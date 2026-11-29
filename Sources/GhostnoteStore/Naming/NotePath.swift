import Foundation
import GhostnoteEngine

/// A note path is the readable place a new note gets inside its folder, grouped by kind (R-005 naming).
/// The store picks it once at creation and never renames it, because the front matter key is the truth.
enum NotePath {
    /// The most characters of a name or a slug, which keeps a path under the file system limit.
    static let longest = 100

    /// Returns the folder of the note below the note folder, and the file name without `.md`.
    /// `appDirectory` is the app folder name that the store chose for an app or title note, and other scopes ignore it.
    static func place(for key: ScopeKey, appDirectory: String?) -> (directory: String, stem: String) {
        switch key {
        case .app:
            let name = appDirectory ?? "app"
            return ("apps/\(name)", name)

        case .title(_, let title):
            let name = appDirectory ?? "app"
            return ("apps/\(name)", NotePath.slug(title, fallback: "title"))

        case .url(let url):
            let host = URLComponents(string: url.string)?.host ?? "site"
            let directory = "sites/\(NotePath.clean(host))"
            if NoteKey.isSite(url) {
                return (directory, NotePath.clean(host))
            }
            return (directory, NotePath.slug(NotePath.pageText(of: url), fallback: "page"))

        case .file(let file):
            let url = URL(fileURLWithPath: file.path)
            let parent = url.deletingLastPathComponent().lastPathComponent
            let name = NotePath.clean(String(url.lastPathComponent.prefix(NotePath.longest)))
            return ("files", "\(name) (\(NotePath.clean(parent == "/" ? "root" : parent)))")
        }
    }

    /// The readable name of an app: the last part of its bundle identifier, or its bundle name without `.app`.
    /// Two apps can share a last part, and the store then numbers the second one.
    static func appName(of app: AppIdentity) -> String {
        let name: String
        switch app {
        case .bundleID(let id):
            name = id.split(separator: ".").last.map(String.init) ?? id

        case .path(let path):
            name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        }
        let cleaned = NotePath.clean(name)
        return cleaned.isEmpty ? "app" : cleaned
    }

    /// Lowercases the text, turns each run of other characters into one hyphen, and cuts it to `longest` characters.
    static func slug(_ text: String, fallback: String) -> String {
        var result = ""
        var pending = false
        for character in text.lowercased() {
            if character.isLetter || character.isNumber {
                if pending, result.isEmpty == false {
                    result.append("-")
                }
                pending = false
                result.append(character)
            } else {
                pending = true
            }
        }
        let cut = String(result.prefix(NotePath.longest))
        return cut.isEmpty ? fallback : cut
    }

    /// Makes text safe as one path component by replacing the slash and the colon, which Finder shows as a slash.
    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }

    /// The path and query of a page, which is all that tells one page of a site from another.
    private static func pageText(of url: URLKey) -> String {
        guard let parts = URLComponents(string: url.string) else { return url.string }
        return parts.path + " " + (parts.query ?? "")
    }
}
