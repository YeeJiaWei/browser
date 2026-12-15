import SwiftData

// The one database connection that every normal window, Settings and Passwords share.
@MainActor
final class OraStore {
    static let shared: OraStore? = try? OraStore()

    let container: ModelContainer
    let context: ModelContext

    private init() throws {
        container = try ModelConfiguration.createOraContainer(isPrivate: false)
        context = ModelContext(container)
    }
}
