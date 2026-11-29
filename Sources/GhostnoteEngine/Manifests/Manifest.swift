import Foundation

/// A manifest is one parsed JSON file, either for an app or for a site (R-004-02, R-004-03).
/// `parse` checks every rule that the packet gives, so a manifest that exists as a value is valid.
enum Manifest: Sendable, Hashable {
    case app(AppManifest)
    case site(SiteManifest)

    /// The schema number that this engine reads.
    static let schema = 1

    /// Parses one file, and takes the folder of the file to place the script of an app manifest beside it.
    static func parse(_ data: Data, directory: URL) throws -> Manifest {
        let raw: RawManifest
        do {
            raw = try JSONDecoder().decode(RawManifest.self, from: data)
        } catch {
            throw ManifestError.malformed(String(describing: error))
        }
        guard raw.schema == Manifest.schema else { throw ManifestError.schema(raw.schema) }

        switch (raw.bundleID, raw.host) {
        case (.some(let bundleID), nil):
            return .app(try Manifest.app(raw, bundleID: bundleID, directory: directory))

        case (nil, .some(let host)):
            return .site(try Manifest.site(raw, host: host))

        default:
            throw ManifestError.form
        }
    }
}

// MARK: - The app form

extension Manifest {
    private static func app(_ raw: RawManifest, bundleID: String, directory: URL) throws -> AppManifest {
        guard bundleID.isEmpty == false else { throw ManifestError.missing("bundleID") }

        switch (raw.scopes, raw.script) {
        case (.some(let scopes), nil):
            guard scopes.isEmpty == false else { throw ManifestError.noScopes }
            return AppManifest(bundleID: bundleID, body: .scopes(try scopes.map(Manifest.entry)))

        case (nil, .some(let name)):
            // A path separator would let a manifest reach a script outside its own folder.
            guard name.isEmpty == false, name.contains("/") == false, name != ".", name != ".." else { throw ManifestError.scriptName(name) }
            return AppManifest(bundleID: bundleID, body: .script(directory.appending(path: name)))

        case (nil, nil):
            throw ManifestError.noScopes

        default:
            throw ManifestError.bothBodies
        }
    }

    private static func entry(_ raw: RawScope) throws -> ScopeEntry {
        guard let level = raw.level, level.isEmpty == false else { throw ManifestError.missing("level") }
        guard let from = raw.from else { throw ManifestError.missing("from") }
        guard let attribute = ScopeEntry.Attribute(rawValue: from) else { throw ManifestError.unknownValue(field: "from", value: from) }
        guard let kindName = raw.kind else { throw ManifestError.missing("as") }
        guard let kind = ScopeKind(rawValue: kindName) else { throw ManifestError.unknownValue(field: "as", value: kindName) }

        if let pattern = raw.match {
            // The first capture group is the value, so a pattern with no group can never give one.
            guard let regex = try? NSRegularExpression(pattern: pattern), regex.numberOfCaptureGroups > 0 else {
                throw ManifestError.badMatch(pattern)
            }
        }
        return ScopeEntry(level: level, from: attribute, kind: kind, match: raw.match)
    }
}

// MARK: - The site form

extension Manifest {
    private static func site(_ raw: RawManifest, host: String) throws -> SiteManifest {
        guard host.isEmpty == false, host.contains("/") == false else { throw ManifestError.missing("host") }
        if let count = raw.pathSegments, count < 0 {
            throw ManifestError.negativeSegments(count)
        }
        return SiteManifest(host: host.lowercased(), keepQuery: raw.keepQuery, pathSegments: raw.pathSegments)
    }
}

// MARK: - The file shape

/// Every field is optional here, so that `parse` can say which rule a file breaks and not only that decoding failed.
private struct RawManifest: Decodable {
    let schema: Int?
    let bundleID: String?
    let host: String?
    let scopes: [RawScope]?
    let script: String?
    let keepQuery: [String]?
    let pathSegments: Int?
}

private struct RawScope: Decodable {
    let level: String?
    let from: String?
    let kind: String?
    let match: String?

    /// `as` is a Swift keyword, so the property is `kind` and the file key stays `as`.
    enum CodingKeys: String, CodingKey {
        case level
        case from
        case kind = "as"
        case match
    }
}
