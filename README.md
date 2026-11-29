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
