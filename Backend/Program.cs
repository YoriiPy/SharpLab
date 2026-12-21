using System.Diagnostics;
using System.Collections.Concurrent;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Completion;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.FindSymbols;
using Microsoft.CodeAnalysis.Host.Mef;
using Microsoft.CodeAnalysis.Text;

var completionHost = MefHostServices.Create(
    MefHostServices.DefaultAssemblies.Concat(new[]
    {
        typeof(CSharpCompilation).Assembly,
        typeof(CompletionService).Assembly,
        typeof(Workspace).Assembly,
        typeof(SymbolFinder).Assembly,
        Assembly.Load("Microsoft.CodeAnalysis.CSharp.Features")
    }));
var cachedReferences = TrustedReferences().ToArray();

var builder = WebApplication.CreateBuilder(args);
builder.WebHost.UseUrls(Environment.GetEnvironmentVariable("IDE_URLS") ?? "http://0.0.0.0:5187");
builder.WebHost.ConfigureKestrel(options => options.Limits.MaxRequestBodySize = 2 * 1024 * 1024);
var app = builder.Build();

var token = Environment.GetEnvironmentVariable("IDE_TOKEN") ?? "";
var listenUrls = Environment.GetEnvironmentVariable("IDE_URLS") ?? "http://0.0.0.0:5187";
bool IsLoopbackUrl(string value) =>
    Uri.TryCreate(value.Trim(), UriKind.Absolute, out var uri) && uri.IsLoopback;
var loopbackOnly = listenUrls.Split(';', StringSplitOptions.RemoveEmptyEntries).All(IsLoopbackUrl);
if (string.IsNullOrEmpty(token) && !loopbackOnly)
    throw new InvalidOperationException("IDE_TOKEN is required for non-loopback listening (fail-closed).");
var sandboxAvailable = File.Exists("/usr/bin/bwrap");
var requireSandbox = !loopbackOnly || Environment.GetEnvironmentVariable("REQUIRE_SANDBOX") == "1";
string TokenHash(string value) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(value)));
bool FixedEquals(string left, string right) =>
    CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(TokenHash(left)), Encoding.UTF8.GetBytes(TokenHash(right)));
var pairings = new ConcurrentDictionary<string, Pairing>();
var analyzeCache = new ConcurrentDictionary<string, AnalyzeDto>();
var analyzeCacheOrder = new LinkedList<string>();
var analyzeCacheLock = new object();
void TouchAnalyzeCache(string key)
{
    lock (analyzeCacheLock)
    {
        analyzeCacheOrder.Remove(key);
        analyzeCacheOrder.AddLast(key);
        while (analyzeCacheOrder.Count > 200)
        {
            var oldest = analyzeCacheOrder.First!.Value;
            analyzeCacheOrder.RemoveFirst();
            analyzeCache.TryRemove(oldest, out _);
        }
    }
}
var runDllCache = new ConcurrentDictionary<string, byte[]>();
var runSemaphore = new SemaphoreSlim(2, 2);
var analyzeSemaphore = new SemaphoreSlim(4, 4);
async Task<IResult> WithAnalysisSlot(HttpContext context, Func<CancellationToken, Task<IResult>> work)
{
    if (!await analyzeSemaphore.WaitAsync(TimeSpan.FromSeconds(2), context.RequestAborted))
        return Results.StatusCode(StatusCodes.Status503ServiceUnavailable);
    using var deadline = CancellationTokenSource.CreateLinkedTokenSource(context.RequestAborted);
    deadline.CancelAfter(TimeSpan.FromSeconds(10));
    try { return await work(deadline.Token); }
    catch (OperationCanceledException) { return Results.StatusCode(StatusCodes.Status503ServiceUnavailable); }
    finally { analyzeSemaphore.Release(); }
}
string CacheKey(object value) => Convert.ToHexString(SHA256.HashData(System.Text.Json.JsonSerializer.SerializeToUtf8Bytes(value)));
bool ValidFiles(IReadOnlyList<SourceFile>? files) =>
    files is not null && files.Count <= 32
    && files.All(f => f is not null
        && !string.IsNullOrWhiteSpace(f.Path) && f.Path.Length <= 256
        && !f.Path.Contains("..") && !Path.IsPathRooted(f.Path)
        && !f.Path.Any(char.IsControl)
        && f.Text is not null && Encoding.UTF8.GetByteCount(f.Text) <= 128 * 1024)
    && files.Sum(f => Encoding.UTF8.GetByteCount(f.Text)) <= 512 * 1024
    && files.Select(f => f.Path.TrimStart('.', '/')).Distinct(StringComparer.OrdinalIgnoreCase).Count() == files.Count;
