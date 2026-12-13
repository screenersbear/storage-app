# Clearance

A small, clean Mac app that shows what's filling your disk.

- A map of every folder by size, one click from Finder.
- Duplicate files found by content, so you can keep one copy.
- A heads-up when a folder grows fast or space runs low.
- A report of what takes the most space, exportable as a PDF or CSV.
- Removal only ever moves things to the Trash, after you confirm.

Links open it at a place (App Hub's GO TO APP uses them): `clearance://settings` opens Settings, and
`clearance://settings/brain` opens Settings at For the brain. From Terminal: `open clearance://settings/brain`.

## Install or update

```bash
[ -d ~/Developer/storage-app ] || git clone https://github.com/screenersbear/storage-app ~/Developer/storage-app; cd ~/Developer/storage-app && git pull && bash Setup.command
```

Needs macOS 13 or later and Apple's free Command Line Tools (`xcode-select --install`).

## Develop

```bash
swift test        # engine tests (also run on Linux)
swift build       # the app
```

See `docs/DESIGN.md` for the look, `CHECKS.md` for checks on a real Mac, and
`HANDOFF.md` for where things are.
