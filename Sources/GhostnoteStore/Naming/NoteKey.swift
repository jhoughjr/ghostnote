import Foundation
import GhostnoteEngine

/// A note key is the text that a scope key becomes in the `key` field of a note (R-005-07).
/// It holds the forms a note for one scope can carry, so a lookup finds a note whichever form its folder wrote.
struct NoteKey: Sendable, Hashable {
    let scope: NoteScope

    /// The key a personal note carries: the bundle identifier or path, the title with its app, the URL key, or the file path.
    let personal: String

    /// The identity of a file in its git repository, and nil for any other scope or a file outside a repository.
    let portable: String?

    /// The file path with the home folder written as `~`, and nil for any other scope.
    let tilde: String?

    /// Every key text that names this scope, for a lookup.
    var candidates: Set<String> {
        Set([self.personal, self.tilde, self.portable].compactMap { $0 })
    }

    /// `home` is the resolved path of the home folder, which the team path rule writes as `~`.
    init(_ key: ScopeKey, home: String) {
        switch key {
        case .app(let app):
            self.scope = .app
            self.personal = NoteKey.text(of: app)
            self.portable = nil
            self.tilde = nil

        case .title(let app, let title):
            self.scope = .title
            self.personal = "\(NoteKey.text(of: app)) :: \(title)"
            self.portable = nil
            self.tilde = nil

        case .url(let url):
            self.scope = NoteKey.isSite(url) ? .site : .url
            self.personal = url.string
            self.portable = nil
            self.tilde = nil

        case .file(let file):
            self.scope = .file
            self.personal = file.path
            self.portable = PortableIdentity.identity(forPath: file.path)
            self.tilde = NoteKey.tilde(file.path, home: home)
        }
    }

    /// A team note keys by the portable identity when there is one, and by the path with `~` when there is none (R-005-07).
    func text(for kind: FolderKind) -> String {
        switch kind {
        case .personal: self.personal
        case .team: self.portable ?? self.tilde ?? self.personal
        }
    }

    static func text(of app: AppIdentity) -> String {
        switch app {
        case .bundleID(let id): id
        case .path(let path): path
        }
    }

    /// The engine gives the site scope and the root page of a site one key, so a URL key with no path and no query is the site note.
    static func isSite(_ url: URLKey) -> Bool {
        guard let parts = URLComponents(string: url.string) else { return false }
        return parts.path.isEmpty && parts.query == nil
    }

    static func tilde(_ path: String, home: String) -> String {
        if path == home { return "~" }
        guard path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    static func expanded(_ key: String, home: String) -> String {
        guard key == "~" || key.hasPrefix("~/") else { return key }
        return home + key.dropFirst()
    }
}
