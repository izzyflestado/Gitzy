import Foundation

/// Calls `onChange` when a single file is written, replaced or deleted. No timer.
///
/// Editors often save by writing a new file and renaming it over the old one, which leaves the open handle pointing at
/// the old file. So after a rename or delete the watcher opens the path again. Bursts of events are merged into one call.
nonisolated final class FileChangeWatcher: @unchecked Sendable {
    private let queue = DispatchQueue(label: "gitzy.file-watcher", qos: .utility)
    private let path: String
    private let onChange: @Sendable () -> Void
    /// Only touched on `queue`.
    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?
    private var stopped = false

    init(path: String, onChange: @escaping @Sendable () -> Void) {
        self.path = path
        self.onChange = onChange
        queue.async { [weak self] in self?.open() }
    }

    deinit { stop() }

    func stop() {
        queue.async { [self] in
            stopped = true
            pending?.cancel()
            source?.cancel()
            source = nil
        }
    }

    private func open() {
        guard !stopped else { return }
        source?.cancel()
        source = nil
        let descriptor = Darwin.open(path, O_EVTONLY)
        guard descriptor >= 0 else {
            // The file is missing right now (mid-replace). Try again shortly.
            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.open() }
            return
        }
        let newSource = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue
        )
        newSource.setEventHandler { [weak self, weak newSource] in
            guard let self, let newSource else { return }
            if !newSource.data.isDisjoint(with: [.rename, .delete]) { self.open() }
            self.schedule()
        }
        newSource.setCancelHandler { Darwin.close(descriptor) }
        source = newSource
        newSource.resume()
    }

    private func schedule() {
        pending?.cancel()
        let item = DispatchWorkItem { [onChange] in onChange() }
        pending = item
        queue.asyncAfter(deadline: .now() + 0.15, execute: item)
    }
}
