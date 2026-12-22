import Foundation

/// A small text log on disk, written only while the user has switched it on.
/// It records what Snaply decided (a drag was seen, a window went to zone 2),
/// never what is in a window: no titles, no app names, no text.
public final class DiagnosticLog {
    public static var defaultURL: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/Snaply/snaply.log")
    }

    public let url: URL
    /// The file is started afresh beyond this size; the previous one is kept once, as `snaply.log.1`.
    public let maxBytes: Int
    public var isEnabled = false

    private let queue = DispatchQueue(label: "com.deverlabs.snaply.log")
    private let now: () -> Date
    private let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    public init(url: URL = DiagnosticLog.defaultURL, maxBytes: Int = 256 * 1024, now: @escaping () -> Date = Date.init) {
        self.url = url
        self.maxBytes = maxBytes
        self.now = now
    }

    public var previousURL: URL { url.appendingPathExtension("1") }

    /// The message is only built when logging is on.
    public func log(_ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        let line = formatter.string(from: now()) + " " + message().replacingOccurrences(of: "\n", with: " ") + "\n"
        queue.async { [self] in append(line) }
    }

    /// Waits for everything logged so far to be on disk.
    public func flush() {
        queue.sync {}
    }

    /// The last lines of the log, oldest first.
    public func tail(_ count: Int) -> [String] {
        flush()
        let files = [previousURL, url]
        let lines = files.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
            .flatMap { $0.split(separator: "\n").map(String.init) }
        return Array(lines.suffix(count))
    }

    public func removeFiles() {
        queue.sync {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: previousURL)
        }
    }

    private func append(_ line: String) {
        let manager = FileManager.default
        let size = (try? manager.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        if size + line.utf8.count > maxBytes {
            try? manager.removeItem(at: previousURL)
            try? manager.moveItem(at: url, to: previousURL)
        }
        if !manager.fileExists(atPath: url.path) {
            try? manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            manager.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }
}
