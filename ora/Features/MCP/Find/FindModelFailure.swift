import Foundation

enum FindModelFailure: Error, Equatable {
    case cliMissing
    case notLoggedIn
    case timedOut
    case failed
    case unusableOutput

    // Says in plain words why the description match did not run.
    var plainReason: String {
        switch self {
        case .cliMissing: "the claude command-line tool was not found on this Mac"
        case .notLoggedIn: "the claude command-line tool is not logged in"
        case .timedOut: "the model took longer than 45 seconds to answer"
        case .failed: "the claude command-line tool stopped with an error"
        case .unusableOutput: "the model gave an answer that Ora could not read"
        }
    }
}
