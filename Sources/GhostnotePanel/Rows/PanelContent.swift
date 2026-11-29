import GhostnoteEngine

/// The panel content is everything the panel text can say: the engine stopped, no chain yet, or the rows of a chain.
/// It is a pure value, so a test covers the words with no UI.
enum PanelContent: Equatable {
    case stopped
    case waiting
    case chain([ScopeRow])

    /// The text the panel shows, one line for each row.
    var text: String {
        switch self {
        case .stopped:
            return "The engine is stopped."

        case .waiting:
            return "No chain has arrived yet."

        case .chain(let rows):
            return rows.map(\.text).joined(separator: "\n")
        }
    }

    init(_ chain: ContextChain) {
        self = .chain(chain.scopes.map(ScopeRow.init))
    }
}
