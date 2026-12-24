# Clearance

A small, clean app for Mac and Windows that shows what's filling your disk.

- A map of every folder by size, one click from Finder.
- Duplicate files found by content, so you can keep one copy. Files that apps load are left out.
- A heads-up when a folder grows fast or space runs low.
- A report of what takes the most space, exportable as a PDF or CSV.
- Removal only ever moves things to the Trash (the Recycle Bin on Windows), after you confirm.

Links open it at a place (App Hub's GO TO APP uses them): `clearance://settings` opens Settings, and
`clearance://settings/brain` opens Settings at For the brain. From Terminal: `open clearance://settings/brain`.

## Install or update

```bash
[ -d ~/Developer/storage-app ] || git clone https://github.com/screenersbear/storage-app ~/Developer/storage-app; cd ~/Developer/storage-app && git pull && bash Setup.command
```

Needs macOS 13 or later and Apple's free Command Line Tools (`xcode-select --install`).

## Windows: install once

Paste this into PowerShell and press Enter:

```powershell
irm https://raw.githubusercontent.com/screenersbear/storage-app/main/windows/install.ps1 | iex
```

It installs Microsoft's free .NET 10 Desktop Runtime if it isn't there, puts Clearance in
`Developer\clearance`, and adds it to the Start menu and the desktop. After that Clearance updates
itself each time it opens (and from the tray), so there's nothing to run again. It scans any drive,
mapped network drives like Z: included; network drives have no Recycle Bin, so nothing is ever
removed there. Needs Windows 10 or 11.

## Develop

```bash
swift test        # Mac engine tests (also run on Linux)
swift build       # the Mac app
dotnet run --project windows/Clearance.Tests      # Windows engine tests (any OS, .NET 10 SDK)
dotnet build windows/Clearance.App                # the Windows app (builds anywhere, runs on Windows)
```

See `docs/DESIGN.md` for the look, `CHECKS.md` for checks on a real Mac or PC, and
`HANDOFF.md` for where things are.