var issuedTokenHashes = new ConcurrentDictionary<string, byte>();
var issuedTokensLock = new object();
var pairingLock = new object();
var stateDirectory = Environment.GetEnvironmentVariable("STATE_DIRECTORY") ?? "/tmp/ultra-csharp-ide";
Directory.CreateDirectory(stateDirectory);
var issuedTokensPath = Path.Combine(stateDirectory, "issued-tokens.txt");
if (File.Exists(issuedTokensPath))
{
    var migrated = false;
    foreach (var line in File.ReadAllLines(issuedTokensPath))
    {
        var value = line.Trim();
        if (string.IsNullOrWhiteSpace(value)) continue;
        if (value.StartsWith("sha256:", StringComparison.Ordinal))
            issuedTokenHashes[value[7..]] = 0;
        else
        {
            issuedTokenHashes[TokenHash(value)] = 0;
            migrated = true;
        }
    }
    if (migrated)
    {
        File.WriteAllLines(issuedTokensPath, issuedTokenHashes.Keys.Select(x => "sha256:" + x));
        if (OperatingSystem.IsLinux() || OperatingSystem.IsMacOS())
            File.SetUnixFileMode(issuedTokensPath, UnixFileMode.UserRead | UnixFileMode.UserWrite);
    }
}
app.Use(async (context, next) =>
{
    var pairPublic = context.Request.Path == "/api/pair/start"
        || context.Request.Path.StartsWithSegments("/api/pair/status");
    if (!string.IsNullOrEmpty(token)
        && context.Request.Path != "/health"
        && !pairPublic)
    {
        var auth = context.Request.Headers.Authorization.ToString();
        var presented = auth.StartsWith("Bearer ", StringComparison.Ordinal) ? auth[7..] : "";
        if (!FixedEquals(presented, token) && !issuedTokenHashes.ContainsKey(TokenHash(presented)))
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            await context.Response.WriteAsync("Unauthorized");
            return;
        }
    }
    await next();
});

app.MapGet("/health", () => Results.Ok(new
{
    ok = true,
    service = "SharpLab Roslyn",
    version = "8.21.0",
    sandbox = sandboxAvailable,
    features = new[] { "analyze", "complete", "diagnostics", "definition", "references", "rename", "codefix", "run", "run-stream", "pairing" },
    limits = new { maxFiles = 32, maxFileBytes = 128 * 1024, maxTotalBytes = 512 * 1024, maxStdinBytes = 64 * 1024 }
}));


app.MapPost("/api/pair/start", () =>
{
    foreach (var stale in pairings.Where(x => x.Value.ExpiresAt < DateTimeOffset.UtcNow).Select(x => x.Key).ToArray())
        pairings.TryRemove(stale, out _);
    if (pairings.Count >= 20)
        return Results.StatusCode(StatusCodes.Status429TooManyRequests);
    var id = Guid.NewGuid().ToString("N");
    string code;
    do { code = RandomNumberGenerator.GetInt32(100000, 1000000).ToString(); }
    while (pairings.Values.Any(x => x.Code == code && x.ExpiresAt >= DateTimeOffset.UtcNow));
    pairings[id] = new Pairing(code, false, null, DateTimeOffset.UtcNow.AddMinutes(10));
    return Results.Ok(new PairStartDto(id, code));
});

app.MapGet("/api/pair/status/{id}", (string id) =>
{
    if (!pairings.TryGetValue(id, out var pairing) || pairing.ExpiresAt < DateTimeOffset.UtcNow)
        return Results.NotFound();
    if (!pairing.Approved) return Results.Ok(new PairStatusDto(false, null));
    if (!pairings.TryRemove(id, out var claimed) || !claimed.Approved)
        return Results.NotFound();
    return Results.Ok(new PairStatusDto(true, claimed.Token));
});

app.MapPost("/api/pair/approve", (PairApproveRequest request, HttpContext context) =>
{
    var auth = context.Request.Headers.Authorization.ToString();
    var presented = auth.StartsWith("Bearer ", StringComparison.Ordinal) ? auth[7..] : "";
    if (!FixedEquals(presented, token))
        return Results.Unauthorized();
    lock (pairingLock)
    {
        var entry = pairings.FirstOrDefault(x => x.Value.Code == request.Code && !x.Value.Approved && x.Value.ExpiresAt >= DateTimeOffset.UtcNow);
        if (entry.Key is null) return Results.NotFound();
        var issued = Convert.ToHexString(RandomNumberGenerator.GetBytes(32)).ToLowerInvariant();
        var hash = TokenHash(issued);
        issuedTokenHashes[hash] = 0;
        lock (issuedTokensLock)
        {
            File.AppendAllText(issuedTokensPath, "sha256:" + hash + Environment.NewLine);
            if (OperatingSystem.IsLinux() || OperatingSystem.IsMacOS())
                File.SetUnixFileMode(issuedTokensPath, UnixFileMode.UserRead | UnixFileMode.UserWrite);
        }
        pairings[entry.Key] = entry.Value with { Approved = true, Token = issued };
        return Results.Ok(new { ok = true });
    }
});

app.MapPost("/api/diagnostics", (DiagnosticsRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    var compilation = BuildCompilation(request.Files);
    return Results.Ok(ReadDiagnostics(compilation, context.RequestAborted));
});

app.MapPost("/api/complete", async (CompletionRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    return await WithAnalysisSlot(context, async Task<IResult> (CancellationToken token) => Results.Ok(await GetCompletions(request, token)));
});

app.MapPost("/api/analyze", async (CompletionRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    var key = CacheKey(request);
    if (analyzeCache.TryGetValue(key, out var cached)) { TouchAnalyzeCache(key); return Results.Ok(cached); }
    if (!await analyzeSemaphore.WaitAsync(TimeSpan.FromSeconds(2))) return Results.StatusCode(StatusCodes.Status503ServiceUnavailable);
    try
    {
    if (analyzeCache.TryGetValue(key, out cached)) { TouchAnalyzeCache(key); return Results.Ok(cached); }
    var result = await AnalyzeOnce(request, context.RequestAborted);
    analyzeCache[key] = result;
    TouchAnalyzeCache(key);
    return Results.Ok(result);
    }
    finally { analyzeSemaphore.Release(); }
});

