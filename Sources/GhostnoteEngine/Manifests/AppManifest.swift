import Foundation

/// An app manifest tells the engine how to read the context of one app, named by its bundle identifier (R-004-02).
/// It holds either a list of scopes read from Accessibility attributes or a script that returns them, and never both.
/// The loader makes it once at `start()`, and the engine only reads it.
struct AppManifest: Sendable, Hashable {
    /// How the manifest finds its scopes.
    ///
    /// - scopes: entries read from the front window, widest first.
    /// - script: the file of a JavaScript for Automation script that returns the scopes (R-004-01).
    enum Body: Sendable, Hashable {
        case scopes([ScopeEntry])
        case script(URL)
    }

    let bundleID: String
    let body: Body
}
