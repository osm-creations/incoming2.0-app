import SwiftUI

struct CalculatorEffectView: View {
    let forceValue: String?
    let onCapture: ([String]) -> Void

    @State private var calculator = EffectCalculator()
    @State private var history = [HistoryEntry]()
    @State private var showsHistory = false

    private struct HistoryEntry: Identifiable {
        let id = UUID()
        let expression: String
        let result: String
    }

    private let rows = [
        ["⌫", "AC", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["+/−", "0", ".", "="]
    ]

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let compact = size.height < 450
            let gap: CGFloat = compact ? 5 : 8
            let bottom: CGFloat = compact ? 4 : 28
            let keyRatio: CGFloat = 90 / 93
            let heightBudget = (size.height - (compact ? 100 : 145) - bottom - gap * 4) / (5 * keyRatio)
            let side = max(1, min((size.width - 32 - gap * 3) / 4, heightBudget, 112))
            VStack(spacing: 0) {
                HStack {
                    Button { showsHistory = true } label: {
                        toolbarSymbol("clock")
                    }
                    .accessibilityLabel("History")
                    Spacer()
                    Menu {
                        Label("Basic", systemImage: "checkmark")
                        Button { UIPasteboard.general.string = calculator.display } label: {
                            Label("Copy Result", systemImage: "doc.on.doc")
                        }
                    } label: {
                        calculatorSymbol
                    }
                    .accessibilityLabel("Calculator options")
                }
                .font(.system(size: 20, weight: .medium))
                .padding(.horizontal, 4)
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    if !calculator.expression.isEmpty && calculator.expression != calculator.display {
                        Text(verbatim: calculator.expression.replacingOccurrences(of: " ", with: ""))
                            .font(.system(size: min(30, side * 0.36)))
                            .foregroundStyle(Color(white: 0.56))
                            .lineLimit(1)
                            .truncationMode(.head)
                    }
                    Text(verbatim: groupedDisplay)
                        .font(.system(size: min(86, side * 0.79), weight: .regular))
                        .minimumScaleFactor(0.24)
                        .allowsTightening(true)
                        .lineLimit(1)
                        .accessibilityLabel("Result " + calculator.display)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.bottom, gap)
                VStack(spacing: gap) {
                    ForEach(rows, id: \.self) { row in
                        HStack(spacing: gap) {
                            ForEach(row, id: \.self) { key in
                                keyButton(key, side: side)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, bottom)
            .frame(width: side * 4 + gap * 3, height: size.height)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showsHistory) {
            NavigationStack {
                Group {
                    if history.isEmpty {
                        ContentUnavailableView("No Calculations", systemImage: "clock")
                    } else {
                        List(history) { entry in
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(verbatim: entry.expression).foregroundStyle(.secondary)
                                Text(verbatim: entry.result).font(.title2)
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .textSelection(.enabled)
                        }
                    }
                }
                .navigationTitle("History")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showsHistory = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private func toolbarSymbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 22))
            .frame(width: 44, height: 44)
            .background(Color(white: 0.12), in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(0.08)) }
    }

    private var calculatorSymbol: some View {
        Canvas { context, _ in
            let outline = Path(roundedRect: CGRect(x: 1, y: 0.8, width: 14, height: 21),
                               cornerRadius: 2.5)
            context.stroke(outline, with: .color(.white), lineWidth: 1.6)
            context.fill(Path(roundedRect: CGRect(x: 3.1, y: 3, width: 9.8, height: 5),
                              cornerRadius: 1), with: .color(.white))
            for row in 0..<3 {
                for column in 0..<3 {
                    let point = CGRect(x: 3.1 + CGFloat(column) * 3.8,
                                       y: 10.3 + CGFloat(row) * 3.2, width: 2.3, height: 2.2)
                    context.fill(Path(ellipseIn: point), with: .color(.white))
                }
            }
        }
        .frame(width: 16, height: 23)
        .frame(width: 44, height: 44)
        .background(Color(white: 0.12), in: Circle())
        .overlay { Circle().strokeBorder(.white.opacity(0.08)) }
    }

    private var groupedDisplay: String {
        let raw = calculator.display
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

    private func keyButton(_ key: String, side: CGFloat) -> some View {
        let isOperator = ["÷", "×", "−", "+", "="].contains(key)
        let isFunction = ["AC", "⌫", "%"].contains(key)
        let selected = isOperator && calculator.pendingOperator == key
        let fill = isOperator ? Color(red: 1, green: 147 / 255, blue: 0)
            : Color(white: isFunction ? 97 / 255 : 53 / 255)

        return Button { apply(key) } label: {
            Group {
                switch key {
                case "⌫": Image(systemName: "delete.left")
                case "+/−": Image(systemName: "plus.forwardslash.minus")
                default: Text(verbatim: key)
                }
            }
            .font(.system(size: side * (key == "⌫" ? 0.35 : (isOperator || key == "%" ? 0.50 : 0.41)),
                          weight: .regular))
            .foregroundStyle(selected ? fill : Color.white)
            .frame(width: side, height: side * 90 / 93)
            .background(selected ? Color.white : fill, in: Capsule())
            .overlay { Capsule().strokeBorder(.white.opacity(0.06), lineWidth: 0.8) }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(keyLabel(key))
    }

    private func keyLabel(_ key: String) -> String {
        switch key {
        case "AC": return "All clear"
        case "⌫": return "Delete last digit"
        case "+/−": return "Change sign"
        case "%": return "Percent"
        case "÷": return "Divide"
        case "×": return "Multiply"
        case "−": return "Subtract"
        case "+": return "Add"
        case "=": return "Equals"
        case ".": return "Decimal point"
        default: return key
        }
    }

    private func apply(_ key: String) {
        let operands = calculator.captured
        let previousExpression = calculator.expression
        calculator.press(key, force: forceValue)
        if operands != calculator.captured {
            onCapture(calculator.captured)
        }
        if key == "=", !previousExpression.isEmpty, calculator.display != "Error" {
            let entry = HistoryEntry(expression: previousExpression, result: calculator.display)
            history.insert(entry, at: 0)
            if history.count > 50 { history.removeLast() }
        }
    }
}
