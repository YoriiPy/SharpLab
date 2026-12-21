import Foundation

enum LocalValue {
    case int(Int)
    case double(Double)
    case bool(Bool)
    case string(String)
    case object(LocalObject)
    case null

    var text: String {
        switch self {
        case .int(let value): return String(value)
        case .double(let value):
            return value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(value)
        case .bool(let value): return value ? "True" : "False"
        case .string(let value): return value
        case .object(let value): return value.className
        case .null: return ""
        }
    }

    var number: Double {
        switch self {
        case .int(let value): return Double(value)
        case .double(let value): return value
        case .bool(let value): return value ? 1 : 0
        case .string(let value): return Double(value) ?? 0
        default: return 0
        }
    }

    var truthy: Bool {
        switch self {
        case .bool(let value): return value
        case .int(let value): return value != 0
        case .double(let value): return value != 0
        case .string(let value): return !value.isEmpty
        case .object: return true
        case .null: return false
        }
    }
}

final class LocalObject {
    let className: String
    var fields: [String: LocalValue] = [:]
    init(className: String) { self.className = className }
}

struct LocalMethod {
    let name: String
    let className: String?
    let parameters: [String]
    let body: String
}

struct LocalClass {
    let name: String
    var fields: [String: String] = [:]
    var methods: [String: LocalMethod] = [:]
}

enum LocalCSharp {
    static let keywords = ["using", "namespace", "class", "struct", "interface", "enum", "public", "private", "protected", "static", "void", "int", "double", "float", "bool", "string", "char", "var", "if", "else", "while", "for", "foreach", "return", "break", "continue", "new", "true", "false", "null", "this", "base", "switch", "case", "default", "try", "catch", "finally", "throw", "async", "await", "Task", "List", "Dictionary", "Console", "Math", "Convert", "String", "DateTime", "Random"]
    struct DocumentationItem { let title: String; let signature: String; let text: String }
    static let documentation: [DocumentationItem] = [
        DocumentationItem(title: "Console.WriteLine", signature: "void WriteLine(object value)", text: "Печатает значение и перевод строки. Пример: Console.WriteLine(\"Привет\");"),
        DocumentationItem(title: "Console.ReadLine", signature: "string ReadLine()", text: "Читает строку ввода. Для числа: int.Parse(Console.ReadLine()!)."),
        DocumentationItem(title: "Math.Max", signature: "double Max(double a, double b)", text: "Возвращает большее из двух чисел."),
        DocumentationItem(title: "Math.Pow", signature: "double Pow(double x, double y)", text: "Возводит x в степень y."),
        DocumentationItem(title: "Convert.ToInt32", signature: "int ToInt32(object value)", text: "Преобразует значение в целое число int."),
        DocumentationItem(title: "List<T>", signature: "List<T> items = new();", text: "Динамический список. Методы: Add, Remove, Contains, Count."),
        DocumentationItem(title: "Dictionary<TKey,TValue>", signature: "Dictionary<string,int> map = new();", text: "Словарь ключ-значение для быстрого поиска по ключу."),
        DocumentationItem(title: "string.Length", signature: "int Length { get; }", text: "Количество символов в строке."),
        DocumentationItem(title: "if / else", signature: "if (condition) { } else { }", text: "Выполняет блок, если условие истинно, иначе else."),
        DocumentationItem(title: "while", signature: "while (condition) { }", text: "Повторяет блок, пока условие истинно."),
        DocumentationItem(title: "for", signature: "for (int i = 0; i < 10; i++) { }", text: "Цикл со счётчиком."),
        DocumentationItem(title: "class", signature: "class Player { public int Health { get; set; } }", text: "Класс описывает объект, его поля, свойства и методы.")
    ]
    static let members: [String: [String]] = [
        "Console": ["WriteLine", "Write", "ReadLine", "ReadKey", "Clear", "ForegroundColor", "BackgroundColor", "ResetColor"],
        "Math": ["Abs", "Max", "Min", "Pow", "Sqrt", "Round", "Floor", "Ceiling", "PI", "E"],
        "Convert": ["ToInt32", "ToDouble", "ToString", "ToBoolean"],
        "String": ["Empty", "IsNullOrEmpty", "IsNullOrWhiteSpace", "Format", "Join", "Concat"],
        "DateTime": ["Now", "Today", "UtcNow"],
        "Random": ["Next", "NextDouble"]
    ]

