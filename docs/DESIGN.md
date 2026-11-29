# Clearance: design

## The idea

A clearance sale makes room. So does this app. The name carries both meanings, and the
mark is a shop tag: a flat mango tag with an ink edge and a punched hole, tilted like it
was just hung on the rack. Empty states keep the joke going quietly ("Nothing on the rack
yet", "No doubles on the shelf", "Everything must go? Only what you pick.").

## One big idea per screen

- **Map**: a squarified treemap of the folder you're in. Tiles keep close to square so
  sizes compare by eye. Next to it, the same items as a list from biggest to smallest,
  each with a one-click Reveal in Finder ring.
- **Duplicates**: sets of identical files, biggest savings first. Nothing is picked for you.
- **Growing**: folders that grew fast this week, with how much and since when.

## The frame

- **Paper** `#FAFAF7` ground, **ink** `#313D45` for text and marks, **mango** `#FFD100`
  leading. No other colours. Mango means "picked" or "just happened".
- **Type**, picked for this project: Futura Condensed ExtraBold for the wordmark and big
  numbers (the price-tag voice); Avenir Next for quiet, small, left-aligned captions;
  the system monospaced face for paths, so long paths read cleanly. All three ship with macOS,
  so the app stays small.
- **Buttons** are thin rings with line icons and a small word underneath. They fill with
  mango while pressed. Disabled rings dim but keep their place, so rows never shift.
- **Print texture on big areas only**: folders are flat ink tint, files are halftone dots,
  bundles of small items are hatched. Shape and pattern tell kinds apart, never colour alone.
- **No paths on the map.** The full path, size, item count and the last action's
  confirmation live in the info bar along the bottom.
- **Every click answers**: buttons flash mango, and a short confirmation appears in the
  info bar ("Revealed in Finder", "Moved 2 items to the Trash, 4.2 GB").
- **Controls never overlap content.** Tabs, the info bar and action rows are their own
  rows with hairlines between them.
- Hairline rules, plenty of empty ground, no boxes around headings, no gradients or soft
  shadows. The app icon's only depth is a hard-edged flat shadow, like print.

## Safety

Nothing is deleted for good. Removal always goes through the Trash after a confirmation
that shows the total. The scan root and its direct children, the home folder (and the
folders above it), the home Library folder itself, and macOS system locations are
protected: the Trash button stays dimmed for them.
