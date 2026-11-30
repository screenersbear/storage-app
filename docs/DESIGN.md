# Clearance: design

## The idea

A clearance sale makes room. So does this app. The name keeps that pun, but the look is
its own world: a glowing phosphor-green readout on deep green, like the HUD in a late-90s
anime, drawn with curves instead of boxes. Contour lines, eccentric rings, a wire grid
that bends up into a wave, dashed connectors running to node dots, rounded panels and
pill labels.

The mark is a disc's grooves drawn as eccentric rings (all leaning toward the lower left,
like a record or an old acoustics textbook cover), with the top-right quarter cleared out
and pulled away as a dashed ghost: a disk, and the space you get back. Empty states keep
the sale joke going quietly ("Nothing on the rack yet", "Everything must go? Only what you
pick.").

## One big idea per screen

- **Map**: a squarified treemap of the folder you're in, drawn as a contour map: each
  folder tile is filled with concentric rounded lines, and bigger folders get more of
  them, so the map ranks at a glance without colour. Next to it, the same items as a list
  from biggest to smallest, each with a one-click Reveal in Finder ring. When a folder is
  picked, a dashed curve joins its tile's node dot to its row in the list.
- **Duplicates**: sets of identical files, biggest savings first. Nothing is picked for you.
- **Growing**: folders that grew fast this week, with how much and since when.
- **Report**: what's taking the most space right now, on one page: the total scanned,
  free space, the top level, the biggest folders (skipping folders that only wrap one
  bigger folder) and the biggest single files, each with its path and share, plus the
  duplicate and growth highlights. Export PDF saves a print version of the look (dark
  green ink on pale paper, Letter pages); Export CSV saves the raw list for a spreadsheet.
  Both go through the standard save panel (File > Export Report, cmd-E / cmd-shift-E).
  Each section has a Copy button that puts just that section on the clipboard as plain
  text: a header, then each item's name and size with its full path under it.

## Motion

Calm and small, never in the way of reading:

- The wire wave behind the header drifts slowly (three gentle motions of 9 to 14 seconds,
  so it never visibly loops). It pauses when Clearance isn't the app in front.
- The free-space ring sweeps round to its figure on launch and when free space changes.
- Picking a tile sends one soft ring of light off its edge, and the dashed line to its
  row draws itself along its path. Both play once per pick.
- While scanning, a pale band slides slowly along the progress bar.

With Reduce Motion on (System Settings > Accessibility > Display) all of it holds still.

## The frame

- **Colours, one green family**: ground `#06120C`, panels `#0A1C13`, tiles `#0B1F15`,
  **phosphor** `#B8F36B` leading (lines, marks, what's picked or pressed), dim `#3F7A47`
  for contours and quiet lines, faint `#1E4128` for hairlines and the backdrop grid, text
  `#DDFFC2`, quiet text `#86AE88`, pale `#C4EEA0` for big numbers and a picked tile's
  label, and dark `#0B2A16` for text on a phosphor fill. No blue and pink, no warm colours.
- **Glow** stays on lines and marks only (outlines, rings, the mark, the gauge), never
  behind body text, so everything stays readable.
- **Type**, picked for this project: SF Pro Expanded for the wordmark and big numbers (the
  wide, technical HUD voice), SF Pro for names, and the system monospaced face for paths,
  sizes and the small spaced-out capitals. All ship with macOS, so the app stays small.
- **Warped grid**: a faint wire floor that bends up into a wave, behind the header and tabs
  only, so it never sits under the map or the lists.
- **Tabs** are rounded pills in monospaced capitals: outlined at rest, filled phosphor with
  dark text when picked.
- **Free space** is a ring gauge with quiet rings inside, like a HUD badge, with the free
  space in words beside it and a filled "Low space" pill when it's tight.
- **Panels and tiles** are rounded, with phosphor outlines on the tiles. Files are a dot
  screen; bundles of small items are hatched with a dashed edge. Shape and pattern tell
  kinds apart, never colour alone. A picked tile lights up from inside with a thick outline.
- **Buttons** are glowing phosphor rings with line icons and a small word underneath,
  filling phosphor while pressed. Disabled rings dim but keep their place.
- **No paths on the map.** The full path, size, item count and the last action's
  confirmation live in the info bar along the bottom.
- **Every click answers**: rings fill while pressed, and a short confirmation appears in a
  phosphor pill in the info bar ("Revealed in Finder", "Moved 2 items to the Trash, 4.2 GB").
- **Controls never overlap content.** Tabs, the info bar and action rows are their own rows.
- The app icon is the ring mark glowing over the wire wave on a near-black green tile; the
  menu-bar icon is the same mark as a template image, so macOS tints it.

## Safety

Nothing is deleted for good. Removal always goes through the Trash after a confirmation
that shows the total. The scan root and its direct children, the home folder (and the
folders above it), the home Library folder itself, and macOS system locations are
protected: the Trash button stays dimmed for them.
