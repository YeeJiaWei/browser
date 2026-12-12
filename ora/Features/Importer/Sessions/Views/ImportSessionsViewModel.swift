import Foundation
import OSLog

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "ImportSessions")

@MainActor
final class ImportSessionsViewModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case importing
        case finished(String)
        case failed(ImportError)
    }

    @Published var source: ImportSource = .chrome {
        didSet { if source != oldValue { reloadProfiles() } }
    }
    @Published var selectedProfileID: String?
    @Published var targetContainerID: UUID?
    @Published private(set) var profiles: [BrowserProfile] = []
    @Published private(set) var phase: Phase = .idle

    private let containers: [(id: UUID, name: String)]

    init(containers: [(id: UUID, name: String)], preselectedContainerID: UUID?) {
        self.containers = containers
        self.targetContainerID = preselectedContainerID ?? containers.first?.id
        reloadProfiles()
    }

    var canImport: Bool {
        phase != .importing && selectedProfileID != nil && targetContainerID != nil
    }

    // Lists the profiles of the chosen source and selects the first one.
    func reloadProfiles() {
        let source = source
        phase = .idle
        profiles = []
        selectedProfileID = nil
        Task {
            do {
                let found = try await Task.detached { try Self.loadProfiles(for: source) }.value
                guard source == self.source else { return }
                profiles = found
                selectedProfileID = found.first?.id
            } catch {
                guard source == self.source else { return }
                phase = .failed(error as? ImportError ?? .cookieFileMissing)
            }
        }
    }

    // Reads the cookies of the chosen profile and writes them into the target Space.
    func runImport() {
        guard canImport,
              let profile = profiles.first(where: { $0.id == selectedProfileID }),
              let target = containers.first(where: { $0.id == targetContainerID })
        else { return }
        phase = .importing
        Task {
            do {
                let cookies = try await Task.detached { try Self.loadCookies(in: profile) }.value
                let store = BrowserEngine.shared.makeProfile(identifier: target.id, isPrivate: false)
                    .dataStore.httpCookieStore
                let written = await CookieStoreWriter.write(cookies, into: store)
                logger.info("Imported \(written) cookies into a Space")
                phase = .finished("Imported \(written) cookies into \(target.name)")
            } catch {
                phase = .failed(error as? ImportError ?? .databaseUnreadable)
            }
        }
    }

    private nonisolated static func loadProfiles(for source: ImportSource) throws -> [BrowserProfile] {
        switch source {
        case .chrome: try ChromeProfileReader.profiles()
        case .safari: try SafariCookieReader.profiles()
        }
    }

    private nonisolated static func loadCookies(in profile: BrowserProfile) throws -> [ImportedCookie] {
        switch profile.source {
        case .chrome: try ChromeCookieReader().cookies(in: profile)
        case .safari: try SafariCookieReader.cookies(in: profile)
        }
    }
}
