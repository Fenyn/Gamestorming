# 3D scenery

Actors are sprites, scenery is models. These models replace flat scenery on the outside maps and on fight boards. The room props (`rooms_*`) share this folder, the shader and the catalog. Their build scripts are `draw_rooms.py`, `draw_room_nature.py` and `draw_room_cuts.py`. Models that follow bought sprites go in `assets/models/room_cuts/`, which git ignores.

## Style

- 64 texture pixels to a metre. Nearest filtering, no mipmaps.
- Flat-shaded faces and a clear outline from every side.
- Paint in broad steps of colour. Leaves are 12 to 15 pixels long. Smaller ones look noisy beside the room props.
- Trees and stones cast shadows. Grass and flowers do not.
- One model stands on one tile. Its height stays near the height of the sprite it replaces, so it hides no more of a creature.

## Models

| Model | Triangles | Height |
|---|---|---|
| `tree_round_a`, `_b` | 582, 574 | 3.9 m |
| `tree_great` | 678 | 6.2 m |
| `conifer_a`, `_b` | 604, 509 | 5.0, 4.3 m |
| `bush` | 314 | 1.0 m |
| `bush_low` | 262 | 0.46 m |
| `boulder_a`, `_b` | 74 | 0.6 m |
| `rock`, `pebble` | 20 | 0.3, 0.1 m |
| `standing_stone` | 72 | 2.1 m |
| `grass_low_a`, `_b` | 90 | 0.4 m |
| `grass_tall_a`, `_b` | 108 | 0.6 m |
| `fireweed` | 92 | 0.55 m |
| `flowers_red`, `flowers_mixed` | 150 | 0.2 m |
| `mushroom` | 102 | 0.2 m |

## How they are built

- **Green round tree (oak):** a trunk with three thin limbs under eight tilted shelves of leaves at different heights (`tree_round`, `oak_crown`). Leaf cards lie nearly flat over each rim, so the outline is leafy from above. Cards that face outward make a smooth ball from the game's camera. Each shelf has one light direction, and it is dark under a higher shelf. The limbs stay behind when the leaves fade, so keep them few.
- **Bush:** lobes. Each lobe has a dark core with leaf cards over it that face outward. The top is lit and the underside is dark.
- **Conifer:** rings of drooping boughs round a dark cone. Each bough is a folded blade.
- **Grass:** thin folded blades from a patch 0.34 m wide. Blades from one root look like an aloe.
- **Stone:** a rough solid with flat faces, broad patches of grey, and moss on top or at the foot.

## Colours

`atlas.res` holds no colours. Red is the step on a ramp (0 dark, 7 light) and green is the ramp. `palette_<season>.res` gives the colours, one row for each ramp. The seasons are summer, autumn, swamp, snow and dead, each with its own `scenery_<season>.tres`. A new season is a new entry in `SEASONS` in `draw_scenery_atlas.py` and a new material.

## Add a model

1. Add its shape to `tools/art/scenery/build_scenery.gd`. If it needs a new surface, add a region to `draw_scenery_atlas.py` and to the table in `build_scenery.gd`.
2. Run `python tools/art/scenery/draw_scenery_atlas.py`.
3. Run `Godot --headless --path . -s tools/art/scenery/build_scenery.gd`. It writes `.res` files, so there is no import step.
4. Look at it with `view_scenery.gd`. The file's header has the command.
5. For low scenery, add a line to `scripts/props/SceneryCatalog.cs` with the path of the sprite it replaces. `SceneryBatch` draws all of one kind together.
6. For anything tall enough to hide a fighter, add the mesh to `Models` in a `scenes/props/tree_*.tscn` scene. `TreeProp` then thins it to dots where it covers the board and hides it near the camera.

## Shaded side and fading

The scenery shader has a per-instance `fill`: soft blue-green light on the shaded side, so trees never go black. `TreeProp` sets it from `ModelFill` (0.4). A model in front of a fighter fades to `ModelGhostShare` (0.06). The boughs of a green fir (the needle ramp) fade down to the squares they cover, and its trunk stays. A share under 0.05 marks a snow tree: it fades as one surface, at the depth of its trunk, and its dots turn to snow.

## The rooms' stones and oasis plants

Snow, desert and swamp stones, oasis grass and the red flower. Their shapes are in `tools/art/scenery/build_room_nature.gd`, which extends `build_scenery.gd`. `draw_room_nature.py` copies the stone and moss from `atlas.png`, paints the leaf and petal, and holds the three palettes (`rooms_snowstone`, `rooms_desert`, `rooms_swampstone`). They read no sprite. Run `draw_scenery_atlas.py` first, then the two commands in the header of `draw_room_nature.py`.

The same scripts build the cave webs (`rooms_cave_web_*`) and the glowing mushrooms (`rooms_glow_shroom_*`). `SceneryGlow.cs` sets how strongly the mushrooms shine through `fill`. The swamp uses `scenery_rooms_glow`, the sewer rooms `scenery_rooms_glow_cave`.

