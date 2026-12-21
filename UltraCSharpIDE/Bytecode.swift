import Foundation

// SharpLab local compiler front-end: C# expression -> bytecode -> stack VM.
// This is an interpreter for a supported subset. It is not JIT, does not
// generate native code, and does not load assemblies. Full Roslyn compilation
// with JIT runs only on the server, where JIT is allowed.

enum BytecodeInstruction: Equatable {
    case pushInt(Int)
    case pushDouble(Double)
    case pushBool(Bool)
    case loadVar(String)
    case storeVar(String)
    case add, subtract, multiply, divide, modulo
    case negate, not
    case equal, notEqual, less, lessOrEqual, greater, greaterOrEqual
    case and, or
    case jump(Int)
    case jumpIfFalse(Int)
    case jumpIfTrueKeep(Int)
    case jumpIfFalseKeep(Int)
}

struct BytecodeProgram {
    let instructions: [BytecodeInstruction]
    let source: String
}

enum BytecodeCompiler {
    static func compile(_ source: String) -> BytecodeProgram? {
        var parser = Parser(text: source)
        guard let instructions = parser.parseExpression(), parser.atEnd else { return nil }
        return BytecodeProgram(instructions: instructions, source: source)
    }

    private struct Parser {
        let chars: [Character]
        var position = 0
        init(text: String) { chars = Array(text) }
        var atEnd: Bool {
            mutating get { skipSpaces(); return position >= chars.count }
        }
        mutating func skipSpaces() {
            while position < chars.count && chars[position] == " " { position += 1 }
        }
        mutating func match(_ token: String) -> Bool {
            skipSpaces()
            let tokenChars = Array(token)
            guard position + tokenChars.count <= chars.count else { return false }
            for (offset, char) in tokenChars.enumerated() where chars[position + offset] != char {
                return false
            }
            position += tokenChars.count
            return true
        }
        mutating func parseExpression() -> [BytecodeInstruction]? { parseOr() }
        mutating func parseOr() -> [BytecodeInstruction]? {
            guard var left = parseAnd() else { return nil }
            while match("||") {
                guard let right = parseAnd() else { return nil }
                // Short-circuit: a true left side stays on the stack and
                // jumps over the right side without evaluating it.
                let jumpIndex = left.count
                left.append(.jumpIfTrueKeep(0))
                left += right
                left[jumpIndex] = .jumpIfTrueKeep(left.count)
            }
            return left
        }
        mutating func parseAnd() -> [BytecodeInstruction]? {
            guard var left = parseComparison() else { return nil }
            while match("&&") {
                guard let right = parseComparison() else { return nil }
                let jumpIndex = left.count
                left.append(.jumpIfFalseKeep(0))
                left += right
                left[jumpIndex] = .jumpIfFalseKeep(left.count)
            }
            return left
        }
        mutating func parseComparison() -> [BytecodeInstruction]? {
            guard var left = parseAdditive() else { return nil }
            for (token, instruction) in [("==", BytecodeInstruction.equal), ("!=", .notEqual),
                                         ("<=", .lessOrEqual), (">=", .greaterOrEqual),
                                         ("<", .less), (">", .greater)] {
                if match(token) {
                    guard let right = parseAdditive() else { return nil }
                    left += right + [instruction]
                    return left
                }
            }
            return left
        }
        mutating func parseAdditive() -> [BytecodeInstruction]? {
            guard var left = parseMultiplicative() else { return nil }
            while true {
                if match("+") {
                    guard let right = parseMultiplicative() else { return nil }
                    left += right + [.add]
                } else if match("-") {
                    guard let right = parseMultiplicative() else { return nil }
                    left += right + [.subtract]
                } else { return left }
            }
        }
        mutating func parseMultiplicative() -> [BytecodeInstruction]? {
            guard var left = parseUnary() else { return nil }
            while true {
                if match("*") {
                    guard let right = parseUnary() else { return nil }
                    left += right + [.multiply]
                } else if match("/") {
                    guard let right = parseUnary() else { return nil }
                    left += right + [.divide]
                } else if match("%") {
                    guard let right = parseUnary() else { return nil }
                    left += right + [.modulo]
                } else { return left }
            }
        }
        mutating func parseUnary() -> [BytecodeInstruction]? {
            if match("-") {
                guard let value = parseUnary() else { return nil }
                return value + [.negate]
            }
            if match("!") {
                guard let value = parseUnary() else { return nil }
                return value + [.not]
            }
            return parsePrimary()
        }
        mutating func parsePrimary() -> [BytecodeInstruction]? {
            skipSpaces()
            guard position < chars.count else { return nil }
            let char = chars[position]
            if char == "(" {
                position += 1
                guard let value = parseExpression(), match(")") else { return nil }
                return value
            }
            if char.isNumber {
                var text = ""
                var dot = false
                while position < chars.count && (chars[position].isNumber || chars[position] == ".") {
                    if chars[position] == "." {
                        if dot { return nil }
                        dot = true
                    }
                    text.append(chars[position])
                    position += 1
                }
                if dot, let value = Double(text) { return [.pushDouble(value)] }
                if let value = Int(text) { return [.pushInt(value)] }
                return nil
            }
            if char.isLetter || char == "_" {
                var name = ""
                while position < chars.count && (chars[position].isLetter || chars[position].isNumber || chars[position] == "_") {
                    name.append(chars[position])
                    position += 1
                }
                if name == "true" { return [.pushBool(true)] }
                if name == "false" { return [.pushBool(false)] }
                return [.loadVar(name)]
            }
            return nil
        }
    }
}

