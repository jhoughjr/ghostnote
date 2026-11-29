# Ghostnote

Ghostnote is a free, open source Mac app for notes that follow your work.
A note attaches to the front app, and to the document or web page in it.
When you come back to that app or document, its note shows again.

The project is a rebuild of Ghostnote on a new context engine.
The engine is a Swift library that runs in the app's own process.
It finds the current context with the Accessibility API, and with small JSON manifests for each app or site.

## Status

The project is at its start. No build is available yet.

## Manifests

A manifest is a small JSON file that tells the engine how to read one app or one site.
The engine loads the manifests that ship in the package, and then the ones in `~/Library/Application Support/Ghostnote/Manifests`.
A user manifest replaces a bundled one with the same `bundleID` or `host`.
The engine reads the folders when it starts, so a changed file needs a restart.
A file that is not valid is skipped, and the reason goes to the log.

An app manifest has `schema` (1), `bundleID`, and then either `scopes` or `script`, never both.

- A scope entry has a `level` label, `from` (`AXDocument`, `AXURL` or `AXTitle`), and `as` (`file`, `url` or `title`).
  An optional `match` is a regular expression, and its first capture group is the value.
- A `script` is the name of a JavaScript for Automation file beside the manifest.
  It prints a JSON array of entries, each with a `level` and exactly one of `url`, `file` or `title`.
  The engine runs it with `osascript` and ends it after 2 seconds.
- List only the scopes that come under the app scope, widest first.
  A scope with no value is left out. When no scope gives a value, or the manifest or script fails, the engine uses its default: AXDocument, then AXURL, then the window title.

A site manifest has `schema` (1), `host`, and optional rules that change only the page key.
`keepQuery` drops every query parameter that it does not list, and `pathSegments` keeps the first N path segments.
A host matches itself and its subdomains.
Every web page also gets a site scope with its host, just above the page scope, and no manifest is needed for that.

## Note files

The `GhostnoteStore` library keeps each note as one Markdown file in a folder that you choose.
You can keep a personal folder and a team folder, and the two stay apart. The team folder can be missing.
The store makes the folder names once, and it never renames a file.

- An app note is `apps/<App>/<App>.md`, and a window title note sits beside it.
- A site note is `sites/<host>/<host>.md`, and a page note sits beside it as a slug.
- A file note is `files/<name> (<parent>).md`.
  File and URL notes are shared by all apps, and app and title notes stay under their app.
- A name that is taken gets a number.

Each file starts with front matter between two `---` lines:
`ghostnote` (1), `id`, `version`, `scope` (`app`, `site`, `url`, `file` or `title`), `key`, `portable`, `author`, `created` and `modified`.
The `id` never changes, and the `version` rises by one on each save.
A save is refused when the file on disk has another version than the note, so a sync tool's newer file is not lost.
A front matter key that the store does not know is kept on save.
A file that is not a note, or has broken front matter, is skipped, logged, and never rewritten.

The `key` is the bundle identifier or path of an app, the app key and the title joined by ` :: `, the URL key of a site or page, or the path of a file.
A team note for a file in a git repository uses `portable` as its key: `<host>/<repository path>#<path in repository>`, read from the `origin` remote.
A team note for a file outside a repository writes your home folder as `~`.

The store keeps an index in `~/Library/Application Support/Ghostnote/index.json`.
It lists the notes and holds the bookmark data of file notes, which finds a note again when its file moves.
You can delete the index, and the store rebuilds it from the folders. Only the bookmarks are lost.

## Plan for the first release

- An app note always shows. A document note shows when the engine finds a document, a file, or a URL.
- Notes are Markdown files in a folder that you choose. Your sync tool syncs that folder.
- A global hotkey opens a small panel. You can pin the panel, and then it follows the context.
- The editor shows styled Markdown with checkboxes that you can click.
- The app asks for permissions only when a feature needs them. App notes need no permissions.
- The app is a notarized download with Sparkle updates. It is not in the Mac App Store.
- The minimum system is macOS 15.

## License

MIT. See [LICENSE](LICENSE).
