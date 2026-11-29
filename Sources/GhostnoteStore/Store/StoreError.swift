import Foundation

/// A store error says why a create or a save did not write.
/// A stale save carries the note as it is on disk now, so the caller can merge and save again.
///
/// - stale: the file has another version than the note that was saved, or another id.
/// - exists: the folder already holds a note for the key.
/// - unknownFolder: the folder is not one of the store's folders.
/// - outsideFolders: the note's file is not inside any of the store's folders.
/// - unreadable: the file on disk is gone or is not a note, and the store never rewrites it.
/// - writeFailed: the file system refused the write.
public enum StoreError: Error, Sendable, Hashable, CustomStringConvertible {
    case stale(current: Note)
    case exists(Note)
    case unknownFolder(URL)
    case outsideFolders(URL)
    case unreadable(URL, reason: String)
    case writeFailed(URL, reason: String)

    public var description: String {
        switch self {
        case .stale(let current):
            "The note \(current.url.path) is at version \(current.version) on disk, so the save was refused."

        case .exists(let note):
            "A note for this key already exists at \(note.url.path)."

        case .unknownFolder(let url):
            "The folder \(url.path) is not one of the store's folders."

        case .outsideFolders(let url):
            "The file \(url.path) is not inside a folder of the store."

        case .unreadable(let url, let reason):
            "The file \(url.path) is not readable as a note: \(reason)"

        case .writeFailed(let url, let reason):
            "The write to \(url.path) failed: \(reason)"
        }
    }
}
