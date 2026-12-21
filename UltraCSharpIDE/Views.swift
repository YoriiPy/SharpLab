import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject private var store: ProjectStore
    @State private var search = ""
    @State private var showingCreate = false
    @State private var showingSettings = false
    @State private var newName = ""
    @State private var template = "Console"

    private var filtered: [IDEProject] {
        store.projects.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
            .sorted { ($0.favorite ? 0 : 1, $1.modifiedAt) < ($1.favorite ? 0 : 1, $0.modifiedAt) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: store.settings.offlineMode == true ? "wifi.slash" : "bolt.fill")
                            .foregroundStyle(store.settings.offlineMode == true ? .orange : .green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.settings.offlineMode == true ? "Полностью локально" : "Local-first + Roslyn").font(.subheadline.weight(.bold))
                            Text(store.settings.offlineMode == true ? "Анализ, подсказки и запуск без интернета" : "Локально сразу, сервер усиливает онлайн")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if filtered.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "folder.badge.plus").font(.largeTitle).foregroundStyle(.green)
                            Text("Нет проектов").font(.headline)
                            Text("Нажми + и создай первый C# проект").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                }
                ForEach(filtered) { project in
                    NavigationLink {
                        WorkspaceView(project: project)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "chevron.left.forwardslash.chevron.right")
                                .font(.title2)
                                .foregroundStyle(.green)
                                .frame(width: 44, height: 44)
                                .background(.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(project.name).font(.headline)
                                    if project.favorite {
                                        Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption)
                                    }
                                }
                                Text("C# • .NET • \(project.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .swipeActions {
                        Button(role: .destructive) { store.deleteProject(project) } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                        Button { store.toggleFavorite(project) } label: {
                            Label("Избранное", systemImage: "star")
                        }
                    }
                }
            }
            .navigationTitle("SharpLab")
            .searchable(text: $search, prompt: "Поиск проектов")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingCreate = true } label: { Image(systemName: "plus") }
                }
            }
            .alert("Новый проект", isPresented: $showingCreate) {
                TextField("Название", text: $newName)
                Button("Консоль") { _ = store.createProject(name: newName, template: "Console"); newName = "" }
                Button("Игра / Player") { _ = store.createProject(name: newName, template: "Game"); newName = "" }
                Button("Коллекции") { _ = store.createProject(name: newName, template: "Collections"); newName = "" }
                Button("Отмена", role: .cancel) { newName = "" }
            }
            .sheet(isPresented: $showingSettings) { SettingsView() }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: ProjectStore
    @Environment(\.dismiss) private var dismiss
    @State private var status = "Не проверено"
    @State private var pairCode = ""
    @State private var selfTestResults: [(name: String, passed: Bool, output: String)] = []
    @State private var docSearch = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Редактор") {
                    Toggle("Тёмная тема", isOn: $store.settings.darkTheme)
                    Toggle("Перенос строк", isOn: $store.settings.lineWrap)
                    Toggle("Автосохранение", isOn: $store.settings.autoSave)
                    Toggle("Подсказки", isOn: $store.settings.completionEnabled)
                    HStack {
                        Text("Размер шрифта")
                        Slider(value: $store.settings.fontSize, in: 11...24, step: 1)
                        Text("\(Int(store.settings.fontSize))").monospacedDigit()
                    }
                }
                Section("Режим работы") {
                    Toggle("Полностью локально без интернета", isOn: Binding(
                        get: { store.settings.offlineMode ?? false },
                        set: { store.settings.offlineMode = $0 }
                    ))
                    Text("Без интернета SharpLab автоматически использует локальные подсказки, анализ, навигацию и локальный запуск поддерживаемого C#.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Локальные тесты") {
                    Button("Запустить тесты интерпретатора") {
                        selfTestResults = LocalCSharp.selfTests()
                    }
                    if !selfTestResults.isEmpty {
                        Text("Пройдено: \(selfTestResults.filter { $0.passed }.count) из \(selfTestResults.count)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(selfTestResults.allSatisfy { $0.passed } ? .green : .orange)
                    }
                    ForEach(Array(selfTestResults.enumerated()), id: \.offset) { _, result in
                        HStack {
                            Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(result.passed ? .green : .red)
                            Text(result.name)
                            Spacer()
                            Text(result.output).font(.caption.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Локальная документация") {
                    TextField("Поиск документации", text: $docSearch).autocorrectionDisabled()
                    ForEach(LocalCSharp.documentation.filter { docSearch.isEmpty || $0.title.localizedCaseInsensitiveContains(docSearch) || $0.text.localizedCaseInsensitiveContains(docSearch) }, id: \.title) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.headline.monospaced())
                            Text(item.signature).font(.caption.monospaced()).foregroundStyle(.secondary)
                            Text(item.text).font(.footnote)
                        }
                    }
                }
                Section("Roslyn-сервер") {
                    TextField("Адрес сервера", text: $store.settings.backendURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Токен", text: $store.settings.backendToken)
                    Button("Проверить соединение") {
                        Task {
                            do {
                                let ok = try await BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken).health()
                                status = ok ? "Сервер работает" : "Сервер ответил ошибкой"
                            } catch {
                                status = "Нет соединения: \(error.localizedDescription)"
                            }
                        }
                    }
                    Button("Подключить этот iPhone") { Task { await pair() } }
                    if !pairCode.isEmpty {
                        Text("Код подключения: \(pairCode)")
                            .font(.title3.bold().monospacedDigit())
                        Text("Скажи этот код Шопи. После подтверждения токен сам сохранится в приложении.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Text(status).foregroundStyle(.secondary)
                }
                Section {
                    Text("Онлайн: полный Roslyn и .NET на сервере. Офлайн: локальный анализатор и локальный интерпретатор поддерживаемого C# без JIT. Полный .NET SDK внутри IPA недоступен из-за ограничений iOS.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Настройки")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

extension SettingsView {
    private func pair() async {
        let client = BackendClient(baseURL: store.settings.backendURL, token: "")
        do {
            let start = try await client.pairStart()
            pairCode = start.code
            status = "Жду подтверждения кода"
            for _ in 0..<150 {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                let result = try await client.pairStatus(id: start.id)
                if result.approved, let token = result.token {
                    store.settings.backendToken = token
                    status = "iPhone подключён к Roslyn-серверу"
                    pairCode = ""
                    return
                }
            }
            status = "Код подключения истёк"
        } catch {
            status = "Не удалось начать подключение: \(error.localizedDescription)"
        }
    }
}

struct WorkspaceView: View {
    @EnvironmentObject private var store: ProjectStore
    let project: IDEProject

    @State private var files: [ProjectFile] = []
    @State private var openFiles: [ProjectFile] = []
    @State private var current: ProjectFile?
    @State private var text = ""
    @State private var cursor = 0
    @State private var command: EditorCommand?
    @State private var completions: [CompletionItem] = []
    @State private var diagnostics: [DiagnosticItem] = []
    @State private var console = "Готово к запуску."
    @State private var stdin = ""
    @State private var running = false
    @State private var showFiles = false
    @State private var showConsole = false
    @State private var showSearch = false
    @State private var showImporter = false
    @State private var newFileName = ""
    @State private var showingNewFile = false
    @State private var renameName = ""
    @State private var showingRename = false
    @State private var searchText = ""
    @State private var replaceText = ""
    @State private var goLine = ""
    @State private var status = "Локальный редактор"
    @State private var analysisTask: Task<Void, Never>?
    @State private var locations: [LocationItem] = []
    @State private var analyzeCache: [Int: (diagnostics: [DiagnosticItem], completions: [CompletionItem])] = [:]
    @State private var runCache: [Int: RunResult] = [:]
    @State private var symbolRename = ""
    @State private var showingSymbolRename = false
    @State private var quickInfo = ""
    @State private var showingQuickInfo = false
    @State private var showOutline = false

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            breadcrumbBar
            if !completions.isEmpty && store.settings.completionEnabled {
                completionBar
            }
            ZStack(alignment: .topLeading) {
                CodeEditor(
                    text: $text,
                    cursor: $cursor,
                    command: $command,
                    fontSize: store.settings.fontSize,
                    dark: store.settings.darkTheme,
                    lineWrap: store.settings.lineWrap,
                    errorRanges: diagnostics.filter { $0.path == current?.relativePath }.compactMap { item in
                        guard let start = item.start, let length = item.length else { return nil }
                        return (start, length, item.severity == "Error")
                    },
                    onTextChanged: scheduleAnalysis
                )
                lineNumbers
                minimap
            }
            bottomBar
        }
        .navigationTitle(current?.name ?? project.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { showFiles = true } label: { Image(systemName: "folder") }.accessibilityLabel("Файлы проекта")
                Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }.accessibilityLabel("Поиск и навигация")
                Button { command = .undo } label: { Image(systemName: "arrow.uturn.backward") }.accessibilityLabel("Отменить")
                Button { command = .redo } label: { Image(systemName: "arrow.uturn.forward") }.accessibilityLabel("Повторить")
                Button { command = .hideKeyboard } label: { Image(systemName: "keyboard.chevron.compact.down") }
                Menu {
                    Button { command = .replaceAll(formatCode(text)) } label: { Label("Форматировать отступы", systemImage: "text.alignleft") }
                    Button { command = .replaceAll(LocalCSharp.quickFix(text: text)); status = "Локальные исправления применены" } label: { Label("Исправить локально", systemImage: "wrench.and.screwdriver") }
                    Button {
                        quickInfo = LocalCSharp.quickInfo(files: sourcePayloads(), text: text, cursor: cursor)
                        showingQuickInfo = true
                    } label: { Label("Quick Info", systemImage: "info.circle") }
                    Button { symbolRename = currentWord(); showingSymbolRename = true } label: { Label("Переименовать символ", systemImage: "pencil") }
                    Button { showOutline = true } label: { Label("Структура файла", systemImage: "list.bullet.indent") }
                    Button { Task { await navigate(definition: true) } } label: { Label("К определению", systemImage: "arrow.right.circle") }
                    Button { Task { await navigate(definition: false) } } label: { Label("Все ссылки", systemImage: "link") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showFiles) { fileSheet }
        .sheet(isPresented: $showConsole) { consoleSheet }
        .sheet(isPresented: $showSearch) { searchSheet }
        .sheet(isPresented: $showOutline) { outlineSheet }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                urls.forEach { store.importFile(from: $0, into: project) }
                reloadFiles()
            }
        }
        .alert("Новый файл", isPresented: $showingNewFile) {
            TextField("Player.cs или Models/Player.cs", text: $newFileName)
            Button("Создать") {
                if let file = store.createFile(named: newFileName, in: project) {
                    reloadFiles()
                    open(file)
                }
                newFileName = ""
            }
            Button("Отмена", role: .cancel) { newFileName = "" }
        }
        .alert("Переименовать", isPresented: $showingRename) {
            TextField("Новое имя", text: $renameName)
            Button("Сохранить") {
                if let current, let renamed = store.renameFile(current, to: renameName, in: project) {
                    openFiles.removeAll { $0 == current }
                    reloadFiles()
                    open(renamed)
                }
            }
            Button("Отмена", role: .cancel) {}
        }
        .onAppear {
            reloadFiles()
            restoreSession()
        }
        .onDisappear {
            saveCurrent()
            saveSession()
        }
        .alert("Переименовать символ", isPresented: $showingSymbolRename) {
            TextField("Новое имя", text: $symbolRename)
            Button("Переименовать везде") { Task { await renameSymbol() } }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Quick Info", isPresented: $showingQuickInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(quickInfo)
        }
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(openFiles) { file in
                    Button { open(file) } label: {
                        HStack(spacing: 5) {
                            Image(systemName: file.isCode ? "doc.text" : "doc")
                            Text(file.name)
                            if openFiles.count > 1 {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .onTapGesture { close(file) }
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(current == file ? Color.green.opacity(0.22) : Color.secondary.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Button { showingNewFile = true } label: {
                    Image(systemName: "plus")
                        .padding(7)
                        .background(Color.secondary.opacity(0.12), in: Circle())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(.bar)
    }

    private var completionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(completions.prefix(30)) { item in
                    Button { applyCompletion(item) } label: {
                        HStack(spacing: 6) {
                            Text(completionBadge(item.kind))
                                .font(.caption2.weight(.black).monospaced())
                                .foregroundStyle(.white)
                                .frame(width: 20, height: 20)
                                .background(completionColor(item.kind), in: RoundedRectangle(cornerRadius: 5))
                            VStack(alignment: .leading, spacing: 1) {
                            Text(item.displayText).font(.caption.weight(.bold)).lineLimit(1)
                            if let detail = item.detail, !detail.isEmpty {
                                Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
        }
        .background(.ultraThinMaterial)
    }

    private func completionBadge(_ kind: String?) -> String {
        switch (kind ?? "").lowercased() {
        case let k where k.contains("method"): return "M"
        case let k where k.contains("property"): return "P"
        case let k where k.contains("field"): return "F"
        case let k where k.contains("class"): return "C"
        case let k where k.contains("interface"): return "I"
        case let k where k.contains("enum"): return "E"
        case let k where k.contains("keyword"): return "K"
        case let k where k.contains("namespace"): return "N"
        case let k where k.contains("snippet"): return "S"
        default: return "•"
        }
    }

    private func completionColor(_ kind: String?) -> Color {
        switch completionBadge(kind) {
        case "M": return .orange
        case "P", "F": return .green
        case "C", "I", "E": return .teal
        case "K": return .purple
        case "N": return .blue
        case "S": return .pink
        default: return .gray
        }
    }

    private var lineNumbers: some View {
        let count = min(2000, max(1, text.components(separatedBy: "\n").count))
        return Text((1...count).map(String.init).joined(separator: "\n"))
            .font(.system(size: store.settings.fontSize - 2, design: .monospaced))
            .foregroundStyle(.secondary.opacity(0.55))
            .multilineTextAlignment(.trailing)
            .frame(width: 34, alignment: .trailing)
            .padding(.top, 12)
            .allowsHitTesting(false)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                saveCurrent()
                showConsole = true
                Task { await run() }
            } label: {
                Label(running ? "Запуск…" : "Запустить", systemImage: "play.fill")
                    .font(.headline)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .disabled(running)

            Button { showConsole = true } label: {
                Label(diagnostics.isEmpty ? "Консоль" : "Консоль • \(diagnostics.count)", systemImage: "terminal")
            }
            .buttonStyle(.bordered)
            .tint(diagnostics.contains { $0.severity == "Error" } ? .red : .accentColor)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Circle().fill(store.settings.offlineMode == true ? Color.orange : Color.green).frame(width: 7, height: 7)
                    Text(status).font(.caption2).lineLimit(1)
                }
                Button { showConsole = true } label: {
                    Text("✕ \(diagnostics.filter { $0.severity == "Error" }.count)  ⚠ \(diagnostics.filter { $0.severity != "Error" }.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(diagnostics.contains { $0.severity == "Error" } ? .red : .secondary)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 1) {
                Text("Ln \(currentLine), Col \(currentColumn)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Text(store.settings.offlineMode == true ? "C# • UTF-8 • офлайн" : "C# • UTF-8 • онлайн").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var currentLine: Int {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        return ns.substring(to: safe).components(separatedBy: "\n").count
    }

    private var currentColumn: Int {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        let before = ns.substring(to: safe)
        return (before.components(separatedBy: "\n").last as NSString?)?.length ?? 0
    }

    private var outlineSymbols: [(name: String, line: Int, icon: String)] {
        var result: [(String, Int, String)] = []
        for (index, line) in text.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            for (keyword, icon) in [("class ", "c.square"), ("interface ", "i.square"), ("enum ", "e.square"), ("struct ", "s.square"), ("namespace ", "n.square")] {
                if trimmed.contains(keyword), let name = trimmed.components(separatedBy: keyword).last?.split(separator: " ").first {
                    result.append((String(name).trimmingCharacters(in: CharacterSet(charactersIn: "{:")), index + 1, icon))
                }
            }
            if trimmed.contains("("), trimmed.contains(")"), !trimmed.hasPrefix("if"), !trimmed.hasPrefix("while"), !trimmed.hasPrefix("for"),
               let name = trimmed.components(separatedBy: "(").first?.split(separator: " ").last,
               name.first?.isUppercase == true {
                result.append((String(name) + "()", index + 1, "f.square"))
            }
        }
        return result
    }

    private var breadcrumbBar: some View {
        Button { showOutline = true } label: {
            HStack(spacing: 4) {
                Image(systemName: "folder.fill").foregroundStyle(.green)
                Text(project.name).lineLimit(1)
                Image(systemName: "chevron.right").font(.caption2)
                Text(current?.relativePath ?? "—").lineLimit(1)
                if let symbol = outlineSymbols.last(where: { $0.line <= currentLine }) {
                    Image(systemName: "chevron.right").font(.caption2)
                    Text(symbol.name).lineLimit(1).foregroundStyle(.green)
                }
                Spacer()
                Image(systemName: "list.bullet.indent")
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
        .background(Color.secondary.opacity(0.08))
    }

    private var minimap: some View {
        let lines = text.components(separatedBy: "\n")
        let total = max(1, lines.count)
        return GeometryReader { geo in
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .trailing, spacing: 1) {
                    ForEach(Array(lines.prefix(220).enumerated()), id: \.offset) { _, line in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.secondary.opacity(line.trimmingCharacters(in: .whitespaces).isEmpty ? 0.05 : 0.35))
                            .frame(width: max(3, min(26, CGFloat(line.count) * 0.7)), height: 2)
                    }
                }
                .padding(.top, 10)
                .padding(.trailing, 3)
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.green.opacity(0.8), lineWidth: 1.5)
                    .frame(width: 30, height: max(24, geo.size.height * 0.18))
                    .offset(y: geo.size.height * 0.82 * CGFloat(max(0, currentLine - 1)) / CGFloat(total))
                    .padding(.trailing, 1)
            }
        }
        .allowsHitTesting(false)
    }

    private var outlineSheet: some View {
        NavigationStack {
            List(outlineSymbols, id: \.line) { symbol in
                Button {
                    showOutline = false
                    command = .goToLine(symbol.line)
                } label: {
                    HStack {
                        Image(systemName: symbol.icon).foregroundStyle(.green)
                        Text(symbol.name)
                        Spacer()
                        Text("строка \(symbol.line)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Структура файла")
            .presentationDetents([.medium, .large])
        }
    }

    private var fileSheet: some View {
        NavigationStack {
            List {
                ForEach(files) { file in
                    Button {
                        open(file)
                        showFiles = false
                    } label: {
                        HStack {
                            Image(systemName: file.isCode ? "doc.text.fill" : "doc")
                                .foregroundStyle(file.isCode ? .green : .secondary)
                            VStack(alignment: .leading) {
                                Text(file.name)
                                Text(file.relativePath).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if current == file { Image(systemName: "checkmark").foregroundStyle(.green) }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            store.deleteFile(file, in: project)
                            openFiles.removeAll { $0 == file }
                            reloadFiles()
                        } label: { Label("Удалить", systemImage: "trash") }
                    }
                }
            }
            .navigationTitle("Файлы проекта")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Импорт") { showImporter = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingNewFile = true } label: { Image(systemName: "plus") }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var consoleSheet: some View {
        NavigationStack {
            VStack(spacing: 10) {
                ScrollView {
                    Text(console.isEmpty ? "Вывода нет." : console)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding()
                }
                .background(Color.black.opacity(0.88), in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(.green)

                if !diagnostics.isEmpty {
                    List(diagnostics) { item in
                        Button {
                            if let file = files.first(where: { $0.relativePath == item.path }) {
                                open(file)
                            }
                            showConsole = false
                            command = .goToLine(item.line)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(item.severity) \(item.code ?? "") • \(item.path):\(item.line):\(item.column)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(item.severity == "Error" ? .red : .orange)
                                Text(item.message).font(.caption)
                            }
                        }
                    }
                    .frame(maxHeight: 180)
                }

                TextField("Ввод программы, каждая строка отдельно", text: $stdin, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                HStack {
                    Button("Очистить") { console = "" }
                    Button("Копировать вывод") { UIPasteboard.general.string = console }
                    Spacer()
                    Button {
                        Task { await run() }
                    } label: {
                        Label(running ? "Выполняется" : "Запустить ещё раз", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(running)
                }
            }
            .padding()
            .navigationTitle("Консоль")
        }
        .presentationDetents([.large])
    }

    private var searchSheet: some View {
        NavigationStack {
            Form {
                Section("Поиск и замена") {
                    TextField("Найти", text: $searchText).autocorrectionDisabled()
                    TextField("Заменить", text: $replaceText).autocorrectionDisabled()
                    Button("Заменить всё") {
                        guard !searchText.isEmpty else { return }
                        command = .replaceAll(text.replacingOccurrences(of: searchText, with: replaceText))
                        showSearch = false
                    }
                }
                Section("Переход") {
                    TextField("Номер строки", text: $goLine).keyboardType(.numberPad)
                    Button("Перейти") {
                        if let line = Int(goLine) { command = .goToLine(line) }
                        showSearch = false
                    }
                }
                Section("Roslyn-навигация") {
                    Button("Перейти к определению") { Task { await navigate(definition: true) } }
                    Button("Найти все ссылки") { Task { await navigate(definition: false) } }
                    ForEach(locations) { location in
                        Button("\(location.path):\(location.line):\(location.column)") {
                            if let file = files.first(where: { $0.relativePath == location.path }) { open(file) }
                            showSearch = false
                            command = .goToLine(location.line)
                        }
                    }
                }
                Section("Структура проекта") {
                    ForEach(Array(Set(LocalCSharp.symbols(files: sourcePayloads()))).sorted(), id: \.self) { symbol in
                        Button(symbol) {
                            searchText = symbol
                        }
                    }
                }
                Section("Поиск по проекту") {
                    ForEach(Array(LocalCSharp.search(files: sourcePayloads(), query: searchText).enumerated()), id: \.offset) { _, result in
                        Button {
                            if let file = files.first(where: { $0.relativePath == result.path }) { open(file) }
                            showSearch = false
                            command = .goToLine(result.line)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(result.path):\(result.line)").font(.caption.weight(.bold))
                                Text(result.preview).font(.caption.monospaced()).lineLimit(1)
                            }
                        }
                    }
                }
                Section("Локальный рефакторинг") {
                    Button("Исправить локально: ;, скобки, using") {
                        command = .replaceAll(LocalCSharp.quickFix(text: text))
                        showSearch = false
                        status = "Локальные исправления применены"
                    }
                    Button("Quick Info о символе") {
                        quickInfo = LocalCSharp.quickInfo(files: sourcePayloads(), text: text, cursor: cursor)
                        showSearch = false
                        showingQuickInfo = true
                    }
                    Button("Переименовать символ везде") {
                        symbolRename = currentWord()
                        showSearch = false
                        showingSymbolRename = true
                    }
                }
                Section("Сниппеты") {
                    Button("Console.WriteLine") { command = .insert("Console.WriteLine();"); showSearch = false }
                    Button("if") { command = .insert("if () {\n    \n}"); showSearch = false }
                    Button("for") { command = .insert("for (int i = 0; i < 10; i++) {\n    \n}"); showSearch = false }
                    Button("foreach") { command = .insert("foreach (var item in items) {\n    \n}"); showSearch = false }
                    Button("class") { command = .insert("class NewClass\n{\n    \n}"); showSearch = false }
                    Button("try/catch") { command = .insert("try {\n    \n} catch (Exception ex) {\n    Console.WriteLine(ex.Message);\n}"); showSearch = false }
                }
                Section("Файл") {
                    if let current {
                        ShareLink(item: store.projectURL(project).appendingPathComponent(current.relativePath)) {
                            Label("Поделиться текущим файлом", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button("Дублировать текущий файл") {
                        if let current {
                            let copyName = current.relativePath.replacingOccurrences(of: ".cs", with: "Copy.cs")
                            if let copy = store.createFile(named: copyName, in: project) {
                                store.write(text, to: copy, in: project)
                                reloadFiles()
                                open(copy)
                            }
                        }
                        showSearch = false
                    }
                    Button("Переименовать текущий файл") {
                        renameName = current?.relativePath ?? ""
                        showSearch = false
                        showingRename = true
                    }
                    Button("Форматировать отступы") {
                        command = .replaceAll(formatCode(text))
                        showSearch = false
                    }
                }
            }
            .navigationTitle("Навигация")
        }
        .presentationDetents([.medium, .large])
    }

    private func reloadFiles() {
        files = store.files(in: project)
    }

    private func open(_ file: ProjectFile, restoreCursor: Int = 0) {
        saveCurrent()
        current = file
        if !openFiles.contains(file) { openFiles.append(file) }
        text = store.read(file, in: project)
        cursor = max(0, min(restoreCursor, (text as NSString).length))
        completions = []
        saveSession()
        scheduleAnalysis()
    }

    private var sessionKey: String { "sharplab-session-\(project.id.uuidString)" }

    private func saveSession() {
        let data: [String: Any] = [
            "open": openFiles.map { $0.relativePath },
            "current": current?.relativePath ?? "",
            "cursor": cursor,
            "stdin": stdin
        ]
        UserDefaults.standard.set(data, forKey: sessionKey)
    }

    private func restoreSession() {
        if let data = UserDefaults.standard.dictionary(forKey: sessionKey),
           let openPaths = data["open"] as? [String], !openPaths.isEmpty {
            openFiles = openPaths.compactMap { path in files.first { $0.relativePath == path } }
            stdin = data["stdin"] as? String ?? ""
            let currentPath = data["current"] as? String ?? ""
            let savedCursor = data["cursor"] as? Int ?? 0
            if let file = openFiles.first(where: { $0.relativePath == currentPath }) ?? openFiles.first {
                open(file, restoreCursor: savedCursor)
                return
            }
        }
        if let first = files.first(where: { $0.name == "Program.cs" }) ?? files.first {
            open(first)
        }
    }

    private func renameSymbol() async {
        let oldName = currentWord()
        let newName = symbolRename.trimmingCharacters(in: .whitespaces)
        guard !oldName.isEmpty, !newName.isEmpty, oldName != newName, let current else { return }
        var renamed = LocalCSharp.rename(files: sourcePayloads(), oldName: oldName, newName: newName)
        var usedServer = false
        if store.settings.offlineMode != true {
            let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
            if let serverRenamed = try? await client.rename(files: sourcePayloads(), path: current.relativePath, position: cursor, newName: newName), !serverRenamed.isEmpty {
                renamed = serverRenamed
                usedServer = true
            }
        }
        for payload in renamed {
            if let file = files.first(where: { $0.relativePath == payload.path }) {
                store.write(payload.text, to: file, in: project)
                if file == current { text = payload.text }
            }
        }
        status = usedServer ? "Символ \(oldName) переименован Roslyn в \(newName)" : "Символ \(oldName) переименован в \(newName) локально"
        scheduleAnalysis()
    }

    private func close(_ file: ProjectFile) {
        openFiles.removeAll { $0 == file }
        saveSession()
        if current == file, let next = openFiles.first {
            open(next)
        }
    }

    private func saveCurrent() {
        guard let current, store.settings.autoSave else { return }
        store.write(text, to: current, in: project)
    }

    private func sourcePayloads() -> [SourcePayload] {
        saveCurrent()
        return files.filter(\.isCode).map { file in
            SourcePayload(path: file.relativePath, text: file == current ? text : store.read(file, in: project))
        }
    }

    private func scheduleAnalysis() {
        saveCurrent()
        analysisTask?.cancel()
        analysisTask = Task {
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled, let current, current.isCode else { return }
            let payloads = sourcePayloads()
            let cacheKey = payloads.map { $0.path + $0.text }.joined().hashValue ^ cursor
            if let cached = analyzeCache[cacheKey] {
                diagnostics = cached.diagnostics
                completions = cached.completions
                status = "Кэш • мгновенно"
                return
            }
            // Local results first, so the user never waits for the network.
            diagnostics = LocalCSharp.diagnostics(files: payloads)
            completions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
            if store.settings.offlineMode == true {
                diagnostics = LocalCSharp.diagnostics(files: payloads)
                completions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
                status = "Локальный режим • без интернета и без JIT"
                return
            }
            let snapshotPath = current.relativePath
            let snapshotText = text
            let snapshotCursor = cursor
            let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
            do {
                let result = try await client.analyze(files: payloads, path: current.relativePath, position: cursor)
                guard !Task.isCancelled, self.current?.relativePath == snapshotPath, self.text == snapshotText, self.cursor == snapshotCursor else { return }
                diagnostics = result.diagnostics
                completions = result.completions
                if analyzeCache.count > 60 { analyzeCache.removeAll() }
                analyzeCache[cacheKey] = (result.diagnostics, result.completions)
                status = "Roslyn подключён • без JIT"
            } catch {
                diagnostics = LocalCSharp.diagnostics(files: payloads)
                completions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
                status = "Нет интернета • локальный анализ"
            }
        }
    }

    private func currentWord() -> String {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        let before = ns.substring(to: safe)
        let parts = before.components(separatedBy: CharacterSet.alphanumerics.inverted)
        return parts.last ?? ""
    }

    private func applyCompletion(_ item: CompletionItem) {
        let word = currentWord()
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        let start = max(0, safe - (word as NSString).length)
        let range = NSRange(location: start, length: safe - start)
        let updated = ns.replacingCharacters(in: range, with: item.insertText)
        command = .replaceRange(updated, start + (item.insertText as NSString).length)
        completions = []
    }

    private func localDiagnostics() -> [DiagnosticItem] {
        var result: [DiagnosticItem] = []
        let pairs: [(Character, Character, String)] = [("{", "}", "фигурная скобка"), ("(", ")", "круглая скобка"), ("[", "]", "квадратная скобка")]
        for (open, close, name) in pairs {
            let opens = text.filter { $0 == open }.count
            let closes = text.filter { $0 == close }.count
            if opens != closes {
                result.append(DiagnosticItem(path: current?.relativePath ?? "Program.cs", line: 1, column: 1, severity: "Warning", message: "Несбалансированная \(name): \(opens) открывающих, \(closes) закрывающих", code: "LOCAL"))
            }
        }
        return result
    }

    private func showRunResult(_ result: RunResult, local: Bool) {
        diagnostics = result.diagnostics
        var output = result.stdout
        if !result.stderr.isEmpty {
            output += (output.isEmpty ? "" : "\n") + result.stderr
        }
        output += "\n\n[\(local ? "Локально" : "Сервер"), код выхода: \(result.exitCode), время: \(result.milliseconds) мс]"
        console = output
        status = local ? "Локальный запуск завершён" : "Запуск завершён"
        UINotificationFeedbackGenerator().notificationOccurred(result.exitCode == 0 ? .success : .error)
    }

    private func run() async {
        let payloads = sourcePayloads()
        running = true
        if store.settings.offlineMode == true {
            console = "Локальный запуск без интернета…"
            let localResult = LocalCSharp.run(files: payloads, stdin: stdin)
            showRunResult(localResult, local: true)
            running = false
            return
        }
        console = "Компиляция и запуск на Roslyn-сервере…"
        let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
        do {
            let result = try await client.run(files: payloads, stdin: stdin)
            showRunResult(result, local: false)
        } catch {
            console = "Нет интернета. Запускаю локально…"
            let localResult = LocalCSharp.run(files: payloads, stdin: stdin)
            showRunResult(localResult, local: true)
        }
        running = false
    }

    private func navigate(definition: Bool) async {
        guard let current else { return }
        if store.settings.offlineMode == true {
            locations = definition
                ? LocalCSharp.definition(files: sourcePayloads(), text: text, cursor: cursor)
                : LocalCSharp.references(files: sourcePayloads(), text: text, cursor: cursor)
            status = locations.isEmpty ? "Локально не найдено" : "Локально найдено мест: \(locations.count)"
            return
        }
        let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
        do {
            locations = definition
                ? try await client.definition(files: sourcePayloads(), path: current.relativePath, position: cursor)
                : try await client.references(files: sourcePayloads(), path: current.relativePath, position: cursor)
            if locations.count == 1, let location = locations.first {
                if let file = files.first(where: { $0.relativePath == location.path }) { open(file) }
                showSearch = false
                command = .goToLine(location.line)
            }
            status = locations.isEmpty ? "Определение не найдено" : "Найдено мест: \(locations.count)"
        } catch {
            locations = definition
                ? LocalCSharp.definition(files: sourcePayloads(), text: text, cursor: cursor)
                : LocalCSharp.references(files: sourcePayloads(), text: text, cursor: cursor)
            status = locations.isEmpty ? "Локально не найдено" : "Локально найдено мест: \(locations.count)"
        }
    }

    private func formatCode(_ source: String) -> String {
        var level = 0
        return source.components(separatedBy: "\n").map { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("}") { level = max(0, level - 1) }
            let formatted = String(repeating: "    ", count: level) + line
            if line.hasSuffix("{") { level += 1 }
            return formatted
        }.joined(separator: "\n")
    }
}
