# Aldric's farm tools and fishing

Draws the tool and fishing pictures in `assets/sprites/heroes/player_farm`, `rod_tips.json`, `hand_points.json`, and the six fish in `assets/fishing/hanging`. Needs Python with numpy and Pillow.

    python tools/art/farm_tools/draw.py            writes what changed, with its normal maps
    python tools/art/farm_tools/draw.py --check    writes nothing, names what differs

It takes about half a minute. New pictures need a Godot import. Names and times are in `clips.py`; the game reads the times from `sprite.tres`, so change both.

- `raster.py`, `limbs.py`, `aldric.py`, `wear.py`, `body.py`, `held.py`, `check_picture.py`: the figure, his homestead clothes, what he holds, the palette check
- `swing.py`, `hoe.py`, `swings.py`, `front_hits.py`: hoe, pickaxe and axe
- `other_tools.py`: sowing, watering, picking, scythe
- `fishing.py`, `hanging_fish.py`: the rod clips and the fish
- `parts/`: Aldric without arms from five sides, painted from our own brief and our own sprite

The stand, walk and run pictures in `player_farm` are not drawn here.
