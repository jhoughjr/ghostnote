/// A note scope is the kind of context that a note is attached to, and it is the `scope` value in the front matter (R-005-07).
///
/// - app: the front app.
/// - site: a web site, named by its host.
/// - url: one web page.
/// - file: one file.
/// - title: a window title under one app.
public enum NoteScope: String, Sendable, Hashable, Codable {
    case app
    case site
    case url
    case file
    case title
}
