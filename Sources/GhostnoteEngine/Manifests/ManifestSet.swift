import Foundation
import os

/// A manifest set is every app manifest by bundle identifier and every site manifest by host, as the engine reads them.
/// The set is a value that `start()` loads once, so a manifest file that changes on disk needs a restart of the engine (R-004-02).
struct ManifestSet: Sendable, Hashable {
    static let empty = ManifestSet(apps: [:], sites: [:])

    /// The log of the loader, for the files that it skips.
    private static let logger = Logger(subsystem: "ghostnote", category: "manifests")

    var apps: [String: AppManifest]
    var sites: [String: SiteManifest]

    /// Returns the manifest of the most specific host that matches, so `m.youtube.com` finds a `youtube.com` manifest (R-004-03).
    func site(forHost host: String) -> SiteManifest? {
        let host = host.lowercased()
        return self.sites
            .filter { host == $0.key || host.hasSuffix(".\($0.key)") }
            .max { $0.key.count < $1.key.count }?
            .value
    }
}

// MARK: - Loading

extension ManifestSet {
    /// Reads every `.json` file in a folder, and logs and skips each file that is invalid.
    /// A folder that does not exist gives an empty set, because the user folder is absent until a user makes it.
    init(directory: URL) {
        self = ManifestSet.empty
        guard FileManager.default.fileExists(atPath: directory.path) else { return }

        let names: [String]
        do {
            names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        } catch {
            ManifestSet.logger.error("The manifest folder \(directory.path, privacy: .public) cannot be read: \(error.localizedDescription, privacy: .public)")
            return
        }

        // A sorted order makes a duplicate key in one folder end the same way on every run.
        for name in names.sorted() where name.hasSuffix(".json") {
            let file = directory.appending(path: name)
            do {
                self.add(try Manifest.parse(try Data(contentsOf: file), directory: directory))
            } catch {
                ManifestSet.logger.error("The manifest \(file.path, privacy: .public) is skipped: \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// Loads the bundled folder, then the user folder, and a user manifest replaces a bundled one with the same bundle identifier or host (R-004-03).
    static func load(bundled: URL?, user: URL?) -> ManifestSet {
        var set = bundled.map { ManifestSet(directory: $0) } ?? ManifestSet.empty
        let own = user.map { ManifestSet(directory: $0) } ?? ManifestSet.empty
        set.apps.merge(own.apps) { _, user in user }
        set.sites.merge(own.sites) { _, user in user }
        return set
    }

    /// Loads the manifests that ship in the package, then the ones in `~/Library/Application Support/Ghostnote/Manifests` (R-004-03).
    static func standard() -> ManifestSet {
        let bundled = Bundle.module.url(forResource: "Manifests", withExtension: nil)
        if bundled == nil {
            ManifestSet.logger.error("The bundled manifests are missing from the package resources.")
        }
        let user = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appending(path: "Ghostnote/Manifests")
        return ManifestSet.load(bundled: bundled, user: user)
    }

    private mutating func add(_ manifest: Manifest) {
        switch manifest {
        case .app(let app):
            self.apps[app.bundleID] = app

        case .site(let site):
            self.sites[site.host] = site
        }
    }
}
