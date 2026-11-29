/// A scope entry is one line of an app manifest: which attribute to read, how to treat it, and the level label it gets (R-004-02).
/// The optional `match` is a regular expression, and its first capture group is the value.
struct ScopeEntry: Sendable, Hashable {
    /// The Accessibility attribute of the front window that an entry reads.
    ///
    /// - document: AXDocument.
    /// - url: AXURL.
    /// - title: AXTitle.
    enum Attribute: String, Sendable, Hashable {
        case document = "AXDocument"
        case url = "AXURL"
        case title = "AXTitle"
    }

    let level: String
    let from: Attribute
    let kind: ScopeKind
    let match: String?
}
