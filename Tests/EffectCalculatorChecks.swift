import Foundation

// Run with swiftc Sources/IncomingClip/Features/EffectCalculator.swift Tests/EffectCalculatorChecks.swift -o /tmp/check-calculator && /tmp/check-calculator.
@main
enum EffectCalculatorChecks {
    static func main() {
        let cases: [(String, String?, String, [String])] = [
            ("1+2+3=", "905", "905", ["1", "2", "3"]),
            ("1+2+3+=", "-52.5", "-52.5", ["1", "2", "3"]),
            ("1+2+3=", nil, "6", ["1", "2", "3"]),
            ("0+0+0=", "7", "7", ["0", "0", "0"]),
            ("+0+0=", "7", "0", []),
            ("4+5+", "7", "5", ["4", "5"]),
            ("1+2=", "7", "3", ["1", "2"]),
            ("1+2+3+4=", "7", "10", []),
            ("2+3×4=", "7", "14", []),
            ("20÷2−3×2=", "7", "4", []),
            ("2.5×4=", "7", "10", []),
            ("0.1+0.2=", nil, "0.3", ["0.1", "0.2"]),
            ("12±+2+3=", "7", "7", ["-12", "2", "3"]),
            ("5+12⌫+7=", "7", "7", ["5", "1", "7"]),
            ("1+3C2+3=", "7", "7", ["1", "2", "3"]),
            ("100+10%=", nil, "110", ["100", "10"]),
            ("50×10%=", nil, "5", []),
            ("2+×5=", "7", "10", []),
            ("2+3==", nil, "8", ["2", "3"]),
            ("7÷0=", nil, "Error", []),
            ("7÷0=5×2=", nil, "10", []),
            ("1+2+3=4", "7", "4", []),
            ("1+2+3=+2+3=", "7", "12", [])
        ]
        for (keys, force, expected, operands) in cases {
            var calculator = EffectCalculator()
            for key in keys { calculator.press(String(key), force: force) }
            precondition(calculator.display == expected, "\(keys): expected \(expected), got \(calculator.display)")
            precondition(calculator.captured == operands, "\(keys): unexpected operands \(calculator.captured)")
            calculator.press("AC")
            precondition(calculator.display == "0" && calculator.captured.isEmpty)
        }
        print("Passed \(cases.count) calculator scenarios.")
    }
}
