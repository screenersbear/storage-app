# Handoff for Claude Code on the Mac

Clearance was written in the cloud, where macOS code can't be run. Its engine
(`Sources/StorageCore`) is tested on Linux and macOS; the app (`Sources/Clearance`) is
compiled and screenshotted on a GitHub macOS runner on every push (see
`.github/workflows/build.yml` and `Scripts/ci-screenshots.sh`). The latest screenshots land on the
`ci-screens` branch (`git fetch origin ci-screens`).

## Where things are

- `Sources/StorageCore`: scanning (`DiskScanner`), partial refresh (`Refresh.swift`), the
  saved scan (`TreeCache`), treemap maths, duplicates, growth history, capacity, Trash plans.
- `Sources/Clearance`: the SwiftUI app. `AppModel*.swift` hold state and actions; one view
  per file. `ChangeTracker` reads the FSEvents log to refresh only changed folders.
- For the brain: `StorageCore/BrainNotes.swift` writes what he clears out, the duplicate copies he removes and
  the reports he exports as short lines for shakusky's mother (`connected/clearance/`, her
  `docs/lesson-format.md`), only on a Mac where she is. `AppModel+Brain.swift` calls it; Settings has a
  switch for each kind. Never a path or what's inside a folder.
- `Sources/IconMaker`: draws the app icon; `Setup.command` turns it into an .icns.
- `docs/DESIGN.md`: the look and why.
- `windows/`: Clearance for Windows (see CLAUDE.md). `install.ps1` is the one-line install;
  `Clearance.Start` keeps `Developer\clearance\versions\<id>` current from the `windows-latest` release
  and opens the app; `ci/` holds the GitHub build's package, sample and walk-through scripts.

## How to work here

1. Run `bash Setup.command` to build and install, and go through `CHECKS.md` after a change you can see.
2. Fix what fails, keeping files under 300 lines and one job per file.
3. Run `swift test` before pushing. Keep logic in StorageCore with tests where possible.

## Rules the app must keep

- Nothing is ever deleted for good: removal only moves items to the Trash (Recycle Bin on Windows,
  never on a network drive), after a
  confirmation that shows the total size.
- Duplicates never offers a file that an app, a tool or a code project loads (`AppFiles`, on both systems). The same
  library in two apps isn't a spare copy: on 17 Dec 2026 clearing 54 of those broke a dozen apps. The map still lets
  him clear a whole app or cache folder.
- Every click gives visible feedback. Controls never overlap content; control rows stay
  aligned even when a button is dimmed.
- Paths never go on the map; they go in the bottom info bar.
- Free tools only, small app, no outside packages.
