import Foundation

/// Reads and writes the JSON config. A file that cannot be parsed is never
/// overwritten: the caller keeps running on its previous config and the broken
/// file stays on disk for the user to fix.
public struct ConfigStore {
    public enum LoadResult: Equatable {
        /// No file yet; defaults are in use.
        case missing(Config)
        case loaded(Config)
        case invalid(message: String)
    }

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static var defaultURL: URL {
        let base =
            FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Snaply", isDirectory: true).appendingPathComponent("config.json")
    }

    public func load() -> LoadResult {
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing(Config()) }
        do {
            let data = try Data(contentsOf: url)
            return .loaded(try JSONDecoder().decode(Config.self, from: data).sanitized())
        } catch let error as DecodingError {
            return .invalid(message: ConfigStore.describe(error))
        } catch {
            return .invalid(message: error.localizedDescription)
        }
    }

    public func save(_ config: Config) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try ConfigStore.encode(config).write(to: url, options: .atomic)
    }

    /// Copies the current file aside, as `config.invalid-<timestamp>.json` next
    /// to it. Used before a file that could not be read is overwritten, so
    /// hand-made layouts in it are never lost. Returns the copy's location.
    @discardableResult
    public func backUpCurrentFile(now: Date = Date()) -> URL? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let folder = url.deletingLastPathComponent()
        let base = "config.invalid-\(formatter.string(from: now))"
        var target = folder.appendingPathComponent("\(base).json")
        var counter = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = folder.appendingPathComponent("\(base)-\(counter).json")
            counter += 1
        }
        do {
            try FileManager.default.copyItem(at: url, to: target)
            return target
        } catch {
            return nil
        }
    }

    public static func encode(_ config: Config) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(config)
    }

    static func describe(_ error: DecodingError) -> String {
        func path(_ context: DecodingError.Context) -> String {
            let joined = context.codingPath.map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }.joined(separator: ".")
            return joined.isEmpty ? "the top level" : joined
        }
        switch error {
        case .dataCorrupted(let context):
            let underlying = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
            return "Not valid JSON at \(path(context)): \(underlying ?? context.debugDescription)"
        case .typeMismatch(_, let context), .valueNotFound(_, let context):
            return "Wrong value at \(path(context)): \(context.debugDescription)"
        case .keyNotFound(let key, let context):
            return "Missing \"\(key.stringValue)\" at \(path(context))"
        @unknown default:
            return error.localizedDescription
        }
    }
}
