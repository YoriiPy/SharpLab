import SwiftUI
import UIKit
import UniformTypeIdentifiers
import CryptoKit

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
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("Настройки")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingCreate = true } label: { Image(systemName: "plus") }.accessibilityLabel("Новый проект")
                }
            }
            .alert("Новый проект", isPresented: $showingCreate) {
                TextField("Название", text: $newName)
                Button("Консоль") { _ = store.createProject(name: newName, template: "Console"); newName = "" }
                Button("Игра / Player") { _ = store.createProject(name: newName, template: "Game"); newName = "" }
                Button("Коллекции") { _ = store.createProject(name: newName, template: "Collections"); newName = "" }
                Button("ИИ врага") { _ = store.createProject(name: newName, template: "EnemyAI"); newName = "" }
                Button("Магазин") { _ = store.createProject(name: newName, template: "Shop"); newName = "" }
                Button("Монстр добреет") { _ = store.createProject(name: newName, template: "Monster"); newName = "" }
                Button("Сейф с кодом") { _ = store.createProject(name: newName, template: "Safe"); newName = "" }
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
    @State private var keyboardPreviewText = "Console.WriteLine(\"Привет!\");"
    @State private var themeJSONText = ""
    @AppStorage("sharplab.keyboard.language") private var keyboardLanguage = "en"
    @AppStorage("sharplab.keyboard.capsLocked") private var capsLocked = false
    @State private var remapKey = "f5"
    @State private var remapAction = "default"
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Кастомизация · Редактор") {
                    Toggle("Тёмная тема", isOn: $store.settings.darkTheme)
                    Toggle("Перенос строк", isOn: $store.settings.lineWrap)
                    Toggle("Автосохранение", isOn: $store.settings.autoSave)
                    Toggle("Подсказки", isOn: $store.settings.completionEnabled)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Размер шрифта кода")
                        Slider(value: $store.settings.fontSize, in: 10...20, step: 0.5)
                        Text(String(format: "%.1f", store.settings.fontSize)).monospacedDigit()
                        Text("По умолчанию 12.5, в ландшафте не больше 12 — так помещается заметно больше строк и символов.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Высота строки")
                        Slider(value: Binding(
                            get: { store.settings.editorLineHeight },
                            set: { store.settings.lineHeightScale = $0 }
                        ), in: 1.02...1.35, step: 0.01)
                        Text("\(Int(store.settings.editorLineHeight * 100))%").monospacedDigit()
                    }
                }
                    Toggle("Номера строк", isOn: Binding(
                        get: { store.settings.lineNumbersVisible },
                        set: { store.settings.showLineNumbers = $0 }
                    ))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Ширина поля номеров")
                        Slider(value: Binding(
                            get: { store.settings.gutter },
                            set: { store.settings.gutterWidth = $0 }
                        ), in: 18...44, step: 1)
                        Text("\(Int(store.settings.gutter))").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Компактность панелей")
                        Slider(value: Binding(
                            get: { store.settings.panelsScale },
                            set: { store.settings.panelCompactness = $0 }
                        ), in: 0.75...1.25, step: 0.05)
                        Text("\(Int(store.settings.panelsScale * 100))%").monospacedDigit()
                    }
                    Stepper("Подсказок на экране: \(store.settings.completionsLimit)", value: Binding(
                        get: { store.settings.completionsLimit },
                        set: { store.settings.suggestionLimit = $0 }
                    ), in: 4...20)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Высота подсказок")
                        Slider(value: Binding(
                            get: { store.settings.completionsHeight },
                            set: { store.settings.suggestionHeight = $0 }
                        ), in: 48...160, step: 4)
                        Text("\(Int(store.settings.completionsHeight))").monospacedDigit()
                    }
                }
                Section("Кастомизация · Тема") {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("using System;").foregroundStyle(store.settings.theme.keyword.color)
                        Text("// заметка").foregroundStyle(store.settings.theme.comment.color)
                        Text("class Door").foregroundStyle(store.settings.theme.type.color)
                        Text("{").foregroundStyle(store.settings.theme.base.color)
                        Text("    public int Fear { get; set; }").foregroundStyle(store.settings.theme.property.color)
                        Text("    public void Knock(string who)").foregroundStyle(store.settings.theme.method.color)
                        Text("    {").foregroundStyle(store.settings.theme.base.color)
                        Text("        Console.WriteLine(who);").foregroundStyle(store.settings.theme.string.color)
                        Text("    }").foregroundStyle(store.settings.theme.base.color)
                        Text("}").foregroundStyle(store.settings.theme.base.color)
                    }
                    .font(.caption.monospaced())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(store.settings.theme.bg.color, in: RoundedRectangle(cornerRadius: 12))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(IDETheme.all) { theme in
                                Button {
                                    store.settings.themeName = theme.name
                                    store.settings.customThemeJSON = nil
                                    store.settings.darkTheme = theme.dark
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 4) {
                                            Circle().fill(theme.accent.color).frame(width: 8, height: 8)
                                            Text(theme.name).font(.caption.weight(.bold)).foregroundStyle(theme.base.color).lineLimit(1)
                                        }
                                        Text("class Player {").font(.caption2.monospaced()).foregroundStyle(theme.keyword.color)
                                        Text("  int Health;").font(.caption2.monospaced()).foregroundStyle(theme.type.color)
                                        Text("  Heal() => \"ok\";").font(.caption2.monospaced()).foregroundStyle(theme.method.color)
                                        HStack(spacing: 3) {
                                            ForEach(Array([theme.keyword, theme.type, theme.method, theme.string, theme.number, theme.accent].enumerated()), id: \.offset) { _, rgb in
                                                RoundedRectangle(cornerRadius: 3).fill(rgb.color).frame(width: 16, height: 8)
                                            }
                                        }
                                    }
                                    .padding(9)
                                    .frame(width: 142, alignment: .leading)
                                    .background(theme.bg.color, in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(store.settings.theme.name == theme.name ? theme.accent.color : Color.secondary.opacity(0.25), lineWidth: store.settings.theme.name == theme.name ? 2.5 : 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    Text("Тема меняет редактор, токены, клавиатуру, панели и подсказки согласованно.")
                        .font(.footnote).foregroundStyle(.secondary)
                    TextEditor(text: $themeJSONText)
                        .font(.caption.monospaced())
                        .frame(height: 150)
                    HStack {
                        Button("Экспорт JSON") { themeJSONText = store.settings.theme.json }
                        Button("Импорт JSON") {
                            if let theme = IDETheme.fromJSON(themeJSONText) {
                                store.settings.customThemeJSON = themeJSONText
                                store.settings.themeName = theme.name
                                store.settings.darkTheme = theme.dark
                                status = "Своя тема применена: \(theme.name)"
                            } else {
                                status = "JSON темы не понят"
                            }
                        }
                        Button("Сброс", role: .destructive) {
                            store.settings.customThemeJSON = nil
                            themeJSONText = ""
                        }
                    }
                    .font(.caption.weight(.semibold))
                }
                Section("Кастомизация · Клавиатура и язык") {
                    Toggle("Скрыть клавиатуру", isOn: Binding(
                        get: { store.settings.keyboardHidden },
                        set: { store.settings.hideKeyboard = $0 }
                    ))
                    Text("Для физической клавиатуры: экранная клавиатура полностью скрыта, код занимает весь экран, печатать можно подключённой клавой. Вернуть — кнопкой с клавиатурой в редакторе или Cmd+K.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker("Язык SharpLab", selection: $keyboardLanguage) {
                        Text("EN").tag("en")
                        Text("RU").tag("ru")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: keyboardLanguage) { _, value in
                        UserDefaults.standard.set(value, forKey: "sharplab.keyboard.mode")
                    }
                    Toggle("Shift+Space — смена языка", isOn: Binding(
                        get: { store.settings.shiftSpaceLanguage },
                        set: { store.settings.shiftSpaceLanguageEnabled = $0 }
                    ))
                    Toggle("Одиночный Shift — Caps", isOn: Binding(
                        get: { store.settings.shiftAsCaps },
                        set: { store.settings.shiftAsCapsEnabled = $0 }
                    ))
                    Toggle("Caps сейчас включён", isOn: $capsLocked)
                    Text("Shift+Space меняет язык внутри SharpLab и не вставляет пробел. Просто нажать и отпустить Shift — Caps. Shift+буква даёт заглавную и Caps не переключает.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Toggle("Кастомная клавиатура C#", isOn: Binding(
                        get: { store.settings.useCustomKeyboard },
                        set: { store.settings.customKeyboard = $0 }
                    ))
                    Picker("Размер клавиатуры", selection: Binding(
                        get: {
                            let scale = store.settings.keyboardHeightScale
                            if scale < 0.76 { return 0 }
                            if scale > 0.90 { return 2 }
                            return 1
                        },
                        set: { store.settings.keyboardScale = [0.70, 0.82, 0.98][$0] }
                    )) {
                        Text("170 / 128").tag(0)
                        Text("200 / 143").tag(1)
                        Text("239 / 170").tag(2)
                    }
                    .pickerStyle(.segmented)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Высота клавиатуры")
                        Slider(value: Binding(
                            get: { store.settings.keyboardHeightScale },
                            set: { store.settings.keyboardScale = $0 }
                        ), in: 0.62...1.2, step: 0.01)
                        Text("\(Int(store.settings.keyboardHeightScale * 100))%").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Радиус клавиш")
                        Slider(value: Binding(
                            get: { store.settings.keyCornerRadius },
                            set: { store.settings.keyRadius = $0 }
                        ), in: 2...16, step: 1)
                        Text("\(Int(store.settings.keyCornerRadius))").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Интенсивность цветов")
                        Slider(value: Binding(
                            get: { store.settings.intensity },
                            set: { store.settings.colorIntensity = $0 }
                        ), in: 0.4...1.4, step: 0.05)
                        Text("\(Int(store.settings.intensity * 100))%").monospacedDigit()
                    }
                    Toggle("Анимации нажатий", isOn: Binding(
                        get: { store.settings.animations },
                        set: { store.settings.animationsEnabled = $0 }
                    ))
                    Text("Свайп по пробелу двигает курсор. Долгое нажатие буквы даёт символ, долгое ⌫ стирает слово. ✂ вставляет сниппеты по кругу.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(keyboardPreviewText.isEmpty ? "Печатай на превью клавиатуры ниже" : keyboardPreviewText)
                        .font(.caption.monospaced())
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(store.settings.theme.bg.color, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(store.settings.theme.base.color)
                    KeyboardPreview(
                        theme: store.settings.theme,
                        scale: store.settings.keyboardHeightScale,
                        radius: store.settings.keyCornerRadius,
                        intensity: store.settings.intensity,
                        animations: store.settings.animations,
                        onInsert: { keyboardPreviewText += $0 },
                        onDelete: { if !keyboardPreviewText.isEmpty { keyboardPreviewText.removeLast() } }
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: SharpKeyboardView.contentHeight(scale: store.settings.keyboardHeightScale, landscape: false))
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                Section("Кастомизация · Макет клавиатуры") {
                    Toggle("Показывать макет", isOn: Binding(
                        get: { store.settings.keyboardMockupEnabled },
                        set: { store.settings.mockupEnabled = $0 }
                    ))
                    Toggle("Свёрнут", isOn: Binding(
                        get: { store.settings.keyboardMockupCollapsed },
                        set: { store.settings.mockupCollapsed = $0 }
                    ))
                    Toggle("Показывать всегда", isOn: Binding(
                        get: { store.settings.keyboardMockupAlwaysShow },
                        set: { store.settings.mockupAlwaysShow = $0 }
                    ))
                    Text("По умолчанию макет свёрнут и появляется, когда экранная клавиатура скрыта для физической. «Всегда» показывает его и поверх обычной работы.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker("Размер макета", selection: Binding(
                        get: { store.settings.keyboardMockupPreset },
                        set: { store.settings.mockupPreset = $0 }
                    )) {
                        Text("60%").tag("60")
                        Text("75%").tag("75")
                        Text("TKL").tag("tkl")
                        Text("Полная").tag("full")
                    }
                    .pickerStyle(.segmented)
                    Picker("Положение", selection: Binding(
                        get: { store.settings.keyboardMockupPosition },
                        set: { store.settings.mockupPosition = $0 }
                    )) {
                        Text("Снизу").tag("bottom")
                        Text("Сверху").tag("top")
                        Text("Поверх").tag("overlay")
                    }
                    .pickerStyle(.segmented)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Масштаб клавиш")
                        Slider(value: Binding(
                            get: { store.settings.keyboardMockupScale },
                            set: { store.settings.mockupScale = $0 }
                        ), in: 0.7...1.3, step: 0.05)
                        Text("\(Int(store.settings.keyboardMockupScale * 100))%").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Высота макета")
                        Slider(value: Binding(
                            get: { store.settings.keyboardMockupHeight },
                            set: { store.settings.mockupHeight = $0 }
                        ), in: 120...320, step: 4)
                        Text("\(Int(store.settings.keyboardMockupHeight))").monospacedDigit()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Прозрачность")
                        Slider(value: Binding(
                            get: { store.settings.keyboardMockupOpacity },
                            set: { store.settings.mockupOpacity = $0 }
                        ), in: 0.55...1.0, step: 0.01)
                        Text("\(Int(store.settings.keyboardMockupOpacity * 100))%").monospacedDigit()
                    }
                    Toggle("Ряд F1–F12", isOn: Binding(
                        get: { store.settings.mockupFunctionRow },
                        set: { store.settings.mockupShowFunctionRow = $0 }
                    ))
                    Toggle("Навигация Home/End/PageUp/PageDown", isOn: Binding(
                        get: { store.settings.mockupNavigation },
                        set: { store.settings.mockupShowNavigation = $0 }
                    ))
                    Toggle("Стрелки", isOn: Binding(
                        get: { store.settings.mockupArrows },
                        set: { store.settings.mockupShowArrows = $0 }
                    ))
                    Toggle("Цифровой блок", isOn: Binding(
                        get: { store.settings.mockupNumpad },
                        set: { store.settings.mockupShowNumpad = $0 }
                    ))
                    Text("Модификаторы липкие: нажми Ctrl, Win, Alt или Shift на макете, затем другую клавишу. Повторное нажатие отменяет. Shift без другой клавиши становится Caps.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker("Переназначить клавишу", selection: $remapKey) {
                        ForEach(KeyboardMockupView.remappableKeys) { key in
                            Text(key.label).tag(key.id)
                        }
                    }
                    Picker("Действие", selection: $remapAction) {
                        ForEach(MockupActionCatalog.actions, id: \.id) { action in
                            Text(action.title).tag(action.id)
                        }
                    }
                    Button("Сохранить переназначение") {
                        var remaps = store.settings.mockupRemaps ?? [:]
                        if remapAction == "default" {
                            remaps.removeValue(forKey: remapKey)
                        } else {
                            remaps[remapKey] = remapAction
                        }
                        store.settings.mockupRemaps = remaps
                        status = "Клавиша переназначена"
                    }
                    if let remaps = store.settings.mockupRemaps, !remaps.isEmpty {
                        ForEach(remaps.sorted { $0.key < $1.key }, id: \.key) { key, action in
                            HStack {
                                Text(key).font(.caption.monospaced())
                                Spacer()
                                Text(MockupActionCatalog.title(action)).font(.caption).foregroundStyle(.secondary)
                                Button(role: .destructive) {
                                    var updated = store.settings.mockupRemaps ?? [:]
                                    updated.removeValue(forKey: key)
                                    store.settings.mockupRemaps = updated
                                } label: { Image(systemName: "trash") }
                            }
                        }
                        Button("Сбросить все переназначения", role: .destructive) {
                            store.settings.mockupRemaps = [:]
                        }
                    }
                }
                Section("Кастомизация · Сброс") {
                    Button("Сбросить к комфортному виду", role: .destructive) {
                        confirmingReset = true
                    }
                    Text("Сервер, токен подключения и проекты не трогаются.")
                        .font(.footnote).foregroundStyle(.secondary)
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
                        Task {
                            let results = await Task.detached(priority: .userInitiated) { LocalCSharp.selfTests() }.value
                            await MainActor.run { selfTestResults = results }
                        }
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
                            Text(result.output).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }
                Section("Обучение") {
                    NavigationLink {
                        DocumentationView()
                    } label: {
                        Label("Локальная документация C#", systemImage: "book.fill")
                    }
                    Text("Учебный ИИ живёт в редакторе: кнопка с мозгом анализирует стиль, ошибки и даёт мини-задачи без интернета.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Roslyn-сервер") {
                    TextField("Адрес сервера", text: $store.settings.backendURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Токен", text: $store.settings.backendToken)
                    Button("Проверить соединение") {
                        Task {
                            do {
                                let info = try await BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken).healthInfo()
                                status = info.ok ? "Сервер работает: \(info.service) \(info.version), возможностей: \(info.features.count)" : "Сервер ответил ошибкой"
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
                Section("О программе") {
                    LabeledContent("Версия", value: "\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"))")
                    LabeledContent("Тема", value: store.settings.theme.name)
                    Text("SharpLab сам выбирает, как запускать код: лёгкое — прямо на телефоне, тяжёлое и полное — через сервер. Режим в интерфейсе не показывается, Пуск один.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .confirmationDialog("Сбросить кастомизацию?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Сбросить", role: .destructive) { resetCustomization() }
                Button("Отмена", role: .cancel) {}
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
    private func resetCustomization() {
        var settings = store.settings
        settings.darkTheme = true
        settings.fontSize = 12.5
        settings.lineWrap = false
        settings.completionEnabled = true
        settings.themeName = nil
        settings.customThemeJSON = nil
        settings.customKeyboard = true
        settings.keyboardScale = 0.82
        settings.keyRadius = 9
        settings.colorIntensity = 1.0
        settings.animationsEnabled = true
        settings.hideKeyboard = false
        settings.lineHeightScale = 1.14
        settings.shiftSpaceLanguageEnabled = true
        settings.shiftAsCapsEnabled = true
        settings.panelCompactness = 1.0
        settings.showLineNumbers = true
        settings.gutterWidth = 28
        settings.suggestionLimit = 12
        settings.suggestionHeight = 84
        settings.mockupEnabled = true
        settings.mockupCollapsed = true
        settings.mockupPreset = "75"
        settings.mockupScale = 1.0
        settings.mockupHeight = 196
        settings.mockupOpacity = 0.97
        settings.mockupPosition = "bottom"
        settings.mockupAlwaysShow = false
        settings.mockupShowFunctionRow = true
        settings.mockupShowNavigation = true
        settings.mockupShowArrows = true
        settings.mockupShowNumpad = true
        settings.mockupRemaps = [:]
        store.settings = settings
        keyboardLanguage = "en"
        UserDefaults.standard.set("en", forKey: "sharplab.keyboard.mode")
        capsLocked = false
        status = "Кастомизация сброшена"
    }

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
    @State private var dirty = false
    @State private var fileCursors: [String: Int] = [:]
    @Environment(\.scenePhase) private var scenePhase
    @State private var runTask: Task<Void, Never>?
    @State private var showFiles = false
    @State private var showConsole = false
    @State private var showSearch = false
    @State private var showImporter = false
    @State private var newFileName = ""
    @State private var showingNewFile = false
    @State private var renameName = ""
    @State private var showingRename = false
    @State private var searchText = ""
    @State private var searchResults: [(path: String, line: Int, preview: String)] = []
    @State private var projectSymbols: [String] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var replaceText = ""
    @State private var goLine = ""
    @State private var status = "Локальный редактор"
    @State private var analysisTask: Task<Void, Never>?
    @State private var analysisGeneration = 0
    @State private var completionGeneration = 0
    @State private var completionsDismissed = false
    @State private var serverFailures = 0
    @State private var serverBackoffUntil = Date.distantPast
    @State private var locations: [LocationItem] = []
    @State private var analyzeCache: [String: (diagnostics: [DiagnosticItem], completions: [CompletionItem])] = [:]
    @State private var runCache: [Int: RunResult] = [:]
    @State private var symbolRename = ""
    @State private var showingSymbolRename = false
    @State private var quickInfo = ""
    @State private var showingQuickInfo = false
    @State private var showOutline = false
    @State private var showTutor = false
    @State private var signatureHelp: String?
    @State private var consoleTab = 0
    @State private var editorScrollY: CGFloat = 0
    @State private var focusMode = false
    @State private var splitConsole = false
    @State private var dismissedHintKey = ""
    @State private var showMethodsStrip = false
    @State private var outlineFilter = ""
    @State private var jumpStack: [Int] = []
    @State private var cachedOutline: [(name: String, line: Int, icon: String, kind: String)] = []
    @State private var cachedLineCount = 1
    @State private var cachedLine = 1
    @State private var cachedColumn = 1
    @Environment(\.dismiss) private var dismissWorkspace
    @AppStorage("sharplab.keyboard.language") private var keyboardLanguage = "en"
    @AppStorage("sharplab.keyboard.capsLocked") private var capsLocked = false
    @AppStorage("sharplab.keyboard.overwrite") private var overwriteMode = false
    @State private var stickyModifiers: Set<String> = []
    @State private var shiftArmWork: DispatchWorkItem?
    @State private var showCustomization = false

    private func toggleLanguage() {
        keyboardLanguage = keyboardLanguage == "ru" ? "en" : "ru"
        UserDefaults.standard.set(keyboardLanguage, forKey: "sharplab.keyboard.mode")
        status = "Язык SharpLab: \(keyboardLanguage.uppercased())"
        command = .focus
    }


    private func toggleCaps() {
        capsLocked.toggle()
        status = capsLocked ? "Caps включён" : "Caps выключен"
        command = .focus
    }

    private func cancelShiftArm() {
        shiftArmWork?.cancel()
        shiftArmWork = nil
    }

    private func armMockupShift() {
        if stickyModifiers.contains("shift") {
            // Second tap with nothing in between: a lone Shift, so Caps.
            cancelShiftArm()
            stickyModifiers.remove("shift")
            if store.settings.shiftAsCaps { toggleCaps() }
            return
        }
        stickyModifiers.insert("shift")
        cancelShiftArm()
        guard store.settings.shiftAsCaps else { return }
        let work = DispatchWorkItem { [self] in
            guard stickyModifiers.contains("shift") else { return }
            stickyModifiers.remove("shift")
            toggleCaps()
        }
        shiftArmWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: work)
    }

    private func toggleSticky(_ modifier: String) {
        if stickyModifiers.contains(modifier) {
            stickyModifiers.remove(modifier)
        } else {
            stickyModifiers.insert(modifier)
        }
        command = .focus
    }

    private func handleFunctionKey(_ number: Int) {
        cancelShiftArm()
        stickyModifiers = []
        switch number {
        case 1:
            quickInfo = LocalCSharp.quickInfo(files: sourcePayloads(), text: text, cursor: cursor)
            showingQuickInfo = true
        case 2:
            symbolRename = currentWord(); showingSymbolRename = true
        case 3:
            showSearch = true
        case 4:
            showOutline = true
        case 5:
            runFromKeyboard()
        case 6:
            consoleTab = 0; showConsole = true
        case 7:
            consoleTab = 1; showConsole = true
        case 8:
            showTutor = true
        case 9:
            showFiles = true
        case 10:
            showSearch = true
        case 11:
            focusMode.toggle()
        case 12:
            showCustomization = true
        default:
            break
        }
        status = "F\(number)"
    }

    private func performMockupAction(_ action: String) {
        switch action {
        case "language": toggleLanguage()
        case "caps": toggleCaps()
        case "run": runFromKeyboard()
        case "save": saveCurrent(force: true); status = "Сохранено"
        case "find": showSearch = true
        case "toggleKeyboard":
            store.settings.hideKeyboard = !store.settings.keyboardHidden; command = .focus
        case "customization": showCustomization = true
        case "escape": handleEscape()
        case "tab": command = .indentLine
        case "shiftTab": command = .outdentLine
        case "delete": command = .deleteForward
        case "backspace": command = .deleteBackward
        case "enter": command = .insert("\n")
        case "space": command = .insert(" ")
        case "comment": command = .toggleComment
        case "duplicate": command = .duplicateLine
        case "deleteLine": command = .deleteLine
        case "selectLine": command = .selectLine
        case "undo": command = .undo
        case "redo": command = .redo
        case "insertSemicolon": command = .insert(";")
        case "insertBraces": command = .insertPair("{}")
        case "insertParens": command = .insertPair("()")
        case "insertBrackets": command = .insertPair("[]")
        case "insertArrow": command = .insert("=>")
        case "insertEquals": command = .insert("==")
        case "insertAnd": command = .insert("&&")
        case "insertOr": command = .insert("||")
        case "modifierShift": armMockupShift()
        case "modifierCtrl": toggleSticky("ctrl")
        case "modifierAlt": toggleSticky("alt")
        case "modifierCmd": toggleSticky("cmd")
        default: break
        }
    }

    private func handleEscape() {
        if !completions.isEmpty || signatureHelp != nil {
            completionsDismissed = true
        } else {
            store.settings.hideKeyboard = true
        }
        command = .focus
    }

    private func insertTyped(_ value: String, modifiers: Set<String>) {
        var result = value
        if result.count == 1, let scalar = result.unicodeScalars.first,
           CharacterSet.letters.contains(scalar) {
            let upper = capsLocked != modifiers.contains("shift")
            result = upper ? result.uppercased() : result.lowercased()
        }
        command = .insert(result)
    }

    private func handleEmulatedCombo(_ key: String, modifiers: Set<String>) {
        cancelShiftArm()
        stickyModifiers = []
        let cmdOrCtrl = modifiers.contains("cmd") || modifiers.contains("ctrl")
        if key == "space", modifiers.contains("shift"), store.settings.shiftSpaceLanguage {
            toggleLanguage()
            return
        }
        if cmdOrCtrl {
            switch key {
            case "r": runFromKeyboard(); return
            case "s": saveCurrent(force: true); status = "Сохранено"; return
            case "f": showSearch = true; return
            case "k":
                if modifiers.contains("shift") { command = .deleteLine }
                else { store.settings.hideKeyboard = !store.settings.keyboardHidden; command = .focus }
                return
            case "l": command = .selectLine; return
            case "d": command = .duplicateLine; return
            case "/": command = .toggleComment; return
            case "z": command = modifiers.contains("shift") ? .redo : .undo; return
            case "arrowLeft": command = .lineStart; return
            case "arrowRight": command = .lineEnd; return
            case "arrowUp": command = .docStart; return
            case "arrowDown": command = .docEnd; return
            case "=": store.settings.fontSize = min(20, store.settings.fontSize + 0.5); return
            case "-": store.settings.fontSize = max(10, store.settings.fontSize - 0.5); return
            case "0": store.settings.fontSize = 12.5; return
            default: break
            }
        }
        if modifiers.contains("alt") {
            switch key {
            case "arrowLeft": command = .wordLeft; return
            case "arrowRight": command = .wordRight; return
            default: break
            }
        }
        switch key {
        case "esc": handleEscape()
        case "tab": command = modifiers.contains("shift") ? .outdentLine : .indentLine
        case "enter": command = .insert("\n")
        case "space": command = .insert(" ")
        case "delete": command = .deleteForward
        case "backspace": command = .deleteBackward
        case "home": command = .lineStart
        case "end": command = .lineEnd
        case "pageUp": command = .pageUp
        case "pageDown": command = .pageDown
        case "insert":
            overwriteMode.toggle(); status = overwriteMode ? "Insert: замена" : "Insert: вставка"
        case "arrowLeft": command = modifiers.contains("shift") ? .selectLeft : .moveLeft
        case "arrowRight": command = modifiers.contains("shift") ? .selectRight : .moveRight
        case "arrowUp": command = modifiers.contains("shift") ? .selectUp : .moveUp
        case "arrowDown": command = modifiers.contains("shift") ? .selectDown : .moveDown
        default:
            if key.count == 1, !cmdOrCtrl, !modifiers.contains("alt") {
                insertTyped(key, modifiers: modifiers)
            } else {
                status = "Комбинация не назначена"
            }
        }
    }

    private func mockupCharacter(for id: String) -> String? {
        let ruLetters: [String: String] = [
            "q": "й", "w": "ц", "e": "у", "r": "к", "t": "е", "y": "н", "u": "г",
            "i": "ш", "o": "щ", "p": "з", "a": "ф", "s": "ы", "d": "в", "f": "а",
            "g": "п", "h": "р", "j": "о", "k": "л", "l": "д", "z": "я", "x": "ч",
            "c": "с", "v": "м", "b": "и", "n": "т", "m": "ь",
            "bracketLeft": "х", "bracketRight": "ъ", "semicolon": "ж", "quote": "э",
            "comma": "б", "period": "ю", "grave": "ё", "slash": "."
        ]
        if keyboardLanguage == "ru", let value = ruLetters[id] { return value }
        let en: [String: String] = [
            "grave": "`", "minus": "-", "equals": "=", "bracketLeft": "[", "bracketRight": "]",
            "backslash": "\\", "semicolon": ";", "quote": "'", "comma": ",", "period": ".", "slash": "/"
        ]
        if let value = en[id] { return value }
        if id.hasPrefix("digit"), let digit = id.last { return String(digit) }
        if id.hasPrefix("numpad"), let digit = id.last, digit.isNumber { return String(digit) }
        switch id {
        case "numpadDivide": return "/"
        case "numpadMultiply": return "*"
        case "numpadMinus": return "-"
        case "numpadPlus": return "+"
        case "numpadDecimal": return "."
        default: break
        }
        if id.count == 1 { return id }
        return nil
    }

    private func shiftedSymbol(_ value: String) -> String {
        let map: [String: String] = ["1": "!", "2": "@", "3": "#", "4": "$", "5": "%",
                                     "6": "^", "7": "&", "8": "*", "9": "(", "0": ")",
                                     "-": "_", "=": "+", "[": "{", "]": "}", "\\": "|",
                                     ";": ":", "'": "\"", ",": "<", ".": ">", "/": "?", "`": "~"]
        return map[value] ?? value
    }

    private func handleMockupKey(_ id: String) {
        if let action = store.settings.mockupRemaps?[id], action != "default" {
            cancelShiftArm()
            if !action.hasPrefix("modifier") { stickyModifiers = [] }
            performMockupAction(action)
            return
        }
        switch id {
        case "shiftLeft", "shiftRight":
            armMockupShift()
            return
        case "ctrlLeft", "ctrlRight":
            cancelShiftArm(); toggleSticky("ctrl"); return
        case "altLeft", "altRight":
            cancelShiftArm(); toggleSticky("alt"); return
        case "winLeft", "winRight", "menu":
            cancelShiftArm(); toggleSticky("cmd"); return
        case "caps":
            cancelShiftArm(); stickyModifiers = []; toggleCaps(); return
        default:
            break
        }
        if id.hasPrefix("f"), let number = Int(id.dropFirst()), (1...12).contains(number) {
            handleFunctionKey(number)
            return
        }
        let modifiers = stickyModifiers
        cancelShiftArm()
        stickyModifiers = []
        switch id {
        case "esc": handleEmulatedCombo("esc", modifiers: modifiers)
        case "tab": handleEmulatedCombo("tab", modifiers: modifiers)
        case "enter", "numpadEnter": handleEmulatedCombo("enter", modifiers: modifiers)
        case "space": handleEmulatedCombo("space", modifiers: modifiers)
        case "backspace": handleEmulatedCombo("backspace", modifiers: modifiers)
        case "delete": handleEmulatedCombo("delete", modifiers: modifiers)
        case "insert": handleEmulatedCombo("insert", modifiers: modifiers)
        case "home": handleEmulatedCombo("home", modifiers: modifiers)
        case "end": handleEmulatedCombo("end", modifiers: modifiers)
        case "pageUp": handleEmulatedCombo("pageUp", modifiers: modifiers)
        case "pageDown": handleEmulatedCombo("pageDown", modifiers: modifiers)
        case "arrowLeft": handleEmulatedCombo("arrowLeft", modifiers: modifiers)
        case "arrowRight": handleEmulatedCombo("arrowRight", modifiers: modifiers)
        case "arrowUp": handleEmulatedCombo("arrowUp", modifiers: modifiers)
        case "arrowDown": handleEmulatedCombo("arrowDown", modifiers: modifiers)
        case "printScreen":
            store.settings.lineWrap.toggle()
            status = store.settings.lineWrap ? "Перенос строк включён" : "Перенос строк выключен"
        case "scrollLock":
            store.settings.animationsEnabled = !store.settings.animations
            status = store.settings.animations ? "Анимации включены" : "Анимации выключены"
        case "pause":
            if running { stopRun() } else { status = "Пауза: программа не запущена" }
        case "numLock":
            store.settings.mockupShowNumpad = !store.settings.mockupNumpad
            status = store.settings.mockupNumpad ? "NumPad показан" : "NumPad скрыт"
        default:
            guard let character = mockupCharacter(for: id) else { return }
            if modifiers.contains("cmd") || modifiers.contains("ctrl") || modifiers.contains("alt") {
                handleEmulatedCombo(character.lowercased(), modifiers: modifiers)
            } else if modifiers.contains("shift"), character.count == 1,
                      let scalar = character.unicodeScalars.first,
                      !CharacterSet.letters.contains(scalar) {
                command = .insert(shiftedSymbol(character))
            } else {
                insertTyped(character, modifiers: modifiers)
            }
        }
    }

    private var languageButton: some View {
        Button { toggleLanguage() } label: {
            Text(keyboardLanguage.uppercased())
                .font(.caption2.weight(.black).monospaced())
                .frame(width: 30, height: 22)
                .background(store.settings.theme.accent.color.opacity(0.20), in: Capsule())
                .overlay(Capsule().stroke(store.settings.theme.accent.color.opacity(0.55)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Сменить язык клавиатуры, сейчас \(keyboardLanguage.uppercased())")
        .accessibilityHint("Shift+Space меняет язык внутри SharpLab")
    }

    private static let outlineDeclarationRegex = try? NSRegularExpression(pattern: #"^\s*(?:public|private|protected|internal|static|sealed|abstract|partial|\s)*(namespace|class|struct|interface|enum|record)\s+([A-Za-z_][A-Za-z0-9_]*)"#)
    private static let outlineMethodRegex = try? NSRegularExpression(pattern: #"^\s*(?:public|private|protected|internal|static|virtual|override|abstract|sealed|async|partial|\s)*(?:void|int|double|float|bool|string|char|long|var|Task|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)"#)
    private static let outlinePropertyRegex = try? NSRegularExpression(pattern: #"^\s*(?:public|private|protected|internal|static|\s)*(?:int|double|float|bool|string|char|long|[A-Z][A-Za-z0-9_<>]*)\s+([A-Z][A-Za-z0-9_]*)\s*\{\s*(?:get|set)"#)


    private var mockupVisible: Bool {
        store.settings.keyboardMockupEnabled && !focusMode &&
            (store.settings.keyboardHidden || store.settings.keyboardMockupAlwaysShow)
    }

    @ViewBuilder
    private var keyboardMockupSection: some View {
        if mockupVisible {
            if store.settings.keyboardMockupCollapsed {
                Button {
                    store.settings.mockupCollapsed = false
                    command = .focus
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "keyboard").font(.caption2.weight(.bold))
                        Text("Клавиатура").font(.caption2.weight(.bold))
                        Text(keyboardLanguage.uppercased()).font(.caption2.weight(.black).monospaced())
                        if capsLocked { Text("CAPS").font(.caption2.weight(.black)).foregroundStyle(.orange) }
                        Spacer()
                        Image(systemName: "chevron.up").font(.caption2.weight(.bold))
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 24 * store.settings.panelsScale)
                    .background(store.settings.theme.panel.color.opacity(store.settings.keyboardMockupOpacity))
                    .foregroundStyle(store.settings.theme.base.color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Развернуть макет физической клавиатуры")
            } else {
                KeyboardMockupView(
                    theme: store.settings.theme,
                    preset: store.settings.keyboardMockupPreset,
                    scale: store.settings.keyboardMockupScale,
                    height: store.settings.keyboardMockupHeight,
                    opacity: store.settings.keyboardMockupOpacity,
                    showFunctionRow: store.settings.mockupFunctionRow,
                    showNavigation: store.settings.mockupNavigation,
                    showArrows: store.settings.mockupArrows,
                    showNumpad: store.settings.mockupNumpad,
                    language: keyboardLanguage,
                    capsLocked: capsLocked,
                    stickyModifiers: stickyModifiers,
                    overwrite: overwriteMode,
                    remaps: store.settings.mockupRemaps ?? [:],
                    onKey: { handleMockupKey($0) },
                    onCollapse: {
                        store.settings.mockupCollapsed = true
                        command = .focus
                    }
                )
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom
            VStack(spacing: 0) {
                if landscape {
                    if !focusMode { compactTopBar }
                    if !focusMode && showMethodsStrip { methodsStrip }
                } else {
                    tabBar
                    tutorHintBar
                }
                if store.settings.keyboardMockupPosition == "top" {
                    keyboardMockupSection
                }
                if landscape && splitConsole {
                    HStack(spacing: 0) {
                        editorStack(landscape: true)
                        Divider()
                        splitConsolePanel
                            .frame(width: max(240, geometry.size.width * 0.34))
                    }
                } else {
                    editorStack(landscape: landscape)
                }
                if store.settings.keyboardMockupPosition != "top" &&
                    store.settings.keyboardMockupPosition != "overlay" {
                    keyboardMockupSection
                }
                if !landscape {
                    bottomBar
                }
            }
            .overlay(alignment: .bottom) {
                if store.settings.keyboardMockupPosition == "overlay" {
                    keyboardMockupSection
                        .padding(.bottom, landscape ? 6 : 40)
                        .shadow(color: .black.opacity(0.35), radius: 10, y: -2)
                }
            }
            .background(store.settings.theme.bg.color)
            .overlay(alignment: .topTrailing) {
                if landscape && focusMode {
                    floatingButtons
                }
            }
            .toolbar(landscape ? .hidden : .visible, for: .navigationBar)
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { showFiles = true } label: { Image(systemName: "folder") }.accessibilityLabel("Файлы проекта")
                Button { showSearch = true } label: { Image(systemName: "magnifyingglass") }.accessibilityLabel("Поиск и навигация")
                Button { showTutor = true } label: { Image(systemName: "brain.head.profile") }.accessibilityLabel("Учебный ИИ")
                Menu {
                    Button { command = .undo } label: { Label("Отменить", systemImage: "arrow.uturn.backward") }
                    Button { command = .redo } label: { Label("Повторить", systemImage: "arrow.uturn.forward") }
                    Button { store.settings.hideKeyboard = !store.settings.keyboardHidden; command = .focus } label: { Label(store.settings.keyboardHidden ? "Показать клавиатуру" : "Скрыть клавиатуру", systemImage: "keyboard") }
                    Button { toggleLanguage() } label: { Label("Язык: \(keyboardLanguage.uppercased()) → \(keyboardLanguage == "ru" ? "EN" : "RU") (Shift+Space)", systemImage: "globe") }
                    Button { showCustomization = true } label: { Label("Кастомизация", systemImage: "slider.horizontal.3") }
                    Button { command = .duplicateLine } label: { Label("Дублировать строку", systemImage: "plus.square.on.square") }
                    Button { command = .deleteLine } label: { Label("Удалить строку", systemImage: "trash") }
                    Button { command = .toggleComment } label: { Label("Комментарий строки", systemImage: "text.bubble") }
                    Button { command = .moveLineUp } label: { Label("Строку вверх", systemImage: "arrow.up") }
                    Button { command = .moveLineDown } label: { Label("Строку вниз", systemImage: "arrow.down") }
                    Button { command = .indentLine } label: { Label("Добавить отступ", systemImage: "increase.indent") }
                    Button { command = .outdentLine } label: { Label("Убрать отступ", systemImage: "decrease.indent") }
                    Button { command = .selectLine } label: { Label("Выделить строку", systemImage: "selection.pin.in.out") }
                    Button { command = .replaceAll(formatCode(text)) } label: { Label("Форматировать отступы", systemImage: "text.alignleft") }
                    Button { command = .replaceAll(LocalCSharp.quickFix(text: text)); status = "Локальные исправления применены" } label: { Label("Исправить локально", systemImage: "wrench.and.screwdriver") }
                    Button {
                        quickInfo = LocalCSharp.quickInfo(files: sourcePayloads(), text: text, cursor: cursor)
                        showingQuickInfo = true
                    } label: { Label("Quick Info", systemImage: "info.circle") }
                    Button { symbolRename = currentWord(); showingSymbolRename = true } label: { Label("Переименовать символ", systemImage: "pencil") }
                    Button { showOutline = true } label: { Label("Структура файла", systemImage: "list.bullet.indent") }
                    Button {
                        if let line = jumpStack.popLast() { command = .goToLine(line) }
                    } label: { Label("Назад по прыжкам", systemImage: "arrow.uturn.left.circle") }
                    .disabled(jumpStack.isEmpty)
                    Button { jumpStack.append(currentLine); Task { await navigate(definition: true) } } label: { Label("К определению", systemImage: "arrow.right.circle") }
                    Button { Task { await navigate(definition: false) } } label: { Label("Все ссылки", systemImage: "link") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $showCustomization) { SettingsView() }
        .sheet(isPresented: $showFiles) { fileSheet }
        .sheet(isPresented: $showConsole) { consoleSheet }
        .sheet(isPresented: $showSearch) { searchSheet }
        .sheet(isPresented: $showOutline) { outlineSheet }
        .sheet(isPresented: $showTutor) {
            TutorView(files: sourcePayloads(), currentText: text, diagnostics: diagnostics)
        }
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
            saveCurrent(force: true)
            saveSession()
        }
        .onChange(of: cursor) { _, _ in refreshCursorCache() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background || phase == .inactive {
                saveCurrent(force: true)
                saveSession()
            }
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

    @ViewBuilder
    private var tutorHintBar: some View {
        if let firstError = diagnostics.first(where: { $0.severity == "Error" }),
           dismissedHintKey != "\(firstError.code ?? ""):\(firstError.line)" {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill").foregroundStyle(.yellow).font(.caption)
                Text(TutorAI.explain(diagnostic: firstError))
                    .font(.caption2)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Button { showTutor = true } label: {
                    Image(systemName: "brain.head.profile").foregroundStyle(.green).font(.caption)
                }
                .accessibilityLabel("Открыть учебный ИИ")
                Button { dismissedHintKey = "\(firstError.code ?? ""):\(firstError.line)" } label: {
                    Image(systemName: "xmark").font(.caption2).foregroundStyle(.secondary)
                }
                .accessibilityLabel("Скрыть подсказку")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minHeight: 24)
            .background(Color.orange.opacity(0.14))
        }
    }

    private var editorErrorRanges: [(Int, Int, Bool)] {
        diagnostics.filter { $0.path == current?.relativePath }.compactMap { item in
            guard let start = item.start, let length = item.length else { return nil }
            return (start, length, item.severity == "Error")
        }
    }

    private func editorStack(landscape: Bool) -> some View {
        VStack(spacing: 0) {
        ZStack(alignment: .topLeading) {
            CodeEditor(
                text: $text,
                cursor: $cursor,
                command: $command,
                fontSize: landscape ? min(store.settings.fontSize, 12) : store.settings.fontSize,
                dark: store.settings.theme.dark,
                lineWrap: store.settings.lineWrap,
                errorRanges: editorErrorRanges,
                theme: store.settings.theme,
                customKeyboard: store.settings.useCustomKeyboard,
                hideKeyboard: store.settings.keyboardHidden,
                lineHeightScale: store.settings.editorLineHeight,
                keyboardScale: store.settings.keyboardHeightScale,
                keyRadius: store.settings.keyCornerRadius,
                intensity: store.settings.intensity,
                animations: store.settings.animations,
                onRun: { runFromKeyboard() },
                onConsole: { consoleTab = 0; showConsole = true },
                onSave: { saveCurrent(force: true); status = "Сохранено" },
                onFind: { showSearch = true },
                landscape: landscape,
                onFontSize: { delta in
                    if delta == 0 { store.settings.fontSize = 12.5 }
                    else { store.settings.fontSize = min(20, max(10, store.settings.fontSize + delta)) }
                },
                onToggleKeyboard: { store.settings.hideKeyboard = !store.settings.keyboardHidden; command = .focus },
                language: keyboardLanguage,
                onToggleLanguage: { toggleLanguage() },
                capsLocked: capsLocked,
                shiftSpaceLanguageEnabled: store.settings.shiftSpaceLanguage,
                shiftAsCapsEnabled: store.settings.shiftAsCaps,
                stickyModifiers: stickyModifiers,
                overwrite: overwriteMode,
                gutterWidth: store.settings.gutter,
                showLineNumbers: store.settings.lineNumbersVisible,
                onCapsToggle: { toggleCaps() },
                onEmulatedCombo: { key, modifiers in handleEmulatedCombo(key, modifiers: modifiers) },
                onFunctionKey: { number in handleFunctionKey(number) },
                onEscape: { handleEscape() },
                onTextChanged: scheduleAnalysis,
                onCursorChanged: updateLocalIntelliSense,
                onQuickInfo: { offset in
                    cursor = offset
                    quickInfo = LocalCSharp.quickInfo(files: sourcePayloads(), text: text, cursor: offset)
                    showingQuickInfo = true
                },
                onScroll: { offsetY in
                    if abs(editorScrollY - offsetY) > 0.5 { editorScrollY = offsetY }
                }
            )
            if store.settings.lineNumbersVisible {
                lineNumbers(landscape: landscape)
            }
            errorStrip
            if store.settings.keyboardHidden {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Spacer()
                        languageButton
                        Button {
                            store.settings.hideKeyboard = false
                            command = .focus
                        } label: {
                            Image(systemName: "keyboard")
                                .font(.caption.weight(.bold))
                                .padding(8)
                                .background(store.settings.theme.panel.color.opacity(0.92), in: Circle())
                                .overlay(Circle().stroke(store.settings.theme.accent.color.opacity(0.5)))
                        }
                        .accessibilityLabel("Показать клавиатуру")
                    }
                }
                .padding(.trailing, 10)
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        intelliSenseDock(landscape: landscape)
        }
    }

    @ViewBuilder
    private func intelliSenseDock(landscape: Bool) -> some View {
        if store.settings.completionEnabled && !completionsDismissed && (!completions.isEmpty || signatureHelp != nil) {
            VStack(alignment: .leading, spacing: 6) {
                if let signatureHelp {
                    HStack(spacing: 6) {
                        Image(systemName: "function").font(.caption2).foregroundStyle(store.settings.theme.accent.color)
                        Text(signatureHelp)
                            .font(.caption.monospaced())
                            .foregroundStyle(store.settings.theme.base.color)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(store.settings.theme.panel.color.opacity(0.97), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.settings.theme.accent.color.opacity(0.45)))
                }
                if !completions.isEmpty {
                    completionPopup(landscape: landscape)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(store.settings.theme.panel.color.opacity(0.6))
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
                            if dirty && current == file {
                                Circle().fill(Color.orange).frame(width: 6, height: 6)
                                    .accessibilityLabel("Несохранённые изменения")
                            }
                            if openFiles.count > 1 {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .onTapGesture { close(file) }
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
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
            .padding(.vertical, 2)
        }
        .background(store.settings.theme.panel.color)
    }

    @ViewBuilder
    private func completionPopup(landscape: Bool) -> some View {
        if landscape {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(completions.prefix(store.settings.completionsLimit).enumerated()), id: \.element.id) { index, item in
                        Button { applyCompletion(item) } label: {
                            HStack(spacing: 5) {
                                Text(completionBadge(item.kind))
                                    .font(.caption2.weight(.black).monospaced())
                                    .foregroundStyle(.white)
                                    .frame(width: 18, height: 18)
                                    .background(completionColor(item.kind), in: RoundedRectangle(cornerRadius: 5))
                                Text(item.displayText).font(.caption.weight(.semibold).monospaced()).lineLimit(1)
                            }
                            .padding(.horizontal, 7)
                            .frame(height: 28)
                            .background(index == 0 ? Color.green.opacity(0.16) : Color.secondary.opacity(0.10), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Button { completionsDismissed = true } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Скрыть подсказки")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .frame(height: 36)
            .background(store.settings.theme.panel.color.opacity(0.97), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25)))
        } else {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "text.cursor").foregroundStyle(.green)
                Text("Подсказки").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                Spacer()
                Text("\(min(store.settings.completionsLimit, completions.count))/\(completions.count)").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                Button { completionsDismissed = true } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Скрыть подсказки")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(completions.prefix(store.settings.completionsLimit).enumerated()), id: \.element.id) { index, item in
                        Button { applyCompletion(item) } label: {
                            HStack(spacing: 8) {
                                Text(completionBadge(item.kind))
                                    .font(.caption2.weight(.black).monospaced())
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                    .background(completionColor(item.kind), in: RoundedRectangle(cornerRadius: 6))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.displayText).font(.subheadline.weight(.semibold).monospaced()).lineLimit(1)
                                    if let detail = item.detail, !detail.isEmpty {
                                        Text(detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                Spacer()
                                if index == 0 {
                                    Text("первая").font(.caption2).foregroundStyle(.green)
                                }
                            }
                            .padding(.horizontal, 9)
                            .frame(height: 32)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(index == 0 ? Color.green.opacity(0.16) : Color.clear)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 40)
                    }
                }
            }
            .frame(maxHeight: landscape ? min(56, CGFloat(store.settings.completionsHeight)) : CGFloat(store.settings.completionsHeight))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(store.settings.theme.panel.color.opacity(0.97), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.25)))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
        }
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
        case let k where k.contains("variable"): return "V"
        case let k where k.contains("local"): return "•"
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
        case "V": return .cyan
        default: return .gray
        }
    }

    private func lineNumbers(landscape: Bool) -> some View {
        let count = min(2000, max(1, cachedLineCount))
        let size = landscape ? min(store.settings.fontSize, 12) : store.settings.fontSize
        return Text((1...count).map(String.init).joined(separator: "\n"))
            .font(.system(size: size, design: .monospaced))
            .lineSpacing(size * (store.settings.editorLineHeight - 1.21))
            .foregroundStyle(.secondary.opacity(0.55))
            .multilineTextAlignment(.trailing)
            .frame(width: CGFloat(store.settings.gutter), alignment: .trailing)
            .offset(y: 6 - editorScrollY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var errorStrip: some View {
        GeometryReader { geometry in
            let totalLines = max(1, cachedLineCount)
            ZStack(alignment: .topTrailing) {
                ForEach(diagnostics.filter { $0.path == current?.relativePath }) { item in
                    Button { command = .goToLine(item.line) } label: {
                        Rectangle()
                            .fill(item.severity == "Error" ? Color.red : Color.yellow)
                            .frame(width: 3, height: 8)
                            .frame(width: 20, height: 14, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .offset(y: geometry.size.height * CGFloat(max(0, item.line - 1)) / CGFloat(totalLines))
                    .accessibilityLabel("Проблема на строке \(item.line)")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .allowsHitTesting(!diagnostics.isEmpty)
    }

    private var bottomBar: some View {
        HStack(spacing: 4) {
            Button {
                if running { stopRun() } else {
                    saveCurrent()
                    consoleTab = diagnostics.contains { $0.severity == "Error" } ? 1 : 0
                    showConsole = true
                    startRun()
                }
            } label: {
                Label(running ? "Стоп" : "Пуск", systemImage: running ? "stop.fill" : "play.fill")
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(running ? .red : .green)
            .accessibilityLabel(running ? "Остановить программу" : "Запустить программу")

            Button { consoleTab = 0; showConsole = true } label: {
                Image(systemName: "terminal")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("Консоль")

            Button { consoleTab = 1; showConsole = true } label: {
                Text("✕\(diagnostics.filter { $0.severity == "Error" }.count) ⚠\(diagnostics.filter { $0.severity != "Error" }.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(diagnostics.contains { $0.severity == "Error" } ? .red : .secondary)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("Проблемы")

            Button { showOutline = true } label: {
                Image(systemName: "list.bullet.indent")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel("Структура файла")

            Button {
                store.settings.hideKeyboard = !store.settings.keyboardHidden
                command = .focus
            } label: {
                Image(systemName: store.settings.keyboardHidden ? "keyboard.fill" : "keyboard")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel(store.settings.keyboardHidden ? "Показать клавиатуру" : "Скрыть клавиатуру")

            languageButton
            Spacer(minLength: 2)
            Text("Ln \(currentLine):\(currentColumn)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(2)
        }
        .padding(.horizontal, 6)
        .frame(height: 34 * store.settings.panelsScale)
        .background(store.settings.theme.panel.color)
    }

    private var currentLine: Int { cachedLine }
    private var currentColumn: Int { cachedColumn }

    private func refreshCursorCache() {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        var line = 1
        var lineStart = 0
        var index = 0
        while index < safe {
            if ns.character(at: index) == 10 {
                line += 1
                lineStart = index + 1
            }
            index += 1
        }
        cachedLine = line
        cachedColumn = safe - lineStart + 1
    }

    private func refreshOutlineCache() {
        cachedLineCount = max(1, text.components(separatedBy: "\n").count)
        cachedOutline = computeOutlineSymbols()
        refreshCursorCache()
    }

    private var outlineSymbols: [(name: String, line: Int, icon: String, kind: String)] { cachedOutline }

    private func computeOutlineSymbols() -> [(name: String, line: Int, icon: String, kind: String)] {
        var result: [(String, Int, String, String)] = []
        let declarationPattern = #"^\s*(?:public|private|protected|internal|static|sealed|abstract|partial|\s)*(namespace|class|struct|interface|enum|record)\s+([A-Za-z_][A-Za-z0-9_]*)"#
        let methodPattern = #"^\s*(?:public|private|protected|internal|static|virtual|override|abstract|sealed|async|partial|\s)*(?:void|int|double|float|bool|string|char|long|var|Task|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)"#
        let propertyPattern = #"^\s*(?:public|private|protected|internal|static|\s)*(?:int|double|float|bool|string|char|long|[A-Z][A-Za-z0-9_<>]*)\s+([A-Z][A-Za-z0-9_]*)\s*\{\s*(?:get|set)"#
        let declarationRegex = Self.outlineDeclarationRegex
        let methodRegex = Self.outlineMethodRegex
        let propertyRegex = Self.outlinePropertyRegex
        _ = declarationPattern; _ = methodPattern; _ = propertyPattern
        for (index, line) in text.components(separatedBy: "\n").enumerated() {
            if let regex = declarationRegex,
               let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
               let kindRange = Range(match.range(at: 1), in: line),
               let nameRange = Range(match.range(at: 2), in: line) {
                let kind = String(line[kindRange])
                let icon: String
                switch kind {
                case "namespace": icon = "n.square"
                case "class": icon = "c.square"
                case "interface": icon = "i.square"
                case "enum": icon = "e.square"
                case "struct": icon = "s.square"
                default: icon = "r.square"
                }
                result.append((String(line[nameRange]), index + 1, icon, kind))
                continue
            }
            if let regex = methodRegex,
               let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
               let nameRange = Range(match.range(at: 1), in: line) {
                let name = String(line[nameRange])
                if !["if", "while", "for", "foreach", "switch", "catch"].contains(name) {
                    result.append((name + "()", index + 1, "f.square", "method"))
                    continue
                }
            }
            if let regex = propertyRegex,
               let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
               let nameRange = Range(match.range(at: 1), in: line) {
                result.append((String(line[nameRange]), index + 1, "p.square", "property"))
            }
        }
        return result
    }

    @ViewBuilder
    private var breadcrumbBar: some View {
        if !breadcrumbChain.isEmpty {
        Button { showOutline = true } label: {
            HStack(spacing: 4) {
                Image(systemName: "doc.text.fill").foregroundStyle(store.settings.theme.accent.color).font(.caption2)
                ForEach(Array(breadcrumbChain.enumerated()), id: \.offset) { index, symbol in
                    if index > 0 {
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                    }
                    Text(symbol).lineLimit(1).foregroundStyle(.green)
                }
                Spacer()
                Image(systemName: "list.bullet.indent").foregroundStyle(.secondary)
            }
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10)
            .frame(height: 24)
        }
        .buttonStyle(.plain)
        .background(Color.secondary.opacity(0.08))
        }
    }

    private var breadcrumbChain: [String] {
        var chain: [String] = []
        let excluded = Set([project.name])
        for kind in ["namespace", "class", "method"] {
            if let symbol = outlineSymbols.last(where: { $0.kind == kind && $0.line <= currentLine }) {
                let name = symbol.name.replacingOccurrences(of: "()", with: "")
                if !excluded.contains(name) && !chain.contains(name) {
                    chain.append(name)
                }
            }
        }
        return chain
    }

    private func startRun() {
        runTask?.cancel()
        runTask = Task { await run() }
    }

    private func stopRun() {
        LocalCSharp.requestStop()
        runTask?.cancel()
        console = "Остановлено пользователем."
        status = "Остановлено"
    }

    private func runFromKeyboard() {
        if running { stopRun(); return }
        saveCurrent()
        consoleTab = diagnostics.contains { $0.severity == "Error" } ? 1 : 0
        if !splitConsole { showConsole = true }
        startRun()
    }

    private var compactTopBar: some View {
        HStack(spacing: 8) {
            Button { dismissWorkspace() } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Назад к проектам")
            Image(systemName: "doc.text.fill").foregroundStyle(store.settings.theme.accent.color)
            Text(current?.name ?? project.name)
                .font(.caption.weight(.bold)).lineLimit(1)
            if let firstError = diagnostics.first(where: { $0.severity == "Error" }) {
                Button { showTutor = true } label: {
                    Label("стр. \(firstError.line)", systemImage: "lightbulb.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.yellow)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ошибка, открыть учебный ИИ")
            }
            Spacer(minLength: 4)
            Text("Ln \(currentLine):\(currentColumn)")
                .font(.caption2.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
            Button { showMethodsStrip.toggle() } label: {
                Image(systemName: showMethodsStrip ? "list.bullet.indent" : "list.bullet")
            }
            .accessibilityLabel("Панель методов")
            Button { splitConsole.toggle() } label: {
                Image(systemName: splitConsole ? "rectangle.split.2x1.fill" : "rectangle.split.2x1")
            }
            .accessibilityLabel("Код и консоль рядом")
            Button { focusMode = true } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                .accessibilityLabel("Режим фокуса")
            Button { showFiles = true } label: { Image(systemName: "folder") }
                .accessibilityLabel("Файлы")
            Button {
                store.settings.hideKeyboard = !store.settings.keyboardHidden
                command = .focus
            } label: { Image(systemName: store.settings.keyboardHidden ? "keyboard.fill" : "keyboard") }
                .accessibilityLabel(store.settings.keyboardHidden ? "Показать клавиатуру" : "Скрыть клавиатуру")
            languageButton
            Button { command = .undo } label: { Image(systemName: "arrow.uturn.backward") }
                .accessibilityLabel("Отменить")
            Button { runFromKeyboard() } label: {
                Label(running ? "Стоп" : "Пуск", systemImage: running ? "stop.fill" : "play.fill")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(running ? .red : store.settings.theme.accent.color)
            .accessibilityLabel(running ? "Остановить программу" : "Запустить программу")
        }
        .padding(.horizontal, 10)
        .frame(height: 30 * store.settings.panelsScale)
        .background(store.settings.theme.panel.color)
        .foregroundStyle(store.settings.theme.base.color)
    }

    private var methodsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(outlineSymbols, id: \.line) { symbol in
                    Button { command = .goToLine(symbol.line) } label: {
                        Label(symbol.name, systemImage: symbol.icon)
                            .font(.caption2.weight(.semibold).monospaced())
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(store.settings.theme.accent.color.opacity(0.16), in: Capsule())
                            .foregroundStyle(store.settings.theme.base.color)
                    }
                    .buttonStyle(.plain)
                }
                if outlineSymbols.isEmpty {
                    Text("Нет классов и методов в файле")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .frame(height: 26 * store.settings.panelsScale)
        .background(store.settings.theme.panel.color.opacity(0.75))
    }

    private var floatingButtons: some View {
        HStack(spacing: 8) {
            Button { runFromKeyboard() } label: {
                Image(systemName: "play.fill")
                    .padding(10)
                    .background(store.settings.theme.accent.color, in: Circle())
                    .foregroundStyle(.black)
            }
            .accessibilityLabel("Запустить")
            Button { consoleTab = 0; showConsole = true } label: {
                Image(systemName: "terminal")
                    .padding(10)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Консоль")
            Button { focusMode = false } label: {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .padding(10)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Выйти из фокуса")
        }
        .padding(10)
        .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
    }

    private var splitConsolePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Label("Консоль", systemImage: "terminal")
                    .font(.caption.weight(.bold))
                Spacer()
                Text("✕\(diagnostics.filter { $0.severity == "Error" }.count) ⚠\(diagnostics.filter { $0.severity != "Error" }.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(diagnostics.contains { $0.severity == "Error" } ? .red : .secondary)
                Button { splitConsole = false } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Закрыть консоль")
                    .accessibilityLabel("Закрыть панель консоли")
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(store.settings.theme.panel.color)
            ScrollView {
                Text(console.isEmpty ? "Готово к запуску." : console)
                    .font(.caption.monospaced())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .textSelection(.enabled)
            }
            if !diagnostics.isEmpty {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(diagnostics.prefix(12)) { item in
                            Button { command = .goToLine(item.line) } label: {
                                Text("\(item.severity == "Error" ? "✕" : "⚠") \(item.line): \(item.message)")
                                    .font(.caption2)
                                    .foregroundStyle(item.severity == "Error" ? .red : .orange)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                }
                .frame(maxHeight: 110)
            }
        }
        .background(store.settings.theme.bg.color)
        .foregroundStyle(store.settings.theme.base.color)
    }

    private var outlineSheet: some View {
        NavigationStack {
            List(outlineSymbols.filter { outlineFilter.isEmpty || $0.name.localizedCaseInsensitiveContains(outlineFilter) }, id: \.line) { symbol in
                Button {
                    jumpStack.append(currentLine)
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
            .searchable(text: $outlineFilter, prompt: "Фильтр символов")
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
                            let wasCurrent = current == file
                            store.deleteFile(file, in: project)
                            openFiles.removeAll { $0 == file }
                            reloadFiles()
                            if wasCurrent {
                                current = nil
                                text = ""
                                dirty = false
                                if let next = files.first(where: { $0.isCode }) ?? files.first {
                                    open(next)
                                }
                            }
                            saveSession()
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
                    Button { showingNewFile = true } label: { Image(systemName: "plus") }.accessibilityLabel("Новый файл")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var consoleSheet: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("Панель", selection: $consoleTab) {
                    Text("Вывод").tag(0)
                    Text("Проблемы (\(diagnostics.count))").tag(1)
                }
                .pickerStyle(.segmented)
                if consoleTab == 1 {
                    if diagnostics.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundStyle(.green)
                            Text("Проблем нет").font(.headline)
                            Text("Локальный анализ и Roslyn не нашли ошибок.").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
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
                                    Text(TutorAI.explain(diagnostic: item)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .listStyle(.plain)
                    }
                } else {
                ScrollViewReader { proxy in
                ScrollView {
                    Text(console.isEmpty ? "Вывода нет." : console)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding()
                        .id("console-bottom")
                }
                .background(store.settings.theme.bg.color, in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(store.settings.theme.string.color)
                .onChange(of: console) { _, _ in
                    withAnimation { proxy.scrollTo("console-bottom", anchor: .bottom) }
                }
                }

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
        .presentationDetents([.medium, .large])
    }

    // Поиск по проекту и символы считаются в фоне, главный поток не ждёт.
    private func refreshProjectSearch() {
        searchTask?.cancel()
        let query = searchText
        let payloads = sourcePayloads()
        searchTask = Task {
            let found = await Task.detached(priority: .userInitiated) {
                (LocalCSharp.search(files: payloads, query: query),
                 Array(Set(LocalCSharp.symbols(files: payloads))).sorted())
            }.value
            guard !Task.isCancelled, query == searchText else { return }
            searchResults = found.0
            projectSymbols = found.1
        }
    }

    private var searchSheet: some View {
        NavigationStack {
            Form {
                Section("Поиск и замена") {
                    TextField("Найти", text: $searchText).autocorrectionDisabled()
                        .onAppear { refreshProjectSearch() }
                        .onChange(of: searchText) { _ in refreshProjectSearch() }
                    TextField("Заменить", text: $replaceText).autocorrectionDisabled()
                    Button("Найти следующее") {
                        guard !searchText.isEmpty else { return }
                        command = .find(searchText)
                        showSearch = false
                    }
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
                    ForEach(projectSymbols, id: \.self) { symbol in
                        Button(symbol) {
                            searchText = symbol
                        }
                    }
                }
                Section("Поиск по проекту") {
                    ForEach(Array(searchResults.enumerated()), id: \.offset) { _, result in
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
                    Button("while") { command = .insert("while () {\n    \n}"); showSearch = false }
                    Button("switch") { command = .insert("switch () {\n    case 1:\n        break;\n    default:\n        break;\n}"); showSearch = false }
                    Button("метод") { command = .insert("static void Method()\n{\n    \n}"); showSearch = false }
                    Button("свойство") { command = .insert("public int Health { get; set; }"); showSearch = false }
                    Button("List") { command = .insert("List<int> numbers = new();"); showSearch = false }
                    Button("Dictionary") { command = .insert("Dictionary<string, int> prices = new();"); showSearch = false }
                    Button("enum") { command = .insert("enum EnemyState { Patrol, Chase, Search, Attack }"); showSearch = false }
                    Button("interface") { command = .insert("interface IInteractable\n{\n    void Interact();\n}"); showSearch = false }
                    Button("TryParse ввод") { command = .insert("if (int.TryParse(Console.ReadLine(), out var number)) {\n    \n}"); showSearch = false }
                    Button("Main") { command = .insert("static void Main()\n{\n    \n}"); showSearch = false }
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

    private func open(_ file: ProjectFile, restoreCursor: Int = 0, restoreLine: Int? = nil, restoreColumn: Int? = nil) {
        if let current { fileCursors[current.relativePath] = cursor }
        saveCurrent(force: true)
        current = file
        if !openFiles.contains(file) { openFiles.append(file) }
        text = store.read(file, in: project)
        if let restoreLine, let restoreColumn {
            let lines = text.components(separatedBy: "\n")
            let lineIndex = max(0, min(restoreLine - 1, max(0, lines.count - 1)))
            let before = lines.prefix(lineIndex).reduce(0) { $0 + ($1 as NSString).length + 1 }
            let column = max(0, min(restoreColumn - 1, lines.indices.contains(lineIndex) ? (lines[lineIndex] as NSString).length : 0))
            cursor = before + column
        } else {
            cursor = max(0, min(restoreCursor != 0 ? restoreCursor : (fileCursors[file.relativePath] ?? 0), (text as NSString).length))
        }
        dirty = false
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
            "line": currentLine,
            "column": currentColumn,
            "stdin": stdin
        ]
        UserDefaults.standard.set(data, forKey: sessionKey)
    }

    private func restoreSession() {
        if let data = UserDefaults.standard.dictionary(forKey: sessionKey),
           let openPaths = data["open"] as? [String], !openPaths.isEmpty {
            openFiles = openPaths.compactMap { path in files.first { $0.relativePath == path } }
            if files.contains(where: { $0.isCode }) {
                openFiles.removeAll { !$0.isCode }
            }
            stdin = data["stdin"] as? String ?? ""
            let currentPath = data["current"] as? String ?? ""
            let savedCursor = data["cursor"] as? Int ?? 0
            let savedLine = data["line"] as? Int
            let savedColumn = data["column"] as? Int
            let savedCurrent = openFiles.first(where: { $0.relativePath == currentPath })
            let mainFile = files.first(where: { $0.name == "Program.cs" }) ?? files.first(where: { $0.isCode })
            if let file = (savedCurrent?.isCode == true ? savedCurrent : mainFile) ?? openFiles.first {
                open(file, restoreCursor: savedCurrent?.isCode == true ? savedCursor : 0,
                     restoreLine: savedCurrent?.isCode == true ? savedLine : nil,
                     restoreColumn: savedCurrent?.isCode == true ? savedColumn : nil)
                return
            }
        }
        if let first = files.first(where: { $0.name == "Program.cs" }) ?? files.first(where: { $0.isCode }) ?? files.first {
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

    private func saveCurrent(force: Bool = false) {
        guard let current else { return }
        guard force || store.settings.autoSave else { return }
        store.write(text, to: current, in: project)
        dirty = false
    }

    private func sourcePayloads(saveCurrentFirst: Bool = true) -> [SourcePayload] {
        if saveCurrentFirst { saveCurrent() }
        return files.filter(\.isCode).map { file in
            SourcePayload(path: file.relativePath, text: file == current ? text : store.read(file, in: project))
        }
    }

    private func scheduleAnalysis() {
        refreshOutlineCache()
        dirty = true
        completionsDismissed = false
        analysisTask?.cancel()
        analysisGeneration += 1
        completionGeneration += 1
        let generation = analysisGeneration
        let completionGen = completionGeneration
        // Local analysis runs off the main thread; a keystroke never waits
        // for completions, diagnostics, disk or network. Stale generations
        // are dropped so fast typing cannot be overwritten by old results.
        if let current, current.isCode {
            let payloads = sourcePayloads(saveCurrentFirst: false)
            let snapshotText = text
            let snapshotCursor = cursor
            let snapshotPath = current.relativePath
            Task.detached(priority: .userInitiated) {
                let localCompletions = LocalCSharp.completions(files: payloads, currentPath: snapshotPath, text: snapshotText, cursor: snapshotCursor)
                let localSignature = LocalCSharp.signatureHelp(files: payloads, text: snapshotText, cursor: snapshotCursor)
                await MainActor.run {
                    guard completionGen == completionGeneration, text == snapshotText, cursor == snapshotCursor else { return }
                    completions = localCompletions
                    signatureHelp = localSignature
                }
            }
        }
        analysisTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, let current, current.isCode else { return }
            saveCurrent()
            let payloads = sourcePayloads(saveCurrentFirst: false)
            let localDiagnostics = await Task.detached(priority: .utility) {
                LocalCSharp.diagnostics(files: payloads)
            }.value
            guard !Task.isCancelled, generation == analysisGeneration else { return }
            diagnostics = localDiagnostics
            TutorHistory.record(diagnostics: diagnostics)
            let digest = SHA256.hash(data: Data((payloads.map { $0.path + "\0" + $0.text }.joined(separator: "\0") + "|\(cursor)").utf8))
            let cacheKey = digest.map { String(format: "%02x", $0) }.joined()
            if let cached = analyzeCache[cacheKey] {
                let localCompletions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
                diagnostics = cached.diagnostics
                completions = mergeCompletions(local: localCompletions, server: cached.completions)
                status = "Готово"
                return
            }
            if store.settings.offlineMode == true || !NetworkMonitor.shared.isSatisfied || Date() < serverBackoffUntil {
                status = "Готово"
                return
            }
            let snapshotPath = current.relativePath
            let snapshotText = text
            let snapshotCursor = cursor
            let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
            do {
                let result = try await client.analyze(files: payloads, path: current.relativePath, position: cursor)
                guard !Task.isCancelled, self.current?.relativePath == snapshotPath, self.text == snapshotText, self.cursor == snapshotCursor else { return }
                let localCompletions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
                diagnostics = result.diagnostics
                completions = mergeCompletions(local: localCompletions, server: result.completions)
                if analyzeCache.count > 60 { analyzeCache.removeAll() }
                analyzeCache[cacheKey] = (result.diagnostics, result.completions)
                serverFailures = 0
                serverBackoffUntil = .distantPast
                status = "Готово"
            } catch {
                serverFailures += 1
                serverBackoffUntil = Date().addingTimeInterval(min(60, Double(1 << min(serverFailures, 6))))
                diagnostics = LocalCSharp.diagnostics(files: payloads)
                completions = LocalCSharp.completions(files: payloads, currentPath: current.relativePath, text: text, cursor: cursor)
                status = "Готово"
            }
        }
    }

    private func updateLocalIntelliSense() {
        guard let current, current.isCode, store.settings.completionEnabled else { return }
        completionGeneration += 1
        let generation = completionGeneration
        let payloads = sourcePayloads(saveCurrentFirst: false)
        let snapshotText = text
        let snapshotCursor = cursor
        let snapshotPath = current.relativePath
        Task.detached(priority: .userInitiated) {
            let localCompletions = LocalCSharp.completions(files: payloads, currentPath: snapshotPath, text: snapshotText, cursor: snapshotCursor)
            let localSignature = LocalCSharp.signatureHelp(files: payloads, text: snapshotText, cursor: snapshotCursor)
            await MainActor.run {
                guard generation == completionGeneration, text == snapshotText, cursor == snapshotCursor else { return }
                completions = localCompletions
                signatureHelp = localSignature
            }
        }
    }

    private func mergeCompletions(local: [CompletionItem], server: [CompletionItem]) -> [CompletionItem] {
        let typed = currentWord().lowercased()
        let frequency: [String: Int] = [
            "console": 0, "console.writeline": 0, "writeline": 0, "console.readline": 4, "readline": 4,
            "math": 8, "list": 10, "dictionary": 12, "string": 14, "int": 16, "bool": 18, "double": 20,
            "convert": 22, "random": 24, "datetime": 28, "task": 32, "exception": 60
        ]
        func rank(_ item: CompletionItem, localIndex: Int?) -> Int {
            let name = item.displayText.lowercased()
            var value = localIndex.map { $0 * 2 } ?? 70
            if let frequent = frequency[name] { value += frequent - 40 }
            if !typed.isEmpty {
                if name == typed { value -= 60 }
                else if name.hasPrefix(typed) { value -= 35 }
                else if name.contains(typed) { value -= 8 }
                else { value += 120 }
            }
            if name.hasSuffix("exception") && !typed.contains("exception") { value += 110 }
            if item.displayText.count > 24 { value += 25 }
            if (item.kind ?? "").lowercased().contains("keyword") { value += 6 }
            return value
        }
        var seen = Set<String>()
        var scored: [(Int, CompletionItem)] = []
        for (index, item) in local.enumerated() where seen.insert(item.displayText.lowercased()).inserted {
            scored.append((rank(item, localIndex: index), item))
        }
        for item in server where seen.insert(item.displayText.lowercased()).inserted {
            scored.append((rank(item, localIndex: nil), item))
        }
        return scored.sorted { $0.0 < $1.0 }.prefix(24).map { $0.1 }
    }

    private func currentWord() -> String {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        let before = ns.substring(to: safe)
        let parts = before.components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_")).inverted)
        return parts.last ?? ""
    }

    private func applyCompletion(_ item: CompletionItem) {
        let word = currentWord()
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        let start = max(0, safe - (word as NSString).length)
        let range = NSRange(location: start, length: safe - start)
        let updated = ns.replacingCharacters(in: range, with: item.insertText)
        let insertLength = (item.insertText as NSString).length
        let offset = item.cursorOffset ?? 0
        command = .replaceRange(updated, max(start, start + insertLength + offset))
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

    private func showRunResult(_ result: RunResult) {
        diagnostics = result.diagnostics
        var output = result.stdout
        if !result.stderr.isEmpty {
            output += (output.isEmpty ? "" : "\n") + result.stderr
        }
        output += "\n\nГотово за \(result.milliseconds) мс, код \(result.exitCode)"
        console = output
        status = "Готово"
        UINotificationFeedbackGenerator().notificationOccurred(result.exitCode == 0 ? .success : .error)
    }

    private func run() async {
        let payloads = sourcePayloads()
        running = true
        defer { running = false }
        let localDiagnostics = LocalCSharp.diagnostics(files: payloads)
        diagnostics = localDiagnostics
        if localDiagnostics.contains(where: { $0.severity == "Error" }) {
            console = "Не запущено: в коде есть ошибки."
            consoleTab = 1
            return
        }
        let unsupported = LocalCSharp.unsupportedLocalReason(files: payloads)
        if unsupported == nil {
            console = ""
            let localResult = await Task.detached(priority: .userInitiated) {
                LocalCSharp.run(files: payloads, stdin: stdin) { chunk in
                    Task { @MainActor in
                        if console.count < 64_000 { console += chunk }
                    }
                }
            }.value
            if Task.isCancelled || localResult.stderr == "Остановлено пользователем" {
                console = "Остановлено пользователем."
                status = "Остановлено"
                return
            }
            showRunResult(localResult)
            return
        }
        if store.settings.offlineMode == true || !NetworkMonitor.shared.isSatisfied {
            console = "Этот фрагмент на телефоне исполнить нельзя, сети нет."
            return
        }
        console = ""
        let client = BackendClient(baseURL: store.settings.backendURL, token: store.settings.backendToken)
        do {
            let result = try await client.runStream(files: payloads, stdin: stdin) { chunk in
                Task { @MainActor in
                    if console.count < 64_000 { console += chunk }
                }
            }
            showRunResult(result)
        } catch {
            if Task.isCancelled {
                console = "Остановлено пользователем."
                status = "Остановлено"
            } else {
                console = "Этот фрагмент на телефоне исполнить нельзя, сети нет."
            }
        }
    }

    private func navigate(definition: Bool) async {
        guard let current else { return }
        if store.settings.offlineMode == true {
            locations = definition
                ? LocalCSharp.definition(files: sourcePayloads(), text: text, cursor: cursor)
                : LocalCSharp.references(files: sourcePayloads(), text: text, cursor: cursor)
            status = locations.isEmpty ? (definition ? "Локально не найдено" : "Совпадений в тексте нет") : (definition ? "Локально найдено мест: \(locations.count)" : "Совпадений в тексте: \(locations.count)")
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
            status = locations.isEmpty ? (definition ? "Локально не найдено" : "Совпадений в тексте нет") : (definition ? "Локально найдено мест: \(locations.count)" : "Совпадений в тексте: \(locations.count)")
        }
    }

    private func formatCode(_ source: String) -> String {
        // Brace counting ignores strings, char literals and comments,
        // so Console.WriteLine("}") does not break indentation.
        var level = 0
        var inBlockComment = false
        return source.components(separatedBy: "\n").map { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { return "" }
            var opens = 0
            var closes = 0
            var inString = false
            var inChar = false
            var inLineComment = false
            var previous: Character = " "
            let chars = Array(line)
            for index in chars.indices {
                let char = chars[index]
                let next: Character = index + 1 < chars.count ? chars[index + 1] : " "
                if inLineComment { break }
                if inBlockComment {
                    if char == "*" && next == "/" { inBlockComment = false }
                    previous = char
                    continue
                }
                if inString {
                    if char == "\"" && previous != "\\" { inString = false }
                    previous = char
                    continue
                }
                if inChar {
                    if char == "'" && previous != "\\" { inChar = false }
                    previous = char
                    continue
                }
                if char == "/" && next == "/" { inLineComment = true; break }
                if char == "/" && next == "*" { inBlockComment = true; previous = char; continue }
                if char == "\"" { inString = true }
                else if char == "'" { inChar = true }
                else if char == "{" { opens += 1 }
                else if char == "}" { closes += 1 }
                previous = char
            }
            let indent = max(0, level - (line.hasPrefix("}") ? 1 : 0))
            let formatted = String(repeating: "    ", count: indent) + line
            level = max(0, level + opens - closes)
            return formatted
        }.joined(separator: "\n")
    }
}


struct KeyboardPreview: UIViewRepresentable {
    let theme: IDETheme
    let scale: Double
    let radius: Double
    let intensity: Double
    let animations: Bool
    let onInsert: (String) -> Void
    let onDelete: () -> Void

    final class Coordinator {
        var signature = ""
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = theme.panel.color.uiColor
        update(container, context: context)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        update(container, context: context)
    }

    private func update(_ container: UIView, context: Context) {
        let signature = "\(theme.name)|\(scale)|\(radius)|\(intensity)|\(animations)"
        guard signature != context.coordinator.signature else { return }
        context.coordinator.signature = signature
        container.subviews.forEach { $0.removeFromSuperview() }
        let keyboard = SharpKeyboardView(
            theme: theme, scale: scale, radius: radius, intensity: intensity,
            animations: animations, landscape: false,
            onInsert: onInsert, onDelete: onDelete, onDeleteWord: onDelete,
            onMove: { _, _ in }, onHide: {}, onRun: {}
        )
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(keyboard)
        NSLayoutConstraint.activate([
            keyboard.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            keyboard.topAnchor.constraint(equalTo: container.topAnchor),
            keyboard.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }
}

private extension Color {
    var uiColor: UIColor { UIColor(self) }
}
