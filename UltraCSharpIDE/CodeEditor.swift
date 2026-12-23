import SwiftUI
import UIKit

enum EditorCommand: Equatable {
    case insert(String)
    case moveLeft, moveRight, moveUp, moveDown
    case undo, redo, hideKeyboard, focus
    case goToLine(Int)
    case replaceAll(String)
    case replaceRange(String, Int)
    case insertPair(String)
    case find(String)
    case duplicateLine, deleteLine, toggleComment
    case moveLineUp, moveLineDown, indentLine, outdentLine, selectLine
    case lineStart, lineEnd, docStart, docEnd, pageUp, pageDown, wordLeft, wordRight, deleteForward
    case selectLeft, selectRight, selectUp, selectDown, deleteBackward
}

final class CodeTextView: UITextView {
    var onRunShortcut: () -> Void = {}
    var onSaveShortcut: () -> Void = {}
    var onFindShortcut: () -> Void = {}
    var onCommentShortcut: () -> Void = {}
    var onDuplicateShortcut: () -> Void = {}
    var onDeleteLineShortcut: () -> Void = {}
    var onToggleKeyboardShortcut: () -> Void = {}
    var onFontShortcut: (Double) -> Void = { _ in }
    var onEditorCommand: (EditorCommand) -> Void = { _ in }
    var onEscapeShortcut: () -> Void = {}
    var onLanguageShortcut: () -> Void = {}
    var onCapsToggle: () -> Void = {}
    var onEmulatedCombo: (String, Set<String>) -> Void = { _, _ in }
    var onFunctionKey: (Int) -> Void = { _ in }
    var stickyModifiers: Set<String> = []
    var shiftSpaceLanguageEnabled = true
    var shiftAsCapsEnabled = true
    private var shiftDownCount = 0
    private var shiftUsedWithOtherKey = false
    private var lastShiftSpaceAt = Date.distantPast

