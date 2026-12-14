import Foundation

struct EffectCalculator {
    private var numbers: [String] = []
    private var operators: [String] = []
    private var entry: String?
    private var finished = false
    private var failed = false
    // A result can start another expression, but only keyed numbers count toward the round.
    private var typedEntry: String?
    private var roundOperands: [String] = []
    private(set) var completedExpression: String?
    private var repeatOperation: (symbol: String, value: String)?
    private(set) var captured: [String] = []

    var display: String { failed ? "Error" : entry ?? numbers.last ?? "0" }
    var pendingOperator: String? { entry == nil ? operators.last : nil }
    var displayLine: String {
        guard !operators.isEmpty else { return Self.grouped(display) }
        return Self.expression(numbers, operators) + (entry.map(Self.grouped) ?? "")
    }

    private static func expression(_ values: [String], _ operations: [String]) -> String {
        values.enumerated().map { index, value in
            grouped(value) + (index < operations.count ? operations[index] : "")
        }.joined()
    }

    private static func grouped(_ raw: String) -> String {
        let unsigned = raw.hasPrefix("-") ? String(raw.dropFirst()) : raw
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        guard let first = parts.first, parts.count <= 2, first.allSatisfy(\.isNumber) else { return raw }
        var grouped = ""
        for (index, digit) in first.enumerated() {
            if index > 0 && (first.count - index).isMultiple(of: 3) { grouped.append(",") }
            grouped.append(digit)
        }
        if parts.count == 2 { grouped += "." + String(parts[1]) }
        return raw.hasPrefix("-") ? "−" + grouped : grouped
    }

    mutating func press(_ key: String, force: String? = nil, operandCount: Int = 3) {
        // Deliver each completed round once, including identical consecutive rounds.
        captured = []
        switch key {
        case "AC": self = Self()
        case "C", "⌫":
            if finished || failed { self = Self(); return }
            guard let previous = entry else { return }
            let shorter = key == "C" ? "" : String(previous.dropLast())
            let cleared = shorter.isEmpty || shorter == "-"
            entry = cleared ? "0" : shorter
            if typedEntry != nil { typedEntry = cleared ? nil : shorter }
        case "+", "−", "×", "÷": selectOperator(key)
        case "=": evaluate(force: force, operandCount: operandCount)
        case "+/−", "±":
            if failed { self = Self() }
            if finished { continueRound(keepingResult: true) }
            entry = Self.toggledSign(entry ?? "0")
            typedEntry = typedEntry.map(Self.toggledSign)
        case "%":
            if finished { continueRound(keepingResult: true) }
            guard let entry, var value = Self.decimal(entry) else { return }
            value /= 100
            // Basic Calculator treats additive percentages as a percentage of the subtotal.
            if let symbol = operators.last, symbol == "+" || symbol == "−",
               let base = Self.total(numbers, Array(operators.dropLast())) {
                value *= base
            }
            guard let result = Self.string(value) else { showError(); return }
            self.entry = result
        case ".", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
            if finished || failed { continueRound(keepingResult: false) }
            let current = entry ?? "0"
            guard current.count < 32 else { return }
            if key == "." {
                guard !current.contains(".") else { return }
                entry = current + "."
            } else if current == "0" || current == "-0" {
                entry = (current.hasPrefix("-") ? "-" : "") + key
            } else {
                entry = current + key
            }
            typedEntry = entry
        default: break
        }
    }

    private static func toggledSign(_ value: String) -> String {
        value.hasPrefix("-") ? String(value.dropFirst()) : "-" + value
    }

    private mutating func continueRound(keepingResult: Bool) {
        if !keepingResult { entry = nil }
        completedExpression = nil
        repeatOperation = nil
        failed = false
        finished = false
    }

    private mutating func commitEntry() {
        guard let entry else { return }
        numbers.append(entry)
        self.entry = nil
        if let typedEntry {
            roundOperands.append(typedEntry)
            self.typedEntry = nil
        }
    }

    private mutating func selectOperator(_ symbol: String) {
        if failed { return }
        if finished { continueRound(keepingResult: true) }
        if entry != nil {
            commitEntry()
            operators.append(symbol)
        } else if !operators.isEmpty {
            operators[operators.count - 1] = symbol
        } else {
            numbers = ["0"]
            operators = [symbol]
        }
    }

    private mutating func finishRoundIfReady(operandCount: Int) {
        guard roundOperands.count >= operandCount else { return }
        defer { roundOperands.removeAll() }
        guard (1...99).contains(operandCount), roundOperands.count == operandCount else { return }
        let canonical = roundOperands.compactMap { Self.decimal($0).flatMap(Self.string) }
        guard canonical.count == operandCount, canonical.allSatisfy({ $0.utf8.count <= 32 }) else { return }
        captured = canonical
    }

    private mutating func evaluate(force: String?, operandCount: Int) {
        if failed { return }
        if finished {
            guard let op = repeatOperation else { return }
            guard let value = Self.total([display, op.value], [op.symbol]).flatMap(Self.string) else { showError(); return }
            completedExpression = Self.expression([display, op.value], [op.symbol])
            entry = value
            return
        }
        if entry != nil { commitEntry() }
        else if !operators.isEmpty { operators.removeLast() }
        guard !numbers.isEmpty else { return }
        guard let actual = Self.total(numbers, operators).flatMap(Self.string) else { showError(); return }
        finishRoundIfReady(operandCount: operandCount)
        completedExpression = Self.expression(numbers, operators)
        if let symbol = operators.last, let value = numbers.last { repeatOperation = (symbol, value) }
        if !captured.isEmpty, let force, Self.decimal(force) != nil {
            entry = force
        } else {
            entry = actual
        }
        finished = true
        numbers.removeAll()
        operators.removeAll()
    }

    private mutating func showError() {
        self = Self()
        failed = true
    }

    private static func decimal(_ text: String) -> Decimal? {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func string(_ number: Decimal) -> String? {
        number.isNaN ? nil : NSDecimalNumber(decimal: number).stringValue
    }

    // Accumulate products and quotients before adding their signed terms.
    private static func total(_ values: [String], _ operations: [String]) -> Decimal? {
        guard values.count == operations.count + 1, let first = values.first,
              var term = decimal(first) else { return nil }
        var sum: Decimal = 0
        for (symbol, operand) in zip(operations, values.dropFirst()) {
            guard let next = decimal(operand) else { return nil }
            switch symbol {
            case "+": sum += term; term = next
            case "−": sum += term; term = -next
            case "×": term *= next
            case "÷":
                guard next != 0 else { return nil }
                term /= next
            default: return nil
            }
        }
        return sum + term
    }
}