async Task<AnalyzeDto> AnalyzeOnce(CompletionRequest request, CancellationToken cancellationToken)
{
    using var workspace = new AdhocWorkspace(completionHost);
    var projectId = ProjectId.CreateNewId();
    var solution = workspace.CurrentSolution
        .AddProject(projectId, "UserProject", "UserProject", LanguageNames.CSharp)
        .WithProjectCompilationOptions(projectId, new CSharpCompilationOptions(OutputKind.ConsoleApplication, nullableContextOptions: NullableContextOptions.Enable))
        .WithProjectParseOptions(projectId, new CSharpParseOptions(LanguageVersion.Preview));
    foreach (var reference in cachedReferences)
        solution = solution.AddMetadataReference(projectId, reference);
    DocumentId? targetId = null;
    foreach (var file in request.Files)
    {
        var documentId = DocumentId.CreateNewId(projectId);
        solution = solution.AddDocument(documentId, file.Path, SourceText.From(file.Text, Encoding.UTF8), filePath: file.Path);
        if (file.Path == request.Path) targetId = documentId;
    }
    var project = solution.GetProject(projectId)!;
    var compilation = await project.GetCompilationAsync(cancellationToken);
    var diagnostics = compilation is CSharpCompilation cs
        ? ReadDiagnostics(cs, cancellationToken)
        : Array.Empty<DiagnosticDto>();
    if (targetId is null) return new AnalyzeDto(diagnostics, Array.Empty<CompletionDto>());
    var document = solution.GetDocument(targetId)!;
    var text = await document.GetTextAsync(cancellationToken);
    var position = Math.Clamp(request.Position, 0, text.Length);
    var service = CompletionService.GetService(document);
    if (service is null) return new AnalyzeDto(diagnostics, Array.Empty<CompletionDto>());
    var completions = await service.GetCompletionsAsync(document, position, cancellationToken: cancellationToken);
    if (completions is null) return new AnalyzeDto(diagnostics, Array.Empty<CompletionDto>());
    var uniqueItems = completions.ItemsList.GroupBy(x => x.DisplayText).Select(x => x.First()).Take(50).ToArray();
    var result = new List<CompletionDto>();
    foreach (var (item, index) in uniqueItems.Select((item, index) => (item, index)))
    {
        var description = index < 25 ? await service.GetDescriptionAsync(document, item, cancellationToken) : null;
        var detail = description?.Text;
        if (!string.IsNullOrWhiteSpace(detail) && detail.Length > 180) detail = detail[..180] + "…";
        result.Add(new CompletionDto(item.DisplayText, item.DisplayText, detail, item.Tags.FirstOrDefault()));
    }
    return new AnalyzeDto(diagnostics, result.ToArray());
}

async Task<CompletionDto[]> GetCompletions(CompletionRequest request, CancellationToken cancellationToken = default)
{
    using var workspace = new AdhocWorkspace(completionHost);
    var projectId = ProjectId.CreateNewId();
    var solution = workspace.CurrentSolution
        .AddProject(projectId, "UserProject", "UserProject", LanguageNames.CSharp)
        .WithProjectCompilationOptions(projectId, new CSharpCompilationOptions(OutputKind.ConsoleApplication, nullableContextOptions: NullableContextOptions.Enable))
        .WithProjectParseOptions(projectId, new CSharpParseOptions(LanguageVersion.Preview));

    foreach (var reference in cachedReferences)
        solution = solution.AddMetadataReference(projectId, reference);

    DocumentId? targetId = null;
    foreach (var file in request.Files)
    {
        var documentId = DocumentId.CreateNewId(projectId);
        solution = solution.AddDocument(documentId, file.Path, SourceText.From(file.Text, Encoding.UTF8), filePath: file.Path);
        if (file.Path == request.Path)
            targetId = documentId;
    }

    if (targetId is null)
        return Array.Empty<CompletionDto>();

    var document = solution.GetDocument(targetId)!;
    var text = await document.GetTextAsync(cancellationToken);
    var position = Math.Clamp(request.Position, 0, text.Length);
    var service = CompletionService.GetService(document);
    if (service is null)
        return Array.Empty<CompletionDto>();

    var completions = await service.GetCompletionsAsync(document, position, cancellationToken: cancellationToken);
    if (completions is null)
        return Array.Empty<CompletionDto>();

    var result = new List<CompletionDto>();
    var uniqueItems = completions.ItemsList
        .GroupBy(x => x.DisplayText)
        .Select(x => x.First())
        .Take(50)
        .ToArray();
    foreach (var (item, index) in uniqueItems.Select((item, index) => (item, index)))
    {
        var description = index < 25 ? await service.GetDescriptionAsync(document, item, cancellationToken) : null;
        var detail = description?.Text;
        if (!string.IsNullOrWhiteSpace(detail) && detail.Length > 180)
            detail = detail[..180] + "…";
        result.Add(new CompletionDto(
            item.DisplayText,
            item.DisplayText,
            detail,
            item.Tags.FirstOrDefault()));
    }

    return result
        .GroupBy(x => x.DisplayText)
        .Select(x => x.First())
        .Take(50)
        .ToArray();
}


