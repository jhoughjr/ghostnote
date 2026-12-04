/// A folder kind says whether a note folder is the user's own or shared with a team (R-005-05).
/// The store keeps the two apart, and a write names the folder it goes to.
///
/// - personal: notes that stay on this Mac and in the user's own sync.
/// - team: notes that a later sync tool shares with a Ghostnote server.
public enum FolderKind: Sendable, Hashable {
    case personal
    case team
}
