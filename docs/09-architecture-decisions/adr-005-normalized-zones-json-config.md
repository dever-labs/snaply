# ADR-005: Normalized zones with integer ids in one JSON file

## Context

Users must be free to define any zones they like, address them from the keyboard, use them across displays of different sizes, and ideally version or share them.

## Decision

- A **zone** is `{id, x, y, width, height}` with coordinates as fractions (0…1) of a display's usable area and an integer `id` ≥ 1 chosen by the user.
- A **layout** is a named list of zones. They may leave parts of the display uncovered. The editor keeps them tiled (shared edges move together) unless the layout sets `allowOverlap`, in which case they may overlap or nest.
- **Displays map to layouts** by display UUID.
- Everything lives in one human-readable JSON file that is watched and reloaded.
- Decoding is lenient about missing keys and strict about wrong types; a sanitizing pass repairs values.

## Consequences

- The same layout works on a laptop panel and an ultrawide, and adapts when the Dock moves.
- The zone id is simultaneously what the overlay shows and what the shortcut addresses; ids 1–9 are reachable by shortcut, higher ids by drag only.
- No grid restriction: anything expressible as rectangles is possible. The price is that the editor needs edge snapping to make tidy layouts easy (it has it).
- Fractions alone cannot express "this zone is always 1720 pt wide". An optional `fixedWidth` per zone covers the horizontal case: the columns under a locked zone get that width, the other columns keep their proportions and share the rest, and the whole thing is ignored on a display where the locked zones would need more than 80 % of the width. There is no fixed height.
- The file can be kept in dotfiles and synced; display UUIDs are machine-specific, so assignments do not transfer but layouts do.
- A `version` field exists for future migrations; there is only version 1 so far.
