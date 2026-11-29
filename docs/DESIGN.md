# Clearance: design

## The idea

A clearance sale makes room. So does this app. The name keeps that pun, but the look is
its own world: the clean menu of a Y2K handheld (wave bands drifting behind a cross-bar of
line icons), drawn flat and quiet, in cool colours only.

The mark is a disc with a centre hole (Y2K optical media) and one quarter cleared out and
pulled away: a disk, and the space you
get back. It is built from one ring cut into parts, like a split-circle specimen. Empty
states keep the sale joke going quietly ("Nothing on the rack yet", "Everything must go?
Only what you pick.").

## One big idea per screen

- **Map**: a squarified treemap of the folder you're in. Tiles keep close to square so
  sizes compare by eye. Next to it, the same items as a list from biggest to smallest,
  each with a one-click Reveal in Finder ring.
- **Duplicates**: sets of identical files, biggest savings first. Nothing is picked for you.
- **Growing**: folders that grew fast this week, with how much and since when.

## The frame

- **Colours, all cool**: icy paper `#F3F7FA`, slate ink `#313D45` for text and marks,
  **aqua** `#3CC4D8` leading (picked, pressed, just happened), deep aqua `#0E7C8C` for small
  marks and thin bars, silver `#C3CDD5` for the icon's shadow. Ice `#CFE9F3` and lavender
  `#C8C6F0` appear only in the wave bands. No blue and pink pairs, no warm colours.
- **Type**, picked for this project: SF Pro Rounded, the system's rounded face, for the
  wordmark (lowercase), big numbers and captions, which gives the soft handheld-menu voice;
  the system monospaced face for paths. Both ship with macOS, so the app stays small.
- **Wave bands**: three flat, overlapping translucent ribbons behind the header and tabs
  only, so they never sit under the map or the lists. Overprint, not gloss: no gradients,
  glows or soft shadows.
- **Tabs** are a cross-bar: a line icon over a small word. The picked tab grows, its icon
  turns deep aqua and a short aqua bar sits under it.
- **Panels and tiles** are rounded white sheets with hairline edges. Folder tiles are tinted
  aqua, deeper for bigger folders; files are a deep aqua halftone; bundles of small items
  are hatched. Shape and pattern tell kinds apart, never colour alone.
- **Buttons** are thin ink rings with line icons and a small word underneath, white at rest
  and aqua while pressed. Disabled rings dim but keep their place, so rows never shift.
- **No paths on the map.** The full path, size, item count and the last action's
  confirmation live in the info bar along the bottom.
- **Every click answers**: rings fill aqua, and a short confirmation appears in an aqua
  capsule in the info bar ("Revealed in Finder", "Moved 2 items to the Trash, 4.2 GB").
- **Controls never overlap content.** Tabs, the info bar and action rows are their own
  rows with hairlines between them.
- Plenty of empty ground and no boxes around headings. The app icon's only depth is a
  hard-edged flat silver shadow under the disc.

## Safety

Nothing is deleted for good. Removal always goes through the Trash after a confirmation
that shows the total. The scan root and its direct children, the home folder (and the
folders above it), the home Library folder itself, and macOS system locations are
protected: the Trash button stays dimmed for them.
