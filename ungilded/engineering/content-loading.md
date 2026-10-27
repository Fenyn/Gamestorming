# Content loading (O04)

Result: the startup import takes a median of 1884 ms. That is about 80% of the 2466 ms from process start to the first scene. The release content references 133 of 1268 equipment records, 243 of 659 creatures and 0 of 1795 spells. A validated bundle would cut the cold import to about 355 ms by the estimate below.

Recommendation: remove the unused spell import first (about 0.3 s, no bundle), then build the bundle for equipment and creatures, because those two cost about 1.2 s for 133 and 243 records.

Decision (2026-10-26): the spell import is removed from `PackLoader`, `DataManager`, the content spike and the manifest. The spell rows below describe the state before that change. No bundle is built; the user chose to keep the raw equipment and creature imports for now.

## How it was measured

- Command: `content_load_spike.tscn`, 5 runs, headless, Debug build, Godot 4.6.2 mono. Values are medians.
- Cold: the first load in the process, run by the `DataManager` autoload. PackLoader logs each stage.
- Warm: three more loads in the same process (pass 1 to 3). JIT and file cache are warm.
- Retained memory: managed bytes still alive after full collections, for each import held in a local variable.
- The OS file cache was not cleared. Every run read files that earlier runs had read.
- The build is Debug. A Release build will be faster. The ratios should hold.

## Time and memory per pack

| Pack | Cold ms | Warm ms, pass 1 | Warm ms, pass 3 | Allocated MB (cold) | Retained MB |
|---|---|---|---|---|---|
| conditions | 81.5 | 5.2 | 3.9 | 1.5 | 0.02 |
| spells | 305.9 | 236.0 | 188.0 | 48.3 | 5.54 |
| equipment | 782.7 | 679.9 | 550.8 | 148.0 | 3.20 |
| pathfinder-monster-core | 494.6 | 337.9 | 237.1 | 152.5 | 2.68 |
| pathfinder-bestiary | 196.6 | 142.7 | 96.4 | 68.3 | 1.31 |
| Total | 1883.5 | 1401.4 | 1063.6 | 418.6 | 12.75 |

| Value | Median |
|---|---|
| Cold total, range of 5 runs | 1883.5 ms (1802.9 to 2001.0) |
| Process start to spike `_Ready` | 2466 ms (2332 to 3486) |
| Managed memory after the cold load | 18.8 MB |
| Working set | 252.6 MB |
| Manifest check (563 entries) | 29.1 ms |
| Feat index walk (6810 files) | 38.0 ms |

## Where startup time goes

| Step | Median ms | Share of 2466 ms |
|---|---|---|
| Pack import in `DataManager._Ready` | 1884 | 76% |
| Manifest check | 29 | 1% |
| Feat index | 38 | 2% |
| Engine, .NET start, other autoloads | about 515 | 21% |

The last row is the remainder. It was not measured on its own.

## Loaded versus referenced

| Pack | Files in pack | Records loaded | Records referenced | Referenced by the Prologue only |
|---|---|---|---|---|
| conditions | 43 | 41 | 41 | 41 (engine enum) |
| spells | 1796 | 1795 | 0 | 0 |
| equipment | 5636 | 1268 | 133 | 5 |
| pathfinder-monster-core | 492 | 492 | 207 | 0 |
| pathfinder-bestiary | 167 | 167 | 36 | 0 |
| feats and class features (display text) | 6818 | 6810 indexed | 146 | 6 |

How each count was found:

- Spells: no script reads `GameDataLoader.Spells` or `FindSpell`. Spells in the game come from `PresetSpells` and `UtilityCantrips`. `SpellCount` is only printed.
- Equipment: string literals in `scripts/` (not `scripts/dev`) that match a loaded slug (22 slugs), plus two freeplay queries (`FreeplayEquipment.Blueprints` and `ArmorBlueprints`: 100 weapons, 31 armors; 111 of the 133 appear only there). The Prologue names 5 slugs: dagger, leather-armor, longsword, scale-mail, steel-shield.
- Creatures: the Prologue uses custom stat blocks from `PrologueBestiary` and loads no pack creature. Freeplay builds its pool from `FreeplayEncounters.EligibleCreatures`, a filter over all loaded creatures. 243 of 659 pass it. `EncounterTables` is only used by `scripts/dev`, so it adds nothing.
- Feats: only the card text reads them (`FeatLookup.Find`). A missing feat is a warning, not an error.
- Conditions: the engine reads the `Condition` enum in many places. All 41 are listed.

## What a validated bundle would save

Estimate, not a measurement. Cost is scaled by record share: equipment by files read (133 of 5636), creatures by records (243 of 659), spells removed.

| Pack | Cold ms now | Cold ms with bundle | Allocated MB now | Allocated MB with bundle |
|---|---|---|---|---|
| conditions | 82 | 82 | 1.5 | 1.5 |
| spells | 306 | 0 | 48.3 | 0 |
| equipment | 783 | 19 | 148.0 | 3.5 |
| creatures | 691 | 255 | 220.8 | 81.4 |
| Total | 1884 | 356 | 418.6 | 86.4 |

- Saved: about 1.5 s per cold start (80%), 332 MB of allocation and about 11 MB of retained managed memory.
- Not included: the cost to read the bundle file, and a Release build.
- Removing only the spell import saves 306 ms and 48 MB with no new file.
- A lazy slug index (the way `FeatLookup` works) would give most of the equipment saving without a bundle, but freeplay queries all weapons and armors at startup of a run.

## What was implemented

- `PackLoader.LoadAll` now times each import step and logs it. It loads the same content as before. It runs the same three Core steps (`LoadConditions`, `LoadSpells`, `LoadEquipment`) that `GameDataLoader.LoadAll` runs. If Core adds a fourth step there, PackLoader must add it.
- `PackLoader.ValidateRequiredContent` reads `engineering/content-manifest.json` and checks each required ID. It reports all missing IDs in one error. It changes nothing that is loaded.
- A missing manifest file skips the check and logs one line, so development imports run without it.
- `DataManager._Ready` calls the check after the feat index. One line.
- `build_content_manifest.py` rebuilds the manifest from the spike output (`CONTENT-QUERY` line).

## Open items

- The check pushes an error but does not stop the game. A release build can read `PackLoader.LastReport` to decide.
- In an exported build `res://engineering/content-manifest.json` is not a file on disk. The check is skipped there. A release export must copy the manifest next to the `pf2e` folder and `DataManager` must point to it.
- The manifest lists string literals only. An ID built from parts at runtime is not found.
- `scripts/presets/Bulwark*` literals count as shared. If Bulwark is not in the release, some equipment IDs can be dropped.
