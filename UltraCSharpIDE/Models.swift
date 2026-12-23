import Foundation

struct IDEProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var createdAt: Date = Date()
    var modifiedAt: Date = Date()
    var favorite: Bool = false
}

struct ProjectFile: Identifiable, Hashable {
    var id: String { relativePath }
    var relativePath: String
    var name: String { (relativePath as NSString).lastPathComponent }
    var isCode: Bool { relativePath.hasSuffix(".cs") }
}

struct IDESettings: Codable {
    var darkTheme = true
    var fontSize = 12.5
    var lineWrap = false
    var backendURL = "http://31.77.16.64:5187"
    var backendToken = ""
    var autoSave = true
    var completionEnabled = true
    var offlineMode: Bool? = false
    var themeName: String? = nil
    var customKeyboard: Bool? = nil
    var keyboardScale: Double? = nil
    var keyRadius: Double? = nil
    var colorIntensity: Double? = nil
    var animationsEnabled: Bool? = nil
    var focusModeDefault: Bool? = nil
    var customThemeJSON: String? = nil
    var hideKeyboard: Bool? = nil
    var lineHeightScale: Double? = nil
    var comfortVersion: Int? = nil
    // Customization (8.32). All optional so old settings.json keeps
    // decoding and the backend token/pairing survive the upgrade.
    var shiftSpaceLanguageEnabled: Bool? = nil
    var shiftAsCapsEnabled: Bool? = nil
    var panelCompactness: Double? = nil
    var showLineNumbers: Bool? = nil
    var gutterWidth: Double? = nil
    var suggestionLimit: Int? = nil
    var suggestionHeight: Double? = nil
    var mockupEnabled: Bool? = nil
    var mockupCollapsed: Bool? = nil
    var mockupPreset: String? = nil
    var mockupScale: Double? = nil
    var mockupHeight: Double? = nil
    var mockupOpacity: Double? = nil
    var mockupPosition: String? = nil
    var mockupAlwaysShow: Bool? = nil
    var mockupShowFunctionRow: Bool? = nil
    var mockupShowNavigation: Bool? = nil
    var mockupShowArrows: Bool? = nil
    var mockupShowNumpad: Bool? = nil
    var mockupRemaps: [String: String]? = nil

    var theme: IDETheme { customThemeJSON.flatMap(IDETheme.fromJSON) ?? IDETheme.named(themeName) }
    var useCustomKeyboard: Bool { customKeyboard ?? true }
    var keyboardHidden: Bool { hideKeyboard ?? false }
    var editorLineHeight: Double { min(1.35, max(1.02, lineHeightScale ?? 1.14)) }
    var keyboardHeightScale: Double { min(1.2, max(0.62, keyboardScale ?? 0.82)) }
    var keyCornerRadius: Double { min(16, max(2, keyRadius ?? 9)) }
    var intensity: Double { min(1.4, max(0.4, colorIntensity ?? 1.0)) }
    var animations: Bool { animationsEnabled ?? true }
    var shiftSpaceLanguage: Bool { shiftSpaceLanguageEnabled ?? true }
    var shiftAsCaps: Bool { shiftAsCapsEnabled ?? true }
    var panelsScale: Double { min(1.25, max(0.75, panelCompactness ?? 1.0)) }
    var lineNumbersVisible: Bool { showLineNumbers ?? true }
    var gutter: Double { min(44, max(18, gutterWidth ?? 28)) }
    var completionsLimit: Int { min(20, max(4, suggestionLimit ?? 12)) }
    var completionsHeight: Double { min(160, max(48, suggestionHeight ?? 84)) }
    var keyboardMockupEnabled: Bool { mockupEnabled ?? true }
    var keyboardMockupCollapsed: Bool { mockupCollapsed ?? true }
    var keyboardMockupPreset: String { mockupPreset ?? "75" }
    var keyboardMockupScale: Double { min(1.3, max(0.7, mockupScale ?? 1.0)) }
    var keyboardMockupHeight: Double { min(320, max(120, mockupHeight ?? 196)) }
    var keyboardMockupOpacity: Double { min(1.0, max(0.55, mockupOpacity ?? 0.97)) }
    var keyboardMockupPosition: String { mockupPosition ?? "bottom" }
    var keyboardMockupAlwaysShow: Bool { mockupAlwaysShow ?? false }
    var mockupFunctionRow: Bool { mockupShowFunctionRow ?? true }
    var mockupNavigation: Bool { mockupShowNavigation ?? true }
    var mockupArrows: Bool { mockupShowArrows ?? true }
    var mockupNumpad: Bool { mockupShowNumpad ?? true }
}

struct CompletionItem: Identifiable, Decodable {
    var id: String { displayText + "|" + (detail ?? "") }
    let displayText: String
    let insertText: String
    let detail: String?
    let kind: String?
    var cursorOffset: Int? = nil
}

struct DiagnosticItem: Identifiable, Decodable {
    var id: String { "\(path):\(line):\(column):\(message)" }
    let path: String
    let line: Int
    let column: Int
    let severity: String
    let message: String
    let code: String?
    var start: Int? = nil
    var length: Int? = nil
}

struct RunResult: Decodable {
    let stdout: String
    let stderr: String
    let exitCode: Int
    let milliseconds: Int
    let diagnostics: [DiagnosticItem]
}

struct SourcePayload: Codable {
    let path: String
    let text: String
}

struct CompletionRequest: Encodable {
    let files: [SourcePayload]
    let path: String
    let position: Int
}

struct DiagnosticsRequest: Encodable {
    let files: [SourcePayload]
}

struct RunRequest: Encodable {
    let files: [SourcePayload]
    let stdin: String
}

struct AnalyzeRequest: Encodable {
    let files: [SourcePayload]
    let path: String
    let position: Int
}

struct AnalyzeResult: Decodable {
    let diagnostics: [DiagnosticItem]
    let completions: [CompletionItem]
}

struct LocationItem: Identifiable, Decodable {
    var id: String { "\(path):\(line):\(column)" }
    let path: String
    let line: Int
    let column: Int
}

struct PairStart: Decodable { let id: String; let code: String }
struct PairStatus: Decodable { let approved: Bool; let token: String? }

struct RenameRequest: Encodable {
    let files: [SourcePayload]
    let path: String
    let position: Int
    let newName: String
}

struct HealthResult: Decodable {
    let ok: Bool
    let service: String
    let version: String
    let features: [String]
}
