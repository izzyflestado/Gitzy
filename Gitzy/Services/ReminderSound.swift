import Foundation

/// Which sound a reminder plays. Gitzy looks for a sound file named `GitzyReminder` (.caf, .aiff or .wav) first in the
/// app itself and then in `~/Library/Sounds`. When there is none, the reminder plays macOS's default notification sound.
nonisolated enum ReminderSound {
    /// The file name, without the extension, that Gitzy looks for.
    static let fileBaseName = "GitzyReminder"
    /// The formats macOS accepts for a notification sound.
    static let fileExtensions = ["caf", "aiff", "wav"]

    /// `~/Library/Sounds`, where macOS also looks for notification sounds.
    static var userSoundsFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Sounds", isDirectory: true)
    }

    /// The full file name (like "GitzyReminder.caf") of the custom sound found in `folders`, or nil when there is none.
    /// Folders are tried in order, and within a folder the formats are tried in the order of `fileExtensions`.
    static func customFileName(in folders: [URL], fileManager: FileManager = .default) -> String? {
        for folder in folders {
            for ext in fileExtensions {
                let name = "\(fileBaseName).\(ext)"
                if fileManager.fileExists(atPath: folder.appendingPathComponent(name).path) { return name }
            }
        }
        return nil
    }

    /// The folders Gitzy looks in: the app's own resources, then `~/Library/Sounds`.
    static func searchFolders(bundle: Bundle = .main) -> [URL] {
        var folders: [URL] = []
        if let resources = bundle.resourceURL { folders.append(resources) }
        folders.append(userSoundsFolder)
        return folders
    }
}
