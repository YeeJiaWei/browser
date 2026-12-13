import Foundation

struct DeviceRequest: Equatable {
    static let deviceNames = ["iphone", "ipad", "desktop"]

    let mode: ResponsiveMode?

    // Reads device, width, height and orientation; returns nil when device is absent.
    static func parse(_ arguments: ToolArguments) throws -> DeviceRequest? {
        guard let raw = arguments.string("device") else {
            if arguments.values["device"] != nil { throw AgentError("device must be iphone, ipad or desktop.") }
            return nil
        }
        let size = try customSize(arguments)
        let orientation = try orientation(arguments)
        let preset: DevicePreset
        switch raw.trimmingCharacters(in: .whitespaces).lowercased() {
        case "iphone": preset = .iPhone
        case "ipad": preset = .iPad
        case "desktop":
            guard size != nil else { return DeviceRequest(mode: nil) }
            preset = .responsive
        default: throw AgentError("device must be iphone, ipad or desktop.")
        }
        return DeviceRequest(mode: ResponsiveMode(preset: preset, customSize: size, orientation: orientation))
    }

    // Reads width and height, which come together, as whole CSS px in the allowed range.
    private static func customSize(_ arguments: ToolArguments) throws -> DeviceSize? {
        let width = try side("width", arguments)
        let height = try side("height", arguments)
        switch (width, height) {
        case let (width?, height?): return DeviceSize(width: width, height: height)
        case (nil, nil): return nil
        default: throw AgentError("width and height must be given together.")
        }
    }

    // Reads one side, or nil when it is absent.
    private static func side(_ key: String, _ arguments: ToolArguments) throws -> Int? {
        guard let value = try arguments.optionalNumber(key) else { return nil }
        let range = DeviceSize.allowedSides
        guard value.rounded() == value, Double(range.lowerBound) ... Double(range.upperBound) ~= value else {
            throw AgentError("\(key) must be a whole number of CSS px from \(range.lowerBound) to \(range.upperBound).")
        }
        return Int(value)
    }

    // Reads the orientation, portrait when absent.
    private static func orientation(_ arguments: ToolArguments) throws -> DeviceOrientation {
        guard let raw = arguments.string("orientation") else { return .portrait }
        guard let orientation = DeviceOrientation(rawValue: raw.lowercased()) else {
            throw AgentError("orientation must be portrait or landscape.")
        }
        return orientation
    }
}
