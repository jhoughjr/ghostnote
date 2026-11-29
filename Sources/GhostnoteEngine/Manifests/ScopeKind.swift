/// A scope kind says what a manifest value is, and so which scope key the engine makes from it (R-004-02).
///
/// - file: a file path or file URL, which gives a file key shared across apps.
/// - url: a web page address, which gives a URL key shared across apps.
/// - title: a window title, which gives a title key under the app.
enum ScopeKind: String, Sendable, Hashable {
    case file
    case url
    case title
}
