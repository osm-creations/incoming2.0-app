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
            ("4+5+", "7", "5", []),
            ("1+2=", "7", "3", []),
            ("1+2+3+4=", "7", "10", []),
            ("2+3×4=", "7", "7", ["2", "3", "4"]),
            ("2+3×4=", nil, "14", ["2", "3", "4"]),
            ("20÷2−3×2=", "7", "4", []),
            ("2.5×4=", "7", "10", []),
            ("0.1+0.2=", nil, "0.3", []),
            ("12±+2+3=", "7", "7", ["-12", "2", "3"]),
            ("5+12⌫+7=", "7", "7", ["5", "1", "7"]),
            ("1+3C2+3=", "7", "7", ["1", "2", "3"]),
            ("100+10%=", nil, "110", []),
            ("200+10%+5=", nil, "225", ["200", "10", "5"]),
            ("50×10%=", nil, "5", []),
            ("2+×5=", "7", "10", []),
            ("2+3==", nil, "8", []),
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
        // A marks the all-clear key. Collect events as the Clip does, one per press.
        let rounds: [(String, Int, String, [[String]])] = [
            ("9=", 1, "123456", [["9"]]),
            ("8÷2=", 3, "4", []),
            ("8÷2=×5=", 3, "123456", [["8", "2", "5"]]),
            ("8÷2=5=", 3, "123456", [["8", "2", "5"]]),
            ("8÷2==×5=", 3, "123456", [["8", "2", "5"]]),
            ("8÷2=±=×5=", 3, "123456", [["8", "2", "5"]]),
            ("8÷2=%=×5=", 3, "123456", [["8", "2", "5"]]),
            ("8÷2=×5==", 3, "617280", [["8", "2", "5"]]),
            ("8÷2=×5=8÷2=×5=", 3, "123456", [["8", "2", "5"], ["8", "2", "5"]]),
            ("3=2=1=", 3, "123456", [["3", "2", "1"]]),
            ("1+2=−3=÷4×5=", 5, "123456", [["1", "2", "3", "4", "5"]]),
            ("1+2+3×4=", 4, "123456", [["1", "2", "3", "4"]]),
            ("1+2+3×4=", 3, "15", []),
            ("1+2+3=4×5=", 2, "123456", [["4", "5"]]),
            ("2.5±÷.5=", 2, "123456", [["-2.5", "0.5"]]),
            ("2+3=+4÷0=", 4, "Error", []),
            ("2+3=+4÷0=5+6=", 4, "11", []),
            ("1+2=A3+4=", 3, "7", []),
            ("1+2+3⌫=", 3, "3", []),
            ("1+2+3C0=", 3, "123456", [["1", "2", "0"]]),
            ("1+2+3+", 3, "3", []),
            (String(repeating: "1+", count: 98) + "1=", 99, "123456", [Array(repeating: "1", count: 99)])
        ]
        for (keys, count, expected, captures) in rounds {
            var calculator = EffectCalculator()
            var events: [[String]] = []
            for key in keys {
                calculator.press(key == "A" ? "AC" : String(key), force: "123456", operandCount: count)
                if !calculator.captured.isEmpty {
                    precondition(key == "=", "Premature capture for \(keys)")
                    events.append(calculator.captured)
                }
            }
            precondition(calculator.display == expected, "\(keys): expected \(expected), got \(calculator.display)")
            precondition(events == captures, "\(keys): unexpected captures \(events)")
        }
        let displayCases: [(String, String, String?)] = [
            ("123+", "123+", nil),
            ("123+456+456", "123+456+456", nil),
            ("123+456+456=", "9,876", "123+456+456"),
            ("123+456+456=7", "7", nil),
            ("123+456+456=+7", "9,876+7", nil),
            ("12+×3", "12×3", nil),
            ("1234+5.", "1,234+5.", nil),
            ("5+6==", "17", "11+6"),
            ("1÷0=", "Error", nil)
        ]
        for (keys, primary, secondary) in displayCases {
            var calculator = EffectCalculator()
            for key in keys { calculator.press(String(key), force: "9876") }
            precondition(calculator.displayLine == primary, "Incorrect main line for \(keys)")
            precondition(calculator.completedExpression == secondary, "Incorrect upper line for \(keys)")
        }
        print("Passed \(displayCases.count) calculator display scenarios.")
        print("Passed \(cases.count) calculator scenarios.")
        print("Passed \(rounds.count) calculator round scenarios.")
    }
}
