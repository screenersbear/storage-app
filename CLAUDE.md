# Clearance: notes for Claude

Read `HANDOFF.md` first (where things are, how to work, the rules the app keeps). `CHECKS.md` is the
checklist for a real Mac.

## Checks from a cloud session (Linux)

- `swift test` runs the engine tests (`Sources/StorageCore`). It needs a Swift toolchain; GitHub's
  `linux` job runs it in the `swift:6.1-noble` container. A plain cloud session has no Swift, so there
  the check is GitHub's Linux job (free: this repo is public).
- The app itself (`Sources/Clearance`, SwiftUI) only builds on macOS. GitHub's free macOS runner
  builds it and puts screenshots on the `ci-screens` branch on every push.

## Windows (`windows/`)

- C# on .NET 10 with WPF, no outside packages. `Clearance.Core` is the engine (a port of StorageCore
  with Windows paths, the Recycle Bin rules and the PDF writer); `Clearance.Tests` is a plain console
  runner (`dotnet run --project windows/Clearance.Tests`), runs on Linux too.
- `Clearance.App` (the window and tray) and `Clearance.Start` (the launcher that updates it) build
  on Linux (`EnableWindowsTargeting`) but only run on Windows. GitHub's `windows` job installs the
  build with the real install line, walks through it (`windows/ci/walkthrough.ps1`) and puts the
  pictures on the `ci-screens-windows` branch. On main it also replaces the `windows-latest` release,
  which is what the install line and the launcher download.
- Not on Windows: the notes for shakusky's mother (BrainNotes) and the FSEvents partial refresh (it
  does a quiet full rescan instead).

## Stays on the Mac

`Setup.command` installs, `CHECKS.md` walks the real app, Full Disk Access. Keep logic in StorageCore
with tests so most work can be checked without a Mac.

## Rules

Repo is public: code only, no personal paths or files. Removal only ever moves to the Trash or the Recycle Bin.
Cloud sessions are the backup for when the Mac is off; the Mac is where Starky mostly codes.