app.MapPost("/api/definition", async (CompletionRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    return await WithAnalysisSlot(context, async Task<IResult> (CancellationToken token) =>
    {
    var (document, workspace) = CreateDocument(request);
    using var _workspace = workspace;
    if (document is null) return Results.Ok(Array.Empty<LocationDto>());
    var rootNode = await document.GetSyntaxRootAsync(token);
    var model = await document.GetSemanticModelAsync(token);
    if (rootNode is null || model is null) return Results.Ok(Array.Empty<LocationDto>());
    var position = Math.Clamp(request.Position, 0, rootNode.FullSpan.Length);
    var node = rootNode.FindToken(Math.Max(0, position - 1)).Parent;
    var symbol = node is null ? null : model.GetSymbolInfo(node).Symbol ?? model.GetDeclaredSymbol(node);
    if (symbol is null) return Results.Ok(Array.Empty<LocationDto>());
    return Results.Ok(symbol.Locations.Where(x => x.IsInSource).Select(ToLocation).ToArray());
    });
});

app.MapPost("/api/references", async (CompletionRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    return await WithAnalysisSlot(context, async Task<IResult> (CancellationToken token) =>
    {
    var (document, workspace) = CreateDocument(request);
    using var _workspace = workspace;
    if (document is null) return Results.Ok(Array.Empty<LocationDto>());
    var rootNode = await document.GetSyntaxRootAsync(token);
    var model = await document.GetSemanticModelAsync(token);
    if (rootNode is null || model is null) return Results.Ok(Array.Empty<LocationDto>());
    var position = Math.Clamp(request.Position, 0, rootNode.FullSpan.Length);
    var node = rootNode.FindToken(Math.Max(0, position - 1)).Parent;
    var symbol = node is null ? null : model.GetSymbolInfo(node).Symbol ?? model.GetDeclaredSymbol(node);
    if (symbol is null) return Results.Ok(Array.Empty<LocationDto>());
    var locations = new List<LocationDto>();
    foreach (var doc in document.Project.Documents)
    {
        if (locations.Count >= 200) break;
        token.ThrowIfCancellationRequested();
        var docRoot = await doc.GetSyntaxRootAsync(token);
        var docModel = await doc.GetSemanticModelAsync(token);
        if (docRoot is null || docModel is null) continue;
        foreach (var candidateNode in docRoot.DescendantNodes())
        {
            token.ThrowIfCancellationRequested();
            var candidate = docModel.GetSymbolInfo(candidateNode).Symbol ?? docModel.GetDeclaredSymbol(candidateNode);
            if (candidate is not null && SymbolEqualityComparer.Default.Equals(candidate, symbol))
                locations.Add(ToLocation(candidateNode.GetLocation()));
            if (locations.Count >= 200) break;
        }
    }
    return Results.Ok(locations.Distinct().ToArray());
    });
});

(Document?, AdhocWorkspace) CreateDocument(CompletionRequest request)
{
    var workspace = new AdhocWorkspace(completionHost);
    var projectId = ProjectId.CreateNewId();
    var solution = workspace.CurrentSolution
        .AddProject(projectId, "UserProject", "UserProject", LanguageNames.CSharp)
        .WithProjectCompilationOptions(projectId, new CSharpCompilationOptions(OutputKind.ConsoleApplication, nullableContextOptions: NullableContextOptions.Enable))
        .WithProjectParseOptions(projectId, new CSharpParseOptions(LanguageVersion.Preview));
    foreach (var reference in cachedReferences)
        solution = solution.AddMetadataReference(projectId, reference);
    DocumentId? targetId = null;
    foreach (var file in request.Files)
    {
        var documentId = DocumentId.CreateNewId(projectId);
        solution = solution.AddDocument(documentId, file.Path, SourceText.From(file.Text, Encoding.UTF8), filePath: file.Path);
        if (file.Path == request.Path) targetId = documentId;
    }
    return (targetId is null ? null : solution.GetDocument(targetId), workspace);
}

static LocationDto ToLocation(Location location)
{
    var span = location.GetLineSpan();
    return new LocationDto(
        string.IsNullOrWhiteSpace(span.Path) ? "Program.cs" : span.Path,
        span.StartLinePosition.Line + 1,
        span.StartLinePosition.Character + 1);
}


app.MapPost("/api/rename", async (RenameRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files) || !IsValidIdentifier(request.NewName)) return Results.BadRequest(new { error = "Invalid rename request" });
    return await WithAnalysisSlot(context, async Task<IResult> (CancellationToken token) =>
    {
    var (document, workspace) = CreateDocument(new CompletionRequest(request.Files, request.Path, request.Position));
    using var _workspace = workspace;
    if (document is null) return Results.Ok(request.Files);
    var rootNode = await document.GetSyntaxRootAsync(token);
    var model = await document.GetSemanticModelAsync(token);
    if (rootNode is null || model is null) return Results.Ok(request.Files);
    var position = Math.Clamp(request.Position, 0, rootNode.FullSpan.Length);
    var node = rootNode.FindToken(Math.Max(0, position - 1)).Parent;
    var symbol = node is null ? null : model.GetSymbolInfo(node).Symbol ?? model.GetDeclaredSymbol(node);
    if (symbol is null || string.IsNullOrWhiteSpace(request.NewName)) return Results.Ok(request.Files);
    var result = new List<SourceFile>();
    foreach (var doc in document.Project.Documents)
    {
        token.ThrowIfCancellationRequested();
        var docRoot = await doc.GetSyntaxRootAsync(token);
        var docModel = await doc.GetSemanticModelAsync(token);
        var docText = await doc.GetTextAsync(token);
        if (docRoot is null || docModel is null)
        {
            result.Add(new SourceFile(doc.FilePath ?? doc.Name, docText.ToString()));
            continue;
        }
        var spans = new List<Microsoft.CodeAnalysis.Text.TextSpan>();
        foreach (var candidateNode in docRoot.DescendantNodes())
        {
            var candidate = docModel.GetSymbolInfo(candidateNode).Symbol ?? docModel.GetDeclaredSymbol(candidateNode);
            if (candidate is not null && SymbolEqualityComparer.Default.Equals(candidate, symbol))
            {
                // Prefer the identifier token inside the node.
                var identifierToken = candidateNode.DescendantTokens().FirstOrDefault(t => t.Text == symbol.Name);
                if (identifierToken != default) spans.Add(identifierToken.Span);
            }
        }
        var updated = docText.ToString();
        foreach (var span in spans.Distinct().OrderByDescending(x => x.Start))
        {
            updated = updated.Remove(span.Start, span.Length).Insert(span.Start, request.NewName.Trim());
        }
        result.Add(new SourceFile(doc.FilePath ?? doc.Name, updated));
    }
    return Results.Ok(result);
    });
});


