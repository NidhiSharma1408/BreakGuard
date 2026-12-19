import Foundation

public struct StateStore {
    public let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("state.json")
    }

    public static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BreakGuard", isDirectory: true)
    }

    /// Returns nil if there is no usable state. An unreadable file is kept
    /// alongside for inspection rather than overwritten.
    public func load() -> Session? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let session = try? JSONDecoder().decode(Session.self, from: data) { return session }
        let aside = url.deletingLastPathComponent().appendingPathComponent("state.unreadable.json")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return nil
    }

    public func save(_ session: Session) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(session).write(to: url, options: .atomic)
    }
}
