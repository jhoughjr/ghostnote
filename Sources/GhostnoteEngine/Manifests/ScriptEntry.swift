import Foundation

/// A script entry is one scope that a strategy script returns, with the level label and exactly one of `url`, `file` or `title` (R-004-02).
/// A script returns a JSON array of them, widest first, and `parse` rejects the whole result when one entry breaks the rule.
struct ScriptEntry: Sendable, Hashable {
    let level: String
    let kind: ScopeKind
    let value: String

    /// Parses the output of a script, and throws when it is not an array of valid entries.
    static func parse(_ data: Data) throws -> [ScriptEntry] {
        let raw: [RawEntry]
        do {
            raw = try JSONDecoder().decode([RawEntry].self, from: data)
        } catch {
            throw ManifestError.malformed(String(describing: error))
        }
        return try raw.map { entry in
            guard let level = entry.level, level.isEmpty == false else { throw ManifestError.missing("level") }

            let given: [(ScopeKind, String)] = [(.url, entry.url), (.file, entry.file), (.title, entry.title)].compactMap { kind, value in
                value.map { (kind, $0) }
            }
            guard given.count == 1, let (kind, value) = given.first else { throw ManifestError.missing("exactly one of url, file and title") }
            return ScriptEntry(level: level, kind: kind, value: value)
        }
    }
}

private struct RawEntry: Decodable {
    let level: String?
    let url: String?
    let file: String?
    let title: String?
}
