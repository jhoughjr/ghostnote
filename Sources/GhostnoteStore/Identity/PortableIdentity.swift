import Foundation

/// A portable identity names a file by its git repository and its place in it, so two checkouts of one repository give one name (R-005-07).
/// It reads the repository's config file and runs no `git` process, and it follows the `.git` file of a worktree or a submodule.
enum PortableIdentity {
    /// Returns `<host>/<repository path>#<path in repository>`, or nil when the file has no repository or the repository has no usable `origin`.
    /// The nearest `.git` decides, so a nested repository does not borrow the origin of the one around it.
    static func identity(forPath path: String) -> String? {
        var directory = URL(fileURLWithPath: path).deletingLastPathComponent()
        while true {
            let dot = directory.appendingPathComponent(".git")
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: dot.path, isDirectory: &isDirectory) {
                guard
                    path.hasPrefix(directory.path + "/"),
                    let config = PortableIdentity.configURL(of: dot, isDirectory: isDirectory.boolValue),
                    let remote = PortableIdentity.originURL(in: config),
                    let place = PortableIdentity.place(of: remote)
                else { return nil }

                return "\(place)#\(path.dropFirst(directory.path.count + 1))"
            }

            let parent = directory.deletingLastPathComponent()
            if parent.path == directory.path { return nil }
            directory = parent
        }
    }

    /// A `.git` folder holds the config itself. A `.git` file names the git directory of a worktree, and that directory's `commondir` file leads to the config.
    static func configURL(of dot: URL, isDirectory: Bool) -> URL? {
        guard isDirectory == false else { return dot.appendingPathComponent("config") }
        guard let text = try? String(contentsOf: dot, encoding: .utf8) else { return nil }
        guard let line = text.components(separatedBy: "\n").first(where: { $0.hasPrefix("gitdir:") }) else { return nil }

        let named = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
        let gitDirectory = URL(fileURLWithPath: named, relativeTo: dot.deletingLastPathComponent()).standardizedFileURL
        let commonFile = gitDirectory.appendingPathComponent("commondir")
        guard let common = try? String(contentsOf: commonFile, encoding: .utf8) else { return gitDirectory.appendingPathComponent("config") }

        let commonName = common.trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(fileURLWithPath: commonName, relativeTo: gitDirectory).standardizedFileURL.appendingPathComponent("config")
    }

    /// Reads the `url` of the `origin` remote from a git config file.
    static func originURL(in config: URL) -> String? {
        guard let text = try? String(contentsOf: config, encoding: .utf8) else { return nil }

        var inOrigin = false
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("[") {
                inOrigin = line.replacingOccurrences(of: " ", with: "") == "[remote\"origin\"]"
            } else if inOrigin, let equals = line.firstIndex(of: "=") {
                let name = line[..<equals].trimmingCharacters(in: .whitespaces).lowercased()
                if name == "url" {
                    return line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
                }
            }
        }
        return nil
    }

    /// Turns a remote into `<host>/<repository path>` for an address with a scheme or the `user@host:path` form, and drops the port and a `.git` end.
    static func place(of remote: String) -> String? {
        var host: String
        var path: String
        if let schemeEnd = remote.range(of: "://") {
            let rest = remote[schemeEnd.upperBound...]
            guard let slash = rest.firstIndex(of: "/") else { return nil }

            host = String(rest[..<slash])
            path = String(rest[rest.index(after: slash)...])
            if let at = host.lastIndex(of: "@") {
                host = String(host[host.index(after: at)...])
            }
            if let colon = host.firstIndex(of: ":") {
                host = String(host[..<colon])
            }
        } else if let colon = remote.firstIndex(of: ":"), remote.hasPrefix("/") == false {
            host = String(remote[..<colon])
            path = String(remote[remote.index(after: colon)...])
            if let at = host.lastIndex(of: "@") {
                host = String(host[host.index(after: at)...])
            }
        } else {
            return nil // A path on this machine names no shared repository.
        }

        while path.hasSuffix("/") {
            path.removeLast()
        }
        if path.hasSuffix(".git") {
            path.removeLast(4)
        }
        while path.hasPrefix("/") {
            path.removeFirst()
        }
        guard host.isEmpty == false, path.isEmpty == false else { return nil }
        return "\(host.lowercased())/\(path)"
    }
}
