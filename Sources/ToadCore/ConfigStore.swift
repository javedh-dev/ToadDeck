import Foundation

/// JSON config at ~/Library/Application Support/ToadDeck/config.json (directory injectable for tests).
public struct ConfigStore {
    public let directory: URL
    public var fileURL: URL { directory.appendingPathComponent("config.json") }

    public static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ToadDeck", isDirectory: true)
    }

    public init(directory: URL = ConfigStore.defaultDirectory) { self.directory = directory }

    public func load() throws -> AppConfig {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return AppConfig() }
        return try JSONDecoder().decode(AppConfig.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ config: AppConfig) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(config).write(to: fileURL, options: .atomic)
    }

    /// Keeps a copy of a file we couldn't read, before it gets overwritten.
    public func backUp() {
        let copy = directory.appendingPathComponent("config.backup.json")
        try? FileManager.default.removeItem(at: copy)
        try? FileManager.default.copyItem(at: fileURL, to: copy)
    }
}
