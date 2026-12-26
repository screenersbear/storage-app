# Checks to run on the Mac

The engine's tests run anywhere (`swift test`). These checks need the real app on a real
Mac. Claude Code on the Mac can run them and fix anything that fails.

## 0. It builds and opens

- [ ] `bash Setup.command` finishes and opens Clearance from /Applications.
- [ ] The Dock and Finder show the cleared-disc icon.
- [ ] First run shows the Full Disk Access screen. After turning access on in System
      Settings and coming back, the scan starts by itself.

## 1. Accuracy (sizes match Finder)

- [ ] Pick three folders of different kinds (for example Pictures, Downloads, one app in
      /Applications). In Finder, Get Info on each and note "on disk" and the item count.
- [ ] In Clearance, pick the same folder: the info bar's "on disk" figure matches Finder's
      within 1%, and the item count matches.
- [ ] Known differences to expect (and not "fix"): hard-linked files count once in
      Clearance; APFS clones and iCloud files that aren't downloaded show what they take
      on disk, which can be less than their size.
- [ ] The startup disk's total looks right next to "used" in the header (the gap is
      system space macOS doesn't let apps read).

## 2. Speed

- [ ] A full scan of the startup disk finishes in a couple of minutes (note the time the
      info bar shows when it's done).
- [ ] Quit and reopen: the last scan shows at once ("Opened your last scan"), then only
      changed folders are looked at again. Reopen to map should feel instant.
- [ ] Make a change (copy a 1 GB file into Downloads), choose Scan > Check for Changes:
      Downloads grows by about 1 GB without a full rescan.
- [ ] While the menu-bar helper runs in the background, Activity Monitor shows Clearance
      near 0% CPU between checks.

## 3. Feel

- [ ] Every big folder is one click from Finder: the ring at the end of each list row,
      and Reveal in the info bar.
- [ ] No paths on the map. Hovering or picking a tile shows the full path in the info bar.
- [ ] Every click shows something: rings fill phosphor while pressed and a confirmation
      appears in the info bar.
- [ ] Nothing overlaps: tabs, map, list and info bar each keep their own row. The four
      info-bar rings stay in place when some are dimmed.
- [ ] The look matches docs/DESIGN.md: phosphor green glowing on deep green, contour lines
      in the folder tiles (more for bigger folders), a dot screen for files, hatching for
      small-file bundles, and a dashed curve from the picked tile to its row in the list.
- [ ] After updating, the Dock and Finder show the new green ring icon (Setup.command
      restarts the Dock). If the old icon lingers, log out and back in once.

## 3b. Report

- [ ] The Report tab (cmd-4) lists the same biggest folders and files you'd expect from the
      map, with sizes that match the info bar.
- [ ] Export PDF opens the save panel; the PDF opens in Preview, reads well and prints
      cleanly in black and white.
- [ ] Export CSV opens in Numbers or Excel with one row per item and sizes in bytes.
- [ ] Copy on a section (for example Biggest files) and paste into Notes: only that
      section, each line a name and size with its full path under it.
- [ ] The header wave drifts slowly and stops when another app is in front; with Reduce
      Motion on, nothing moves. Activity Monitor shows little CPU while it drifts.

## 3c. Its own window (windowed mode)

- [ ] `Scripts/window-check.sh` says "WINDOW pass" and leaves window-normal, window-small and window-full
      pictures in build/screens.
- [ ] Out of full screen: no Mac title bar, dots or shadow; the phosphor edge, the bar and the bottom ticks.
      Drag by the bar; double-click it; resize from every edge.
- [ ] Drag the window small: it turns into the badge where it is, and back when dragged big. The compact
      button (arrow into a box) does the same in one click and comes back to the same size and place.
- [ ] The badge's bottom line opens the normal window on Growing (or the Map). Full screen shows no frame.

## 4. Safety

- [ ] Move to Trash always asks first and shows the total. The item lands in the Trash
      and can be put back.
- [ ] The Trash ring is dimmed for /Applications, /Users, the home folder, ~/Library and
      anything under /System.
- [ ] Duplicates lists only his own files: nothing inside an app, the Library (except iCloud Drive and other
      cloud folders), a hidden folder, node_modules, a Python setup or a code project (`AppFiles.swift`).
- [ ] In Duplicates, picking every copy of a file and pressing Trash picked refuses
      ("Keep at least one copy").

## 5. Notifications and the menu bar

- [ ] macOS asks once to allow notifications.
- [ ] The disc shows in the menu bar with free space; closing the window keeps it running.
- [ ] Click a notification: Clearance opens on that folder (or on Duplicates).
- [ ] Settings can turn off notifications and the menu-bar helper.

## 5b. Links (App Hub's GO TO APP)

- [ ] `open clearance://settings/brain` in Terminal: Clearance comes up with Settings open, scrolled to For the brain.
- [ ] Same with Clearance closed first: it opens, then Settings at For the brain.
- [ ] `open clearance://settings`: Settings opens at the top.
- [ ] Close Settings, then open it by hand (Clearance menu, Settings…): it opens at the top, not at For the brain.
- [ ] On a Mac without Mother (no For the brain section): the brain link still opens Settings, with no error.

## Known quirk

Each build is signed with one local certificate ("Clearance Local Signing" in the login
keychain, made by `Scripts/sign-app.sh` the first time), so Full Disk Access carries over to
updates. The first update after that certificate is made needs access turned on once more.

- [ ] After a second `bash Setup.command`, Clearance opens straight to the map with no access screen.
- [ ] `codesign -d -r- /Applications/Clearance.app` shows `certificate leaf = H"..."`, not `cdhash`.
- [ ] If the access screen comes back anyway, Setup printed "one-off signature": the certificate
      couldn't be made or used. Keychain Access should show "Clearance Local Signing".

# Checks to run on the Windows PC

GitHub's `windows` job already installs each build with the real install line, scans a sample
folder, opens every tab, asks to move a file to the Recycle Bin (and answers Keep), exports the
report, moves itself to a newer version, and presses the buttons through Windows' automation
(pictures on the `ci-screens-windows` branch). These need the real PC:

- [ ] The install line runs in PowerShell, installs the .NET 10 Desktop Runtime if missing, and opens
      Clearance on C:. It's in the Start menu and on the desktop with the green disc icon.
- [ ] Scanning C: finishes in a few minutes; the C: total is close to "Used space" in Properties.
- [ ] The drive menu lists Z: (the NAS); scanning it works, and Recycle on Z: explains that network
      drives have no Recycle Bin and offers File Explorer instead.
- [ ] Recycle on a file in Downloads asks first with the size, and the file is then in the Recycle
      Bin and can be restored.
- [ ] Closing the window leaves the tray icon; its menu shows free space, Open, Scan again,
      Notifications, Open at sign-in and Quit.
- [ ] A low-space notification appears (Windows shows it as a toast) when a drive is under 15% free.
- [ ] After a push to main, opening Clearance shows "Updating Clearance…" briefly and runs the new
      version (`%LOCALAPPDATA%\Clearance\update.log` says "now on ...").
