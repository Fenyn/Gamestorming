# Player creator

These scripts draw the hero a player makes for Freeplay. They draw the body, hair, faces, beards, headwear, six outfits, eight armor looks, the weapons and off-hand items, and every standing, walking, fighting and farming picture.

## Install

Python 3.13 with numpy and Pillow:

    pip install numpy pillow

## Run

Run this from the `ungilded` folder and give it a folder outside the repo:

    python tools/art/player_creator/draw.py ../../player_creator_out

It takes about 12 minutes. `--jobs 4` limits it to four processes at once (the default is 6). `--pack-only` skips the drawing and packs the pictures from the last run again.

## Output

- `player_creator_out/cells` holds the drawings of each script.
- `player_creator_out/game` holds the finished files, in the same folders as in the game: `assets/sprites/heroes/own`, `assets/fx/thrown` and `scenes/fx/own`.

The scripts never change the game's own files. To use a new drawing, copy it from `player_creator_out/game` into the project.

## Scripts

| File | What it draws |
| --- | --- |
| `base_heads.py`, `heads5.py`, `colours5.py` | heads, hair, faces, beards, headwear and their colors |
| `outfits5.py`, `body5.py`, `field_rig/` | the body in each outfit or armor look, standing, walking and running |
| `fight5.py`, `motions5.py`, `blows5.py`, `arms5.py`, `fight_rig/` | the fight pictures and the arms for each weapon |
| `weapons5.py`, `shafts5.py` | weapons, shields and thrown items |
| `armor_field.py`, `armor5.py`, `armor7.py`, `armor8.py`, `arms8.py` | the armor looks |
| `farm5.py` | farm work and fishing |

`plug5.py` and `join5.py` fit the head and arms to the body. `places.py` holds the folders. `tools/art/own_hero` packs the drawings into the files the game loads.

A script can also run alone with one outfit or armor look, for example `python tools/art/player_creator/body5.py coat`. Its drawings then go to `tools/art/player_creator/cells`, unless `PLAYER_CREATOR_OUT` names another folder.

## What it reads

- `assets/sprites/heroes/own/weapons.json` says which drawing and motion each weapon uses. Edit it to add a weapon.
- The falling and lying pictures are repainted from Aldric's sprites in `assets/sprites/heroes/player_prologue` and `player_v3`.
- `fight_rig/layers` and `fight_rig/walk` hold the project's own leg and shield pieces.
- `farm5.py` uses the farm tools in `tools/art/farm_tools`.
- `field_rig/joints.json` holds joint positions of the walk and jog clips from the Quaternius Universal Animation Library, which is CC0.