The snow, bare and dead trees come from `build_room_trees.gd`, which runs after `build_room_nature.gd`. `view_room_trees.gd` shows them. `limb` draws a tapered branch and `lay` puts snow or moss along its upper side. The snow pines are the shared conifer with a snow pad on each bough. The `rooms_snow_pine_far_*` models have the same outline and a third fewer triangles; `TreeProp.FarModels` uses them two squares or more outside the board. The round snow trees and bushes are leaf clumps, snowy above and dark below (`snow_crown`). Palettes: `rooms_snowtree`, `rooms_deadwood`, `rooms_swampwood`, `rooms_drywood`. They read no sprite.

Snow is one ramp (`SNOW` in `draw_room_nature.py`) for the trees and the rocks. Snow loads are shaded round (`soft`). In flat faces they look like stone.

The Prologue sewer uses `scenery_rooms_sewer`: the room props' atlas with duller bones, because the lantern falls straight on them. `FloorClutter.AddModel` picks it.

## Sewer details

The folder `sewer/` holds the small models for the sewer rooms, all our own work: 13 for S1 and S2, and 30 for S3 to S9. In `tools/art/sewer_details/`, run `draw_atlas.py` for the texture, `build_details.gd` for the models and `make_scenes.py` for the scenes in `scenes/props/sewer/`. The scenes also use ward household, street and room models with darker copies of their materials (`ward_*.tres`). The ward's own materials are unchanged. The shader is `detail_prop.gdshader`, which takes the room shade. The models for S3 to S9 have their own texture, `deep_atlas.res`: run `draw_deep_atlas.py`, then `build_deep.gd`, then `make_scenes.py`. Webs, scum, grease, the tally and the worn path use `detail_film.gdshader`, which lets the stone show through.

## Life on the outside maps

The `life_*` models, palettes and materials are our own work, built by `tools/art/outer/build_life.gd`. Run it headless with `-s res://tools/art/outer/build_life.gd`. Each look in its `LOOKS` table is a palette and a material `scenery_life_*.tres`. `life_atlas_low.res` is the shared atlas with leaves and fruit on the row that fades down to the ground, for low trees whose crown hangs over the party (`life_apple`, `life_thorn`, `life_birch`). The scenes that place them are `scenes/world/landmarks/details/`. `FieldSegment.Details` loads them, and `FieldSegment.Details.cs` logs a prop that blocks an exit, a chest or a monster.

## Switch

`SceneryCatalog.On` is on by default since 2026-12-24. In a debug build, press F9, open Jump and clear "3D scenery" for the flat pictures. The next map or fight uses it.

## Sources

All models, textures and palettes for the outside set are our own work, built by the scripts above. No bought or downloaded files are in them. `scenery_room_cuts.tres` and its models belong to the room props and are in `assets/models/room_cuts/`, which git ignores.

References, for study only, are in `design/scenery3d/refs/` (`chosen.jpg`, and `candidates.txt` for the source files):

Four shots of Octopath Traveler, two of Octopath Traveler II and two of Final Fantasy Tactics: The Ivalice Chronicles. Taken from the set as a whole:

- Conifers are rings of drooping boughs.
- Broad crowns are leaf clumps over a dark core, with a lit top and a dark underside.
- Trees cast shadows on the ground.
- Stones have flat faces and a pixel texture.
- Grass stands in short separate tufts.

## The homestead

The `life_yard_*` models are the homestead's planning board, stump, old footings, broken bridge ends, tent, chopping block, furrows, wheel tracks, damp ground, straw, plough and fallen scarecrow. Our own work, built by `tools/art/outer/build_homestead.gd`. The map and what stands on it come from `tools/world/homestead/draw_homestead.py`. Plants there set `sway` in `scenery.gdshader` for the wind; it is 0 everywhere else.

The `life_crop_*` and `life_soil_*` models are the homestead's crops in four growth steps and its tilled earth, dry and wet. Our own work, built by `tools/art/outer/build_crops.gd`. `scripts/homestead/FarmPlots.cs` places them.

The `homestead/` models are the farm's finished buildings, their frames, the scaffold, the oven, the coop and the trader's cart. Our own work, built by `tools/art/homestead/build_houses.gd` on the ward's timber parts, with the ward atlas regraded by `draw_house_atlas.py`. `tools/world/homestead/draw_buildings.py` writes the scenes in `scenes/homestead/buildings/`, and `building_sites.tscn` says which ruin each one replaces. A `_lit` model holds only the window panes that shine after dark.

## The overgrown farms

The models of the farm rooms (barn posts, stalls, loft front, rails, hay and doors, the mill house, wheel and stones, old beams, windfalls and the cellar tunnel) are our own work, built by `tools/art/outer/build_farm_rooms.gd`. The room dressings in `tools/world/room_life/table_farm.py` place them.
