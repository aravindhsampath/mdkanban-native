import Foundation

/// Watches a single file for changes using kernel-level DispatchSource.
/// Handles inode swaps from atomic writes (write tmp → rename over original).
public final class FileWatcher: @unchecked Sendable {
    private let path: String
    private let queue = DispatchQueue(label: "com.aravindh.mdkanban.filewatcher", qos: .utility)
    private var source: DispatchSourceFileSystemObject?
    private var fd: Int32 = -1
    private var debounceWork: DispatchWorkItem?
    private let onChange: () -> Void

    /// If true, external change events are suppressed (set during app-initiated writes).
    public var suppress = false

    public init(path: String, onChange: @escaping () -> Void) {
        self.path = path
        self.onChange = onChange
        startWatching()
    }

    deinit {
        stop()
    }

    public func stop() {
        source?.cancel()
        source = nil
        if fd >= 0 { close(fd); fd = -1 }
        debounceWork?.cancel()
    }

    /// Temporarily suppress reload for a duration (call after writing file).
    public func suppressFor(milliseconds: Int = 300) {
        suppress = true
        queue.asyncAfter(deadline: .now() + .milliseconds(milliseconds)) { [weak self] in
            self?.suppress = false
        }
    }

    // MARK: - Private

    private func startWatching() {
        fd = Darwin.open(path, O_EVTONLY)
        guard fd >= 0 else { return }

        let events: DispatchSource.FileSystemEvent = [.write, .delete, .rename, .revoke]
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: events, queue: queue)

        src.setEventHandler { [weak self] in
            guard let self else { return }
            let flags = src.data
            if flags.contains(.delete) || flags.contains(.rename) || flags.contains(.revoke) {
                // Inode changed (atomic write). Reopen fd and restart watcher.
                self.stop()
                // Brief delay for the new file to settle
                self.queue.asyncAfter(deadline: .now() + .milliseconds(50)) { [weak self] in
                    self?.startWatching()
                    self?.scheduleCallback()
                }
            } else {
                self.scheduleCallback()
            }
        }

        src.setCancelHandler { [fd] in
            if fd >= 0 { Darwin.close(fd) }
        }

        // Avoid double-close: fd is now owned by the cancel handler
        self.fd = -1
        source = src
        src.resume()
    }

    private func scheduleCallback() {
        guard !suppress else { return }
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.suppress else { return }
            DispatchQueue.main.async { self.onChange() }
        }
        debounceWork = work
        queue.asyncAfter(deadline: .now() + .milliseconds(200), execute: work)
    }
}