enum BytecodeVM {
    static func run(_ program: BytecodeProgram, variables input: [String: Double]) -> Double? {
        var variables = input
        var stack: [Double] = []
        stack.reserveCapacity(program.instructions.count)
        var pc = 0
        var steps = 0
        while pc < program.instructions.count {
            steps += 1
            if steps > 200_000 { return nil }
            let instruction = program.instructions[pc]
            pc += 1
            switch instruction {
            case .pushInt(let value): stack.append(Double(value))
            case .pushDouble(let value): stack.append(value)
            case .pushBool(let value): stack.append(value ? 1 : 0)
            case .jump(let target):
                pc = target
            case .jumpIfFalse(let target):
                guard let value = stack.popLast() else { return nil }
                if value == 0 { pc = target }
            case .jumpIfTrueKeep(let target):
                guard let value = stack.last else { return nil }
                if value != 0 { pc = target } else { stack.removeLast() }
            case .jumpIfFalseKeep(let target):
                guard let value = stack.last else { return nil }
                if value == 0 { pc = target } else { stack.removeLast() }
            case .storeVar(let name):
                guard let value = stack.last else { return nil }
                variables[name] = value
            case .loadVar(let name):
                guard let value = variables[name] else { return nil }
                stack.append(value)
            case .negate:
                guard let value = stack.popLast() else { return nil }
                stack.append(-value)
            case .not:
                guard let value = stack.popLast() else { return nil }
                stack.append(value == 0 ? 1 : 0)
            case .add, .subtract, .multiply, .divide, .modulo,
                 .equal, .notEqual, .less, .lessOrEqual, .greater, .greaterOrEqual,
                 .and, .or:
                guard let right = stack.popLast(), let left = stack.popLast() else { return nil }
                switch instruction {
                case .add: stack.append(left + right)
                case .subtract: stack.append(left - right)
                case .multiply: stack.append(left * right)
                case .divide: stack.append(right == 0 ? 0 : left / right)
                case .modulo: stack.append(right == 0 ? 0 : left.truncatingRemainder(dividingBy: right))
                case .equal: stack.append(left == right ? 1 : 0)
                case .notEqual: stack.append(left != right ? 1 : 0)
                case .less: stack.append(left < right ? 1 : 0)
                case .lessOrEqual: stack.append(left <= right ? 1 : 0)
                case .greater: stack.append(left > right ? 1 : 0)
                case .greaterOrEqual: stack.append(left >= right ? 1 : 0)
                case .and: stack.append(left != 0 && right != 0 ? 1 : 0)
                case .or: stack.append(left != 0 || right != 0 ? 1 : 0)
                default: return nil
                }
            }
        }
        return stack.count == 1 ? stack[0] : nil
    }
}