    static func completions(files: [SourcePayload], currentPath: String, text: String, cursor: Int) -> [CompletionItem] {
        let ns = text as NSString
        let safeCursor = max(0, min(cursor, ns.length))
        let prefix = ns.substring(to: safeCursor)
        var names: [String] = []

        if let dot = prefix.lastIndex(of: ".") {
            let before = String(prefix[..<dot])
            let owner = before.split { !$0.isLetter && !$0.isNumber && $0 != "_" }.last.map(String.init) ?? ""
            if let known = members[owner] {
                names = known
            } else {
                let typeName = inferType(owner: owner, in: prefix) ?? owner
                let classes = parseClasses(files)
                if let localClass = classes[typeName] {
                    names = Array(localClass.fields.keys) + Array(localClass.methods.keys)
                }
            }
            names += ["ToString", "Equals", "GetHashCode", "GetType"]
        } else {
            names = keywords + symbols(files: files)
            names += ["Console.WriteLine", "Console.ReadLine", "if ()", "while ()", "for ()", "foreach ()", "class", "static void Main"]
        }

        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }.prefix(60).map {
            CompletionItem(displayText: $0, insertText: $0, detail: "Локально, без интернета", kind: "local")
        }
    }

    static func diagnostics(files: [SourcePayload]) -> [DiagnosticItem] {
        var result: [DiagnosticItem] = []
        for file in files {
            let text = stripStringsAndComments(file.text)
            for pair in [("(", ")"), ("{", "}"), ("[", "]")] {
                let open = text.filter { String($0) == pair.0 }.count
                let close = text.filter { String($0) == pair.1 }.count
                if open != close {
                    result.append(DiagnosticItem(path: file.path, line: 1, column: 1, severity: "Error", message: "Несбалансированные скобки \(pair.0)\(pair.1): \(open) / \(close)", code: "LOCAL001"))
                }
            }
            if !file.text.contains("Main") && file.path == "Program.cs" {
                result.append(DiagnosticItem(path: file.path, line: 1, column: 1, severity: "Warning", message: "Не найден метод Main", code: "LOCAL002"))
            }
        }
        return result
    }

    static func definition(files: [SourcePayload], text: String, cursor: Int) -> [LocationItem] {
        let word = wordAt(text: text, cursor: cursor)
        guard !word.isEmpty else { return [] }
        var result: [LocationItem] = []
        for file in files {
            for (index, line) in file.text.components(separatedBy: "\n").enumerated() {
                if line.contains("class \(word)") || line.contains("struct \(word)") || line.contains(" \(word)(") || line.contains(" \(word) {") {
                    result.append(LocationItem(path: file.path, line: index + 1, column: 1))
                }
            }
        }
        return result
    }

    static func references(files: [SourcePayload], text: String, cursor: Int) -> [LocationItem] {
        let word = wordAt(text: text, cursor: cursor)
        guard !word.isEmpty else { return [] }
        var result: [LocationItem] = []
        for file in files {
            for (index, line) in file.text.components(separatedBy: "\n").enumerated() where line.contains(word) {
                result.append(LocationItem(path: file.path, line: index + 1, column: 1))
            }
        }
        return Array(result.prefix(200))
    }

    static func run(files: [SourcePayload], stdin: String) -> RunResult {
        let started = Date()
        let interpreter = LocalInterpreter(files: files, stdin: stdin)
        let output = interpreter.runMain()
        let milliseconds = Int(Date().timeIntervalSince(started) * 1000)
        return RunResult(stdout: output.stdout, stderr: output.stderr, exitCode: output.exitCode, milliseconds: milliseconds, diagnostics: diagnostics(files: files))
    }

    static func symbols(files: [SourcePayload]) -> [String] {
        var result: [String] = []
        let patterns = [
            #"\b(?:class|struct|interface|enum)\s+([A-Za-z_][A-Za-z0-9_]*)"#,
            #"\b(?:public|private|protected|internal|static|\s)+\s*(?:void|int|double|float|bool|string|char|var|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\("#,
            #"\b(?:int|double|float|bool|string|char|var)\s+([A-Za-z_][A-Za-z0-9_]*)\b"#
        ]
        for file in files {
            for pattern in patterns {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                let range = NSRange(file.text.startIndex..., in: file.text)
                for match in regex.matches(in: file.text, range: range) where match.numberOfRanges > 1 {
                    if let range = Range(match.range(at: 1), in: file.text) {
                        result.append(String(file.text[range]))
                    }
                }
            }
        }
        return result
    }

    static func parseClasses(_ files: [SourcePayload]) -> [String: LocalClass] {
        var classes: [String: LocalClass] = [:]
        for file in files {
            let text = file.text
            guard let regex = try? NSRegularExpression(pattern: #"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)"#) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let nameRange = Range(match.range(at: 1), in: text),
                      let brace = text[Range(match.range, in: text)!.upperBound...].firstIndex(of: "{"),
                      let body = balancedBody(in: text, openingBrace: brace) else { continue }
                let name = String(text[nameRange])
                var localClass = LocalClass(name: name)
                localClass.fields = parseFields(body)
                for method in parseMethods(body, className: name) {
                    localClass.methods[method.name] = method
                }
                classes[name] = localClass
            }
        }
        return classes
    }

    static func parseMethods(_ text: String, className: String?) -> [LocalMethod] {
        var result: [LocalMethod] = []
        guard let regex = try? NSRegularExpression(pattern: #"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(([^()]*)\)\s*\{"#) else { return result }
        let range = NSRange(text.startIndex..., in: text)
        let blocked: Set<String> = ["if", "while", "for", "foreach", "switch", "catch", "using", "lock"]
        for match in regex.matches(in: text, range: range) {
            guard let nameRange = Range(match.range(at: 1), in: text),
                  let paramsRange = Range(match.range(at: 2), in: text),
                  let fullRange = Range(match.range, in: text) else { continue }
            let name = String(text[nameRange])
            if blocked.contains(name) { continue }
            let brace = text.index(before: fullRange.upperBound)
            guard let body = balancedBody(in: text, openingBrace: brace) else { continue }
            let params = String(text[paramsRange]).split(separator: ",").map { part in
                part.split(separator: " ").last.map(String.init) ?? ""
            }.filter { !$0.isEmpty }
            result.append(LocalMethod(name: name, className: className, parameters: params, body: body))
        }
        return result
    }

    static func balancedBody(in text: String, openingBrace: String.Index) -> String? {
        var depth = 0
        var index = openingBrace
        var inString = false
        var escaped = false
        while index < text.endIndex {
            let char = text[index]
            if escaped {
                escaped = false
            } else if char == "\\" && inString {
                escaped = true
            } else if char == "\"" {
                inString.toggle()
            } else if !inString && char == "{" {
                depth += 1
            } else if !inString && char == "}" {
                depth -= 1
                if depth == 0 {
                    let start = text.index(after: openingBrace)
                    return String(text[start..<index])
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    private static func parseFields(_ body: String) -> [String: String] {
        var fields: [String: String] = [:]
        guard let regex = try? NSRegularExpression(pattern: #"\b(?:public|private|protected|internal)?\s*(int|double|float|bool|string|char)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:\{[^}]*\}|;|=)"#) else { return fields }
        let range = NSRange(body.startIndex..., in: body)
        for match in regex.matches(in: body, range: range) {
            if let typeRange = Range(match.range(at: 1), in: body),
               let nameRange = Range(match.range(at: 2), in: body) {
                fields[String(body[nameRange])] = String(body[typeRange])
            }
        }
        return fields
    }

    private static func inferType(owner: String, in prefix: String) -> String? {
        let patterns = [
            "var\\s+\(owner)\\s*=\\s*new\\s+([A-Za-z_][A-Za-z0-9_]*)",
            "([A-Z][A-Za-z0-9_]*)\\s+\(owner)\\b"
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: prefix, range: NSRange(prefix.startIndex..., in: prefix)),
                  match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: prefix) else { continue }
            return String(prefix[range])
        }
        return nil
    }

    private static func wordAt(text: String, cursor: Int) -> String {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        var start = safe
        var end = safe
        while start > 0 {
            let char = ns.substring(with: NSRange(location: start - 1, length: 1))
            if char.range(of: "[A-Za-z0-9_]", options: .regularExpression) == nil { break }
            start -= 1
        }
        while end < ns.length {
            let char = ns.substring(with: NSRange(location: end, length: 1))
            if char.range(of: "[A-Za-z0-9_]", options: .regularExpression) == nil { break }
            end += 1
        }
        return ns.substring(with: NSRange(location: start, length: end - start))
    }

    private static func stripStringsAndComments(_ text: String) -> String {
        var result = ""
        var inString = false
        var escaped = false
        for char in text {
            if escaped {
                escaped = false
                result.append(" ")
            } else if char == "\\" && inString {
                escaped = true
                result.append(" ")
            } else if char == "\"" {
                inString.toggle()
                result.append(" ")
            } else {
                result.append(inString ? " " : char)
            }
        }
        return result
    }
}

final class LocalInterpreter {
    private let files: [SourcePayload]
    private var inputLines: [String]
    private var output = ""
    private var error = ""
    private var steps = 0
    private let classes: [String: LocalClass]
    private let methods: [String: LocalMethod]

    init(files: [SourcePayload], stdin: String) {
        self.files = files
        self.inputLines = stdin.components(separatedBy: "\n")
        self.classes = LocalCSharp.parseClasses(files)
        var allMethods: [String: LocalMethod] = [:]
        for file in files {
            for method in LocalCSharp.parseMethods(file.text, className: nil) {
                allMethods[method.name] = method
            }
        }
        self.methods = allMethods
    }

    func runMain() -> (stdout: String, stderr: String, exitCode: Int) {
        guard let main = methods["Main"] else {
            // Top-level statements fallback: run the first file without using/class wrappers.
            if let first = files.first {
                var env: [String: LocalValue] = [:]
                _ = execute(body: first.text, env: &env, thisObject: nil)
                return (output, error, error.isEmpty ? 0 : 1)
            }
            return ("", "Не найден метод Main", 1)
        }
        var env: [String: LocalValue] = [:]
        _ = execute(body: main.body, env: &env, thisObject: nil)
        return (output, error, error.isEmpty ? 0 : 1)
    }

    private enum Flow { case normal, breakLoop, continueLoop, returned(LocalValue) }

    private func execute(body: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        var parser = StatementParser(text: body)
        while let statement = parser.next() {
            steps += 1
            if steps > 200_000 {
                error = "Локальный запуск остановлен: слишком много шагов"
                return .returned(.null)
            }
            let flow = execute(statement: statement, env: &env, thisObject: thisObject)
            if case .normal = flow { continue }
            return flow
        }
        return .normal
    }

    private func execute(statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        let trimmed = statement.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("using ") || trimmed.hasPrefix("namespace ") { return .normal }
        if trimmed == "break" { return .breakLoop }
        if trimmed == "continue" { return .continueLoop }
        if trimmed.hasPrefix("return") {
            let expr = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            return .returned(expr.isEmpty ? .null : evaluate(expr, env: &env, thisObject: thisObject))
        }
        if trimmed.hasPrefix("if") {
            return executeIf(trimmed, env: &env, thisObject: thisObject)
        }
        if trimmed.hasPrefix("while") {
            guard let condition = parenthesized(trimmed), let block = blockBody(trimmed) else { return .normal }
            while evaluate(condition, env: &env, thisObject: thisObject).truthy {
                steps += 1
                if steps > 200_000 { error = "Локальный запуск остановлен: слишком много шагов"; break }
                let flow = execute(body: block, env: &env, thisObject: thisObject)
                if case .breakLoop = flow { break }
                if case .returned = flow { return flow }
            }
            return .normal
        }
        if trimmed.hasPrefix("for") {
            return executeFor(trimmed, env: &env, thisObject: thisObject)
        }
        if trimmed.hasPrefix("Console.WriteLine") || trimmed.hasPrefix("Console.Write") {
            let isLine = trimmed.hasPrefix("Console.WriteLine")
            let expr = parenthesized(trimmed) ?? ""
            let value = expr.isEmpty ? "" : evaluate(expr, env: &env, thisObject: thisObject).text
            output += value + (isLine ? "\n" : "")
            return .normal
        }
        if let declaration = parseDeclaration(trimmed) {
            env[declaration.name] = declaration.value.map { evaluate($0, env: &env, thisObject: thisObject) } ?? defaultValue(declaration.type)
            return .normal
        }
        if let assignment = parseAssignment(trimmed) {
            let value = evaluate(assignment.expression, env: &env, thisObject: thisObject)
            assign(target: assignment.target, value: value, env: &env, thisObject: thisObject)
            return .normal
        }
        _ = evaluate(trimmed, env: &env, thisObject: thisObject)
        return .normal
    }

    private func executeIf(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let condition = parenthesized(statement) else { return .normal }
        let afterCondition = statementAfterParenthesized(statement)
        if evaluate(condition, env: &env, thisObject: thisObject).truthy {
            if let block = blockBody(afterCondition) {
                return execute(body: block, env: &env, thisObject: thisObject)
            }
            return execute(statement: afterCondition, env: &env, thisObject: thisObject)
        }
        if let elseRange = afterCondition.range(of: "else") {
            let elsePart = String(afterCondition[elseRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if elsePart.hasPrefix("if") {
                return executeIf(elsePart, env: &env, thisObject: thisObject)
            }
            if let block = blockBody(elsePart) {
                return execute(body: block, env: &env, thisObject: thisObject)
            }
            return execute(statement: elsePart, env: &env, thisObject: thisObject)
        }
        return .normal
    }

    private func executeFor(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let header = parenthesized(statement), let block = blockBody(statement) else { return .normal }
        let parts = splitTopLevel(header, separator: ";")
        guard parts.count == 3 else { return .normal }
        _ = execute(statement: parts[0], env: &env, thisObject: thisObject)
        while evaluate(parts[1], env: &env, thisObject: thisObject).truthy {
            steps += 1
            if steps > 200_000 { error = "Локальный запуск остановлен: слишком много шагов"; break }
            let flow = execute(body: block, env: &env, thisObject: thisObject)
            if case .breakLoop = flow { break }
            if case .returned = flow { return flow }
            _ = execute(statement: parts[2], env: &env, thisObject: thisObject)
        }
        return .normal
    }

    private func evaluate(_ expression: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> LocalValue {
        var parser = ExpressionParser(text: expression, interpreter: self, env: env, thisObject: thisObject)
        let value = parser.parseExpression()
        env = parser.env
        return value
    }

    fileprivate func callFunction(name: String, arguments: [LocalValue], thisObject: LocalObject?) -> LocalValue {
        if name == "Console.ReadLine" {
            if inputLines.isEmpty { return .string("") }
            return .string(inputLines.removeFirst())
        }
        if name.hasPrefix("Math.") {
            let values = arguments.map { $0.number }
            switch String(name.dropFirst(5)) {
            case "Abs": return .double(abs(values.first ?? 0))
            case "Max": return .double(values.max() ?? 0)
            case "Min": return .double(values.min() ?? 0)
            case "Pow": return .double(pow(values.first ?? 0, values.dropFirst().first ?? 0))
            case "Sqrt": return .double(sqrt(values.first ?? 0))
            case "Round": return .double((values.first ?? 0).rounded())
            case "Floor": return .double(floor(values.first ?? 0))
            case "Ceiling": return .double(ceil(values.first ?? 0))
            default: return .null
            }
        }
        if name == "Convert.ToInt32" || name == "int.Parse" {
            return .int(Int(arguments.first?.number ?? 0))
        }
        if name == "Convert.ToDouble" || name == "double.Parse" {
            return .double(arguments.first?.number ?? 0)
        }
        if name == "Convert.ToString" {
            return .string(arguments.first?.text ?? "")
        }

        let shortName = name.split(separator: ".").last.map(String.init) ?? name
        var method: LocalMethod?
        var receiver = thisObject
        if name.contains(".") {
            let owner = String(name.split(separator: ".").first ?? "")
            if let object = currentEnvValue(owner), case .object(let localObject) = object {
                receiver = localObject
                method = classes[localObject.className]?.methods[shortName]
            }
        }
        if method == nil { method = methods[shortName] }
        guard let method else { return .null }
        var localEnv: [String: LocalValue] = [:]
        for (index, parameter) in method.parameters.enumerated() {
            localEnv[parameter] = index < arguments.count ? arguments[index] : .null
        }
        let flow = execute(body: method.body, env: &localEnv, thisObject: receiver)
        if case .returned(let value) = flow { return value }
        return .null
    }

    private var envStack: [[String: LocalValue]] = []
    fileprivate func currentEnvValue(_ name: String) -> LocalValue? {
        envStack.last?[name]
    }
    fileprivate func pushEnv(_ env: [String: LocalValue]) { envStack.append(env) }
    fileprivate func popEnv() { _ = envStack.popLast() }

    fileprivate func makeObject(className: String) -> LocalValue {
        let object = LocalObject(className: className)
        if let localClass = classes[className] {
            for (field, type) in localClass.fields {
                object.fields[field] = defaultValue(type)
            }
        }
        return .object(object)
    }

    private func assign(target: String, value: LocalValue, env: inout [String: LocalValue], thisObject: LocalObject?) {
        let clean = target.trimmingCharacters(in: .whitespaces)
        if clean.contains(".") {
            let parts = clean.split(separator: ".").map(String.init)
            if parts.count == 2, let stored = env[parts[0]], case .object(let object) = stored {
                object.fields[parts[1]] = value
                return
            }
        }
        if let thisObject, thisObject.fields[clean] != nil, env[clean] == nil {
            thisObject.fields[clean] = value
            return
        }
        env[clean] = value
    }

    private func defaultValue(_ type: String) -> LocalValue {
        switch type {
        case "double", "float": return .double(0)
        case "bool": return .bool(false)
        case "string", "char": return .string("")
        default: return .int(0)
        }
    }

    private func parseDeclaration(_ statement: String) -> (type: String, name: String, value: String?)? {
        let pattern = #"^(?:const\s+)?(int|double|float|bool|string|char|var|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:=\s*(.+))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: statement, range: NSRange(statement.startIndex..., in: statement)),
              let typeRange = Range(match.range(at: 1), in: statement),
              let nameRange = Range(match.range(at: 2), in: statement) else { return nil }
        var value: String?
        if match.numberOfRanges > 3, let valueRange = Range(match.range(at: 3), in: statement) {
            value = String(statement[valueRange])
        }
        return (String(statement[typeRange]), String(statement[nameRange]), value)
    }

    private func parseAssignment(_ statement: String) -> (target: String, expression: String)? {
        for op in ["+=", "-=", "*=", "/=", "%="] where statement.contains(op) {
            let parts = statement.components(separatedBy: op)
            guard parts.count == 2 else { continue }
            let target = parts[0].trimmingCharacters(in: .whitespaces)
            return (target, "\(target) \(op.dropLast()) (\(parts[1]))")
        }
        if statement.hasSuffix("++") {
            let target = String(statement.dropLast(2)).trimmingCharacters(in: .whitespaces)
            return (target, "\(target) + 1")
        }
        if statement.hasSuffix("--") {
            let target = String(statement.dropLast(2)).trimmingCharacters(in: .whitespaces)
            return (target, "\(target) - 1")
        }
        let parts = splitTopLevel(statement, separator: "=")
        guard parts.count == 2, !statement.contains("=="), !statement.contains(">="), !statement.contains("<="), !statement.contains("!=") else { return nil }
        return (parts[0].trimmingCharacters(in: .whitespaces), parts[1])
    }

    private func parenthesized(_ text: String) -> String? {
        guard let open = text.firstIndex(of: "(") else { return nil }
        var depth = 0
        var index = open
        var inString = false
        var escaped = false
        while index < text.endIndex {
            let char = text[index]
            if escaped { escaped = false }
            else if char == "\\" && inString { escaped = true }
            else if char == "\"" { inString.toggle() }
            else if !inString && char == "(" { depth += 1 }
            else if !inString && char == ")" {
                depth -= 1
                if depth == 0 {
                    return String(text[text.index(after: open)..<index])
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    private func statementAfterParenthesized(_ text: String) -> String {
        guard let open = text.firstIndex(of: "(") else { return text }
        var depth = 0
        var index = open
        while index < text.endIndex {
            if text[index] == "(" { depth += 1 }
            if text[index] == ")" {
                depth -= 1
                if depth == 0 {
                    return String(text[text.index(after: index)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            index = text.index(after: index)
        }
        return ""
    }

    private func blockBody(_ text: String) -> String? {
        guard let brace = text.firstIndex(of: "{") else { return nil }
        return LocalCSharp.balancedBody(in: text, openingBrace: brace)
    }

    private func splitTopLevel(_ text: String, separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        var inString = false
        var escaped = false
        for char in text {
            if escaped {
                current.append(char); escaped = false; continue
            }
            if char == "\\" && inString {
                current.append(char); escaped = true; continue
            }
            if char == "\"" { inString.toggle() }
            if !inString {
                if char == "(" || char == "{" || char == "[" { depth += 1 }
                if char == ")" || char == "}" || char == "]" { depth -= 1 }
                if char == separator && depth == 0 {
                    parts.append(current); current = ""; continue
                }
            }
            current.append(char)
        }
        parts.append(current)
        return parts
    }
}

private struct StatementParser {
    private let text: String
    private var index: String.Index

    init(text: String) {
        self.text = text
        self.index = text.startIndex
    }

    mutating func next() -> String? {
        while index < text.endIndex && text[index].isWhitespace {
            index = text.index(after: index)
        }
        guard index < text.endIndex else { return nil }
        let start = index
        var braceDepth = 0
        var parenDepth = 0
        var inString = false
        var escaped = false
        var sawBrace = false

        while index < text.endIndex {
            let char = text[index]
            if escaped {
                escaped = false
            } else if char == "\\" && inString {
                escaped = true
            } else if char == "\"" {
                inString.toggle()
            } else if !inString {
                if char == "(" { parenDepth += 1 }
                if char == ")" { parenDepth -= 1 }
                if char == "{" { braceDepth += 1; sawBrace = true }
                if char == "}" {
                    braceDepth -= 1
                    if sawBrace && braceDepth == 0 {
                        index = text.index(after: index)
                        let rest = String(text[index...]).trimmingCharacters(in: .whitespacesAndNewlines)
                        if rest.hasPrefix("else") {
                            continue
                        }
                        return String(text[start..<index])
                    }
                }
                if char == ";" && braceDepth == 0 && parenDepth == 0 {
                    let statement = String(text[start..<index])
                    index = text.index(after: index)
                    return statement
                }
            }
            index = text.index(after: index)
        }
        let rest = String(text[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return rest.isEmpty ? nil : rest
    }
}

private struct ExpressionParser {
    private let chars: [Character]
    private var position = 0
    private let interpreter: LocalInterpreter
    var env: [String: LocalValue]
    private let thisObject: LocalObject?

    init(text: String, interpreter: LocalInterpreter, env: [String: LocalValue], thisObject: LocalObject?) {
        self.chars = Array(text)
        self.interpreter = interpreter
        self.env = env
        self.thisObject = thisObject
    }

    mutating func parseExpression() -> LocalValue { parseOr() }

    private mutating func parseOr() -> LocalValue {
        var left = parseAnd()
        while match("||") {
            let right = parseAnd()
            left = .bool(left.truthy || right.truthy)
        }
        return left
    }

    private mutating func parseAnd() -> LocalValue {
        var left = parseComparison()
        while match("&&") {
            let right = parseComparison()
            left = .bool(left.truthy && right.truthy)
        }
        return left
    }

    private mutating func parseComparison() -> LocalValue {
        var left = parseAdd()
        while true {
            if match("==") { left = .bool(equal(left, parseAdd())) }
            else if match("!=") { left = .bool(!equal(left, parseAdd())) }
            else if match(">=") { left = .bool(left.number >= parseAdd().number) }
            else if match("<=") { left = .bool(left.number <= parseAdd().number) }
            else if match(">") { left = .bool(left.number > parseAdd().number) }
            else if match("<") { left = .bool(left.number < parseAdd().number) }
            else { break }
        }
        return left
    }

    private mutating func parseAdd() -> LocalValue {
        var left = parseMultiply()
        while true {
            if match("+") {
                let right = parseMultiply()
                if case .string = left {
                    left = .string(left.text + right.text)
                } else if case .string = right {
                    left = .string(left.text + right.text)
                } else if isDouble(left) || isDouble(right) {
                    left = .double(left.number + right.number)
                } else {
                    left = .int(Int(left.number) + Int(right.number))
                }
            } else if match("-") {
                let right = parseMultiply()
                left = isDouble(left) || isDouble(right) ? .double(left.number - right.number) : .int(Int(left.number) - Int(right.number))
            } else { break }
        }
        return left
    }

    private mutating func parseMultiply() -> LocalValue {
        var left = parseUnary()
        while true {
            if match("*") {
                let right = parseUnary()
                left = isDouble(left) || isDouble(right) ? .double(left.number * right.number) : .int(Int(left.number) * Int(right.number))
            } else if match("/") {
                let right = parseUnary()
                if isDouble(left) || isDouble(right) {
                    left = .double(right.number == 0 ? 0 : left.number / right.number)
                } else {
                    left = .int(Int(right.number) == 0 ? 0 : Int(left.number) / Int(right.number))
                }
            } else if match("%") {
                let right = parseUnary()
                left = .int(Int(right.number) == 0 ? 0 : Int(left.number) % Int(right.number))
            } else { break }
        }
        return left
    }

    private mutating func parseUnary() -> LocalValue {
        if match("!") { return .bool(!parseUnary().truthy) }
        if match("-") {
            let value = parseUnary()
            return isDouble(value) ? .double(-value.number) : .int(-Int(value.number))
        }
        if match("+") { return parseUnary() }
        return parsePrimary()
    }

    private mutating func parsePrimary() -> LocalValue {
        skipSpaces()
        guard position < chars.count else { return .null }
        let char = chars[position]
        if char == "(" {
            position += 1
            let value = parseExpression()
            _ = match(")")
            return value
        }
        if char == "$" {
            position += 1
            return parseString(interpolated: true)
        }
        if char == "\"" {
            return parseString(interpolated: false)
        }
        if char == "'" {
            position += 1
            var value = ""
            while position < chars.count && chars[position] != "'" {
                value.append(chars[position]); position += 1
            }
            if position < chars.count { position += 1 }
            return .string(value)
        }
        if char.isNumber || char == "." {
            return parseNumber()
        }
        if char.isLetter || char == "_" {
            let name = parseName()
            if name == "true" { return .bool(true) }
            if name == "false" { return .bool(false) }
            if name == "null" { return .null }
            if name == "new" {
                skipSpaces()
                let className = parseName()
                if match("(") {
                    _ = parseArguments()
                }
                return interpreter.makeObject(className: className)
            }
            if match("(") {
                interpreter.pushEnv(env)
                let arguments = parseArguments()
                let value = interpreter.callFunction(name: name, arguments: arguments, thisObject: thisObject)
                interpreter.popEnv()
                return value
            }
            if name.contains(".") {
                let parts = name.split(separator: ".").map(String.init)
                if parts.count == 2 {
                    if parts[1] == "Length" || parts[1] == "Count" {
                        if let value = env[parts[0]] { return .int(value.text.count) }
                    }
                    if let stored = env[parts[0]], case .object(let object) = stored {
                        return object.fields[parts[1]] ?? .null
                    }
                    if parts[0] == "Math" && parts[1] == "PI" { return .double(Double.pi) }
                    if parts[0] == "Math" && parts[1] == "E" { return .double(2.718281828459045) }
                }
            }
            if let value = env[name] { return value }
            if let thisObject, let value = thisObject.fields[name] { return value }
            return .null
        }
        position += 1
        return .null
    }

    private mutating func parseArguments() -> [LocalValue] {
        var arguments: [LocalValue] = []
        skipSpaces()
        if match(")") { return arguments }
        while true {
            arguments.append(parseExpression())
            if match(",") { continue }
            _ = match(")")
            break
        }
        return arguments
    }

    private mutating func parseString(interpolated: Bool) -> LocalValue {
        guard position < chars.count, chars[position] == "\"" else { return .string("") }
        position += 1
        var result = ""
        while position < chars.count {
            let char = chars[position]
            if char == "\\" && position + 1 < chars.count {
                let next = chars[position + 1]
                result.append(next == "n" ? "\n" : next == "t" ? "\t" : next)
                position += 2
                continue
            }
            if interpolated && char == "{" {
                position += 1
                var expr = ""
                var depth = 1
                while position < chars.count && depth > 0 {
                    if chars[position] == "{" { depth += 1 }
                    if chars[position] == "}" { depth -= 1; if depth == 0 { break } }
                    expr.append(chars[position]); position += 1
                }
                if position < chars.count { position += 1 }
                var sub = ExpressionParser(text: expr, interpreter: interpreter, env: env, thisObject: thisObject)
                result += sub.parseExpression().text
                env = sub.env
                continue
            }
            if char == "\"" {
                position += 1
                break
            }
            result.append(char)
            position += 1
        }
        return .string(result)
    }

    private mutating func parseNumber() -> LocalValue {
        var text = ""
        var isDouble = false
        while position < chars.count && (chars[position].isNumber || chars[position] == "." || chars[position] == "_") {
            if chars[position] == "." { isDouble = true }
            if chars[position] != "_" { text.append(chars[position]) }
            position += 1
        }
        if position < chars.count && (chars[position] == "f" || chars[position] == "F" || chars[position] == "d" || chars[position] == "D") {
            isDouble = true; position += 1
        }
        return isDouble ? .double(Double(text) ?? 0) : .int(Int(text) ?? 0)
    }

    private mutating func parseName() -> String {
        skipSpaces()
        var name = ""
        while position < chars.count {
            let char = chars[position]
            if char.isLetter || char.isNumber || char == "_" || char == "." {
                name.append(char); position += 1
            } else { break }
        }
        while name.hasSuffix(".") { name.removeLast() }
        return name
    }

    private mutating func match(_ token: String) -> Bool {
        skipSpaces()
        let tokenChars = Array(token)
        guard position + tokenChars.count <= chars.count else { return false }
        for offset in tokenChars.indices where chars[position + offset] != tokenChars[offset] {
            return false
        }
        position += tokenChars.count
        return true
    }

    private mutating func skipSpaces() {
        while position < chars.count && chars[position].isWhitespace { position += 1 }
    }

    private func isDouble(_ value: LocalValue) -> Bool {
        if case .double = value { return true }
        return false
    }

    private func equal(_ left: LocalValue, _ right: LocalValue) -> Bool {
        if case .string = left { return left.text == right.text }
        if case .string = right { return left.text == right.text }
        if case .bool = left { return left.truthy == right.truthy }
        return left.number == right.number
    }
}
