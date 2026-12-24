# Game art

This repo is public. Git ignores everything in this folder except art made for this project and art under an open licence. `.gitignore` here names those files.

- Bought packs, closed licences and files whose source is not written down stay hidden, so a fresh clone lacks them.
- To publish a new folder, write down its source, then add it to `.gitignore` here and to `tools/art/finished_art_list.py`.
- `python tools/art/check_public_art.py` fails when git would publish a file that is not on that list.

## Open licences used here

| Files | Source | Licence |
| --- | --- | --- |
| `fonts/pixeloid/` | Pixeloid Sans, GGBotNet | SIL Open Font License 1.1, `fonts/pixeloid/License.txt` |
| `shaders/vfx/vfx_essential*` | VFX Essential, Excifroge | MIT, `shaders/vfx/LICENSE.txt` |
| `ui/hud_icons/`, `ui/map_icons/` | Kenney Board Game Icons | CC0, `License.txt` in each folder |
| `ui/kenney/` | Kenney Fantasy UI Borders, recoloured | CC0, `ui/kenney/SOURCES.md` |

The other files git shows here were made for Ungilded, some of them with image tools and then finished on the pixel grid.
