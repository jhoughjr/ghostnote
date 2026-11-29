import GhostnoteEngine

/// A scope row is the text of one chain scope in the panel: the level, the state, and the key's text for a found scope.
/// It is a pure value made from a `ContextScope`, so a test covers it with no UI.
struct ScopeRow: Equatable {
    let level: String
    let state: String
    let key: String?

    /// The row as one line, with the key last and omitted when the scope found none.
    var text: String {
        guard let key = self.key else { return "\(self.level)  \(self.state)" }

        return "\(self.level)  \(self.state)  \(key)"
    }

    init(_ scope: ContextScope) {
        self.level = scope.level
        switch scope.state {
        case .found(let key):
            self.state = "found"
            self.key = ScopeRow.text(of: key)

        case .noPermission:
            self.state = "noPermission"
            self.key = nil

        case .noStrategy:
            self.state = "noStrategy"
            self.key = nil
        }
    }

    static func text(of key: ScopeKey) -> String {
        switch key {
        case .app(let identity):
            return ScopeRow.text(of: identity)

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
