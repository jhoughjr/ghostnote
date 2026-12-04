@testable import GhostnoteStore

extension TestFolders {
    /// Makes a store over the given folders, with the index and the home folder of this world, so no test reaches Application Support.
    func store(folders: [NoteFolder]? = nil) -> NoteStore {
        NoteStore(
            folders: folders ?? [self.personal],
            indexDirectory: self.index,
            author: "Tester",
            home: self.home
        )
    }
}
