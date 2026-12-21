import Foundation
import Network

final class NetworkMonitor {
    static let shared = NetworkMonitor()
    private let monitor = NWPathMonitor()
    private let lock = NSLock()
    private var satisfied = true
    var isSatisfied: Bool {
        lock.lock(); defer { lock.unlock() }; return satisfied
    }
    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            lock.lock(); satisfied = path.status == .satisfied; lock.unlock()
        }
        monitor.start(queue: DispatchQueue(label: "sharplab.network"))
    }
}

enum BackendError: LocalizedError {
    case badURL
    case server(String)
    var errorDescription: String? {
        switch self {
        case .badURL: return "Неверный адрес Roslyn-сервера"
        case .server(let text): return text
        }
    }
}

struct BackendClient {
    let baseURL: String
    let token: String

    func completions(files: [SourcePayload], path: String, position: Int) async throws -> [CompletionItem] {
        try await post("api/complete", body: CompletionRequest(files: files, path: path, position: position))
    }

    func analyze(files: [SourcePayload], path: String, position: Int) async throws -> AnalyzeResult {
        try await post("api/analyze", body: AnalyzeRequest(files: files, path: path, position: position))
    }

    func diagnostics(files: [SourcePayload]) async throws -> [DiagnosticItem] {
        try await post("api/diagnostics", body: DiagnosticsRequest(files: files))
    }

    func definition(files: [SourcePayload], path: String, position: Int) async throws -> [LocationItem] {
        try await post("api/definition", body: CompletionRequest(files: files, path: path, position: position))
    }

    func references(files: [SourcePayload], path: String, position: Int) async throws -> [LocationItem] {
        try await post("api/references", body: CompletionRequest(files: files, path: path, position: position))
    }

    func rename(files: [SourcePayload], path: String, position: Int, newName: String) async throws -> [SourcePayload] {
        try await post("api/rename", body: RenameRequest(files: files, path: path, position: position, newName: newName))
    }

    func run(files: [SourcePayload], stdin: String) async throws -> RunResult {
        try await post("api/run", body: RunRequest(files: files, stdin: stdin), timeout: 30)
    }

    struct RunStreamEvent: Decodable {
        let type: String
        let text: String?
        let result: RunResult?
    }

    func runStream(files: [SourcePayload], stdin: String, onChunk: @escaping (String) -> Void) async throws -> RunResult {
        guard let url = URL(string: baseURL)?.appendingPathComponent("api/run/stream") else { throw BackendError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        addToken(&request)
        request.httpBody = try JSONEncoder().encode(RunRequest(files: files, stdin: stdin))
        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw BackendError.server("Сервер вернул \(status)")
        }
        var finalResult: RunResult?
        for try await line in bytes.lines {
            guard let data = line.data(using: .utf8),
                  let event = try? JSONDecoder().decode(RunStreamEvent.self, from: data) else { continue }
            if event.type == "stdout" || event.type == "stderr", let text = event.text {
                onChunk(text)
            } else if event.type == "final" {
                finalResult = event.result
            }
        }
        guard let finalResult else { throw BackendError.server("Сервер не прислал результат запуска") }
        return finalResult
    }

    func pairStart() async throws -> PairStart {
        try await post("api/pair/start", body: [String: String]())
    }

    func pairStatus(id: String) async throws -> PairStatus {
        guard let url = URL(string: baseURL)?.appendingPathComponent("api/pair/status/\(id)") else { throw BackendError.badURL }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw BackendError.server("Код подключения истёк") }
        return try JSONDecoder().decode(PairStatus.self, from: data)
    }

    func health() async throws -> Bool {
        try await healthInfo().ok
    }

    func healthInfo() async throws -> HealthResult {
        guard let url = URL(string: baseURL)?.appendingPathComponent("health") else { throw BackendError.badURL }
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        addToken(&request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw BackendError.server("Сервер ответил ошибкой")
        }
        return try JSONDecoder().decode(HealthResult.self, from: data)
    }

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B, timeout: TimeInterval = 12) async throws -> T {
        guard let url = URL(string: baseURL)?.appendingPathComponent(path) else { throw BackendError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        addToken(&request)
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw BackendError.server(String(data: data, encoding: .utf8) ?? "Сервер вернул \(status)")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func addToken(_ request: inout URLRequest) {
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }
}

enum LocalCompletion {
    static let words = [
        "Console.WriteLine", "Console.Write", "Console.ReadLine", "Console.ReadKey",
        "using System;", "namespace", "class", "static", "void", "int", "string", "bool",
        "double", "float", "var", "if", "else", "for", "foreach", "while", "return",
        "public", "private", "protected", "new", "List", "Dictionary", "Math", "Random"
    ]

    static func items(prefix: String) -> [CompletionItem] {
        words.filter { prefix.isEmpty || $0.lowercased().contains(prefix.lowercased()) }
            .map { CompletionItem(displayText: $0, insertText: $0, detail: "Локальная подсказка", kind: "keyword") }
    }
}
