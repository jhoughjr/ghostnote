import GhostnoteEngine
import GhostnoteStore

/// A scope section is one chain scope as the panel shows it: a level, a line of detail, and the note columns under it.
/// It is a pure value made by `PanelModel`, so a test covers the rows with no UI.
struct ScopeSection: Equatable {
    /// The scope level as the engine named it.
    let level: String

    /// The key's text for a found scope, else `no permission` or `no strategy`.
    let detail: String

    /// The key of a found scope, which the notes are looked up by. A scope that is not found has none and no columns.
    let key: ScopeKey?

    /// The folder kinds that get a column, personal first.
    let kinds: [FolderKind]

    let needsPermission: Bool

    init(_ scope: ContextScope, kinds: [FolderKind]) {
        self.level = scope.level
        switch scope.state {
        case .found(let key):
            self.detail = ScopeSection.text(of: key)
            self.key = key
            self.kinds = kinds
            self.needsPermission = false

        case .noPermission:
            self.detail = "no permission"
            self.key = nil
            self.kinds = []
            self.needsPermission = true

        case .noStrategy:
            self.detail = "no strategy"
            self.key = nil
            self.kinds = []
            self.needsPermission = false
        }
    }

    static func text(of key: ScopeKey) -> String {
        switch key {
        case .app(let identity):
            return ScopeSection.text(of: identity)

        case .file(let file):
            return file.path

        case .url(let url):
            return url.string

        case .title(_, let title):
            return title
        }
    }

    static func text(of identity: AppIdentity) -> String {
        switch identity {
        case .bundleID(let bundleID):
            return bundleID

        case .path(let path):
            return path
        }
    }
}
