import Foundation
import Security

@MainActor
final class ProjectStore: ObservableObject {
    @Published var projects: [IDEProject] = []
    @Published var settings = IDESettings() {
        didSet { saveSettings() }
    }

    private let fm = FileManager.default
    private var root: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Projects", isDirectory: true)
    }
    private var filesCache: [UUID: [ProjectFile]] = [:]
    private var contentCache: [String: String] = [:]
    private func cacheKey(_ file: ProjectFile, _ project: IDEProject) -> String { "\(project.id.uuidString)/\(file.relativePath)" }
    private func invalidateCache(_ project: IDEProject) {
        filesCache[project.id] = nil
        contentCache = contentCache.filter { !$0.key.hasPrefix(project.id.uuidString + "/") }
    }
    private var metadataURL: URL { root.appendingPathComponent("projects.json") }
    private var settingsURL: URL { root.appendingPathComponent("settings.json") }

    init() {
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        load()
        if projects.isEmpty {
            _ = createProject(name: "HelloCSharp")
        }
    }

    func projectURL(_ project: IDEProject) -> URL {
        root.appendingPathComponent(project.id.uuidString, isDirectory: true)
    }

    @discardableResult
    func createProject(name: String, template: String = "Console") -> IDEProject {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let project = IDEProject(name: clean.isEmpty ? "Новый проект" : clean)
        let url = projectURL(project)
        try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        let program: String
        switch template {
        case "Game":
            program = """
            using System;
            using System.Collections.Generic;

            class Player
            {
                public string Name { get; set; }
                public int Health { get; set; }
                public Player(string name) { Name = name; Health = 100; }
                public void Heal(int amount) { Health += amount; }
            }

            static class Program
            {
                static void Main()
                {
                    var player = new Player("Герой");
                    player.Heal(20);
                    Console.WriteLine($"{player.Name}: {player.Health} HP");
                }
            }
            """
        case "Collections":
            program = """
            using System;
            using System.Collections.Generic;

            static class Program
            {
                static void Main()
                {
                    var items = new List<string> { "меч", "щит", "зелье" };
                    foreach (var item in items) Console.WriteLine(item);
                    var prices = new Dictionary<string, int>();
                    prices["меч"] = 50;
                    Console.WriteLine($"Меч: {prices["меч"]}");
                }
            }
            """
        case "EnemyAI":
            program = """
            using System;

            enum EnemyState { Patrol, Chase, Search, Attack }

            static class Program
            {
                static void Main()
                {
                    double distance = 1.5;
                    bool visible = true;
                    EnemyState state;
                    if (distance <= 2 && visible) state = EnemyState.Attack;
                    else if (visible) state = EnemyState.Chase;
                    else if (distance <= 12) state = EnemyState.Search;
                    else state = EnemyState.Patrol;
                    switch (state)
                    {
                        case EnemyState.Attack:
                            Console.WriteLine("Враг атакует!");
                            break;
                        case EnemyState.Chase:
                            Console.WriteLine("Враг преследует");
                            break;
                        case EnemyState.Search:
                            Console.WriteLine("Враг ищет");
                            break;
                        default:
                            Console.WriteLine("Враг патрулирует");
                            break;
                    }
                }
            }
            """
        case "Shop":
            program = """
            using System;
            using System.Collections.Generic;

            static class Program
            {
                static void Main()
                {
                    var prices = new Dictionary<string, int>();
                    prices["аптечка"] = 50;
                    prices["батарейка"] = 30;
                    prices["нож"] = 25;
                    Console.WriteLine("Магазин:");
                    foreach (var item in prices) Console.WriteLine($"{item.Key} - {item.Value} ₽");
                    Console.Write("Что купить? ");
                    string choice = Console.ReadLine();
                    if (prices.ContainsKey(choice))
                    {
                        Console.WriteLine($"Куплено: {choice} за {prices[choice]} ₽");
                    }
                    else
                    {
                        Console.WriteLine("Такого товара нет");
                    }
                }
            }
            """
        case "Monster":
            program = """
            using System;

            // Твоя идея: монстр добреет от доброты, но убьёт, если заметит манипуляцию.
            class Monster
            {
                public int Humanity { get; set; }
                public int Suspicion { get; set; }

                public void Act(string action)
                {
                    if (action == "еда") Humanity += 25;
                    else if (action == "спокойно") Humanity += 15;
                    else if (action == "резко") Suspicion += 30;
                    else if (action == "оружие") Suspicion += 45;
                    Console.WriteLine($"Действие: {action}. Человечность {Humanity}, подозрение {Suspicion}");
                }
            }

            static class Program
            {
                static void Main()
                {
                    var monster = new Monster();
                    string[] actions = { "спокойно", "еда", "спокойно", "еда" };
                    foreach (var action in actions) monster.Act(action);
                    if (monster.Suspicion >= 60) Console.WriteLine("Он понял манипуляцию. Конец.");
                    else if (monster.Humanity >= 80) Console.WriteLine("Он снова становится человеком.");
                    else Console.WriteLine("Он ещё монстр, но уже слушает тебя.");
                }
            }
            """
        case "Safe":
            program = """
            using System;

            static class Program
            {
                static void Main()
                {
                    int code = 1947;
                    int attempts = 5;
                    while (attempts > 0)
                    {
                        Console.Write($"Код сейфа, попыток осталось: {attempts}. Ввод: ");
                        string input = Console.ReadLine();
                        if (!int.TryParse(input, out var guess))
                        {
                            Console.WriteLine("Нужны только цифры.");
                            continue;
                        }
                        if (guess == code)
                        {
                            Console.WriteLine("Сейф открыт!");
                            return;
                        }
                        attempts--;
                        Console.WriteLine("Неверный код.");
                    }
                    Console.WriteLine("Сейф заблокирован.");
                }
            }
            """
        default:
            program = """
            using System;

            namespace \(sanitizedNamespace(project.name))
            {
                static class Program
                {
                    static void Main()
                    {
                        Console.WriteLine("Hello, C#!");
                    }
                }
            }
            """
        }
        try? program.write(to: url.appendingPathComponent("Program.cs"), atomically: true, encoding: .utf8)
        let csproj = """
        <Project Sdk="Microsoft.NET.Sdk">
          <PropertyGroup>
            <OutputType>Exe</OutputType>
            <TargetFramework>net9.0</TargetFramework>
            <ImplicitUsings>enable</ImplicitUsings>
            <Nullable>enable</Nullable>
          </PropertyGroup>
        </Project>
        """
        try? csproj.write(to: url.appendingPathComponent("\(project.name).csproj"), atomically: true, encoding: .utf8)
        projects.insert(project, at: 0)
        saveProjects()
        return project
    }

    private func sanitizedNamespace(_ name: String) -> String {
        let filtered = name.filter { $0.isLetter || $0.isNumber || $0 == "_" }
        if filtered.isEmpty { return "MyProject" }
        return filtered.first!.isNumber ? "Project" + filtered : filtered
    }

    func deleteProject(_ project: IDEProject) {
        invalidateCache(project)
        try? fm.removeItem(at: projectURL(project))
        projects.removeAll { $0.id == project.id }
        saveProjects()
    }

    func toggleFavorite(_ project: IDEProject) {
        guard let index = projects.firstIndex(where: { $0.id == project.id }) else { return }
        projects[index].favorite.toggle()
        saveProjects()
    }

    func files(in project: IDEProject) -> [ProjectFile] {
        if let cached = filesCache[project.id] { return cached }
        let base = projectURL(project)
        guard let enumerator = fm.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey]) else { return [] }
        var result: [ProjectFile] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            let basePath = base.standardizedFileURL.path
            let fullPath = url.standardizedFileURL.path
            var relative = fullPath.hasPrefix(basePath + "/") ? String(fullPath.dropFirst(basePath.count + 1)) : url.lastPathComponent
            while relative.hasPrefix("/") { relative.removeFirst() }
            if relative.hasPrefix(".sharplab-backup/") { continue }
            result.append(ProjectFile(relativePath: relative))
        }
        let sorted = result.sorted { left, right in
            func rank(_ file: ProjectFile) -> Int {
                if file.name == "Program.cs" { return 0 }
                if file.isCode { return 1 }
                if file.relativePath.hasSuffix(".csproj") { return 3 }
                return 2
            }
            if rank(left) != rank(right) { return rank(left) < rank(right) }
            return left.relativePath.localizedStandardCompare(right.relativePath) == .orderedAscending
        }
        filesCache[project.id] = sorted
        return sorted
    }

    func read(_ file: ProjectFile, in project: IDEProject) -> String {
        let key = cacheKey(file, project)
        if let cached = contentCache[key] { return cached }
        let url = projectURL(project).appendingPathComponent(file.relativePath)
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        contentCache[key] = text
        return text
    }

    func write(_ text: String, to file: ProjectFile, in project: IDEProject) {
        let url = projectURL(project).appendingPathComponent(file.relativePath)
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let old = try? String(contentsOf: url, encoding: .utf8)
        if old == text { return }
        if let old {
            let backup = projectURL(project).appendingPathComponent(".sharplab-backup").appendingPathComponent(file.relativePath + ".bak")
            try? fm.createDirectory(at: backup.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? old.write(to: backup, atomically: true, encoding: .utf8)
        }
        try? text.write(to: url, atomically: true, encoding: .utf8)
        contentCache[cacheKey(file, project)] = text
    }

    func createFile(named name: String, in project: IDEProject) -> ProjectFile? {
        invalidateCache(project)
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("..") else { return nil }
        let file = ProjectFile(relativePath: clean)
        let url = projectURL(project).appendingPathComponent(clean)
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: url.path) {
            let initial = clean.hasSuffix(".cs") ? "using System;\n\n" : ""
            try? initial.write(to: url, atomically: true, encoding: .utf8)
        }
        touch(project)
        return file
    }

    func deleteFile(_ file: ProjectFile, in project: IDEProject) {
        invalidateCache(project)
        try? fm.removeItem(at: projectURL(project).appendingPathComponent(file.relativePath))
        touch(project)
    }

    func renameFile(_ file: ProjectFile, to newName: String, in project: IDEProject) -> ProjectFile? {
        invalidateCache(project)
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains("..") else { return nil }
        let source = projectURL(project).appendingPathComponent(file.relativePath)
        let target = projectURL(project).appendingPathComponent(clean)
        try? fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        do {
            try fm.moveItem(at: source, to: target)
            touch(project)
            return ProjectFile(relativePath: clean)
        } catch {
            return nil
        }
    }

    func importFile(from source: URL, into project: IDEProject) {
        invalidateCache(project)
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let target = projectURL(project).appendingPathComponent(source.lastPathComponent)
        try? fm.removeItem(at: target)
        try? fm.copyItem(at: source, to: target)
        touch(project)
    }

    private func touch(_ project: IDEProject) {
        guard let index = projects.firstIndex(where: { $0.id == project.id }) else { return }
        projects[index].modifiedAt = Date()
        saveProjects()
    }

    private func load() {
        if let data = try? Data(contentsOf: metadataURL),
           let decoded = try? JSONDecoder().decode([IDEProject].self, from: data) {
            projects = decoded.sorted { $0.modifiedAt > $1.modifiedAt }
        }
        if let data = try? Data(contentsOf: settingsURL),
           var decoded = try? JSONDecoder().decode(IDESettings.self, from: data) {
            if decoded.backendToken.isEmpty {
                decoded.backendToken = TokenKeychain.read()
            }
            // One-time comfort migration (8.31): the old 15pt+ default and
            // tall keyboard ate the code area on iPhone. Clamp once, then
            // the user's own slider choices are respected forever.
            if (decoded.comfortVersion ?? 0) < 1 {
                decoded.fontSize = min(decoded.fontSize, 13)
                decoded.keyboardScale = min(decoded.keyboardScale ?? 0.82, 0.82)
                if decoded.lineHeightScale == nil { decoded.lineHeightScale = 1.14 }
                decoded.comfortVersion = 1
            }
            settings = decoded
        } else {
            var fresh = IDESettings()
            fresh.backendToken = TokenKeychain.read()
            fresh.comfortVersion = 1
            settings = fresh
        }
    }

    private func saveProjects() {
        if let data = try? JSONEncoder().encode(projects) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    private func saveSettings() {
        TokenKeychain.write(settings.backendToken)
        var copy = settings
        copy.backendToken = ""
        if let data = try? JSONEncoder().encode(copy) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }
}

// Backend token lives in Keychain, not in settings.json.
enum TokenKeychain {
    private static let service = "com.gasan.ultracsharpide"
    private static let account = "backend-token"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func write(_ token: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        if token.isEmpty {
            SecItemDelete(query as CFDictionary)
            return
        }
        let attributes: [String: Any] = [kSecValueData as String: Data(token.utf8)]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = Data(token.utf8)
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(insert as CFDictionary, nil)
        }
    }
}
