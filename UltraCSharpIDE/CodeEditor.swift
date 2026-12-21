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
}

final class CodeTextView: UITextView {
    var onRunShortcut: () -> Void = {}
    var onSaveShortcut: () -> Void = {}
    var onFindShortcut: () -> Void = {}
    var onCommentShortcut: () -> Void = {}
    var onDuplicateShortcut: () -> Void = {}
    var onDeleteLineShortcut: () -> Void = {}

    override var keyCommands: [UIKeyCommand]? {
        [
            UIKeyCommand(title: "Пуск / Стоп", action: #selector(runShortcut), input: "r", modifierFlags: .command),
            UIKeyCommand(title: "Сохранить", action: #selector(saveShortcut), input: "s", modifierFlags: .command),
            UIKeyCommand(title: "Найти", action: #selector(findShortcut), input: "f", modifierFlags: .command),
            UIKeyCommand(title: "Комментарий", action: #selector(commentShortcut), input: "/", modifierFlags: .command),
            UIKeyCommand(title: "Дублировать строку", action: #selector(duplicateShortcut), input: "d", modifierFlags: .command),
            UIKeyCommand(title: "Удалить строку", action: #selector(deleteLineShortcut), input: "k", modifierFlags: [.command, .shift])
        ]
    }
    @objc private func runShortcut() { onRunShortcut() }
    @objc private func saveShortcut() { onSaveShortcut() }
    @objc private func findShortcut() { onFindShortcut() }
    @objc private func commentShortcut() { onCommentShortcut() }
    @objc private func duplicateShortcut() { onDuplicateShortcut() }
    @objc private func deleteLineShortcut() { onDeleteLineShortcut() }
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
    var onTextChanged: () -> Void
    var onCursorChanged: () -> Void = {}
    var onQuickInfo: (Int) -> Void = { _ in }
    var onScroll: (CGFloat) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> CodeTextView {
        let view = CodeTextView()
        view.delegate = context.coordinator
        view.backgroundColor = theme.bg.ui
        view.textColor = theme.base.ui
        view.tintColor = theme.accent.ui
        view.font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        view.autocapitalizationType = .none
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.textContainerInset = UIEdgeInsets(top: 12, left: 44, bottom: 80, right: 8)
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
        view.typingAttributes = [
            .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
            .foregroundColor: theme.base.ui
        ]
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
        view.tintColor = theme.accent.ui
        view.typingAttributes = [
            .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
            .foregroundColor: theme.base.ui
        ]
        // Highlight last: setting font/textColor after it would wipe
        // every token color back to monochrome base.
        context.coordinator.highlight(view)
        context.coordinator.textView = view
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
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: CodeEditor
        weak var textView: UITextView?
        private var keyboardSignature = ""
        private var highlightWork: DispatchWorkItem?
        private var lastHighlightKey = ""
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
                parent.onFontSize(min(22, parent.fontSize + 1))
                recognizer.scale = 1
            } else if recognizer.scale < 0.85 {
                parent.onFontSize(max(10, parent.fontSize - 1))
                recognizer.scale = 1
            }
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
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
                view.insertText(value)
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
                view.insertText(value)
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
                let cursor = min(view.selectedRange.location, ns.length)
                let lineRange = ns.lineRange(for: NSRange(location: cursor, length: 0))
                let line = ns.substring(with: lineRange)
                let newLine: String
                var cursorShift = 0
                if command == .indentLine {
                    newLine = "    " + line
                    cursorShift = 4
                } else if line.hasPrefix("    ") {
                    newLine = String(line.dropFirst(4))
                    cursorShift = -4
                } else if line.hasPrefix("\t") {
                    newLine = String(line.dropFirst())
                    cursorShift = -1
                } else {
                    newLine = line
                }
                if newLine != line {
                    view.text = ns.replacingCharacters(in: lineRange, with: newLine)
                    parent.text = view.text
                    view.selectedRange = NSRange(location: max(lineRange.location, min(cursor + cursorShift, (view.text as NSString).length)), length: 0)
                    highlight(view)
                    parent.onTextChanged()
                }
            case .selectLine:
                let ns = view.text as NSString
                let lineRange = ns.lineRange(for: NSRange(location: min(view.selectedRange.location, ns.length), length: 0))
                let length = lineRange.length > 0 && ns.substring(with: lineRange).hasSuffix("\n") ? lineRange.length - 1 : lineRange.length
                view.selectedRange = NSRange(location: lineRange.location, length: max(0, length))
                view.becomeFirstResponder()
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
            let signature = "\(parent.customKeyboard)|\(parent.theme.name)|\(parent.keyboardScale)|\(parent.keyRadius)|\(parent.intensity)|\(parent.animations)|\(parent.landscape)"
            guard signature != keyboardSignature else { return }
            keyboardSignature = signature
            if parent.customKeyboard {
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
                    onHide: { [weak self] in self?.textView?.resignFirstResponder() },
                    onRun: { [weak self] in self?.parent.onRun() }
                )
                view.inputAccessoryView = nil
            } else {
                view.inputView = nil
                view.inputAccessoryView = makeAccessory()
            }
            if view.isFirstResponder {
                view.reloadInputViews()
            }
        }

        private func keyboardInsert(_ text: String) {
            guard let view = textView else { return }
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
            if dy != 0 {
                moveLine(view, direction: dy)
            } else if dx != 0 {
                move(view, offset: dx)
            }
            view.scrollRangeToVisible(view.selectedRange)
        }

        func makeAccessory() -> UIView {
            let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 44))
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
                stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 6),
                stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -6),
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
                button.heightAnchor.constraint(equalToConstant: 32).isActive = true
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
                    .foregroundColor: base
                ]
            )
            let ns = view.text as NSString
            let cursorForKey = min(selected.location, ns.length)
            let lineForKey = ns.length == 0 ? 0 : ns.lineRange(for: NSRange(location: cursorForKey, length: 0)).location
            let bracketContext = cursorForKey > 0 && "()[]{}".contains(ns.substring(with: NSRange(location: cursorForKey - 1, length: 1))) ? cursorForKey : -1
            let highlightKey = "\(view.text.hashValue)|\(parent.fontSize)|\(parent.theme.name)|\(parent.intensity)|\(lineForKey)|\(bracketContext)|\(parent.errorRanges)"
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

    private var mode: Mode = Mode(rawValue: UserDefaults.standard.string(forKey: "sharplab.keyboard.mode") ?? "") ?? .en {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "sharplab.keyboard.mode") }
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
        let base: CGFloat = landscape ? 168 : 236
        let scaled = (base * CGFloat(scale / 0.92)).rounded()
        return landscape ? min(200, max(152, scaled)) : min(300, max(196, scaled))
    }
    private var contentHeight: CGFloat { Self.contentHeight(scale: scale, landscape: landscape) }
    private var targetHeight: CGFloat { contentHeight + safeAreaInsets.bottom }
    private var stripHeight: CGFloat { landscape ? 26 : 30 }
    private var rowHeight: CGFloat { (contentHeight - 32 - stripHeight) / 4 }

    init(theme: IDETheme, scale: Double, radius: Double, intensity: Double, animations: Bool, landscape: Bool,
         onInsert: @escaping (String) -> Void, onDelete: @escaping () -> Void, onDeleteWord: @escaping () -> Void,
         onMove: @escaping (Int, Int) -> Void, onHide: @escaping () -> Void, onRun: @escaping () -> Void) {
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
        stack.spacing = 5
        stack.distribution = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -6)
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
        button.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: landscape ? 14 : 16, weight: kind == .letter ? .medium : .semibold)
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
        row.spacing = 5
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
        let semicolonKey = makeKey(";", kind: .accent, weight: 1.05) { [weak self] in self?.onInsert(";") }
        semicolonKey.accessibilityLabel = "Точка с запятой"
        semicolonKey.accessibilityHint = "Свайп вверх: точка с запятой и новая строка"
        semicolonKey.accessibilityIdentifier = ";"
        let semicolonSwipe = UISwipeGestureRecognizer(target: self, action: #selector(symbolSwipedUp(_:)))
        semicolonSwipe.direction = .up
        semicolonKey.addGestureRecognizer(semicolonSwipe)
        let spaceKey = makeKey("пробел · свайп = курсор", kind: .letter, weight: landscape ? 4.2 : 2.6) { [weak self] in self?.onInsert(" ") }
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
        return row([modeKey, tabKey, semicolonKey, spaceKey, left, right, up, down, hide, run, enter], height: rowHeight)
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
        let now = Date()
        if now.timeIntervalSince(lastShiftTap) < 0.35 {
            capsLocked.toggle()
            shifted = capsLocked
        } else if capsLocked {
            capsLocked = false
            shifted = false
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
