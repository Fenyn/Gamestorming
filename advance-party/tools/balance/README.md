# Balance runs

A scripted player plays the demo from landing to First rain on the real `data/`, through `Sim` commands only, and prints when each research, stage, night and blackout happened. Run it after you change a number in `data/` to see whether the demo still follows design section 14.

| File | What it is |
|---|---|
| `run_route.gd` | The runner. Loads `data/`, plays the route, prints the report. |
| `player.gd` | The scripted player. Walks, mines, crafts, places, feeds machines, eats and refills, one action at a time. |
| `route.json` | The build order, the players, the body numbers, the life support set and the stage windows. |

## Running it

From the repo root, in PowerShell:

```
$godot = "G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe"
& $godot --headless --path advance-party -s tools/balance/run_route.gd                      # steady player to First rain
& $godot --headless --path advance-party -s tools/balance/run_route.gd -- --player=slow     # slow player
& $godot --headless --path advance-party -s tools/balance/run_route.gd -- --strict          # exit 1 if a stage misses its window
```

| Flag | Meaning |
|---|---|
| `--player=steady`, `slow` or `steady_nolife` | Which player in `route.json` plays. Default steady. `steady_nolife` is the steady player without the life support set, to see when the lander stock runs dry. |
| `--data=<dir>` | Load the data from this folder instead of `res://data/`. For a tuning pass that changes many numbers at once, copy `data/` to a scratch folder, edit the copy and point this flag at it, so `data/` and the suite stay as they are until the numbers are agreed. Absolute paths work. |
| `--until=<stage>` | Stop when this stage fires. Default `first_rain`. `none` plays on to `--minutes`. `goals` plays until every goal in `data/goals.json` is done. |
| `--minutes=<n>` | Stop after n minutes of game time. Default 125. |
| `--what-if=<path>` | A JSON file deep-merged over `data/` for this run only, for example `{"machines": {"regolith_oven": {"per_unit": 0.008}}}`. Absolute paths work. Use it to try a number before you write it into `data/`. |
| `--strict` | Exit 1 when a stage is outside its window in `route.json`, a stage before `--until` never fired, or the player blacked out. |
| `--check` | Do not play. Place every machine of the route with free building and power, and list refused placements, inserters with nothing to take from or give to, belts that end at a machine with no port there, and machines on no power network, then note fluid ports with no pipe. Run it after you edit `route.json`. |
| `--log` | Also print the player's notes: route notes, refused commands, stalls. |
| `--debug` | The log plus every fetch, smelt and chore. Long. |
| `--steps` | List every step with its start and end minute. Without it the report lists steps of a minute or more. |

A steady run to First rain takes about 35 s (about 54 minutes of game at 400 to 800 us a tick). The slow player to First rain takes about 35 s. A run with `--until=blue_sky` takes about 4 s.

The test `tests/sim/test_route.gd` plays the same route on `data/`. The default suite plays the steady player to minute 15 and checks Blue sky and the life support set, and runs a bare sim with nothing built to check when the lander's oxygen runs out. Set `AP_FULL_ROUTE=1` to also play the steady and the slow player to First rain (about 70 s):

```
$env:AP_FULL_ROUTE = "1"; & $godot --headless --path advance-party -s tests/run_core.gd -- --only=route
```

Clear the variable afterwards (`$env:AP_FULL_ROUTE = ""`), or every later run in that shell plays the long routes.

## Reading the report

The report lists, in order:

1. The timeline: every research, stage, blackout and empty meter, in minutes, with `day` or `night` for each stage.
2. Each stage against its window in `route.json`: `in`, `early` or `late`.
3. Power by stage period, split into day and night: average supply and demand over all networks, the lander network's satisfaction, and the most energy the batteries held.
4. The average draw of each kind of machine in each period, and the share of samples it was working.
5. Every 2 minutes: Pressure, Heat, forcing, humidity, the sun, and the lander's oxygen and water. Use this to see which reading is short of a trigger.
6. The lander's oxygen, water and rations when each stage fired, and the minute the lander first held no oxygen or no water.
7. With a `life_set` in the route: the minute every machine of the set had worked, and over the next full day what reached the lander from it (oxygen and water a second, rations grown a second) against one player's need, split into day and night, with the set network's power satisfaction.
8. Blackouts, meters that ran empty, and the meters at the end.
9. Where the player's time went (walking, mining, acting, standing while crafts finish, idle), how long the craft queue and the lab sat empty, which pack the lab was waiting for, and the hand crafting queued by recipe.
10. Steps that took a minute or more, and stalls: steps that waited `stall_minutes` without progress, with the reason.

A late stage usually shows up in one of three places: the lab waiting for a pack, long `prepare` or `place` steps (parts take too long to craft), or a reading that climbs too slowly in the 2-minute table.

## The players

Both players walk at `rules.player.walk_speed`, reach 4 m to use a machine and 8 m to place one, refill air before a trip the tank cannot cover, eat below 60 s of food and carry what the backpack holds. The steady player wastes no time. The slow player takes 1.5 times as long for every walk and action, and skips every route step tagged `extra`, so it builds only what each stage needs. The body numbers are in `route.json` under `body`.

## The route

`route.json` `steps` run in order. A step that cannot finish yet (parts short, a tech not done, a stage not reached) waits while chores run.

| Step | Does |
|---|---|
| `take_kit` | Takes the starting kit from the lander. |
| `place` | Places `def` at `at` with `rot` (0 to 3, clockwise). Gets the parts first: from crates and machines, by mining, by smelting in a hand-fed smelter, and by hand crafting. `name` lets later steps refer to it, `keep` stops the player taking from it, `recipe` sets the recipe, `hand` marks a smelter the player feeds by hand for that plate. |
| `line` | Places one `def` on every cell from `from` to `to`. |
| `research` | Adds techs to the research order. The player starts the next one whenever the lab is free. |
| `wait` | Waits for a `tech`, a `stage` or a `minute`. |
| `chore` | Starts a standing job: `feed` keeps a machine above `below` of an item, `stock` keeps a crate holding `items`, `lab` hand-crafts packs for the lab. |
| `stop` | Ends a chore. |
| `hand` | Marks a smelter as hand-fed for a plate, or clears the mark. |
| `prepare` | Crafts the parts for a list of machines before a long trip. |
| `carry` | Gets a number of an item into the backpack. |
| `away` | While on, chores wait until the current step is a `wait`, so the player does not walk home in the middle of a trip. |
| `note` | Writes a line to the log. |

Steps tagged `extra` are skipped by the slow player, and steps tagged `life` (the set's placements) by `steady_nolife`, which still researches Life support so Fluid handling stays reachable. The route key `life_set` lists the machine ids the life support report measures. Map cells and deposits come from `data/map.json`; if the map moves, run `--check` and fix the coordinates.
