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

struct CodeEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var cursor: Int
    @Binding var command: EditorCommand?
    var fontSize: Double
    var dark: Bool
    var lineWrap: Bool
    var errorRanges: [(Int, Int, Bool)] = []
    var onTextChanged: () -> Void
    var onCursorChanged: () -> Void = {}
    var onQuickInfo: (Int) -> Void = { _ in }
    var onScroll: (CGFloat) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = dark ? UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1) : .systemBackground
        view.textColor = dark ? .white : .black
        view.tintColor = .systemGreen
        view.font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        view.autocapitalizationType = .none
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.textContainerInset = UIEdgeInsets(top: 12, left: 44, bottom: 80, right: 8)
        view.inputAccessoryView = context.coordinator.makeAccessory()
        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.longPressed(_:)))
        longPress.minimumPressDuration = 0.55
        longPress.delegate = context.coordinator
        view.addGestureRecognizer(longPress)
        view.text = text
        context.coordinator.highlight(view)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text {
            let selected = view.selectedRange
            view.text = text
            view.selectedRange = NSRange(location: min(selected.location, (text as NSString).length), length: 0)
            context.coordinator.highlight(view)
        }
        view.font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        view.backgroundColor = dark ? UIColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1) : .systemBackground
        view.textContainer.lineBreakMode = lineWrap ? .byWordWrapping : .byClipping
        view.textContainer.widthTracksTextView = lineWrap
        if let command {
            DispatchQueue.main.async {
                context.coordinator.execute(command, in: view)
                self.command = nil
            }
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: CodeEditor
        private var highlightWork: DispatchWorkItem?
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
            let dark = parent.dark
            func c(_ r: Double, _ g: Double, _ b: Double) -> UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
            let base = dark ? c(0.85, 0.87, 0.92) : c(0.12, 0.13, 0.18)
            let attributed = NSMutableAttributedString(
                string: view.text,
                attributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular),
                    .foregroundColor: base
                ]
            )
            let ns = view.text as NSString
            if ns.length > 200_000 {
                view.attributedText = attributed
                view.selectedRange = selected
                return
            }
            // Token layers, broad first, specific later. Strings/comments last.
            let layers: [(String, UIColor, Bool)] = [
                // punctuation
                (#"[\{\}\(\)\[\];,\.]"#, dark ? c(0.55,0.58,0.66) : c(0.42,0.45,0.52), false),
                // operators
                (#"\+\+|--|=>|==|!=|<=|>=|&&|\|\||\?\?|[+\-*/%=<>!&|?:]"#, dark ? c(0.45,0.85,0.95) : c(0.0,0.45,0.65), false),
                // local variables / parameters (camelCase identifiers)
                (#"\b[a-z_][A-Za-z0-9_]*\b"#, dark ? c(0.78,0.85,1.0) : c(0.10,0.25,0.65), false),
                // properties / fields after dot
                (#"(?<=\.)[A-Z][A-Za-z0-9_]*"#, dark ? c(0.55,0.95,0.75) : c(0.0,0.55,0.35), false),
                // types / classes / interfaces (PascalCase)
                (#"\b[A-Z][A-Za-z0-9_]*\b"#, dark ? c(0.35,0.90,0.80) : c(0.0,0.50,0.50), true),
                // method calls and declarations
                (#"\b[A-Za-z_][A-Za-z0-9_]*(?=\s*\()"#, dark ? c(1.0,0.85,0.45) : c(0.65,0.42,0.0), true),
                // builtin types
                (#"\b(int|string|bool|double|float|long|short|byte|char|decimal|object|dynamic|uint|ulong|void|var)\b"#, dark ? c(0.30,0.80,1.0) : c(0.0,0.35,0.85), true),
                // keywords
                (#"\b(using|namespace|class|struct|interface|enum|record|static|public|private|protected|internal|sealed|abstract|virtual|override|readonly|const|return|if|else|for|foreach|while|do|new|async|await|try|catch|finally|throw|switch|case|default|break|continue|true|false|null|this|base|in|is|as|out|ref|params|get|set|init|event|delegate|operator|implicit|explicit|unchecked|checked|unsafe|lock|yield|when|where)\b"#, dark ? c(0.78,0.55,1.0) : c(0.50,0.10,0.85), true),
                // namespace / using names
                (#"(?<=using )[A-Za-z0-9_.]+"#, dark ? c(0.45,0.90,0.85) : c(0.0,0.55,0.50), false),
                (#"(?<=namespace )[A-Za-z0-9_.]+"#, dark ? c(0.45,0.90,0.85) : c(0.0,0.55,0.50), true),
                // attributes
                (#"\[[A-Z][A-Za-z0-9_]*(\([^\]]*\))?\]"#, dark ? c(1.0,0.65,0.85) : c(0.80,0.15,0.45), false),
                // numbers
                (#"\b\d[\d_]*(\.\d+)?([eE][+-]?\d+)?[fFdDmMuUlL]*\b|\b0[xX][0-9a-fA-F_]+\b"#, dark ? c(1.0,0.70,0.40) : c(0.85,0.40,0.0), false),
                // char literals
                (#"'(\\.|[^'\\])'"#, dark ? c(1.0,0.60,0.50) : c(0.85,0.25,0.10), false),
                // strings (incl. interpolated/verbatim prefixes)
                (#"[$@]*\"([^\"\\]|\\.)*\""#, dark ? c(0.65,0.95,0.55) : c(0.10,0.55,0.10), false),
                // interpolation holes inside strings
                (#"\{[^{}]+\}"#, dark ? c(1.0,0.85,0.45) : c(0.65,0.42,0.0), true),
                // preprocessor
                (#"^\s*#(if|else|endif|region|endregion|define|undef|pragma|nullable).*$"#, dark ? c(0.60,0.60,0.70) : c(0.45,0.45,0.55), false),
                // comments last so nothing inside is recolored
                (#"//.*$"#, dark ? c(0.45,0.55,0.45) : c(0.35,0.50,0.35), false),
                (#"/\*[\s\S]*?\*/"#, dark ? c(0.45,0.55,0.45) : c(0.35,0.50,0.35), false)
            ]
            for (pattern, color, bold) in layers {
                let regex: NSRegularExpression
                if let cached = Self.regexCache[pattern] {
                    regex = cached
                } else if let compiled = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) {
                    Self.regexCache[pattern] = compiled
                    regex = compiled
                } else { continue }
                for match in regex.matches(in: view.text, range: NSRange(location: 0, length: ns.length)) {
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
                value: dark ? UIColor.white.withAlphaComponent(0.06) : UIColor.black.withAlphaComponent(0.05),
                range: lineRange)
            // Matching bracket highlight
            if cursorLocation > 0 {
                let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}", ")": "(", "]": "[", "}": "{"]
                let textChars = Array(view.text)
                let index = min(cursorLocation - 1, textChars.count - 1)
                if index >= 0, let match = pairs[textChars[index]] {
                    let opening = "([{".contains(textChars[index])
                    var depth = 0
                    var scan = index
                    while scan >= 0 && scan < textChars.count {
                        if textChars[scan] == textChars[index] { depth += 1 }
                        if textChars[scan] == match {
                            depth -= 1
                            if depth == 0 {
                                let nsIndex = (String(textChars.prefix(scan)) as NSString).length
                                attributed.addAttribute(.backgroundColor, value: UIColor.systemGreen.withAlphaComponent(0.35),
                                    range: NSRange(location: nsIndex, length: 1))
                                break
                            }
                        }
                        scan += opening ? 1 : -1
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
