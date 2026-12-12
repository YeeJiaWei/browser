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

    // Returns a finite number argument, accepting numeric strings.
    func number(_ key: String) -> Double? {
        let value: Double? = switch values[key] {
        case let value as NSNumber: value.doubleValue
        case let value as String: Double(value.trimmingCharacters(in: .whitespaces))
        default: nil
        }
        return value?.isFinite == true ? value : nil
    }

    // Returns a finite number argument, nil when absent, and throws when it is present but not a finite number.
    func optionalNumber(_ key: String) throws -> Double? {
        guard values[key] != nil, !(values[key] is NSNull) else { return nil }
        guard let value = number(key) else { throw AgentError("\(key) must be a finite number.") }
        return value
    }

    // Returns a numeric array argument of an exact length.
    func numbers(_ key: String, count: Int) -> [Double]? {
        guard let items = values[key] as? [Any] else { return nil }
        let list = items.compactMap { ($0 as? NSNumber)?.doubleValue }.filter(\.isFinite)
        return list.count == count ? list : nil
    }

    // Returns the required tab_id argument.
    func tabID() throws -> Int {
        guard let number = number("tab_id"), number >= 1, number.rounded() == number, number < Double(Int.max) else {
            throw AgentError("tab_id is required (an integer from tabs_context or tabs_create).")
        }
        return Int(number)
    }
}
