/// A manifest error says why one manifest file is invalid, so the loader can log the reason and skip the file (R-004-02).
enum ManifestError: Error, Sendable, Hashable, CustomStringConvertible {
    case malformed(String)
    case schema(Int?)
    case form
    case noScopes
    case bothBodies
    case missing(String)
    case unknownValue(field: String, value: String)
    case badMatch(String)
    case scriptName(String)
    case negativeSegments(Int)

    var description: String {
        switch self {
        case .malformed(let reason):
            "The file is not a manifest: \(reason)"

        case .schema(let found):
            "The schema is \(found.map(String.init) ?? "missing"), and only 1 is known."

        case .form:
            "A manifest names exactly one of bundleID and host."

        case .noScopes:
            "An app manifest needs scopes or a script."

        case .bothBodies:
            "An app manifest holds scopes or a script, never both."

        case .missing(let field):
            "The field \(field) is missing or empty."

        case .unknownValue(let field, let value):
            "The value \(value) is not allowed for \(field)."

        case .badMatch(let pattern):
            "The match \(pattern) is not a regular expression with a capture group."

        case .scriptName(let name):
            "The script \(name) must be a plain file name beside the manifest."

        case .negativeSegments(let count):
            "pathSegments is \(count), and it cannot be negative."
        }
    }
}
