import Foundation

/// A site manifest narrows the page key of a web site, and it never changes the site scope (R-004-03).
/// `keepQuery` drops every query parameter that it does not list, and `pathSegments` keeps the first N path segments.
/// A host matches itself and its subdomains, so one manifest for `youtube.com` also covers `m.youtube.com`.
struct SiteManifest: Sendable, Hashable {
    let host: String
    let keepQuery: [String]?
    let pathSegments: Int?

    /// Returns the page key after both rules, and the key as given when nothing needs to change.
    func narrow(_ page: URLKey) -> URLKey {
        guard var parts = URLComponents(string: page.string) else { return page }

        if let keep = self.keepQuery {
            let items = (parts.percentEncodedQueryItems ?? []).filter { keep.contains($0.name) }
            parts.percentEncodedQueryItems = items.isEmpty ? nil : items
        }
        if let count = self.pathSegments {
            let kept = parts.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: true).prefix(count)
            parts.percentEncodedPath = kept.isEmpty ? "" : "/" + kept.joined(separator: "/")
        }

        guard let string = parts.string, let narrowed = URLKey(string) else { return page }
        return narrowed
    }
}
