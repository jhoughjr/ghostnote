/// A note file error says why one file is not a note, so the store can log the reason and skip the file.
enum NoteFileError: Error, Sendable, Hashable, CustomStringConvertible {
    case noFrontMatter
    case unterminated
    case unknownFormat(String?)
    case missing(String)
    case invalid(field: String, value: String)

    var description: String {
        switch self {
        case .noFrontMatter:
            "The file does not start with front matter."

        case .unterminated:
            "The front matter has no closing line."

        case .unknownFormat(let found):
            "The ghostnote value is \(found ?? "missing"), and only 1 is known."

        case .missing(let field):
            "The field \(field) is missing."

        case .invalid(let field, let value):
            "The value \(value) is not valid for \(field)."
        }
    }
}
