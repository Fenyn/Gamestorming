# Condition badges

The game shows the 16x16 badges in `pixel/`, written by `tools/art/draw_pixel_badges.py` (2026-12-27).

- `pixel/own/`: 16 badges drawn for Ungilded, row by row in the script. The colours are measured from the Raven icons, the shapes are ours.
- `pixel/raven/`: 28 badges from Raven Premium by Clockwork Raven Studios, a bought pack. 24 are unchanged. We changed `offguard` (red bar), `enfeebled` (red arrow), `stupified` (split in two) and `brokenarmor` (crack). Git hides this folder and it must stay hidden, because the pack may be used in a game but not shared.

A clone without `pixel/raven/` shows the older badges for those names.

The 65 older badges beside this file and their `tiles/` were drawn for Ungilded by code on a 22x22 grid. None was traced from another icon set.

- `tools/art/draw_condition_badges.py` draws 64 of them (2026-12-27).
- `tools/art/draw_broken_armor.py` draws `brokenarmor.png`.

Until 2026-12-27 the 64 came from a Roll20 Marketplace pack (item 21475), which came with no licence. Do not copy its files back in.
