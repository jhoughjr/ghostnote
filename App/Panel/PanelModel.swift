import GhostnoteEngine
import GhostnoteStore

/// The panel model is the rows of one chain, widest scope first, with the folder kinds that get a column.
/// An app note always shows, because the first scope of a chain is the app scope, and each deeper scope shows under it (R-006-01).
/// With no team folder the kinds hold only personal, so only personal notes show.
struct PanelModel: Equatable {
    let sections: [ScopeSection]

    /// Whether a scope reads no permission, which is when the panel shows the row that opens the Accessibility setting.
    var showsPermissionRow: Bool {
        self.sections.contains { $0.needsPermission }
    }

    /// Whether the columns carry labels, which is only when personal and team notes sit side by side.
    var labelsColumns: Bool {
        self.sections.contains { $0.kinds.count > 1 }
    }

    init(chain: ContextChain, kinds: [FolderKind]) {
        self.sections = chain.scopes.map { ScopeSection($0, kinds: kinds) }
    }
}
