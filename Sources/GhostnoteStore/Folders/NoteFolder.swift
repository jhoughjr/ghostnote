import Foundation

/// A note folder is one folder of Markdown notes, marked personal or team (R-005-05).
/// The store takes a list of them, and a folder that does not exist yet is legal, so an absent team folder reads as empty.
public struct NoteFolder: Sendable, Hashable {
    public let url: URL
    public let kind: FolderKind

    public init(url: URL, kind: FolderKind) {
        self.url = url
        self.kind = kind
    }
}
