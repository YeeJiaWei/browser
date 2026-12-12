import Foundation

struct ToolArguments {
    let values: [String: Any]

    // Returns a string argument.
    func string(_ key: String) -> String? {
        values[key] as? String
    }

    // Returns a boolean argument, accepting "true" and "false" strings.
    func bool(_ key: String) -> Bool? {
        switch values[key] {
        case let value as Bool: value
        case let value as String: Bool(value.lowercased())
        default: nil
        }
    }

    // Returns a number argument, accepting numeric strings.
    func number(_ key: String) -> Double? {
        switch values[key] {
        case let value as NSNumber: value.doubleValue
        case let value as String: Double(value.trimmingCharacters(in: .whitespaces))
        default: nil
        }
    }

    // Returns the required tab_id argument.
    func tabID() throws -> Int {
        guard let number = number("tab_id"), number >= 1, number.rounded() == number, number < Double(Int.max) else {
            throw AgentError("tab_id is required (an integer from tabs_context or tabs_create).")
        }
        return Int(number)
    }
}
