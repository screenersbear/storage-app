# Clearance: notes for Claude

Read `HANDOFF.md` first (where things are, how to work, the rules the app keeps). `CHECKS.md` is the
checklist for a real Mac.

## Checks from a cloud session (Linux)

- `swift test` runs the engine tests (`Sources/StorageCore`). It needs a Swift toolchain; GitHub's
  `linux` job runs it in the `swift:6.1-noble` container. A plain cloud session has no Swift, so there
  the check is GitHub's Linux job (free: this repo is public).
- The app itself (`Sources/Clearance`, SwiftUI) only builds on macOS. GitHub's free macOS runner
  builds it and puts screenshots on the `ci-screens` branch on every push.

## Stays on the Mac

`Setup.command` installs, `CHECKS.md` walks the real app, Full Disk Access. Keep logic in StorageCore
with tests so most work can be checked without a Mac.

## Rules

Repo is public: code only, no personal paths or files. Removal only ever moves to the Trash.
Cloud sessions are the backup for when the Mac is off; the Mac is where Starky mostly codes.
