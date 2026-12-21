import Foundation

/// Calls back when the config file changes on disk, however it was saved.
///
/// Editors save in two ways. Some replace the file (write a new one, rename it
/// over the old), which shows up as a change to the folder. Others write into
/// the existing file, which the folder does not report. So both the folder and
/// the file are watched, and the file watch is renewed after every change
/// because a replaced file is a different file.
public final class ConfigWatcher {
    private let url: URL
    private let queue: DispatchQueue
    private let debounce: TimeInterval
    private let onChange: () -> Void
    private var folderSource: DispatchSourceFileSystemObject?
    private var fileSource: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?

    public init(url: URL, queue: DispatchQueue = .main, debounce: TimeInterval = 0.25, onChange: @escaping () -> Void) {
        self.url = url
        self.queue = queue
        self.debounce = debounce
        self.onChange = onChange
    }

    deinit { stop() }

    public func start() {
        stop()
        let folder = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        folderSource = makeSource(path: folder.path, events: .write)
        watchFile()
    }

    public func stop() {
        pending?.cancel()
        pending = nil
        folderSource?.cancel()
        folderSource = nil
        fileSource?.cancel()
        fileSource = nil
    }

    private func watchFile() {
        fileSource?.cancel()
        fileSource = makeSource(path: url.path, events: [.write, .extend, .delete, .rename])
    }

    private func makeSource(path: String, events: DispatchSource.FileSystemEvent) -> DispatchSourceFileSystemObject? {
        let descriptor = open(path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: events, queue: queue)
        source.setEventHandler { [weak self] in self?.changed() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        return source
    }

    /// Saves often arrive as a burst of events; report them once, after they settle.
    private func changed() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.watchFile()
            self.onChange()
        }
        pending = work
        queue.asyncAfter(deadline: .now() + debounce, execute: work)
    }
}
