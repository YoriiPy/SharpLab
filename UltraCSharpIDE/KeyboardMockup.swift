import SwiftUI

// MARK: - Physical keyboard mockup
//
// A real, tappable model of a physical keyboard. It owns only layout and
// rendering; WorkspaceView interprets every key (sticky modifiers,
// remaps, editor actions), so behaviour lives in exactly one place.

struct MockupKey: Identifiable, Hashable {
    enum Kind { case letter, modifier, action, navigation, function, space }
    let id: String
    let label: String
    var ruLabel: String? = nil
    var units: Double = 1
    var kind: Kind = .letter
}

enum MockupActionCatalog {
    static let actions: [(id: String, title: String)] = [
        ("default", "Как обычно"),
        ("language", "Сменить язык RU/EN"),
        ("caps", "Caps"),
        ("run", "Пуск / Стоп"),
        ("save", "Сохранить"),
        ("find", "Поиск"),
        ("toggleKeyboard", "Скрыть / показать клавиатуру"),
        ("customization", "Кастомизация"),
        ("escape", "Esc"),
        ("tab", "Tab"),
        ("shiftTab", "Shift+Tab"),
        ("delete", "Delete вперёд"),
        ("backspace", "Backspace"),
        ("enter", "Enter"),
        ("space", "Пробел"),
        ("comment", "Комментарий строки"),
        ("duplicate", "Дублировать строку"),
        ("deleteLine", "Удалить строку"),
        ("selectLine", "Выделить строку"),
        ("undo", "Отменить"),
        ("redo", "Повторить"),
        ("insertSemicolon", "Вставить ;"),
        ("insertBraces", "Вставить { }"),
        ("insertParens", "Вставить ( )"),
        ("insertBrackets", "Вставить [ ]"),
        ("insertArrow", "Вставить =>"),
        ("insertEquals", "Вставить =="),
        ("insertAnd", "Вставить &&"),
        ("insertOr", "Вставить ||"),
        ("modifierShift", "Модификатор Shift"),
        ("modifierCtrl", "Модификатор Ctrl"),
        ("modifierAlt", "Модификатор Alt"),
        ("modifierCmd", "Модификатор Win/Cmd"),
        ("none", "Ничего")
    ]
    static func title(_ id: String) -> String {
        actions.first { $0.id == id }?.title ?? id
    }
}

struct KeyboardMockupView: View {
    let theme: IDETheme
    let preset: String
    let scale: Double
    let height: Double
    let opacity: Double
    let showFunctionRow: Bool
    let showNavigation: Bool
    let showArrows: Bool
    let showNumpad: Bool
    let language: String
    let capsLocked: Bool
    let stickyModifiers: Set<String>
    let overwrite: Bool
    let remaps: [String: String]
    let onKey: (String) -> Void
    let onCollapse: () -> Void

    private var shiftArmed: Bool { stickyModifiers.contains("shift") }

    var body: some View {
        VStack(spacing: 3) {
            header
            GeometryReader { geometry in
                let rows = layoutRows
                let maxUnits = rows.map { $0.reduce(0) { $0 + $1.units } }.max() ?? 15
                let contentWidth = max(geometry.size.width, CGFloat(maxUnits) * 30 * CGFloat(scale))
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(spacing: 3) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            HStack(spacing: 3) {
                                ForEach(row) { key in
                                    keyButton(key, rowUnits: maxUnits, contentWidth: contentWidth)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .frame(width: contentWidth, height: geometry.size.height, alignment: .topLeading)
                }
            }
            .frame(height: CGFloat(height))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(theme.panel.color.opacity(opacity))
        .overlay(Rectangle().fill(theme.accent.color.opacity(0.35)).frame(height: 1), alignment: .top)
    }

    private var header: some View {
        HStack(spacing: 7) {
            Image(systemName: "keyboard").font(.caption2.weight(.bold))
            Text("Клавиатура \(presetTitle)").font(.caption2.weight(.bold))
            Text(language.uppercased())
                .font(.caption2.weight(.black).monospaced())
                .padding(.horizontal, 5).padding(.vertical, 1)
                .background(theme.accent.color.opacity(0.22), in: Capsule())
            if capsLocked {
                Text("CAPS").font(.caption2.weight(.black))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Color.orange.opacity(0.3), in: Capsule())
            }
            if overwrite {
                Text("INS").font(.caption2.weight(.black))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Color.purple.opacity(0.3), in: Capsule())
            }
            ForEach(["shift", "ctrl", "alt", "cmd"].filter { stickyModifiers.contains($0) }, id: \.self) { mod in
                Text(mod.uppercased()).font(.caption2.weight(.black))
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Color.green.opacity(0.3), in: Capsule())
            }
            Spacer(minLength: 2)
            Button(action: onCollapse) {
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).padding(4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Свернуть макет клавиатуры")
        }
        .frame(height: 22)
        .foregroundStyle(theme.base.color)
    }