app.MapPost("/api/codefix", (DiagnosticsRequest request) =>
{
    if (!ValidFiles(request.Files)) return Results.BadRequest(new { error = "Invalid files" });
    var compilation = BuildCompilation(request.Files);
    var diagnostics = ReadDiagnostics(compilation);
    var actions = new List<object>();
    foreach (var diagnostic in diagnostics.Take(20))
    {
        var title = diagnostic.Code switch
        {
            "CS1002" => "Вставить точку с запятой",
            "CS1513" => "Добавить закрывающую скобку",
            "CS0246" => "Добавить недостающий using или создать тип",
            "CS0103" => "Исправить имя или создать переменную",
            "CS1061" => "Исправить имя члена типа",
            _ => null
        };
        if (title is not null)
            actions.Add(new { title, code = diagnostic.Code, path = diagnostic.Path, line = diagnostic.Line, column = diagnostic.Column });
    }
    return Results.Ok(actions);
});

app.MapPost("/api/run", async (RunRequest request, HttpContext context) =>
{
    if (!ValidFiles(request.Files) || (request.Stdin?.Length ?? 0) > 64 * 1024)
        return Results.BadRequest(new { error = "Invalid run request" });
    if (!await runSemaphore.WaitAsync(TimeSpan.FromSeconds(2), context.RequestAborted)) return Results.StatusCode(StatusCodes.Status503ServiceUnavailable);
    using var deadline = CancellationTokenSource.CreateLinkedTokenSource(context.RequestAborted);
    deadline.CancelAfter(TimeSpan.FromSeconds(25));
    try
    {
    var stopwatch = Stopwatch.StartNew();
    var compilation = BuildCompilation(request.Files);
    var diagnostics = ReadDiagnostics(compilation, deadline.Token);
    if (diagnostics.Any(x => x.Severity == "Error"))
    {
        return Results.Ok(new RunDto("", "Компиляция не удалась.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics));
    }

    var directory = Path.Combine(Path.GetTempPath(), "ultra-csharp-" + Guid.NewGuid().ToString("N"));
    Directory.CreateDirectory(directory);
    try
    {
        var dllPath = Path.Combine(directory, "UserProgram.dll");
        var runKey = CacheKey(request.Files);
        if (!runDllCache.TryGetValue(runKey, out var dllBytes))
        {
            using var memory = new MemoryStream();
            var emit = compilation.Emit(memory, cancellationToken: deadline.Token);
            if (!emit.Success)
            {
                return Results.Ok(new RunDto("", "Ошибка записи сборки.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics));
            }
            dllBytes = memory.ToArray();
            if (runDllCache.Count > 64) runDllCache.Clear();
            runDllCache[runKey] = dllBytes;
        }
        await File.WriteAllBytesAsync(dllPath, dllBytes, deadline.Token);

        var runtimeMajor = Environment.Version.Major;
        var runtimeConfig = "{\"runtimeOptions\":{\"tfm\":\"net" + runtimeMajor + ".0\",\"framework\":{\"name\":\"Microsoft.NETCore.App\",\"version\":\"" + runtimeMajor + ".0.0\"}}}";
        await File.WriteAllTextAsync(Path.Combine(directory, "UserProgram.runtimeconfig.json"), runtimeConfig, deadline.Token);

        if (requireSandbox && !sandboxAvailable)
            return Results.Ok(new RunDto("", "Не запущено: песочница недоступна.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics));
        var dotnetPath = Environment.ProcessPath ?? "/opt/dotnet/dotnet";
        var dotnetDirectory = Path.GetDirectoryName(dotnetPath) ?? "/opt/dotnet";
        var binds = new List<string> { "--ro-bind /usr /usr" };
        foreach (var path in new[] { "/lib", "/lib64", dotnetDirectory }.Distinct())
            if (Directory.Exists(path)) binds.Add($"--ro-bind {path} {path}");
        var start = sandboxAvailable
            ? new ProcessStartInfo("/usr/bin/bwrap",
                string.Join(" ", binds) + $" --bind \"{directory}\" \"{directory}\" --dev /dev --proc /proc --unshare-net --unshare-pid --unshare-ipc --unshare-uts --cap-drop ALL --new-session --die-with-parent \"{dotnetPath}\" \"{dllPath}\"")
            : new ProcessStartInfo(dotnetPath, $"\"{dllPath}\"");
        start.WorkingDirectory = directory;
        start.RedirectStandardInput = true;
        start.RedirectStandardOutput = true;
        start.RedirectStandardError = true;
        start.UseShellExecute = false;
        start.CreateNoWindow = true;
        start.Environment.Clear();
        start.Environment["PATH"] = Environment.GetEnvironmentVariable("PATH") ?? "/usr/bin:/bin";
        start.Environment["DOTNET_CLI_TELEMETRY_OPTOUT"] = "1";
        // Real RyuJIT in the separate user process: no ReadyToRun image,
        // tiered compilation on, quick JIT for loops, no PGO profiling.
        start.Environment["DOTNET_ReadyToRun"] = "0";
        start.Environment["DOTNET_TieredCompilation"] = "1";
        start.Environment["DOTNET_TieredPGO"] = "0";
        start.Environment["DOTNET_TC_QuickJitForLoops"] = "1";
        start.Environment["HOME"] = directory;
        start.Environment["TMPDIR"] = directory;
        start.Environment["LANG"] = "ru_RU.UTF-8";
        start.Environment["DOTNET_GCHeapHardLimit"] = "0x10000000";

        using var process = Process.Start(start)!;
        var stdoutBuilder = new StringBuilder();
        var stderrBuilder = new StringBuilder();
        async Task ReadLimited(StreamReader reader, StringBuilder builder)
        {
            var buffer = new char[4096];
            while (true)
            {
                var read = await reader.ReadAsync(buffer, 0, buffer.Length);
                if (read == 0) break;
                lock (builder)
                {
                    if (builder.Length < 64_000)
                        builder.Append(buffer, 0, Math.Min(read, 64_000 - builder.Length));
                }
                if (builder.Length >= 64_000)
                {
                    try { process.Kill(entireProcessTree: true); } catch { }
                    break;
                }
            }
        }
        string Snapshot(StringBuilder builder)
        {
            lock (builder) return builder.ToString();
        }
        var stdinTask = Task.Run(async () =>
        {
            try { await process.StandardInput.WriteAsync(request.Stdin ?? ""); process.StandardInput.Close(); } catch { }
        });
        var stdoutTask = ReadLimited(process.StandardOutput, stdoutBuilder);
        var stderrTask = ReadLimited(process.StandardError, stderrBuilder);
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            await Task.WhenAny(Task.WhenAll(stdoutTask, stderrTask), Task.Delay(2000));
            return Results.Ok(new RunDto(Snapshot(stdoutBuilder), "Остановлено: слишком долго (15 секунд).", 124, (int)stopwatch.ElapsedMilliseconds, diagnostics));
        }

        await Task.WhenAny(Task.WhenAll(stdoutTask, stderrTask), Task.Delay(2000));
        var stdout = Limit(Snapshot(stdoutBuilder));
        var stderr = Limit(Snapshot(stderrBuilder));
        var runResult = new RunDto(stdout, stderr, process.ExitCode, (int)stopwatch.ElapsedMilliseconds, diagnostics);
        return Results.Ok(runResult);
    }
    finally
    {
        try { Directory.Delete(directory, recursive: true); } catch { }
    }
    }
    catch (OperationCanceledException)
    {
        return Results.Ok(new RunDto("", "Остановлено: общий дедлайн запуска (25 секунд).", 124, 25000, Array.Empty<DiagnosticDto>()));
    }
    finally { runSemaphore.Release(); }
});

app.MapPost("/api/run/stream", async (RunRequest request, HttpContext context) =>
{
    context.Response.ContentType = "application/x-ndjson";
    var writeLock = new SemaphoreSlim(1, 1);
    async Task WriteEvent(object value)
    {
        await writeLock.WaitAsync();
        try
        {
            await context.Response.WriteAsync(System.Text.Json.JsonSerializer.Serialize(value, new System.Text.Json.JsonSerializerOptions { PropertyNamingPolicy = System.Text.Json.JsonNamingPolicy.CamelCase }) + "\n");
            await context.Response.Body.FlushAsync();
        }
        catch (Exception ex) { Console.Error.WriteLine("run/stream write failed: " + ex.Message); }
        finally { writeLock.Release(); }
    }
    if (!ValidFiles(request.Files) || (request.Stdin?.Length ?? 0) > 64 * 1024)
        { context.Response.StatusCode = StatusCodes.Status400BadRequest; return; }
    if (!await runSemaphore.WaitAsync(TimeSpan.FromSeconds(2), context.RequestAborted)) { context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable; return; }
    using var deadline = CancellationTokenSource.CreateLinkedTokenSource(context.RequestAborted);
    deadline.CancelAfter(TimeSpan.FromSeconds(25));
    try
    {
    var stopwatch = Stopwatch.StartNew();
    var compilation = BuildCompilation(request.Files);
    var diagnostics = ReadDiagnostics(compilation, deadline.Token);
    if (diagnostics.Any(x => x.Severity == "Error"))
    {
        await WriteEvent(new { type = "final", result = new RunDto("", "Компиляция не удалась.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics) }); return;
    }

    var directory = Path.Combine(Path.GetTempPath(), "ultra-csharp-" + Guid.NewGuid().ToString("N"));
    Directory.CreateDirectory(directory);
    try
    {
        var dllPath = Path.Combine(directory, "UserProgram.dll");
        var runKey = CacheKey(request.Files);
        if (!runDllCache.TryGetValue(runKey, out var dllBytes))
        {
            using var memory = new MemoryStream();
            var emit = compilation.Emit(memory, cancellationToken: deadline.Token);
            if (!emit.Success)
            {
                await WriteEvent(new { type = "final", result = new RunDto("", "Ошибка записи сборки.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics) }); return;
            }
            dllBytes = memory.ToArray();
            if (runDllCache.Count > 64) runDllCache.Clear();
            runDllCache[runKey] = dllBytes;
        }
        await File.WriteAllBytesAsync(dllPath, dllBytes, deadline.Token);

        var runtimeMajor = Environment.Version.Major;
        var runtimeConfig = "{\"runtimeOptions\":{\"tfm\":\"net" + runtimeMajor + ".0\",\"framework\":{\"name\":\"Microsoft.NETCore.App\",\"version\":\"" + runtimeMajor + ".0.0\"}}}";
        await File.WriteAllTextAsync(Path.Combine(directory, "UserProgram.runtimeconfig.json"), runtimeConfig, deadline.Token);

        if (requireSandbox && !sandboxAvailable)
        {
            await WriteEvent(new { type = "final", result = new RunDto("", "Не запущено: песочница недоступна.", 1, (int)stopwatch.ElapsedMilliseconds, diagnostics) }); return;
        }
        var dotnetPath = Environment.ProcessPath ?? "/opt/dotnet/dotnet";
        var dotnetDirectory = Path.GetDirectoryName(dotnetPath) ?? "/opt/dotnet";
        var binds = new List<string> { "--ro-bind /usr /usr" };
        foreach (var path in new[] { "/lib", "/lib64", dotnetDirectory }.Distinct())
            if (Directory.Exists(path)) binds.Add($"--ro-bind {path} {path}");
        var start = sandboxAvailable
            ? new ProcessStartInfo("/usr/bin/bwrap",
                string.Join(" ", binds) + $" --bind \"{directory}\" \"{directory}\" --dev /dev --proc /proc --unshare-net --unshare-pid --unshare-ipc --unshare-uts --cap-drop ALL --new-session --die-with-parent \"{dotnetPath}\" \"{dllPath}\"")
            : new ProcessStartInfo(dotnetPath, $"\"{dllPath}\"");
        start.WorkingDirectory = directory;
        start.RedirectStandardInput = true;
        start.RedirectStandardOutput = true;
        start.RedirectStandardError = true;
        start.UseShellExecute = false;
        start.CreateNoWindow = true;
        start.Environment.Clear();
        start.Environment["PATH"] = Environment.GetEnvironmentVariable("PATH") ?? "/usr/bin:/bin";
        start.Environment["DOTNET_CLI_TELEMETRY_OPTOUT"] = "1";
        // Real RyuJIT in the separate user process: no ReadyToRun image,
        // tiered compilation on, quick JIT for loops, no PGO profiling.
        start.Environment["DOTNET_ReadyToRun"] = "0";
        start.Environment["DOTNET_TieredCompilation"] = "1";
        start.Environment["DOTNET_TieredPGO"] = "0";
        start.Environment["DOTNET_TC_QuickJitForLoops"] = "1";
        start.Environment["HOME"] = directory;
        start.Environment["TMPDIR"] = directory;
        start.Environment["LANG"] = "ru_RU.UTF-8";
        start.Environment["DOTNET_GCHeapHardLimit"] = "0x10000000";

        using var process = Process.Start(start)!;
        var stdoutBuilder = new StringBuilder();
        var stderrBuilder = new StringBuilder();
        async Task ReadLimited(StreamReader reader, StringBuilder builder, string kind)
        {
            var buffer = new char[4096];
            while (true)
            {
                var read = await reader.ReadAsync(buffer, 0, buffer.Length);
                if (read == 0) break;
                string chunk;
                lock (builder)
                {
                    var take = Math.Min(read, Math.Max(0, 64_000 - builder.Length));
                    chunk = new string(buffer, 0, take);
                    builder.Append(chunk);
                }
                if (chunk.Length > 0)
                    await WriteEvent(new { type = kind, text = chunk });
                if (builder.Length >= 64_000)
                {
                    try { process.Kill(entireProcessTree: true); } catch { }
                    break;
                }
            }
        }
        string Snapshot(StringBuilder builder)
        {
            lock (builder) return builder.ToString();
        }
        var stdinTask = Task.Run(async () =>
        {
            try { await process.StandardInput.WriteAsync(request.Stdin ?? ""); process.StandardInput.Close(); } catch { }
        });
        var stdoutTask = ReadLimited(process.StandardOutput, stdoutBuilder, "stdout");
        var stderrTask = ReadLimited(process.StandardError, stderrBuilder, "stderr");
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            await Task.WhenAny(Task.WhenAll(stdoutTask, stderrTask), Task.Delay(2000));
            await WriteEvent(new { type = "final", result = new RunDto(Snapshot(stdoutBuilder), "Остановлено: слишком долго (15 секунд).", 124, (int)stopwatch.ElapsedMilliseconds, diagnostics) }); return;
        }

        await Task.WhenAny(Task.WhenAll(stdoutTask, stderrTask), Task.Delay(2000));
        var stdout = Limit(Snapshot(stdoutBuilder));
        var stderr = Limit(Snapshot(stderrBuilder));
        await WriteEvent(new { type = "final", result = new RunDto(stdout, stderr, process.ExitCode, (int)stopwatch.ElapsedMilliseconds, diagnostics) }); return;
    }
    finally
    {
        try { Directory.Delete(directory, recursive: true); } catch { }
    }
    }
    catch (OperationCanceledException)
    {
        await WriteEvent(new { type = "final", result = new RunDto("", "Остановлено: общий дедлайн запуска (25 секунд).", 124, 25000, Array.Empty<DiagnosticDto>()) }); return;
    }
    finally { runSemaphore.Release(); }
});

_ = Task.Run(async () =>
{
    try
    {
        var warmup = new CompletionRequest(
            new List<SourceFile> { new("Program.cs", "using System; class P{static void Main(){Console.}}") },
            "Program.cs",
            49);
        await GetCompletions(warmup);
        var template = new List<SourceFile> { new("Program.cs", "using System; class P{static void Main(){Console.WriteLine(\"SharpLab\");}}") };
        var compilation = BuildCompilation(template);
        _ = ReadDiagnostics(compilation);
        using var memory = new MemoryStream();
        if (compilation.Emit(memory).Success)
            runDllCache[CacheKey(template)] = memory.ToArray();
    }
    catch { }
});

app.Run();

bool IsValidIdentifier(string? value)
{
    if (string.IsNullOrWhiteSpace(value) || value.Length > 128) return false;
    var name = value.Trim();
    if (!(char.IsLetter(name[0]) || name[0] == '_')) return false;
    return name.All(ch => char.IsLetterOrDigit(ch) || ch == '_');
}

CSharpCompilation BuildCompilation(IReadOnlyList<SourceFile> files)
{
    var trees = files.Select(file =>
        CSharpSyntaxTree.ParseText(
            SourceText.From(file.Text, Encoding.UTF8),
            new CSharpParseOptions(LanguageVersion.Preview),
            path: file.Path));

    return CSharpCompilation.Create(
        "UserProgram",
        trees,
        cachedReferences,
        new CSharpCompilationOptions(
            OutputKind.ConsoleApplication,
            optimizationLevel: OptimizationLevel.Release,
            nullableContextOptions: NullableContextOptions.Enable));
}

static IEnumerable<MetadataReference> TrustedReferences()
{
    var trusted = AppContext.GetData("TRUSTED_PLATFORM_ASSEMBLIES") as string ?? "";
    var allowed = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
    {
        "System.Private.CoreLib.dll", "System.Runtime.dll", "System.Console.dll",
        "System.Collections.dll", "System.Collections.Concurrent.dll", "System.Linq.dll",
        "System.Threading.dll", "System.Threading.Tasks.dll", "System.IO.dll",
        "System.Net.Http.dll", "System.Private.Uri.dll", "System.Text.Json.dll", "System.Text.RegularExpressions.dll",
        "System.Globalization.dll", "System.Reflection.dll", "System.Runtime.Extensions.dll",
        "System.ComponentModel.dll", "System.ObjectModel.dll", "netstandard.dll"
    };
    foreach (var path in trusted.Split(Path.PathSeparator, StringSplitOptions.RemoveEmptyEntries))
    {
        if (File.Exists(path) && allowed.Contains(Path.GetFileName(path)))
            yield return MetadataReference.CreateFromFile(path);
    }
}

static DiagnosticDto[] ReadDiagnostics(CSharpCompilation compilation, CancellationToken cancellationToken = default)
{
    return compilation.GetDiagnostics(cancellationToken)
        .Where(d => d.Severity is DiagnosticSeverity.Error or DiagnosticSeverity.Warning)
        .Take(200)
        .Select(d =>
        {
            var span = d.Location.GetLineSpan();
            return new DiagnosticDto(
                string.IsNullOrWhiteSpace(span.Path) ? "Program.cs" : span.Path,
                span.StartLinePosition.Line + 1,
                span.StartLinePosition.Character + 1,
                d.Severity.ToString(),
                d.GetMessage(),
                d.Id,
                d.Location.SourceSpan.Start,
                d.Location.SourceSpan.Length);
        })
        .ToArray();
}

static string Limit(string value) => value.Length <= 64_000 ? value : value[..64_000] + "\n[вывод обрезан]";

public sealed record Pairing(string Code, bool Approved, string? Token, DateTimeOffset ExpiresAt);
public sealed record PairStartDto(string Id, string Code);
public sealed record PairStatusDto(bool Approved, string? Token);
public sealed record PairApproveRequest(string Code);
public sealed record SourceFile(string Path, string Text);
public sealed record DiagnosticsRequest(List<SourceFile> Files);
public sealed record CompletionRequest(List<SourceFile> Files, string Path, int Position);
public sealed record RenameRequest(List<SourceFile> Files, string Path, int Position, string NewName);
public sealed record RunRequest(List<SourceFile> Files, string? Stdin);
public sealed record CompletionDto(string DisplayText, string InsertText, string? Detail, string? Kind);
public sealed record DiagnosticDto(string Path, int Line, int Column, string Severity, string Message, string? Code, int Start = 0, int Length = 0);
public sealed record LocationDto(string Path, int Line, int Column);
public sealed record AnalyzeDto(DiagnosticDto[] Diagnostics, CompletionDto[] Completions);
public sealed record RunDto(string Stdout, string Stderr, int ExitCode, int Milliseconds, DiagnosticDto[] Diagnostics);
