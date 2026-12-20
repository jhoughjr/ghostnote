# Ghostnote

Ghostnote is a free, open source Mac app for notes that follow your work.
A note attaches to the front app, and to the document or web page in it.
When you come back to that app or document, its note shows again.

The project is a rebuild of Ghostnote on a new context engine.
The engine is a Swift library that runs in the app's own process.
It finds the current context with the Accessibility API, and with small JSON manifests for each app or site.

## Status

The Mac app for one person is built, and there is no download yet.
There is no server and no team sync, no live editing, and no notarized build or updater.

## The app

The app is a menu bar app with no Dock icon, and it needs macOS 15 or later.
`Ghostnote.xcodeproj` holds the app target, which sits in `App/` and uses the Swift package.
XcodeGen makes the project from `project.yml`, and both files are committed.
Run `xcodegen generate` after you add or remove a file in `App/`.
The project signs with the development certificate of team `L9G66SYUL8`. A build with `CODE_SIGNING_ALLOWED=NO` signs nothing.

    xcodebuild -project Ghostnote.xcodeproj -scheme Ghostnote build

- Option Command N opens the panel on the current context. You can record another hotkey in Settings.
- The panel never makes Ghostnote the front app. An unpinned panel hides when it loses the key, and a pinned panel stays and follows the context.
- The panel shows the app note first, and each deeper scope under it, widest first.
  A scope that reads no permission shows a row that opens the Accessibility setting. App notes need no permission.
- The editor shows the Markdown source styled, with larger headings, bold, italic, and `- [ ]` boxes that a click toggles. The file holds the text you typed.
- Typing saves after a short pause. A note is made only when you type in an empty scope.
  A save that the store refuses because the file on disk is newer shows that note, and keeps your text until you pick one.
- The settings hold the personal folder (`~/Documents/Ghostnote` by default), the optional team folder, the hotkey, and the author name.
  With a team folder, personal and team notes sit side by side, and the column you type in picks the folder of a new note.
- The menu bar icon gets a dot when a scope of the current context has a note. The menu opens the notes folder in Finder.

For a check that must not touch your folders, launch the binary with `GHOSTNOTE_HOME` set to a temporary folder.
The app then keeps notes, the index and the settings under that folder and in memory, and writes to no other place.

`GhostnotePanel` stays as a developer tool: `swift run GhostnotePanel` shows the raw chain.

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
