import Foundation
import GhostnoteStore

/// The app settings are the personal folder, the optional team folder, and the author name.
/// Each setter saves at once and calls `onChange`, so the library and the panel follow.
@MainActor
final class AppSettings {
    private enum Key {
        static let personalFolder = "personalFolder"
        static let teamFolder = "teamFolder"
        static let author = "author"
    }

    private let storage: any SettingsStorage
    private let launch: LaunchEnvironment

    var onChange: (() -> Void)?

    /// The default is `~/Documents/Ghostnote`, which the store makes at the first save.
    var personalFolder: URL {
        get {
            if let path = self.storage.string(forKey: Key.personalFolder) {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            if let home = self.launch.home {
                return home.appendingPathComponent("Notes", isDirectory: true)
            }
            return URL.documentsDirectory.appendingPathComponent("Ghostnote", isDirectory: true)
        }
        set {
            self.storage.set(newValue.path, forKey: Key.personalFolder)
            self.onChange?()
        }
    }

    /// Nil means no team folder, and then only personal notes show.
    var teamFolder: URL? {
        get {
            guard let path = self.storage.string(forKey: Key.teamFolder) else { return nil }

            return URL(fileURLWithPath: path, isDirectory: true)
        }
        set {
            self.storage.set(newValue?.path, forKey: Key.teamFolder)
            self.onChange?()
        }
    }

    var author: String {
        get {
            self.storage.string(forKey: Key.author) ?? NSFullUserName()
        }
        set {
            self.storage.set(newValue, forKey: Key.author)
            self.onChange?()
        }
    }

    /// The index sits in Application Support, or in the temporary folder of a check.
    var indexDirectory: URL {
        guard let home = self.launch.home else { return NoteStore.defaultIndexDirectory }

        return home.appendingPathComponent("Index", isDirectory: true)
    }

    /// The folders the store gets, personal first.
    var folders: [NoteFolder] {
        var folders = [NoteFolder(url: self.personalFolder, kind: .personal)]
        if let team = self.teamFolder {
            folders.append(NoteFolder(url: team, kind: .team))
        }
        return folders
    }

    init(launch: LaunchEnvironment = LaunchEnvironment()) {
        self.launch = launch
        self.storage = launch.home == nil ? UserDefaultsStorage() : MemoryStorage()
    }
}
