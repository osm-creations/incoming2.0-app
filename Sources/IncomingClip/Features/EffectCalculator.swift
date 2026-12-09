import Foundation

struct EffectCalculator {
    private var numbers: [String] = []
    private var operators: [String] = []
    private var entry: String?
    private var finished = false
    private var failed = false
    private var startsWithTypedNumber = true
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

    mutating func press(_ key: String, force: String? = nil) {
        switch key {
        case "AC": self = Self()
        case "C", "⌫":
            if finished || failed { self = Self(); return }
            guard let previous = entry else { return }
            let shorter = key == "C" ? "" : String(previous.dropLast())
            entry = shorter.isEmpty || shorter == "-" ? "0" : shorter
        case "+", "−", "×", "÷": selectOperator(key)
        case "=": evaluate(force: force)
        case "+/−", "±":
            if failed { self = Self() }
            if finished { beginWithResult() }
            let value = entry ?? "0"
            entry = value.hasPrefix("-") ? String(value.dropFirst()) : "-" + value
        case "%":
            if finished && !failed { beginWithResult() }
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
            if finished || failed { self = Self() }
            let current = entry ?? "0"
            guard current.count < 32 else { return }
            if key == "." {
                if !current.contains(".") { entry = current + "." }
            } else if current == "0" || current == "-0" {
                entry = (current.hasPrefix("-") ? "-" : "") + key
            } else {
                entry = current + key
            }
        default: break
        }
    }

    private mutating func beginWithResult() {
        let previous = display
        self = Self()
        entry = previous
        startsWithTypedNumber = false
    }

    private mutating func selectOperator(_ symbol: String) {
        if failed { return }
        if finished { beginWithResult() }
        if let entry {
            numbers.append(entry)
            operators.append(symbol)
            self.entry = nil
        } else if !operators.isEmpty {
            operators[operators.count - 1] = symbol
        } else {
            startsWithTypedNumber = false
            numbers = ["0"]
            operators = [symbol]
        }
        captured = addends(numbers, operators)
    }

    private func addends(_ values: [String], _ operations: [String]) -> [String] {
        guard startsWithTypedNumber, values.count <= 3, !operations.isEmpty,
              operations.allSatisfy({ $0 == "+" }) else { return [] }
        let canonical = values.compactMap { Self.decimal($0).flatMap(Self.string) }
        guard canonical.count == values.count, canonical.allSatisfy({ $0.utf8.count <= 32 }) else { return [] }
        return canonical
    }

    private mutating func evaluate(force: String?) {
        if failed { return }
        if finished {
            guard let op = repeatOperation else { return }
            guard let value = Self.total([display, op.value], [op.symbol]).flatMap(Self.string) else { showError(); return }
            completedExpression = Self.expression([display, op.value], [op.symbol])
            entry = value
            return
        }
        var values = numbers
        var operations = operators
        if let entry { values.append(entry) }
        else if !operations.isEmpty { operations.removeLast() }
        guard !values.isEmpty else { return }
        guard let actual = Self.total(values, operations).flatMap(Self.string) else { showError(); return }
        captured = addends(values, operations)
        completedExpression = Self.expression(values, operations)
        if let symbol = operations.last, let value = values.last { repeatOperation = (symbol, value) }
        if captured.count == 3, let force, Self.decimal(force) != nil {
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
