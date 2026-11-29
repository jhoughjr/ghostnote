import Foundation

/// Builds a chain from one reading, with the default strategy order that applies when no manifest gives a scope (G-06).
enum ChainBuilder {
    /// Puts the app scope first, then the scopes of the app's manifest or the default document scope, with a site scope above the first web page.
    /// `script` holds the entries that the app's script returned, and nil when the script failed, so the default applies and the cause is logged where it failed (R-004-02).
    static func chain(for reading: FrontReading, manifests: ManifestSet = .empty, script: [ScriptEntry]? = nil) -> ContextChain {
        let app = ChainBuilder.appScope(for: reading)
        let listed = ChainBuilder.manifestScopes(for: reading, manifests: manifests, script: script)
        let scopes = listed.isEmpty ? [ChainBuilder.document(for: reading)] : listed
        return ContextChain(scopes: [app] + ChainBuilder.addingSite(to: scopes, manifests: manifests))
    }

    static func appScope(for reading: FrontReading) -> ContextScope {
        ContextScope(level: "app", state: .found(.app(reading.app)))
    }

    /// Tries AXDocument, then AXURL, then the window title, and takes the first that gives a key.
    static func document(for reading: FrontReading) -> ContextScope {
        guard reading.trusted else { return ContextScope(level: "document", state: .noPermission) }

        let candidates: [ScopeKey?] = [
            reading.document.flatMap(ChainBuilder.key(forAddress:)),
            reading.url.flatMap(ChainBuilder.key(forAddress:)),
            reading.title.flatMap { $0.isEmpty ? nil : ScopeKey.title(app: reading.app, title: $0) },
        ]
        guard let key = candidates.compactMap({ $0 }).first else { return ContextScope(level: "document", state: .noStrategy) }
        return ContextScope(level: "document", state: .found(key))
    }

    /// A file URL gives a file key, an http or https URL gives a URL key, and any other address gives nil.
    static func key(forAddress address: String) -> ScopeKey? {
        if let url = URL(string: address), url.isFileURL, let file = FileKey(url) {
            return .file(file)
        }
        if let page = URLKey(address) {
            return .url(page)
        }
        return nil
    }
}

// MARK: - Manifest scopes

extension ChainBuilder {
    /// Returns the scopes that the manifest of the front app gives, leaving out each one with no value, and nothing when the app has no manifest.
    /// A scopes manifest reads Accessibility attributes, so without the grant it gives nothing and the default shows the missing permission.
    /// A script needs no grant, so its entries count with or without it (R-004-02).
    static func manifestScopes(for reading: FrontReading, manifests: ManifestSet, script: [ScriptEntry]?) -> [ContextScope] {
        guard case .bundleID(let bundleID) = reading.app, let manifest = manifests.apps[bundleID] else { return [] }

        switch manifest.body {
        case .scopes(let entries):
            guard reading.trusted else { return [] }
            return entries.compactMap { entry in
                ChainBuilder.value(of: entry, in: reading).flatMap { value in
                    ChainBuilder.scope(level: entry.level, kind: entry.kind, value: value, app: reading.app)
                }
            }

        case .script:
            return (script ?? []).compactMap { entry in
                ChainBuilder.scope(level: entry.level, kind: entry.kind, value: entry.value, app: reading.app)
            }
        }
    }

    /// Reads the attribute of an entry from the reading, and takes the first capture group of `match` when the entry has one.
    static func value(of entry: ScopeEntry, in reading: FrontReading) -> String? {
        let attribute: String? = switch entry.from {
        case .document: reading.document
        case .url: reading.url
        case .title: reading.title
        }
        guard let attribute, attribute.isEmpty == false else { return nil }
        guard let pattern = entry.match else { return attribute }

        let range = NSRange(attribute.startIndex..., in: attribute)
        guard let regex = try? NSRegularExpression(pattern: pattern), let found = regex.firstMatch(in: attribute, range: range) else { return nil }
        // A group that took no part in the match has the location NSNotFound.
        guard found.numberOfRanges > 1, let group = Range(found.range(at: 1), in: attribute) else { return nil }
        return String(attribute[group])
    }

    /// Makes a found scope from a value, and gives nil when the value cannot make the key its kind needs.
    static func scope(level: String, kind: ScopeKind, value: String, app: AppIdentity) -> ContextScope? {
        guard let key = ChainBuilder.key(of: kind, value: value, app: app) else { return nil }
        return ContextScope(level: level, state: .found(key))
    }

    /// A file value is a file URL or an absolute path, a url value is an http or https address, and a title value is any text.
    static func key(of kind: ScopeKind, value: String, app: AppIdentity) -> ScopeKey? {
        switch kind {
        case .file:
            if let url = URL(string: value), url.isFileURL {
                return FileKey(url).map(ScopeKey.file)
            }
            guard value.hasPrefix("/") else { return nil }
            return FileKey(URL(fileURLWithPath: value)).map(ScopeKey.file)

        case .url:
            return URLKey(value).map(ScopeKey.url)

        case .title:
            return value.isEmpty ? nil : ScopeKey.title(app: app, title: value)
        }
    }
}

// MARK: - Site scope

extension ChainBuilder {
    /// Puts a site scope just above the first scope that holds a web page, and narrows that page key by the site manifest (R-004-03).
    /// The site scope names the exact host of the page, and the manifest only decides how much of the page address is kept.
    static func addingSite(to scopes: [ContextScope], manifests: ManifestSet) -> [ContextScope] {
        guard let index = scopes.firstIndex(where: { ChainBuilder.page(of: $0) != nil }), let page = ChainBuilder.page(of: scopes[index]) else {
            return scopes // No scope holds a web page, so there is no site.
        }
        guard let host = page.host, let site = URLKey("https://\(host)") else { return scopes }

        var result = scopes
        if let manifest = manifests.site(forHost: host) {
            result[index] = ContextScope(level: scopes[index].level, state: .found(.url(manifest.narrow(page))))
        }
        result.insert(ContextScope(level: "site", state: .found(.url(site))), at: index)
        return result
    }

    private static func page(of scope: ContextScope) -> URLKey? {
        guard case .found(.url(let page)) = scope.state else { return nil }
        return page
    }
}
