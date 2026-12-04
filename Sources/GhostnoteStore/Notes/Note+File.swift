import Foundation

// MARK: - Reading and writing the file form

extension Note {
    /// Reads a note from the text of a file, and throws when the front matter is missing, broken, or from a format the store does not know.
    init(parsing text: String, url: URL, folder: NoteFolder) throws {
        // Split on "\n" with components, because Swift treats "\r\n" as one character and a split on "\n" would miss it.
        let lines = text.components(separatedBy: "\n")
        guard let first = lines.first, Note.isMarker(first) else { throw NoteFileError.noFrontMatter }
        guard let close = lines.indices.dropFirst().first(where: { Note.isMarker(lines[$0]) }) else { throw NoteFileError.unterminated }

        var fields: [String: String] = [:]
        var unknown: [String] = []
        for line in lines[1..<close] {
            if let colon = line.firstIndex(of: ":"), Note.isFieldName(line[..<colon]) {
                let name = String(line[..<colon])
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
                if Note.knownFields.contains(name) {
                    fields[name] = value
                } else {
                    unknown.append(line.trimmingCharacters(in: .newlines))
                }
            } else if line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                unknown.append(line.trimmingCharacters(in: .newlines))
            }
        }

        guard fields["ghostnote"] == "1" else { throw NoteFileError.unknownFormat(fields["ghostnote"]) }

        let idText = try Note.required("id", in: fields)
        guard let id = UUID(uuidString: idText) else { throw NoteFileError.invalid(field: "id", value: idText) }

        let versionText = try Note.required("version", in: fields)
        guard let version = Int(versionText), version >= 1 else { throw NoteFileError.invalid(field: "version", value: versionText) }

        let scopeText = try Note.required("scope", in: fields)
        guard let scope = NoteScope(rawValue: scopeText) else { throw NoteFileError.invalid(field: "scope", value: scopeText) }

        self.init(
            id: id,
            version: version,
            scope: scope,
            key: try Note.text("key", in: fields),
            portable: try fields["portable"].map { try Note.unquoted($0, field: "portable") },
            author: try Note.text("author", in: fields),
            created: try Note.date("created", in: fields),
            modified: try Note.date("modified", in: fields),
            body: lines[(close + 1)...].joined(separator: "\n"),
            folder: folder,
            url: url,
            unknownFrontMatter: unknown
        )
    }

    /// Writes the file form, with the known keys first in a fixed order and the unknown lines after them.
    func rendered() -> String {
        var lines = [
            "---",
            "ghostnote: 1",
            "id: \(self.id.uuidString)",
            "version: \(self.version)",
            "scope: \(self.scope.rawValue)",
            "key: \(Note.quoted(self.key))",
        ]
        if let portable = self.portable {
            lines.append("portable: \(Note.quoted(portable))")
        }
        lines.append("author: \(Note.quoted(self.author))")
        lines.append("created: \(self.created.formatted(.iso8601))")
        lines.append("modified: \(self.modified.formatted(.iso8601))")
        lines.append(contentsOf: self.unknownFrontMatter)
        lines.append("---")
        return lines.joined(separator: "\n") + "\n" + self.body
    }
}

// MARK: - Field helpers

extension Note {
    private static func isMarker(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespacesAndNewlines) == "---"
    }

    private static func isFieldName(_ name: Substring) -> Bool {
        name.isEmpty == false && name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
    }

    private static func required(_ field: String, in fields: [String: String]) throws -> String {
        guard let value = fields[field], value.isEmpty == false else { throw NoteFileError.missing(field) }
        return value
    }

    private static func text(_ field: String, in fields: [String: String]) throws -> String {
        try Note.unquoted(Note.required(field, in: fields), field: field)
    }

    private static func date(_ field: String, in fields: [String: String]) throws -> Date {
        let value = try Note.required(field, in: fields)
        guard let date = try? Date(value, strategy: .iso8601) else { throw NoteFileError.invalid(field: field, value: value) }
        return date
    }

    /// Text values are written as JSON strings, which are also valid double-quoted YAML, so a colon or a quote in a key never breaks the line.
    /// A value that a person typed without quotes is read as it stands.
    private static func quoted(_ value: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        guard let data = try? encoder.encode(value), let text = String(data: data, encoding: .utf8) else { return "\"\"" }
        return text
    }

    private static func unquoted(_ value: String, field: String) throws -> String {
        guard value.hasPrefix("\"") else { return value }
        guard let text = try? JSONDecoder().decode(String.self, from: Data(value.utf8)) else {
            throw NoteFileError.invalid(field: field, value: value)
        }
        return text
    }
}