    override var keyCommands: [UIKeyCommand]? {
        var commands: [UIKeyCommand] = [
            UIKeyCommand(title: "Пуск / Стоп", action: #selector(runShortcut), input: "r", modifierFlags: .command),
            UIKeyCommand(title: "Пуск / Стоп", action: #selector(runShortcut), input: "\r", modifierFlags: .command),
            UIKeyCommand(title: "Сохранить", action: #selector(saveShortcut), input: "s", modifierFlags: .command),
            UIKeyCommand(title: "Найти", action: #selector(findShortcut), input: "f", modifierFlags: .command),
            UIKeyCommand(title: "Комментарий", action: #selector(commentShortcut), input: "/", modifierFlags: .command),
            UIKeyCommand(title: "Дублировать строку", action: #selector(duplicateShortcut), input: "d", modifierFlags: .command),
            UIKeyCommand(title: "Удалить строку", action: #selector(deleteLineShortcut), input: "k", modifierFlags: [.command, .shift]),
            UIKeyCommand(title: "Показать / скрыть клавиатуру", action: #selector(toggleKeyboardShortcut), input: "k", modifierFlags: .command),
            UIKeyCommand(title: "Выделить строку", action: #selector(selectLineShortcut), input: "l", modifierFlags: .command),
            UIKeyCommand(title: "Отступ", action: #selector(tabShortcut), input: "\t", modifierFlags: []),
            UIKeyCommand(title: "Убрать отступ", action: #selector(shiftTabShortcut), input: "\t", modifierFlags: .shift),
            UIKeyCommand(title: "Начало строки", action: #selector(lineStartShortcut), input: UIKeyCommand.inputHome, modifierFlags: []),
            UIKeyCommand(title: "Конец строки", action: #selector(lineEndShortcut), input: UIKeyCommand.inputEnd, modifierFlags: []),
            UIKeyCommand(title: "Начало строки", action: #selector(lineStartShortcut), input: UIKeyCommand.inputLeftArrow, modifierFlags: .command),
            UIKeyCommand(title: "Конец строки", action: #selector(lineEndShortcut), input: UIKeyCommand.inputRightArrow, modifierFlags: .command),
            UIKeyCommand(title: "Начало файла", action: #selector(docStartShortcut), input: UIKeyCommand.inputUpArrow, modifierFlags: .command),
            UIKeyCommand(title: "Конец файла", action: #selector(docEndShortcut), input: UIKeyCommand.inputDownArrow, modifierFlags: .command),
            UIKeyCommand(title: "Страница вверх", action: #selector(pageUpShortcut), input: UIKeyCommand.inputPageUp, modifierFlags: []),
            UIKeyCommand(title: "Страница вниз", action: #selector(pageDownShortcut), input: UIKeyCommand.inputPageDown, modifierFlags: []),
            UIKeyCommand(title: "Слово влево", action: #selector(wordLeftShortcut), input: UIKeyCommand.inputLeftArrow, modifierFlags: .alternate),
            UIKeyCommand(title: "Слово вправо", action: #selector(wordRightShortcut), input: UIKeyCommand.inputRightArrow, modifierFlags: .alternate),
            UIKeyCommand(title: "Шрифт крупнее", action: #selector(fontUpShortcut), input: "=", modifierFlags: .command),
            UIKeyCommand(title: "Шрифт мельче", action: #selector(fontDownShortcut), input: "-", modifierFlags: .command),
            UIKeyCommand(title: "Шрифт по умолчанию", action: #selector(fontResetShortcut), input: "0", modifierFlags: .command),
            UIKeyCommand(title: "Стереть вперёд", action: #selector(deleteForwardShortcut), input: "\u{7F}", modifierFlags: []),
            UIKeyCommand(title: "Сменить язык RU/EN", action: #selector(languageShortcut), input: " ", modifierFlags: .command),
            UIKeyCommand(title: "Сменить язык RU/EN", action: #selector(languageShortcut), input: " ", modifierFlags: .control),
            UIKeyCommand(title: "Закрыть подсказки", action: #selector(escapeShortcut), input: UIKeyCommand.inputEscape, modifierFlags: [])
        ]
        if shiftSpaceLanguageEnabled {
            commands.append(UIKeyCommand(title: "Сменить язык RU/EN", action: #selector(shiftSpaceShortcut), input: " ", modifierFlags: .shift))
        }
        commands.forEach { $0.wantsPriorityOverSystemBehavior = true }
        return commands
    }
    @objc private func runShortcut() { onRunShortcut() }
    @objc private func saveShortcut() { onSaveShortcut() }
    @objc private func findShortcut() { onFindShortcut() }
    @objc private func commentShortcut() { onCommentShortcut() }
    @objc private func duplicateShortcut() { onDuplicateShortcut() }
    @objc private func deleteLineShortcut() { onDeleteLineShortcut() }
    @objc private func toggleKeyboardShortcut() { onToggleKeyboardShortcut() }
    @objc private func selectLineShortcut() { onEditorCommand(.selectLine) }
    @objc private func tabShortcut() { onEditorCommand(.indentLine) }
    @objc private func shiftTabShortcut() { onEditorCommand(.outdentLine) }
    @objc private func lineStartShortcut() { onEditorCommand(.lineStart) }
    @objc private func lineEndShortcut() { onEditorCommand(.lineEnd) }
    @objc private func docStartShortcut() { onEditorCommand(.docStart) }
    @objc private func docEndShortcut() { onEditorCommand(.docEnd) }
    @objc private func pageUpShortcut() { onEditorCommand(.pageUp) }
    @objc private func pageDownShortcut() { onEditorCommand(.pageDown) }
    @objc private func wordLeftShortcut() { onEditorCommand(.wordLeft) }
    @objc private func wordRightShortcut() { onEditorCommand(.wordRight) }
    @objc private func fontUpShortcut() { onFontShortcut(0.5) }
    @objc private func fontDownShortcut() { onFontShortcut(-0.5) }
    @objc private func fontResetShortcut() { onFontShortcut(0) }
    @objc private func deleteForwardShortcut() { onEditorCommand(.deleteForward) }
    @objc private func escapeShortcut() { onEscapeShortcut() }
    @objc private func languageShortcut() { onLanguageShortcut() }
    @objc private func shiftSpaceShortcut() {
        guard shiftSpaceLanguageEnabled else { return }
        // pressesBegan usually handles Shift+Space first; this is the
        // backup path, deduplicated so the language never flips twice.
        if Date().timeIntervalSince(lastShiftSpaceAt) < 0.35 { return }
        lastShiftSpaceAt = Date()
        shiftUsedWithOtherKey = true
        onLanguageShortcut()
    }

    private func comboIdentifier(for key: UIKey) -> String {
        switch key.keyCode {
        case .keyboardSpacebar: return "space"
        case .keyboardTab: return "tab"
        case .keyboardEscape: return "esc"
        case .keyboardDeleteOrBackspace: return "backspace"
        case .keyboardDeleteForward: return "delete"
        case .keyboardReturnOrEnter, .keypadEnter: return "enter"
        case .keyboardLeftArrow: return "arrowLeft"
        case .keyboardRightArrow: return "arrowRight"
        case .keyboardUpArrow: return "arrowUp"
        case .keyboardDownArrow: return "arrowDown"
        case .keyboardHome: return "home"
        case .keyboardEnd: return "end"
        case .keyboardPageUp: return "pageUp"
        case .keyboardPageDown: return "pageDown"
        case .keyboardInsert: return "insert"
        default:
            let raw = key.charactersIgnoringModifiers.lowercased()
            let value = raw.isEmpty ? key.characters.lowercased() : raw
            // Russian system layout: map by physical position so
            // Cmd/Ctrl combinations still land on the Latin key.
            let byPosition: [String: String] = ["к": "r", "ы": "s", "а": "f", "л": "k",
                                                "д": "l", "в": "d", "я": "z", "й": "q",
                                                "ц": "w", "у": "e", "е": "t", "н": "y",
                                                "г": "u", "ш": "i", "щ": "o", "з": "p",
                                                "ф": "a", "п": "g", "р": "h", "о": "j",
                                                "ж": ";", "э": "'", "ч": "x", "с": "c",
                                                "м": "v", "и": "b", "т": "n", "ь": "m",
                                                "б": ",", "ю": "."]
            return byPosition[value] ?? value
        }
    }

    private func functionNumber(for key: UIKey) -> Int? {
        let codes: [UIKeyboardHIDUsage] = [.keyboardF1, .keyboardF2, .keyboardF3, .keyboardF4,
                                            .keyboardF5, .keyboardF6, .keyboardF7, .keyboardF8,
                                            .keyboardF9, .keyboardF10, .keyboardF11, .keyboardF12]
        guard let index = codes.firstIndex(of: key.keyCode) else { return nil }
        return index + 1
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let key = press.key else { continue }
            if key.keyCode == .keyboardLeftShift || key.keyCode == .keyboardRightShift {
                if shiftDownCount == 0 { shiftUsedWithOtherKey = false }
                shiftDownCount += 1
                continue
            }
            if shiftDownCount > 0 { shiftUsedWithOtherKey = true }
            if key.keyCode == .keyboardSpacebar,
               key.modifierFlags.contains(.shift),
               shiftSpaceLanguageEnabled {
                if Date().timeIntervalSince(lastShiftSpaceAt) >= 0.35 {
                    lastShiftSpaceAt = Date()
                    onLanguageShortcut()
                }
                handled = true
                continue
            }
            if key.keyCode == .keyboardCapsLock {
                if shiftAsCapsEnabled { onCapsToggle() }
                handled = true
                continue
            }
            if let number = functionNumber(for: key) {
                onFunctionKey(number)
                handled = true
                continue
            }
            if !stickyModifiers.isEmpty {
                var modifiers = stickyModifiers
                if key.modifierFlags.contains(.shift) { modifiers.insert("shift") }
                if key.modifierFlags.contains(.command) { modifiers.insert("cmd") }
                if key.modifierFlags.contains(.control) { modifiers.insert("ctrl") }
                if key.modifierFlags.contains(.alternate) { modifiers.insert("alt") }
                onEmulatedCombo(comboIdentifier(for: key), modifiers)
                handled = true
                continue
            }
        }
        if handled { return }
        super.pressesBegan(presses, with: event)
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var shiftReleased = false
        for press in presses {
            guard let key = press.key else { continue }
            if key.keyCode == .keyboardLeftShift || key.keyCode == .keyboardRightShift {
                shiftDownCount = max(0, shiftDownCount - 1)
                shiftReleased = true
            }
        }
        super.pressesEnded(presses, with: event)
        // A lone Shift press-and-release is Caps. Shift+letter, Shift+Space,
        // Shift+arrows and Shift+Tab all mark the Shift as used, so Caps
        // never flips after a real combination.
        if shiftReleased, shiftDownCount == 0, !shiftUsedWithOtherKey, shiftAsCapsEnabled {
            onCapsToggle()
        }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        shiftDownCount = 0
        shiftUsedWithOtherKey = false
        super.pressesCancelled(presses, with: event)
    }
}

/// Zero-height input view: software keyboard fully hidden while the
/// text view stays first responder, so a hardware keyboard keeps working.
final class HiddenInputView: UIInputView {
    init() {
        super.init(frame: .zero, inputViewStyle: .keyboard)
        allowsSelfSizing = true
        backgroundColor = .clear
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: 0) }
}

struct CodeEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var cursor: Int
    @Binding var command: EditorCommand?
    var fontSize: Double
    var dark: Bool
    var lineWrap: Bool
    var errorRanges: [(Int, Int, Bool)] = []
    var theme: IDETheme = IDETheme.all[0]
    var customKeyboard: Bool = true
    var hideKeyboard: Bool = false
    var lineHeightScale: Double = 1.14
    var keyboardScale: Double = 0.92
    var keyRadius: Double = 9
    var intensity: Double = 1.0
    var animations: Bool = true
    var onRun: () -> Void = {}
    var onConsole: () -> Void = {}
    var onSave: () -> Void = {}
    var onFind: () -> Void = {}
    var landscape: Bool = false
    var onFontSize: (Double) -> Void = { _ in }
    var onToggleKeyboard: () -> Void = {}
    var language: String = "en"
    var onToggleLanguage: () -> Void = {}
    var capsLocked: Bool = false
    var shiftSpaceLanguageEnabled: Bool = true
    var shiftAsCapsEnabled: Bool = true
    var stickyModifiers: Set<String> = []
    var overwrite: Bool = false
    var gutterWidth: Double = 28
    var showLineNumbers: Bool = true
    var onCapsToggle: () -> Void = {}
    var onEmulatedCombo: (String, Set<String>) -> Void = { _, _ in }
    var onFunctionKey: (Int) -> Void = { _ in }
    var onEscape: () -> Void = {}
    var onTextChanged: () -> Void
    var onCursorChanged: () -> Void = {}
    var onQuickInfo: (Int) -> Void = { _ in }
    var onScroll: (CGFloat) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func paragraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        let height = CGFloat(fontSize * lineHeightScale)
        style.minimumLineHeight = height
        style.maximumLineHeight = height
        style.lineSpacing = 0
        return style
    }

    func cursorColor() -> UIColor {
        let accent = theme.accent
        let luminance = 0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b
        // Dark accents on dark themes make the caret invisible; lift it
        // toward the base text color until it reads clearly.
        if theme.dark && luminance < 0.35 {
            return accent.mixed(with: theme.base, amount: 0.55).ui
        }
        return accent.ui
    }

    func typingAttributes() -> [NSAttributedString.Key: Any] {
        [
            .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
            .foregroundColor: theme.base.ui,
            .paragraphStyle: paragraphStyle()
        ]
    }

    func makeUIView(context: Context) -> CodeTextView {
        let view = CodeTextView()
        view.delegate = context.coordinator
        view.backgroundColor = theme.bg.ui
        view.textColor = theme.base.ui
        view.tintColor = cursorColor()
        view.font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        view.autocapitalizationType = .none
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.textContainerInset = UIEdgeInsets(top: 6, left: showLineNumbers ? CGFloat(gutterWidth) + 8 : 8, bottom: 28, right: 4)
        view.textContainer.lineFragmentPadding = 2
        context.coordinator.textView = view
        wireShortcuts(view, context: context)
        context.coordinator.installKeyboard(in: view)
        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.longPressed(_:)))
        longPress.minimumPressDuration = 0.55
        longPress.delegate = context.coordinator
        view.addGestureRecognizer(longPress)
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinched(_:)))
        pinch.delegate = context.coordinator
        view.addGestureRecognizer(pinch)
        view.text = text
        view.typingAttributes = typingAttributes()
        context.coordinator.highlight(view)
        return view
    }

    func updateUIView(_ view: CodeTextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text {
            view.text = text
            let location = max(0, min(cursor, (text as NSString).length))
            view.selectedRange = NSRange(location: location, length: 0)
            view.scrollRangeToVisible(view.selectedRange)
        }
        view.backgroundColor = theme.bg.ui
        view.tintColor = cursorColor()
        view.textContainerInset = UIEdgeInsets(top: 6, left: showLineNumbers ? CGFloat(gutterWidth) + 8 : 8, bottom: 28, right: 4)
        view.textContainer.lineFragmentPadding = 2
        view.typingAttributes = typingAttributes()
        // Highlight last: setting font/textColor after it would wipe
        // every token color back to monochrome base.
        context.coordinator.highlight(view)
        context.coordinator.textView = view
        let layoutKey = "\(fontSize)|\(lineHeightScale)|\(landscape)|\(hideKeyboard)"
        if layoutKey != context.coordinator.lastLayoutKey {
            context.coordinator.lastLayoutKey = layoutKey
            DispatchQueue.main.async { [weak view] in
                guard let view else { return }
                view.layoutIfNeeded()
                view.scrollRangeToVisible(view.selectedRange)
            }
        }
        wireShortcuts(view, context: context)
        context.coordinator.installKeyboard(in: view)
        view.textContainer.lineBreakMode = lineWrap ? .byWordWrapping : .byClipping
        view.textContainer.widthTracksTextView = lineWrap
        if let command {
            DispatchQueue.main.async {
                context.coordinator.execute(command, in: view)
                self.command = nil
            }
        }
    }

    private func wireShortcuts(_ view: CodeTextView, context: Context) {
        view.onRunShortcut = { onRun() }
        view.onSaveShortcut = { onSave() }
        view.onFindShortcut = { onFind() }
        view.onCommentShortcut = { context.coordinator.execute(.toggleComment, in: view) }
        view.onDuplicateShortcut = { context.coordinator.execute(.duplicateLine, in: view) }
        view.onDeleteLineShortcut = { context.coordinator.execute(.deleteLine, in: view) }
        view.onToggleKeyboardShortcut = { onToggleKeyboard() }
        view.onLanguageShortcut = { onToggleLanguage() }
        view.onCapsToggle = { onCapsToggle() }
        view.onEmulatedCombo = { key, modifiers in onEmulatedCombo(key, modifiers) }
        view.onFunctionKey = { number in onFunctionKey(number) }
        view.stickyModifiers = stickyModifiers
        view.shiftSpaceLanguageEnabled = shiftSpaceLanguageEnabled
        view.shiftAsCapsEnabled = shiftAsCapsEnabled
        view.onEscapeShortcut = { onEscape() }
        view.onEditorCommand = { context.coordinator.execute($0, in: view) }
        view.onFontShortcut = { delta in onFontSize(delta) }
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: CodeEditor
        weak var textView: UITextView?
        private var keyboardSignature = ""
        var lastLayoutKey = ""
        private var highlightWork: DispatchWorkItem?
        private var lastHighlightKey = ""
        private var suppressCapsTransform = false
        private static var regexCache: [String: NSRegularExpression] = [:]
        init(_ parent: CodeEditor) { self.parent = parent }

        private func scheduleHighlight(_ view: UITextView) {
            highlightWork?.cancel()
            let work = DispatchWorkItem { [weak self, weak view] in
                guard let self, let view else { return }
                self.highlight(view)
            }
            highlightWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.016, execute: work)
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            parent.cursor = textView.selectedRange.location
            scheduleHighlight(textView)
            parent.onTextChanged()
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            parent.onScroll(scrollView.contentOffset.y)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            parent.cursor = textView.selectedRange.location
            scheduleHighlight(textView)
            parent.onCursorChanged()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        @objc func longPressed(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began, let view = recognizer.view as? UITextView else { return }
            let point = recognizer.location(in: view)
            if let position = view.closestPosition(to: point) {
                let offset = view.offset(from: view.beginningOfDocument, to: position)
                parent.cursor = offset
                parent.onQuickInfo(offset)
            }
        }

        @objc func pinched(_ recognizer: UIPinchGestureRecognizer) {
            guard recognizer.state == .ended || recognizer.state == .changed else { return }
            if recognizer.scale > 1.18 {
                parent.onFontSize(0.5)
                recognizer.scale = 1
            } else if recognizer.scale < 0.85 {
                parent.onFontSize(-0.5)
                recognizer.scale = 1
            }
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if text == "\t" {
                if range.length > 0 {
                    execute(.indentLine, in: textView)
                } else {
                    keyboardInsert("    ")
                }
                return false
            }
            // App-internal Caps: invert the case of typed letters.
            // Programmatic inserts (custom keyboard, snippets, commands)
            // set suppressCapsTransform so they are never flipped twice.
            if parent.capsLocked, !suppressCapsTransform, text.count == 1,
               let scalar = text.unicodeScalars.first,
               CharacterSet.letters.contains(scalar) {
                let flipped = text == text.uppercased() ? text.lowercased() : text.uppercased()
                suppressCapsTransform = true
                if parent.overwrite, range.length == 0 {
                    let ns = textView.text as NSString
                    if range.location < ns.length,
                       ns.substring(with: NSRange(location: range.location, length: 1)) != "\n" {
                        textView.selectedRange = NSRange(location: range.location, length: 1)
                    }
                }
                textView.insertText(flipped)
                suppressCapsTransform = false
                return false
            }
            if parent.overwrite, !suppressCapsTransform, text.count == 1, text != "\n", range.length == 0 {
                let ns = textView.text as NSString
                if range.location < ns.length,
                   ns.substring(with: NSRange(location: range.location, length: 1)) != "\n" {
                    suppressCapsTransform = true
                    textView.selectedRange = NSRange(location: range.location, length: 1)
                    textView.insertText(text)
                    suppressCapsTransform = false
                    return false
                }
            }
            let pairs: [String: String] = ["{": "}", "(": ")", "[": "]", "\"": "\""]
            let nsText = textView.text as NSString
            // Overtype auto-inserted closing bracket instead of duplicating it
            if range.length == 0, [")", "]", "}"].contains(text),
               range.location < nsText.length,
               nsText.substring(with: NSRange(location: range.location, length: 1)) == text {
                textView.selectedRange = NSRange(location: range.location + 1, length: 0)
                return false
            }
            // Wrap selection in pair instead of replacing it
            if range.length > 0, let closing = pairs[text] {
                let selected = nsText.substring(with: range)
                textView.insertText(text + selected + closing)
                textView.selectedRange = NSRange(location: range.location + 1, length: range.length)
                return false
            }
            if let closing = pairs[text] {
                textView.insertText(text + closing)
                if let selected = textView.selectedTextRange,
                   let position = textView.position(from: selected.start, offset: -1) {
                    textView.selectedTextRange = textView.textRange(from: position, to: position)
                }
                return false
            }
            if text == "\n" {
                let ns = textView.text as NSString
                let before = ns.substring(to: range.location)
                let lastLine = before.components(separatedBy: "\n").last ?? ""
                let indent = String(lastLine.prefix { $0 == " " || $0 == "\t" })
                let nextChar = range.location < ns.length ? ns.substring(with: NSRange(location: range.location, length: 1)) : ""
                if lastLine.trimmingCharacters(in: .whitespaces).hasSuffix("{"), nextChar == "}" {
                    textView.insertText("\n" + indent + "    \n" + indent)
                    if let selected = textView.selectedTextRange,
                       let position = textView.position(from: selected.start, offset: -(indent.count + 1)) {
                        textView.selectedTextRange = textView.textRange(from: position, to: position)
                    }
                    return false
                }
                let extra = lastLine.trimmingCharacters(in: .whitespaces).hasSuffix("{") ? "    " : ""
                textView.insertText("\n" + indent + extra)
                return false
            }
            return true
        }

        func execute(_ command: EditorCommand, in view: UITextView) {
            switch command {
            case .insert(let value):
                suppressCapsTransform = true
                view.insertText(value)
                suppressCapsTransform = false
            case .moveLeft:
                move(view, offset: -1)
            case .moveRight:
                move(view, offset: 1)
            case .moveUp:
                moveLine(view, direction: -1)
            case .moveDown:
                moveLine(view, direction: 1)
            case .undo:
                view.undoManager?.undo()
            case .redo:
                view.undoManager?.redo()
            case .hideKeyboard:
                view.resignFirstResponder()
            case .focus:
                view.becomeFirstResponder()
            case .goToLine(let line):
                let lines = view.text.components(separatedBy: "\n")
                let target = max(1, min(line, lines.count))
                let offset = lines.prefix(target - 1).reduce(0) { $0 + ($1 as NSString).length + 1 }
                view.selectedRange = NSRange(location: offset, length: 0)
                view.scrollRangeToVisible(view.selectedRange)
                view.becomeFirstResponder()
            case .replaceAll(let value):
                view.text = value
                parent.text = value
                highlight(view)
                parent.onTextChanged()
            case .replaceRange(let value, let newCursor):
                view.text = value
                parent.text = value
                view.selectedRange = NSRange(location: max(0, min(newCursor, (value as NSString).length)), length: 0)
                highlight(view)
                parent.onTextChanged()
            case .insertPair(let value):
                suppressCapsTransform = true
                view.insertText(value)
                suppressCapsTransform = false
                move(view, offset: -1)
            case .duplicateLine:
                let ns = view.text as NSString
                let lineRange = ns.lineRange(for: NSRange(location: min(view.selectedRange.location, ns.length), length: 0))
                let line = ns.substring(with: lineRange)
                let insertAt = lineRange.location + lineRange.length
                let insertion = line.hasSuffix("\n") ? line : "\n" + line
                view.text = ns.replacingCharacters(in: NSRange(location: insertAt, length: 0), with: insertion)
                parent.text = view.text
                view.selectedRange = NSRange(location: insertAt + (insertion as NSString).length - lineRange.length, length: 0)
                highlight(view)
                parent.onTextChanged()
            case .deleteLine:
                let ns = view.text as NSString
                let lineRange = ns.lineRange(for: NSRange(location: min(view.selectedRange.location, ns.length), length: 0))
                view.text = ns.replacingCharacters(in: lineRange, with: "")
                parent.text = view.text
                view.selectedRange = NSRange(location: min(lineRange.location, (view.text as NSString).length), length: 0)
                highlight(view)
                parent.onTextChanged()
            case .toggleComment:
                let ns = view.text as NSString
                let lineRange = ns.lineRange(for: NSRange(location: min(view.selectedRange.location, ns.length), length: 0))
                let line = ns.substring(with: lineRange)
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                let indent = String(line.prefix { $0 == " " || $0 == "\t" })
                let newLine: String
                if trimmed.hasPrefix("//") {
                    var uncommented = String(trimmed.dropFirst(2))
                    if uncommented.hasPrefix(" ") { uncommented = String(uncommented.dropFirst()) }
                    newLine = indent + uncommented + (line.hasSuffix("\n") ? "\n" : "")
                } else {
                    newLine = indent + "// " + trimmed + (line.hasSuffix("\n") ? "\n" : "")
                }
                view.text = ns.replacingCharacters(in: lineRange, with: newLine)
                parent.text = view.text
                view.selectedRange = NSRange(location: min(lineRange.location + (newLine as NSString).length, (view.text as NSString).length), length: 0)
                highlight(view)
                parent.onTextChanged()
            case .moveLineUp, .moveLineDown:
                let direction = command == .moveLineUp ? -1 : 1
                let ns = view.text as NSString
                let cursor = min(view.selectedRange.location, ns.length)
                let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
                let column = cursor - lineRange.location
                var lines = view.text.components(separatedBy: "\n")
                let before = ns.substring(to: lineRange.location)
                let lineIndex = before.isEmpty ? 0 : before.components(separatedBy: "\n").count - 1
                let target = lineIndex + direction
                if lines.indices.contains(lineIndex), lines.indices.contains(target) {
                    lines.swapAt(lineIndex, target)
                    view.text = lines.joined(separator: "\n")
                    parent.text = view.text
                    let newOffset = lines.prefix(target).reduce(0) { $0 + ($1 as NSString).length + 1 }
                    view.selectedRange = NSRange(location: min(newOffset + column, (view.text as NSString).length), length: 0)
                    highlight(view)
                    parent.onTextChanged()
                }
            case .indentLine, .outdentLine:
                let ns = view.text as NSString
                let selection = view.selectedRange
                let startLine = ns.lineRange(for: NSRange(location: min(selection.location, ns.length), length: 0))
                let endLocation = min(selection.location + max(0, selection.length - 1), ns.length)
                let endLine = ns.lineRange(for: NSRange(location: endLocation, length: 0))
                let blockRange = NSRange(location: startLine.location, length: endLine.location + endLine.length - startLine.location)
                let block = ns.substring(with: blockRange)
                let hasTrailingNewline = block.hasSuffix("\n")
                var lines = block.components(separatedBy: "\n")
                if hasTrailingNewline { lines.removeLast() }
                var firstShift = 0
                var totalShift = 0
                let newLines = lines.enumerated().map { index, line -> String in
                    if command == .indentLine {
                        if index == 0 { firstShift = 4 }
                        totalShift += 4
                        return "    " + line
                    }
                    if line.hasPrefix("    ") {
                        if index == 0 { firstShift = -4 }
                        totalShift -= 4
                        return String(line.dropFirst(4))
                    }
                    if line.hasPrefix("\t") {
                        if index == 0 { firstShift = -1 }
                        totalShift -= 1
                        return String(line.dropFirst())
                    }
                    return line
                }
                let newBlock = newLines.joined(separator: "\n") + (hasTrailingNewline ? "\n" : "")
                if newBlock != block {
                    view.text = ns.replacingCharacters(in: blockRange, with: newBlock)
                    parent.text = view.text
                    let newLocation = max(blockRange.location, selection.location + firstShift)
                    let newLength = max(0, selection.length + totalShift - firstShift)
                    view.selectedRange = NSRange(location: min(newLocation, (view.text as NSString).length),
                                                 length: min(newLength, max(0, (view.text as NSString).length - newLocation)))
                    highlight(view)
                    parent.onTextChanged()
                } else if selection.length == 0 && command == .indentLine {
                    view.insertText("    ")
                }
            case .selectLine:
                let ns = view.text as NSString
                let lineRange = ns.lineRange(for: NSRange(location: min(view.selectedRange.location, ns.length), length: 0))
                let length = lineRange.length > 0 && ns.substring(with: lineRange).hasSuffix("\n") ? lineRange.length - 1 : lineRange.length
                view.selectedRange = NSRange(location: lineRange.location, length: max(0, length))
                view.becomeFirstResponder()
            case .lineStart, .lineEnd:
                let ns = view.text as NSString
                let cursor = min(view.selectedRange.location, ns.length)
                let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
                var location = lineRange.location
                if command == .lineEnd {
                    location = lineRange.location + lineRange.length
                    if location > lineRange.location, ns.substring(with: NSRange(location: location - 1, length: 1)) == "\n" {
                        location -= 1
                    }
                }
                view.selectedRange = NSRange(location: location, length: 0)
                view.scrollRangeToVisible(view.selectedRange)
            case .docStart:
                view.selectedRange = NSRange(location: 0, length: 0)
                view.scrollRangeToVisible(view.selectedRange)
            case .docEnd:
                let length = (view.text as NSString).length
                view.selectedRange = NSRange(location: length, length: 0)
                view.scrollRangeToVisible(view.selectedRange)
            case .pageUp, .pageDown:
                let linesPerPage = max(5, Int(view.bounds.height / max(10, CGFloat(parent.fontSize * parent.lineHeightScale))) - 2)
                for _ in 0..<linesPerPage {
                    moveLine(view, direction: command == .pageUp ? -1 : 1)
                }
                view.scrollRangeToVisible(view.selectedRange)
            case .wordLeft, .wordRight:
                let ns = view.text as NSString
                var location = min(view.selectedRange.location, ns.length)
                func isWord(_ index: Int) -> Bool {
                    guard index >= 0, index < ns.length else { return false }
                    let ch = ns.substring(with: NSRange(location: index, length: 1))
                    return ch.range(of: "^[A-Za-z0-9_]$", options: .regularExpression) != nil
                }
                if command == .wordLeft {
                    while location > 0, !isWord(location - 1) { location -= 1 }
                    while location > 0, isWord(location - 1) { location -= 1 }
                } else {
                    while location < ns.length, !isWord(location) { location += 1 }
                    while location < ns.length, isWord(location) { location += 1 }
                }
                view.selectedRange = NSRange(location: location, length: 0)
                view.scrollRangeToVisible(view.selectedRange)
            case .selectLeft, .selectRight, .selectUp, .selectDown:
                let ns = view.text as NSString
                let selection = view.selectedRange
                let anchor = selection.location
                let head = selection.location + selection.length
                switch command {
                case .selectLeft:
                    let newHead = max(0, head - 1)
                    view.selectedRange = NSRange(location: min(anchor, newHead), length: abs(newHead - anchor))
                case .selectRight:
                    let newHead = min(ns.length, head + 1)
                    view.selectedRange = NSRange(location: min(anchor, newHead), length: abs(newHead - anchor))
                case .selectUp, .selectDown:
                    moveLine(view, direction: command == .selectUp ? -1 : 1)
                    let newHead = view.selectedRange.location
                    view.selectedRange = NSRange(location: min(anchor, newHead), length: abs(newHead - anchor))
                default:
                    break
                }
                view.scrollRangeToVisible(view.selectedRange)
            case .deleteBackward:
                view.deleteBackward()
            case .deleteForward:
                let ns = view.text as NSString
                if view.selectedRange.length == 0, view.selectedRange.location < ns.length {
                    view.selectedRange = NSRange(location: view.selectedRange.location, length: 1)
                }
                view.deleteBackward()
            case .find(let query):
                guard !query.isEmpty else { break }
                let ns = view.text as NSString
                let start = min(view.selectedRange.location + max(1, view.selectedRange.length), ns.length)
                var found = ns.range(of: query, options: [.caseInsensitive], range: NSRange(location: start, length: ns.length - start))
                if found.location == NSNotFound {
                    found = ns.range(of: query, options: [.caseInsensitive])
                }
                if found.location != NSNotFound {
                    view.selectedRange = found
                    view.scrollRangeToVisible(found)
                    view.becomeFirstResponder()
                }
            }
            parent.cursor = view.selectedRange.location
        }

        private func move(_ view: UITextView, offset: Int) {
            let length = (view.text as NSString).length
            let location = max(0, min(length, view.selectedRange.location + offset))
            view.selectedRange = NSRange(location: location, length: 0)
        }

        private func moveLine(_ view: UITextView, direction: Int) {
            let ns = view.text as NSString
            let cursor = view.selectedRange.location
            let before = ns.substring(to: cursor)
            let lineIndex = before.components(separatedBy: "\n").count - 1
            let column = (before.components(separatedBy: "\n").last as NSString?)?.length ?? 0
            let lines = view.text.components(separatedBy: "\n")
            let target = max(0, min(lines.count - 1, lineIndex + direction))
            let start = lines.prefix(target).reduce(0) { $0 + ($1 as NSString).length + 1 }
            let location = start + min(column, (lines[target] as NSString).length)
            view.selectedRange = NSRange(location: location, length: 0)
            view.scrollRangeToVisible(view.selectedRange)
        }

        func installKeyboard(in view: UITextView) {
            let signature = "\(parent.customKeyboard)|\(parent.hideKeyboard)|\(parent.language)|\(parent.capsLocked)|\(parent.shiftSpaceLanguageEnabled)|\(parent.shiftAsCapsEnabled)|\(parent.theme.name)|\(parent.keyboardScale)|\(parent.keyRadius)|\(parent.intensity)|\(parent.animations)|\(parent.landscape)"
            guard signature != keyboardSignature else { return }
            keyboardSignature = signature
            if parent.hideKeyboard {
                view.inputView = HiddenInputView()
                view.inputAccessoryView = nil
            } else if parent.customKeyboard {
                view.inputView = SharpKeyboardView(
                    theme: parent.theme,
                    scale: parent.keyboardScale,
                    radius: parent.keyRadius,
                    intensity: parent.intensity,
                    animations: parent.animations,
                    landscape: parent.landscape,
                    onInsert: { [weak self] text in self?.keyboardInsert(text) },
                    onDelete: { [weak self] in self?.keyboardDelete() },
                    onDeleteWord: { [weak self] in self?.keyboardDeleteWord() },
                    onMove: { [weak self] dx, dy in self?.keyboardMove(dx: dx, dy: dy) },
                    onHide: { [weak self] in self?.parent.onToggleKeyboard() },
                    onRun: { [weak self] in self?.parent.onRun() },
                    language: parent.language,
                    capsLocked: parent.capsLocked,
                    shiftSpaceLanguageEnabled: parent.shiftSpaceLanguageEnabled,
                    shiftAsCapsEnabled: parent.shiftAsCapsEnabled,
                    onToggleLanguage: { [weak self] in self?.parent.onToggleLanguage() },
                    onCapsToggle: { [weak self] in self?.parent.onCapsToggle() },
                    onLanguageChanged: { [weak self] language in
                        guard let self, self.parent.language != language else { return }
                        self.parent.onToggleLanguage()
                    }
                )
                view.inputAccessoryView = nil
            } else {
                view.inputView = nil
                view.inputAccessoryView = makeAccessory()
            }
            if view.isFirstResponder {
                view.reloadInputViews()
                DispatchQueue.main.async { [weak view] in
                    guard let view else { return }
                    view.scrollRangeToVisible(view.selectedRange)
                }
            }
        }

        private func keyboardInsert(_ text: String) {
            guard let view = textView else { return }
            if !parent.stickyModifiers.isEmpty {
                let identifier: String
                switch text {
                case " ": identifier = "space"
                case "\n": identifier = "enter"
                case "    ": identifier = "tab"
                default: identifier = text.lowercased()
                }
                parent.onEmulatedCombo(identifier, parent.stickyModifiers)
                return
            }
            suppressCapsTransform = true
            defer { suppressCapsTransform = false }
            if text == "    " {
                let ns = view.text as NSString
                let cursor = min(view.selectedRange.location, ns.length)
                let before = ns.substring(to: cursor)
                let word = before.components(separatedBy: CharacterSet.alphanumerics.inverted).last ?? ""
                // (text, cursor offset from start in UTF-16 units)
                let snippets: [String: (String, Int)] = [
                    "cw": ("Console.WriteLine();", 18),
                    "if": ("if () {\n    \n}", 4),
                    "for": ("for (int i = 0; i < 10; i++) {\n    \n}", 35),
                    "fore": ("foreach (var item in items) {\n    \n}", 34),
                    "while": ("while () {\n    \n}", 7),
                    "prop": ("public int  { get; set; }", 11),
                    "cls": ("class \n{\n    \n}", 6),
                    "void": ("void ()\n{\n    \n}", 5),
                    "try": ("try {\n    \n} catch (Exception ex) {\n    Console.WriteLine(ex.Message);\n}", 10)
                ]
                if let snippet = snippets[word] {
                    let start = cursor - (word as NSString).length
                    view.selectedRange = NSRange(location: start, length: (word as NSString).length)
                    view.insertText(snippet.0)
                    move(view, offset: snippet.1 - (snippet.0 as NSString).length)
                    return
                }
                view.insertText(text)
                return
            }
            if text == "\n" {
                _ = textView(view, shouldChangeTextIn: view.selectedRange, replacementText: "\n")
                return
            }
            if ["{}", "()", "[]", "<>"].contains(text) {
                view.insertText(text)
                move(view, offset: -1)
                return
            }
            // Route single chars through shouldChange for auto-pairing.
            if text.count == 1, ["{", "(", "[", "\""].contains(text) {
                if textView(view, shouldChangeTextIn: view.selectedRange, replacementText: text) {
                    view.insertText(text)
                }
                return
            }
            // Snippet keys land the cursor where typing continues,
            // not after the closing brace.
            let snippetCursor: [String: Int] = [
                "Console.WriteLine();": -2,
                "if () {\n    \n}": -10,
                "while () {\n    \n}": -10,
                "for (int i = 0; i < 10; i++) {\n    \n}": -2,
                "foreach (var item in items) {\n    \n}": -2,
                "public int  { get; set; }": -14,
                "class \n{\n    \n}": -9,
                "try {\n    \n} catch (Exception ex) {\n    \n}": -32
            ]
            view.insertText(text)
            if let offset = snippetCursor[text] {
                move(view, offset: offset)
            }
        }

        private func keyboardDelete() {
            if !parent.stickyModifiers.isEmpty {
                parent.onEmulatedCombo("backspace", parent.stickyModifiers)
                return
            }
            textView?.deleteBackward()
        }

        private func keyboardDeleteWord() {
            guard let view = textView else { return }
            let ns = view.text as NSString
            var location = min(view.selectedRange.location, ns.length)
            if view.selectedRange.length > 0 {
                view.deleteBackward()
                return
            }
            func isWord(_ ch: String) -> Bool {
                ch.range(of: "^[A-Za-z0-9_]$", options: .regularExpression) != nil
            }
            while location > 0 {
                let ch = ns.substring(with: NSRange(location: location - 1, length: 1))
                if isWord(ch) { break }
                location -= 1
            }
            while location > 0 {
                let ch = ns.substring(with: NSRange(location: location - 1, length: 1))
                if !isWord(ch) { break }
                location -= 1
            }
            let length = view.selectedRange.location - location
            if length > 0 {
                view.selectedRange = NSRange(location: location, length: length)
                view.deleteBackward()
            } else {
                view.deleteBackward()
            }
        }

        private func keyboardMove(dx: Int, dy: Int) {
            guard let view = textView else { return }
            if !parent.stickyModifiers.isEmpty {
                let identifier = dy < 0 ? "arrowUp" : dy > 0 ? "arrowDown" : dx < 0 ? "arrowLeft" : "arrowRight"
                parent.onEmulatedCombo(identifier, parent.stickyModifiers)
                return
            }
            if dy != 0 {
                moveLine(view, direction: dy)
            } else if dx != 0 {
                move(view, offset: dx)
            }
            view.scrollRangeToVisible(view.selectedRange)
        }

        func makeAccessory() -> UIView {
            let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 36))
            scroll.backgroundColor = UIColor.secondarySystemBackground
            scroll.showsHorizontalScrollIndicator = false
            let stack = UIStackView()
            stack.axis = .horizontal
            stack.spacing = 6
            stack.alignment = .center
            stack.translatesAutoresizingMaskIntoConstraints = false
            scroll.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 8),
                stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -8),
                stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4),
                stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -4),
            ])
            let keys = ["⌨︎↓", ";", ".", ",", "{ }", "( )", "[ ]", "< >", "=", "=>", "==", "!=", "&&", "||", "!", "+", "-", "*", "/", ":", "_", "\"", "'", "Tab", "←", "→", "↑", "↓", "↩"]
            for key in keys {
                let button = UIButton(type: .system)
                button.setTitle(key, for: .normal)
                button.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: 15, weight: .semibold)
                button.backgroundColor = UIColor.tertiarySystemBackground
                button.layer.cornerRadius = 8
                button.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
                button.widthAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true
                button.heightAnchor.constraint(equalToConstant: 28).isActive = true
                button.accessibilityIdentifier = key
                button.addTarget(self, action: #selector(accessoryTapped(_:)), for: .touchUpInside)
                stack.addArrangedSubview(button)
            }
            return scroll
        }

        @objc private func accessoryTapped(_ sender: UIButton) {
            guard let key = sender.accessibilityIdentifier else { return }
            switch key {
            case "Tab": parent.command = .insert("    ")
            case "{ }": parent.command = .insertPair("{}")
            case "( )": parent.command = .insertPair("()")
            case "[ ]": parent.command = .insertPair("[]")
            case "< >": parent.command = .insertPair("<>")
            case "←": parent.command = .moveLeft
            case "→": parent.command = .moveRight
            case "↑": parent.command = .moveUp
            case "↓": parent.command = .moveDown
            case "↩": parent.command = .insert("\n")
            case "⌨︎↓": parent.command = .hideKeyboard
            default: parent.command = .insert(key)
            }
        }

        func highlight(_ view: UITextView) {
            let selected = view.selectedRange
            let theme = parent.theme
            func col(_ value: RGB) -> UIColor {
                if parent.intensity >= 1 { return value.ui }
                return value.mixed(with: theme.base, amount: 1 - parent.intensity).ui
            }
            let base = theme.base.ui
            let attributed = NSMutableAttributedString(
                string: view.text,
                attributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular),
                    .foregroundColor: base,
                    .paragraphStyle: parent.paragraphStyle()
                ]
            )
            let ns = view.text as NSString
            let cursorForKey = min(selected.location, ns.length)
            let lineForKey = ns.length == 0 ? 0 : ns.lineRange(for: NSRange(location: cursorForKey, length: 0)).location
            let bracketContext = cursorForKey > 0 && "()[]{}".contains(ns.substring(with: NSRange(location: cursorForKey - 1, length: 1))) ? cursorForKey : -1
            let highlightKey = "\(view.text.hashValue)|\(parent.fontSize)|\(parent.lineHeightScale)|\(parent.theme.name)|\(parent.intensity)|\(lineForKey)|\(bracketContext)|\(parent.errorRanges)"
            if highlightKey == lastHighlightKey { return }
            lastHighlightKey = highlightKey
            if ns.length > 200_000 {
                view.attributedText = attributed
                view.selectedRange = selected
                return
            }
            // Token layers, broad first, specific later. Strings/comments last.
            let layers: [(String, UIColor, Bool)] = [
                // punctuation
                (#"[\{\}\(\)\[\];,\.]"#, col(theme.base.mixed(with: theme.bg, amount: 0.35)), false),
                // operators
                (#"\+\+|--|=>|==|!=|<=|>=|&&|\|\||\?\?|[+\-*/%=<>!&|?:]"#, col(theme.op), false),
                // local variables / parameters (camelCase identifiers)
                (#"\b[a-z_][A-Za-z0-9_]*\b"#, col(theme.property), false),
                // properties / fields after dot
                (#"(?<=\.)[A-Z][A-Za-z0-9_]*"#, col(theme.property), false),
                // types / classes / interfaces (PascalCase)
                (#"\b[A-Z][A-Za-z0-9_]*\b"#, col(theme.type), true),
                // method calls and declarations
                (#"\b[A-Za-z_][A-Za-z0-9_]*(?=\s*\()"#, col(theme.method), true),
                // builtin types
                (#"\b(int|string|bool|double|float|long|short|byte|char|decimal|object|dynamic|uint|ulong|void|var)\b"#, col(theme.type), true),
                // keywords
                (#"\b(using|namespace|class|struct|interface|enum|record|static|public|private|protected|internal|sealed|abstract|virtual|override|readonly|const|return|if|else|for|foreach|while|do|new|async|await|try|catch|finally|throw|switch|case|default|break|continue|true|false|null|this|base|in|is|as|out|ref|params|get|set|init|event|delegate|operator|implicit|explicit|unchecked|checked|unsafe|lock|yield|when|where)\b"#, col(theme.keyword), true),
                // namespace / using names
                (#"(?<=using )[A-Za-z0-9_.]+"#, col(theme.type), false),
                (#"(?<=namespace )[A-Za-z0-9_.]+"#, col(theme.type), true),
                // attributes
                (#"\[[A-Z][A-Za-z0-9_]*(\([^\]]*\))?\]"#, col(theme.property), false),
                // numbers
                (#"\b\d[\d_]*(\.\d+)?([eE][+-]?\d+)?[fFdDmMuUlL]*\b|\b0[xX][0-9a-fA-F_]+\b"#, col(theme.number), false),
                // char literals
                (#"'(\\.|[^'\\])'"#, col(theme.string), false),
                // strings (incl. interpolated/verbatim prefixes)
                (#"[$@]*\"([^\"\\]|\\.)*\""#, col(theme.string), false),
                // preprocessor
                (#"^\s*#(if|else|endif|region|endregion|define|undef|pragma|nullable).*$"#, col(theme.comment), false),
                // comments last so nothing inside is recolored
                (#"//.*$"#, col(theme.comment), false),
                (#"/\*[\s\S]*?\*/"#, col(theme.comment), false)
            ]
            for (pattern, color, bold) in layers {
                let regex: NSRegularExpression
                if let cached = Self.regexCache[pattern] {
                    regex = cached
                } else if let compiled = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) {
                    Self.regexCache[pattern] = compiled
                    regex = compiled
                } else { continue }
                let searchRange: NSRange
                if ns.length > 60_000 {
                    let center = min(selected.location, ns.length)
                    let start = max(0, center - 30_000)
                    searchRange = NSRange(location: start, length: min(60_000, ns.length - start))
                } else {
                    searchRange = NSRange(location: 0, length: ns.length)
                }
                for match in regex.matches(in: view.text, range: searchRange) {
                    attributed.addAttribute(.foregroundColor, value: color, range: match.range)
                    if bold {
                        attributed.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .semibold), range: match.range)
                    }
                }
            }
            // Current line highlight
            let cursorLocation = min(selected.location, ns.length)
            let lineRange = ns.lineRange(for: NSRange(location: cursorLocation, length: 0))
            attributed.addAttribute(.backgroundColor,
                value: theme.dark ? UIColor.white.withAlphaComponent(0.06) : UIColor.black.withAlphaComponent(0.05),
                range: lineRange)
            // Matching bracket highlight
            if cursorLocation > 0 && cursorLocation <= ns.length {
                // UTF-16 offsets throughout: emoji before the cursor must not
                // shift bracket matching.
                let pairs: [String: String] = ["(": ")", "[": "]", "{": "}", ")": "(", "]": "[", "}": "{"]
                let index = cursorLocation - 1
                let current = ns.substring(with: NSRange(location: index, length: 1))
                if let match = pairs[current] {
                    let opening = "([{".contains(current)
                    var depth = 0
                    var scan = index
                    var scanned = 0
                    while scan >= 0 && scan < ns.length && scanned < 20_000 {
                        let char = ns.substring(with: NSRange(location: scan, length: 1))
                        if char == current { depth += 1 }
                        if char == match {
                            depth -= 1
                            if depth == 0 {
                                attributed.addAttribute(.backgroundColor, value: UIColor.systemGreen.withAlphaComponent(0.35),
                                    range: NSRange(location: scan, length: 1))
                                break
                            }
                        }
                        scan += opening ? 1 : -1
                        scanned += 1
                    }
                }
            }
            for (start, length, isError) in parent.errorRanges {
                guard start >= 0, length > 0, start + length <= ns.length else { continue }
                let range = NSRange(location: start, length: length)
                attributed.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                attributed.addAttribute(.underlineColor, value: isError ? UIColor.systemRed : UIColor.systemOrange, range: range)
            }
            let offset = view.contentOffset
            view.textStorage.beginEditing()
            view.textStorage.setAttributedString(attributed)
            view.textStorage.endEditing()
            view.selectedRange = selected
            view.contentOffset = offset
        }
    }
}

// MARK: - SharpLab custom C# keyboard

final class SharpKeyboardView: UIInputView {
    enum Mode: String { case en, ru, symbols, extra }
    enum Kind { case letter, symbol, bracket, oper, action, danger, accent, mode }

    private let theme: IDETheme
    private let scale: Double
    private let radius: Double
    private let intensity: Double
    private let animations: Bool
    private let landscape: Bool
    private let onInsert: (String) -> Void
    private let onDelete: () -> Void
    private let onDeleteWord: () -> Void
    private let onMove: (Int, Int) -> Void
    private let onHide: () -> Void
    private let onRun: () -> Void
    private let shiftSpaceLanguageEnabled: Bool
    private let shiftAsCapsEnabled: Bool
    private let onToggleLanguage: () -> Void
    private let onCapsToggle: () -> Void
    private let onLanguageChanged: (String) -> Void

    private var mode: Mode = .en {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "sharplab.keyboard.mode")
            if mode == .en || mode == .ru {
                UserDefaults.standard.set(mode.rawValue, forKey: "sharplab.keyboard.language")
                onLanguageChanged(mode.rawValue)
            }
        }
    }
    private var shifted = false
    private var capsLocked = false
    private var lastShiftTap = Date.distantPast
    private var backspaceTimer: Timer?
    private var suppressTap: Set<ObjectIdentifier> = []
    private var previousMode: Mode = Mode(rawValue: UserDefaults.standard.string(forKey: "sharplab.keyboard.previousMode") ?? "") ?? .en {
        didSet { UserDefaults.standard.set(previousMode.rawValue, forKey: "sharplab.keyboard.previousMode") }
    }
    private let stack = UIStackView()
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    static func contentHeight(scale: Double, landscape: Bool) -> CGFloat {
        let base: CGFloat = landscape ? 160 : 224
        let scaled = (base * CGFloat(scale / 0.92)).rounded()
        return landscape ? min(184, max(128, scaled)) : min(272, max(168, scaled))
    }
    private var contentHeight: CGFloat { Self.contentHeight(scale: scale, landscape: landscape) }
    private var targetHeight: CGFloat { contentHeight + safeAreaInsets.bottom }
    private var stripHeight: CGFloat { landscape ? 22 : 26 }
    private var rowHeight: CGFloat { (contentHeight - 26 - stripHeight) / 4 }

    init(theme: IDETheme, scale: Double, radius: Double, intensity: Double, animations: Bool, landscape: Bool,
         onInsert: @escaping (String) -> Void, onDelete: @escaping () -> Void, onDeleteWord: @escaping () -> Void,
         onMove: @escaping (Int, Int) -> Void, onHide: @escaping () -> Void, onRun: @escaping () -> Void,
         language: String = "en", capsLocked: Bool = false,
         shiftSpaceLanguageEnabled: Bool = true, shiftAsCapsEnabled: Bool = true,
         onToggleLanguage: @escaping () -> Void = {}, onCapsToggle: @escaping () -> Void = {},
         onLanguageChanged: @escaping (String) -> Void = { _ in }) {
        self.theme = theme
        self.scale = scale
        self.radius = radius
        self.intensity = intensity
        self.animations = animations
        self.landscape = landscape
        self.onInsert = onInsert
        self.onDelete = onDelete
        self.onDeleteWord = onDeleteWord
        self.onMove = onMove
        self.onHide = onHide
        self.onRun = onRun
        self.shiftSpaceLanguageEnabled = shiftSpaceLanguageEnabled
        self.shiftAsCapsEnabled = shiftAsCapsEnabled
        self.onToggleLanguage = onToggleLanguage
        self.onCapsToggle = onCapsToggle
        self.onLanguageChanged = onLanguageChanged
        self.capsLocked = capsLocked
        self.shifted = capsLocked
        let savedMode = Mode(rawValue: UserDefaults.standard.string(forKey: "sharplab.keyboard.mode") ?? "") ?? .en
        if (savedMode == .en || savedMode == .ru), savedMode.rawValue != language {
            self.mode = Mode(rawValue: language) ?? .en
        } else {
            self.mode = savedMode
        }
        let screen = UIScreen.main.bounds
        super.init(frame: CGRect(x: 0, y: 0, width: landscape ? max(screen.width, screen.height) : min(screen.width, screen.height), height: 236), inputViewStyle: .keyboard)
        allowsSelfSizing = true
        frame.size.height = targetHeight
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        clipsToBounds = true
        backgroundColor = theme.panel.mixed(with: theme.bg, amount: 0.35).ui
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: -3)
        stack.axis = .vertical
        stack.spacing = 4
        stack.distribution = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 5),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -5)
        ])
        rebuild()
        haptic.prepare()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: targetHeight)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window {
            frame.size.width = window.bounds.width
            frame.size.height = targetHeight
            invalidateIntrinsicContentSize()
        } else {
            backspaceTimer?.invalidate()
            backspaceTimer = nil
        }
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        frame.size.height = targetHeight
        invalidateIntrinsicContentSize()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if abs(frame.size.height - targetHeight) > 1, window != nil {
            frame.size.height = targetHeight
        }
    }

    private func color(_ kind: Kind) -> UIColor {
        let base: RGB
        switch kind {
        case .letter: base = theme.panel.mixed(with: theme.base, amount: theme.dark ? 0.10 : 0.04)
        case .symbol: base = theme.op.mixed(with: theme.panel, amount: 0.72)
        case .bracket: base = theme.accent.mixed(with: theme.panel, amount: 0.68)
        case .oper: base = theme.number.mixed(with: theme.panel, amount: 0.72)
        case .action: base = theme.panel.mixed(with: theme.base, amount: 0.16)
        case .danger: base = RGB(0xFF453A).mixed(with: theme.panel, amount: 0.68)
        case .accent: base = theme.accent
        case .mode: base = theme.keyword.mixed(with: theme.panel, amount: 0.62)
        }
        if intensity < 1 {
            return base.mixed(with: theme.panel, amount: (1 - intensity) * 0.7).ui
        }
        return base.ui
    }

    private var onAccent: UIColor {
        let accent = theme.accent
        let luminance = 0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b
        return luminance > 0.45 ? .black : .white
    }

    private func titleColor(_ kind: Kind) -> UIColor {
        switch kind {
        case .accent: return onAccent
        case .symbol: return theme.op.ui
        case .bracket: return theme.accent.ui
        case .oper: return theme.number.ui
        case .danger: return RGB(0xFF6B61).ui
        case .mode: return theme.keyword.ui
        default: return theme.base.ui
        }
    }

    private func suppressNextTap(_ view: UIView?) {
        guard let view else { return }
        suppressTap.insert(ObjectIdentifier(view))
    }

    private func makeKey(_ title: String, kind: Kind, weight: CGFloat = 1, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(titleColor(kind), for: .normal)
        button.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: landscape ? 13 : 15, weight: kind == .letter ? .medium : .semibold)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.6
        button.backgroundColor = color(kind)
        button.layer.cornerRadius = CGFloat(radius)
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = theme.dark ? 0.35 : 0.18
        button.layer.shadowRadius = 2
        button.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        button.accessibilityLabel = title
        button.tag = Int(weight * 100)
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self else { return }
            // A long-press or swipe already inserted its alternate; the
            // touch-up that follows must not insert the plain key too.
            if let button, self.suppressTap.contains(ObjectIdentifier(button)) {
                self.suppressTap.remove(ObjectIdentifier(button))
                return
            }
            if [";", "{ }", "( )", "[ ]", "⏎", "▶ Пуск"].contains(title) {
                self.haptic.impactOccurred(intensity: 0.55)
            }
            if self.animations && !UIAccessibility.isReduceMotionEnabled, let button {
                UIView.animate(withDuration: 0.07, animations: {
                    button.transform = CGAffineTransform(scaleX: 0.93, y: 0.90)
                    button.alpha = 0.82
                }) { _ in
                    UIView.animate(withDuration: 0.13, delay: 0, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.6) {
                        button.transform = .identity
                        button.alpha = 1
                    }
                }
            }
            action()
        }, for: .touchUpInside)
        return button
    }

    private func row(_ keys: [UIButton], height: CGFloat) -> UIStackView {
        let row = UIStackView(arrangedSubviews: keys)
        row.axis = .horizontal
        row.spacing = 4
        row.distribution = .fill
        row.heightAnchor.constraint(equalToConstant: height).isActive = true
        if let first = keys.first {
            let baseWeight = max(0.1, CGFloat(first.tag) / 100.0)
            for key in keys.dropFirst() {
                let weight = CGFloat(key.tag) / 100.0
                key.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: weight / baseWeight).isActive = true
            }
        }
        return row
    }

    private func letterRow(_ letters: String, extra: [UIButton] = []) -> UIStackView {
        var keys: [UIButton] = []
        for ch in letters {
            let raw = String(ch)
            let title = shifted ? raw.uppercased() : raw
            let key = makeKey(title, kind: .letter) { [weak self] in
                guard let self else { return }
                self.onInsert(self.shifted ? raw.uppercased() : raw)
                if self.shifted && !self.capsLocked {
                    self.shifted = false
                    self.rebuild()
                }
            }
            let long = UILongPressGestureRecognizer(target: self, action: #selector(letterLongPressed(_:)))
            long.minimumPressDuration = 0.38
            key.accessibilityIdentifier = raw
            key.addGestureRecognizer(long)
            keys.append(key)
        }
        keys.append(contentsOf: extra)
        return row(keys, height: rowHeight)
    }

    @objc private func letterLongPressed(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let raw = recognizer.view?.accessibilityIdentifier else { return }
        suppressNextTap(recognizer.view)
        haptic.impactOccurred(intensity: 0.9)
        let alternates: [String: String] = ["a": "@", "s": "$", "d": "#", "f": "%", "g": "&", "h": "*", "j": "_", "k": "-", "l": "+", "q": "!", "w": "?", "e": "=", "r": "|", "t": "~", "y": "^", "u": "(", "i": ")", "o": "[", "p": "]", "z": "<", "x": ">", "c": "{", "v": "}", "b": "/", "n": "\\", "m": ":", "х": "ъ", "е": "ё"]
        let alternate = alternates[raw] ?? raw.uppercased()
        onInsert(shifted || capsLocked ? alternate.uppercased() : alternate)
    }

    private func symbolStrip() -> UIStackView {
        // Portrait: 11 wide keys instead of 21 unreadable ones; operators
        // live in the Код/Ещё layers. Landscape has room for all 21.
        let symbols: [(String, Kind, String)] = landscape ? [
            (";", .accent, ";"), (".", .symbol, "."), (",", .symbol, ","),
            ("{ }", .bracket, "{}"), ("( )", .bracket, "()"), ("[ ]", .bracket, "[]"),
            ("=", .oper, "="), ("=>", .oper, "=>"), ("==", .oper, "=="), ("!=", .oper, "!="),
            ("&&", .oper, "&&"), ("||", .oper, "||"), ("!", .oper, "!"),
            ("+", .oper, "+"), ("-", .oper, "-"), ("*", .oper, "*"), ("/", .oper, "/"),
            ("_", .symbol, "_"), ("\"", .symbol, "\""), ("'", .symbol, "'"), (":", .symbol, ":")
        ] : [
            (";", .accent, ";"), (".", .symbol, "."), (",", .symbol, ","),
            ("{ }", .bracket, "{}"), ("( )", .bracket, "()"), ("[ ]", .bracket, "[]"),
            ("=", .oper, "="), ("_", .symbol, "_"), ("\"", .symbol, "\""),
            (":", .symbol, ":"), ("=>", .oper, "=>")
        ]
        let swipeLabels: [String: String] = [";": "↵", "=": "==", "!": "!=", ".": "?.", "/": "//", "+": "++", "-": "--", "'": "\""]
        let keys = symbols.map { item in
            let key = makeKey(item.0, kind: item.1) { [weak self] in self?.onInsert(item.2) }
            key.accessibilityIdentifier = item.2
            if let swipeLabel = swipeLabels[item.2] {
                let label = UILabel()
                label.text = swipeLabel
                label.font = UIFont.monospacedSystemFont(ofSize: 8, weight: .semibold)
                label.textColor = theme.comment.ui
                label.translatesAutoresizingMaskIntoConstraints = false
                key.addSubview(label)
                NSLayoutConstraint.activate([
                    label.topAnchor.constraint(equalTo: key.topAnchor, constant: 1),
                    label.trailingAnchor.constraint(equalTo: key.trailingAnchor, constant: -3)
                ])
                key.accessibilityHint = "Свайп вверх: \(swipeLabel)"
            }
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(symbolSwipedUp(_:)))
            swipe.direction = .up
            key.addGestureRecognizer(swipe)
            return key
        }
        return row(keys, height: stripHeight)
    }

    @objc private func symbolSwipedUp(_ recognizer: UISwipeGestureRecognizer) {
        guard let raw = recognizer.view?.accessibilityIdentifier else { return }
        suppressNextTap(recognizer.view)
        haptic.impactOccurred(intensity: 0.7)
        let alternates: [String: String] = ["=": "==", "!": "!=", ".": "?.", ",": ":", "{}": "{\n    \n}", "()": "{\n    \n}", "[]": "<>", "=>": "==", "&&": "||", "+": "++", "-": "--", "*": "*=", "/": "//", "_": "__", "\"": "\"\"", "'": "\"", ":": "::", ";": ";\n"]
        onInsert(alternates[raw] ?? raw)
    }

    private func bottomRow() -> UIStackView {
        let modeTitle: String
        switch mode {
        case .en: modeTitle = "Код"
        case .symbols: modeTitle = "Рус"
        case .ru: modeTitle = "Лат"
        case .extra: modeTitle = "Назад"
        }
        let modeKey = makeKey(modeTitle, kind: .mode, weight: 1.15) { [weak self] in
            guard let self else { return }
            switch self.mode {
            case .en: self.mode = .symbols
            case .symbols: self.mode = .ru
            case .ru: self.mode = .en
            case .extra: self.mode = self.previousMode
            }
            self.rebuild()
        }
        modeKey.accessibilityHint = "Долгое нажатие: слой Ещё"
        let modeLong = UILongPressGestureRecognizer(target: self, action: #selector(modeLongPressed(_:)))
        modeLong.minimumPressDuration = 0.42
        modeKey.addGestureRecognizer(modeLong)
        let tabKey = makeKey("Tab", kind: .action, weight: 1.1) { [weak self] in self?.onInsert("    ") }
        let spaceKey = makeKey("пробел · свайп = курсор", kind: .letter, weight: landscape ? 4.2 : 2.6) { [weak self] in
            guard let self else { return }
            // Temporary Shift + Space switches language inside SharpLab.
            // With Caps locked, Space stays a space.
            if self.shiftSpaceLanguageEnabled, self.shifted, !self.capsLocked {
                self.shifted = false
                self.onToggleLanguage()
                self.rebuild()
                return
            }
            self.onInsert(" ")
        }
        spaceKey.titleLabel?.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(spacePanned(_:)))
        spaceKey.addGestureRecognizer(pan)
        let left = makeKey("←", kind: .action, weight: 0.85) { [weak self] in self?.onMove(-1, 0) }
        let right = makeKey("→", kind: .action, weight: 0.85) { [weak self] in self?.onMove(1, 0) }
        let up = makeKey("↑", kind: .action, weight: 0.85) { [weak self] in self?.onMove(0, -1) }
        let down = makeKey("↓", kind: .action, weight: 0.85) { [weak self] in self?.onMove(0, 1) }
        let hide = makeKey("⌨︎↓", kind: .action, weight: 0.95) { [weak self] in self?.onHide() }
        let run = makeKey("▶ Пуск", kind: .accent, weight: 1.35) { [weak self] in self?.onRun() }
        let enter = makeKey("⏎", kind: .accent, weight: 1.15) { [weak self] in self?.onInsert("\n") }
        return row(landscape ? [modeKey, tabKey, spaceKey, left, right, up, down, hide, enter] : [modeKey, tabKey, spaceKey, left, right, up, down, hide, run, enter], height: rowHeight)
    }

    private var spaceAccumulator: CGFloat = 0
    @objc private func spacePanned(_ recognizer: UIPanGestureRecognizer) {
        let translation = recognizer.translation(in: self)
        if recognizer.state == .began { spaceAccumulator = 0 }
        let delta = translation.x - spaceAccumulator
        let step: CGFloat = 11
        if abs(delta) >= step {
            suppressNextTap(recognizer.view)
            let chars = Int(delta / step)
            onMove(chars, 0)
            spaceAccumulator += CGFloat(chars) * step
            haptic.impactOccurred(intensity: 0.35)
        }
        if recognizer.state == .ended || recognizer.state == .cancelled {
            spaceAccumulator = 0
        }
    }

    private func rebuild() {
        suppressTap.removeAll()
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        stack.addArrangedSubview(symbolStrip())
        switch mode {
        case .en:
            stack.addArrangedSubview(letterRow("qwertyuiop"))
            stack.addArrangedSubview(letterRow("asdfghjkl"))
            let shift = makeKey(capsLocked ? "⇪•" : (shifted ? "⇪" : "⇧"), kind: shifted ? .accent : .action, weight: 1.35) { [weak self] in
                self?.shiftTapped()
            }
            let back = backspaceKey()
            stack.addArrangedSubview(row([shift] + letterButtons("zxcvbnm") + [back], height: rowHeight))
        case .ru:
            stack.addArrangedSubview(letterRow("йцукенгшщзх"))
            stack.addArrangedSubview(letterRow("фывапролджэ"))
            let shift = makeKey(capsLocked ? "⇪•" : (shifted ? "⇪" : "⇧"), kind: shifted ? .accent : .action, weight: 1.2) { [weak self] in
                self?.shiftTapped()
            }
            stack.addArrangedSubview(row([shift] + letterButtons("ячсмитьбю") + [backspaceKey()], height: rowHeight))
        case .symbols:
            stack.addArrangedSubview(letterRow("1234567890"))
            let row2 = ["!", "@", "#", "$", "%", "^", "&", "*", "(", ")"].map { symbol in
                makeKey(symbol, kind: .symbol) { [weak self] in self?.onInsert(symbol) }
            }
            stack.addArrangedSubview(row(row2, height: rowHeight))
            let row3 = ["-", "_", "=", "+", "[", "]", "{", "}", "|", "\\"].map { symbol in
                makeKey(symbol, kind: .oper) { [weak self] in self?.onInsert(symbol) }
            }
            stack.addArrangedSubview(row(row3 + [backspaceKey()], height: rowHeight))
        case .extra:
            let operators = ["++", "--", "+=", "-=", "*=", "/=", "%=", "??=", "?.", "::"].map { symbol in
                makeKey(symbol, kind: .oper) { [weak self] in self?.onInsert(symbol) }
            }
            stack.addArrangedSubview(row(operators, height: rowHeight))
            let directives = ["#if", "#region", "//", "///", "/*", "*/", "\\n", "\\t", "\\\"", "$"].map { symbol in
                makeKey(symbol, kind: .symbol) { [weak self] in self?.onInsert(symbol) }
            }
            stack.addArrangedSubview(row(directives, height: rowHeight))
            let snippets: [(String, String)] = [
                ("cw", "Console.WriteLine();"), ("if", "if () {\n    \n}"),
                ("for", "for (int i = 0; i < 10; i++) {\n    \n}"),
                ("fore", "foreach (var item in items) {\n    \n}"),
                ("while", "while () {\n    \n}"), ("prop", "public int  { get; set; }"),
                ("cls", "class \n{\n    \n}"), ("try", "try {\n    \n} catch (Exception ex) {\n    \n}")
            ]
            let snippetKeys = snippets.map { item in
                let key = makeKey(item.0, kind: .mode) { [weak self] in self?.onInsert(item.1) }
                key.accessibilityLabel = "Сниппет \(item.0)"
                return key
            }
            stack.addArrangedSubview(row(snippetKeys + [backspaceKey()], height: rowHeight))
        }
        stack.addArrangedSubview(bottomRow())
    }

    @objc private func modeLongPressed(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, mode != .extra else { return }
        suppressNextTap(recognizer.view)
        previousMode = mode
        mode = .extra
        haptic.impactOccurred(intensity: 0.7)
        rebuild()
    }

    private func shiftTapped() {
        if shiftAsCapsEnabled {
            // One tap on Shift is Caps, exactly like the physical key.
            // Temporary one-letter Shift is Shift+Space's partner state:
            // it is armed by tapping Shift while Caps is on is not needed;
            // language switching uses the armed state below.
            if capsLocked {
                capsLocked = false
                shifted = false
                onCapsToggle()
            } else if shifted {
                // Second tap while armed: this was a lone Shift, so Caps.
                shifted = false
                capsLocked = true
                shifted = true
                onCapsToggle()
            } else {
                // First tap arms temporary Shift so Shift+Space and
                // Shift+letter work; a quick second tap turns it into Caps,
                // and a lone tap becomes Caps after a short pause.
                shifted = true
                let armedAt = Date()
                lastShiftTap = armedAt
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { [weak self] in
                    guard let self, self.shifted, !self.capsLocked, self.lastShiftTap == armedAt else { return }
                    self.capsLocked = true
                    self.onCapsToggle()
                    self.rebuild()
                }
            }
            rebuild()
            return
        }
        let now = Date()
        if now.timeIntervalSince(lastShiftTap) < 0.35 {
            capsLocked.toggle()
            shifted = capsLocked
            onCapsToggle()
        } else if capsLocked {
            capsLocked = false
            shifted = false
            onCapsToggle()
        } else {
            shifted.toggle()
        }
        lastShiftTap = now
        rebuild()
    }

    private func letterButtons(_ letters: String) -> [UIButton] {
        letters.map { ch in
            let raw = String(ch)
            let title = shifted ? raw.uppercased() : raw
            let key = makeKey(title, kind: .letter) { [weak self] in
                guard let self else { return }
                self.onInsert(self.shifted ? raw.uppercased() : raw)
                if self.shifted && !self.capsLocked {
                    self.shifted = false
                    self.rebuild()
                }
            }
            let long = UILongPressGestureRecognizer(target: self, action: #selector(letterLongPressed(_:)))
            long.minimumPressDuration = 0.38
            key.accessibilityIdentifier = raw
            key.addGestureRecognizer(long)
            return key
        }
    }

    private func backspaceKey() -> UIButton {
        let key = makeKey("⌫", kind: .danger, weight: 1.35) { [weak self] in self?.onDelete() }
        let long = UILongPressGestureRecognizer(target: self, action: #selector(backspaceLongPressed(_:)))
        long.minimumPressDuration = 0.42
        key.addGestureRecognizer(long)
        key.accessibilityLabel = "Стереть, долгое нажатие стирает слово"
        return key
    }

    @objc private func backspaceLongPressed(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            suppressNextTap(recognizer.view)
            haptic.impactOccurred(intensity: 0.9)
            onDeleteWord()
            backspaceTimer?.invalidate()
            backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                    self?.onDelete()
                }
            }
        case .ended, .cancelled, .failed:
            backspaceTimer?.invalidate()
            backspaceTimer = nil
        default:
            break
        }
    }
}