    private var presetTitle: String {
        switch preset {
        case "60": return "60%"
        case "tkl": return "TKL"
        case "full": return "полная"
        default: return "75%"
        }
    }

    private func displayLabel(_ key: MockupKey) -> String {
        var label = language == "ru" ? (key.ruLabel ?? key.label) : key.label
        if key.kind == .letter, capsLocked != shiftArmed {
            label = label.uppercased()
        }
        return label
    }

    private func isActive(_ key: MockupKey) -> Bool {
        switch key.id {
        case "shiftLeft", "shiftRight": return shiftArmed || capsLocked
        case "ctrlLeft", "ctrlRight": return stickyModifiers.contains("ctrl")
        case "altLeft", "altRight": return stickyModifiers.contains("alt")
        case "winLeft", "winRight", "menu": return stickyModifiers.contains("cmd")
        case "caps": return capsLocked
        case "insert": return overwrite
        default: return false
        }
    }

    private func keyButton(_ key: MockupKey, rowUnits: Double, contentWidth: CGFloat) -> some View {
        let spacing = CGFloat(max(0, layoutRows.map(\.count).max() ?? 1) - 1) * 3
        let unit = max(18, (contentWidth - spacing) / CGFloat(rowUnits))
        let width = unit * CGFloat(key.units) + CGFloat(max(0, key.units - 1)) * 3
        let remap = remaps[key.id]
        return Button { onKey(key.id) } label: {
            VStack(spacing: 0) {
                Text(displayLabel(key))
                    .font(.system(size: max(8, 11 * scale), weight: key.kind == .letter ? .medium : .semibold, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                if let remap, remap != "default" {
                    Text(MockupActionCatalog.title(remap))
                        .font(.system(size: 6.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(theme.accent.color)
                }
            }
            .frame(width: width)
            .frame(maxHeight: .infinity)
            .background(isActive(key) ? theme.accent.color.opacity(0.85) : keyBackground(key),
                        in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.black.opacity(0.25), lineWidth: 0.5))
            .foregroundStyle(isActive(key) ? Color.black : theme.base.color)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Клавиша \(displayLabel(key))")
    }

    private func keyBackground(_ key: MockupKey) -> Color {
        switch key.kind {
        case .letter, .space: return theme.panel.color.opacity(0.55)
        case .modifier: return theme.accent.color.opacity(0.18)
        case .function: return theme.keyword.color.opacity(0.20)
        case .navigation: return theme.type.color.opacity(0.20)
        case .action: return theme.method.color.opacity(0.20)
        }
    }

    // MARK: Layouts

    private func k(_ id: String, _ label: String, ru: String? = nil, units: Double = 1,
                   kind: MockupKey.Kind = .letter) -> MockupKey {
        MockupKey(id: id, label: label, ruLabel: ru, units: units, kind: kind)
    }

    private var functionRow: [MockupKey] {
        var row = [k("esc", "Esc", kind: .action)]
        row += (1...12).map { k("f\($0)", "F\($0)", kind: .function) }
        if preset == "75" && showNavigation { row.append(k("delete", "Del", kind: .navigation)) }
        if (preset == "tkl" || preset == "full") && showNavigation {
            row += [k("printScreen", "Prt", kind: .navigation), k("scrollLock", "Scr", kind: .navigation), k("pause", "Pau", kind: .navigation)]
        }
        if preset == "full" && showNumpad {
            row += [k("numLock", "Num", kind: .navigation), k("numpadDivide", "/", kind: .navigation),
                    k("numpadMultiply", "*", kind: .navigation), k("numpadMinus", "-", kind: .navigation)]
        }
        return row
    }

    private var numberRow: [MockupKey] {
        var row = [k("grave", "`", ru: "Ё")]
        row += (1...9).map { k("digit\($0)", "\($0)") }
        row += [k("digit0", "0"), k("minus", "-"), k("equals", "="),
                k("backspace", "⌫", units: 2, kind: .action)]
        if (preset == "tkl" || preset == "full") && showNavigation {
            row += [k("insert", "Ins", kind: .navigation), k("home", "Home", kind: .navigation), k("pageUp", "PgUp", kind: .navigation)]
        }
        if preset == "full" && showNumpad {
            row += [k("numpad7", "7"), k("numpad8", "8"), k("numpad9", "9"), k("numpadPlus", "+", kind: .action)]
        }
        return row
    }

    private var topLetterRow: [MockupKey] {
        let en = Array("qwertyuiop")
        let ru = Array("йцукенгшщз")
        var row = [k("tab", "Tab", units: 1.5, kind: .action)]
        row += zip(en, ru).map { k(String($0.0), String($0.0), ru: String($0.1)) }
        row += [k("bracketLeft", "[", ru: "х"), k("bracketRight", "]", ru: "ъ"), k("backslash", "\\", units: 1.5)]
        if (preset == "tkl" || preset == "full") && showNavigation {
            row += [k("delete", "Del", kind: .navigation), k("end", "End", kind: .navigation), k("pageDown", "PgDn", kind: .navigation)]
        }
        if preset == "75" && showNavigation { row.append(k("pageUp", "PgUp", kind: .navigation)) }
        if preset == "full" && showNumpad {
            row += [k("numpad4", "4"), k("numpad5", "5"), k("numpad6", "6")]
        }
        return row
    }

    private var homeLetterRow: [MockupKey] {
        let en = Array("asdfghjkl")
        let ru = Array("фывапролд")
        var row = [k("caps", "Caps", units: 1.75, kind: .modifier)]
        row += zip(en, ru).map { k(String($0.0), String($0.0), ru: String($0.1)) }
        row += [k("semicolon", ";", ru: "ж"), k("quote", "'", ru: "э"),
                k("enter", "Enter", units: 2.25, kind: .action)]
        if preset == "75" && showNavigation { row.append(k("pageDown", "PgDn", kind: .navigation)) }
        if preset == "full" && showNumpad {
            row += [k("numpad1", "1"), k("numpad2", "2"), k("numpad3", "3"), k("numpadEnter", "⏎", kind: .action)]
        }
        return row
    }

    private var bottomLetterRow: [MockupKey] {
        let en = Array("zxcvbnm")
        let ru = Array("ячсмить")
        var row = [k("shiftLeft", "Shift", units: 2.25, kind: .modifier)]
        row += zip(en, ru).map { k(String($0.0), String($0.0), ru: String($0.1)) }
        row += [k("comma", ",", ru: "б"), k("period", ".", ru: "ю"), k("slash", "/", ru: "."),
                k("shiftRight", "Shift", units: preset == "60" || preset == "75" ? 1.75 : 2.75, kind: .modifier)]
        if showArrows && preset != "60" {
            row.append(k("arrowUp", "↑", kind: .navigation))
        }
        if preset == "75" && showNavigation { row.append(k("end", "End", kind: .navigation)) }
        if preset == "full" && showNumpad {
            row += [k("numpad0", "0", units: 2), k("numpadDecimal", ".")]
        }
        return row
    }

    private var bottomRow: [MockupKey] {
        var row: [MockupKey] = [
            k("ctrlLeft", "Ctrl", units: 1.25, kind: .modifier),
            k("winLeft", "Win", units: 1.25, kind: .modifier),
            k("altLeft", "Alt", units: 1.25, kind: .modifier),
            k("space", "Space", units: preset == "60" ? 5.5 : 6.25, kind: .space),
            k("altRight", "Alt", units: 1.25, kind: .modifier),
            k("winRight", "Win", units: 1.25, kind: .modifier),
            k("menu", "Menu", units: 1.25, kind: .modifier),
            k("ctrlRight", "Ctrl", units: 1.25, kind: .modifier)
        ]
        if showArrows {
            row += [k("arrowLeft", "←", kind: .navigation),
                    k("arrowDown", "↓", kind: .navigation),
                    k("arrowRight", "→", kind: .navigation)]
            if preset == "60" { row.insert(k("arrowUp", "↑", kind: .navigation), at: row.count - 2) }
        }
        return row
    }

    private var layoutRows: [[MockupKey]] {
        var rows: [[MockupKey]] = []
        if preset != "60" && showFunctionRow { rows.append(functionRow) }
        rows += [numberRow, topLetterRow, homeLetterRow, bottomLetterRow, bottomRow]
        return rows
    }

    static var remappableKeys: [MockupKey] {
        let view = KeyboardMockupView(theme: IDETheme.all[0], preset: "full", scale: 1, height: 196,
                                      opacity: 1, showFunctionRow: true, showNavigation: true,
                                      showArrows: true, showNumpad: true, language: "en",
                                      capsLocked: false, stickyModifiers: [], overwrite: false,
                                      remaps: [:], onKey: { _ in }, onCollapse: {})
        var seen = Set<String>()
        return view.layoutRows.flatMap { $0 }.filter { seen.insert($0.id).inserted }
    }
}
