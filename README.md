# Gamestorming

A sampler platter of game ideas. Each subfolder is a standalone prototype with its own README.

Projects developed with assistance of Claude.

## Games

| Game | Description | Play |
|---|---|---|
| [advance-party](advance-party/) | First-person factory and terraforming game. One pioneer on a cold planet builds machines that raise Pressure, Heat and Water. Demo ends at First rain. Art and sound are not in git. | — |
| [autobattler](autobattler/) | TFT-style Pathfinder 2e autobattler with a full-fidelity PF2e Remaster rules engine. C#. | — |
| [coinshot](coinshot/) | First-person Mistborn traversal. Steel-push and iron-pull on metal anchors to fly through a city. | [Play in browser](https://fenyn.github.io/Gamestorming/coinshot/) |
| [combat-proto](combat-proto/) | 3D melee combat prototype. For Honor directional stance meets Sekiro posture/deflection. Greybox. | — |
| [delve](delve/) | PF2e roguelite combat proof. HD-2D tactical encounters on generated maps, full Remaster rules engine. C#. | — |
| [drifter](drifter/) | Roguelite dice combat on a barren alien planet. Pixel art cards, physical 3D dice. | — |
| [end-of-the-line](end-of-the-line/) | Logistics incremental with sentient trains. Rail network expansion inside a 3-day time loop. | — |
| [green-bean](green-bean/) | First-person barista simulator. Ring up orders, print tickets, assemble drinks via tactile mini-games. | [Play in browser](https://fenyn.github.io/Gamestorming/green-bean/) |
| [heirloom](heirloom/) | First-person rural life sim in mid-2000s Washington. Pay the land bills, rebuild grandpa's '69 Camaro. | — |
| [life-magic](life-magic/) | Idle game powered by your heartbeat. Tick speed scales with real heart rate. | [Play in browser](https://fenyn.github.io/Gamestorming/life-magic/) |
| [mythos](mythos/) | Lane-combat card game with city building. Norse mythology, summon units, destroy the Grand Lodge. | [Play in browser](https://fenyn.github.io/Gamestorming/mythos/) |
| [redshift](redshift/) | Zero-g Newtonian spaceship time-trial racer. 6DOF flight with ghost replays. | — |
| [skeleton-crew](skeleton-crew/) | 2–4 player co-op roguelike ship sim. First-person, multiplayer, FTL meets friendslop. | — |
| [spacefarm](spacefarm/) | 2D top-down sci-fi farming aboard an alien ship. First-contact survival, crew of 16. | — |
| [the-maw-of-rrrbl](the-maw-of-rrrbl/) | Builder-incremental. Place marble track pieces in 3D, earn Sparks, feed The Maw. | — |
| [war-tactics](war-tactics/) | WWII isometric squad-tactics roguelike. Shooting minigames, permadeath, and medal pickups. | [Play in browser](https://fenyn.github.io/Gamestorming/war-tactics/) |
| [worldseed](worldseed/) | Terraform an alien planet by farming exotic crops. Manage power and deploy nanobot bees. | — |
| [zenith](zenith/) | Eidolarch, a dueling card game between mages and swordsmen. 3D table client with an AI, hotseat, an adventure mode and online ranked play (desktop only). Alpha. | [Play in browser](https://fenyn.github.io/Gamestorming/zenith/) |

## Shared code

- [godot-base](godot-base/) — shared addon (state machine, save, audio, input, transitions, UI scaffolding). See its README for the module list and install instructions.
- [designs](designs/) — design documents for game concepts that don't have a project folder yet.

## Conventions

- Godot 4.6, GDScript with explicit type annotations (no `:=` with untyped sources)
- Autoloads live in `scripts/autoload/` and never declare `class_name`
- snake_case file names; objects placed in `.tscn` scenes, not spawned from scripts
- Each project is self-contained; cross-project reuse goes through `godot-base`

## Adding a new game

1. Create a new folder at the root (e.g. `my-game/`)
2. Put the full Godot project inside it (with its own `project.godot`)
3. Add a `README.md` and an entry to the `games` matrix in `.github/workflows/build-all.yml` (if web-exportable)
4. Add a row to the table above, and a card to the landing page `index.html` if it plays in a browser

## Web builds

Pushing `main` runs `.github/workflows/build-all.yml`, which exports every game in its `games` matrix with the "Web" preset in a Godot CI container and publishes them, with `index.html` as the landing page, to GitHub Pages at https://fenyn.github.io/Gamestorming/.

A game whose art packs are kept out of the repo (gitignored local asset packs) cannot be exported by CI. Export it locally instead into `web-prebuilt/<game>/` and commit that folder; the workflow copies every `web-prebuilt/<game>/` to the site as it is. Zenith works this way: `powershell -File zenith\tools\web\export_web.ps1`. Keep such a game out of the `games` matrix.
