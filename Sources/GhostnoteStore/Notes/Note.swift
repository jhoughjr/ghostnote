import Foundation

/// A note is one Markdown file, read as its front matter and its body (R-005-07).
/// The `id` never changes and the `version` rises by one on each save (R-005-06), so a sync tool can tell one note from a copy of it.
/// Only `body` is editable, and a save writes it back through the store.
public struct Note: Sendable, Hashable {
    /// The front matter keys that the store knows.
    static let knownFields: Set<String> = ["ghostnote", "id", "version", "scope", "key", "portable", "author", "created", "modified"]

    public let id: UUID
    public let version: Int
    public let scope: NoteScope
    public let key: String
    public let portable: String?
    public let author: String
    public let created: Date
    public let modified: Date
    public var body: String
    public let folder: NoteFolder
    public let url: URL

    /// The front matter lines that the store does not know, kept as written so a save does not lose them.
    public let unknownFrontMatter: [String]

    init(
        id: UUID,
        version: Int,
        scope: NoteScope,
        key: String,
        portable: String?,
        author: String,
        created: Date,
        modified: Date,
        body: String,
        folder: NoteFolder,
        url: URL,
        unknownFrontMatter: [String]
    ) {
        self.id = id
        self.version = version
        self.scope = scope
        self.key = key
        self.portable = portable
        self.author = author
        self.created = created
        self.modified = modified
        self.body = body
        self.folder = folder
        self.url = url
        self.unknownFrontMatter = unknownFrontMatter
    }
}
