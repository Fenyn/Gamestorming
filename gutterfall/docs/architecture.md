# Gutterfall architecture

Drawn against the design in `designs/gutterfall.md` and reviewed on 2026-12-09. No code exists yet.

An independent Opus review tried to break this architecture and found 13 defects. All are fixed below, and the largest are listed under "What the review changed".

## Six rules

1. `core/` is plain rules: RefCounted classes with no Nodes, no autoloads, no `Time` and no global RNG. The same seed and inputs give the same events.
2. Dependencies point one way: View, then Play, then Rules, then Sim and State. Nothing lower calls up.
3. Content is data. Peg types, class kits, charms, twists, favours and attacks are JSON written in one vocabulary of triggers, conditions and verbs. Code never names a class, a peg type or a charm.
4. Every piece of state has one owner and one lifetime, and can be cloned. The guide line and the bots work on clones, and nothing a clone does can reach the run.
5. No object in `core/` keeps a reference to the object that owns it. Context is passed into each call. Godot does not collect RefCounted cycles, so a back-reference would leak every cloned board. Verbs are static functions in preloaded scripts, because a lambda that uses `self` holds a strong reference.
6. Numbers are whole. JSON values are converted at load and a fraction is refused. Mult is held in hundredths so x1.5 is exact, and Base x Mult stops at a ceiling and never wraps.

## Layers

| Layer | Files | Owns | Must not |
|---|---|---|---|
| Sim | `core/sim/ball_sim.gd`, `geom.gd`, `sim_port.gd` | Motion: balls, swept contacts, the catcher, a sideways force, a swing. `step()` returns its contacts. | Know peg types, score or randomness. |
| State | `core/state/layout.gd`, `tuning.gd`, `player_state.gd`, `board_state.gd`, `throw_state.gd`, `meter.gd` | The numbers, split by lifetime. `Layout` and `Tuning` are read-only and shared. | Hold rules beyond keeping themselves valid. |
| Rules | `core/rules/ring.gd`, `effects.gd`, `conditions.gd`, `verb_registry.gd`, `verbs/*.gd`, `selectors.gd`, `stats.gd`, `throw_end.gd`, `hazards.gd`, `attacks.gd`, `deal.gd`, `favour.gd` | What an event means: whether a contact rings, effect order, picking pegs, ending a throw, hazards, dealing a pool onto a layout. | Reach into the sim past its port, or know the view exists. |
| Play | `core/play/board_play.gd`, `guide.gd`, `board_read.gd`, `stall.gd`, `run.gd`, `duel.gd` | Sequence: a throw, a board, a run, a duel. This is the only public API. `BoardPlay` stays thin and calls Rules. | Branch on a named piece of content. |
| Content | `core/content/content.gd`, `defs.gd`, `data/*.json` | Loading definitions and refusing bad ones. | Change at run time. |
| Util | `core/util/seed_mix.gd`, `game_event.gd`, `replay.gd` | Seeded draws, plain-data events, and the record that replays a run. | Depend on anything else. |
| Bots | `bots/aim_bot.gd` | Picking an aim and when to press. | Use anything but the Play API, or see what a player cannot. |
| View | `scenes/`, `scripts/`, one autoload `Session`, `data/skin.json`, `data/audio.json`, `assets/` | Drawing state, playing events and sounds, turning input into commands. It finds a piece's sprite and sound by its id. | Hold rules, change state, or name a piece of content. |

Folders: `gutterfall/core/` (`sim`, `state`, `rules`, `play`, `content`, `util`), `bots/`, `data/`, `assets/` (pack crops and `SOURCES.md`), `scenes/`, `scripts/`, `boards_src/` (layout scenes), `tests/`, `tools/` (with `tools/art/`), `docs/`.

## State by lifetime

| Lifetime | Holds | Object |
|---|---|---|
| Run | Balls, coin, Meter progress, class, charms with their own counters, the pool (each peg's type, level and wear) | `PlayerState` |
| Board | A working copy of `PlayerState`. Per peg: type, overlay (none, Stone, Bramble), hits needed, lit, link to its pool entry. Hazards, a waiting attack, charges, board stats for the Favour. | `BoardState` |
| Throw | Base, Mult, counters, balls in flight, the current ring and the ring queue | `ThrowState` |
| Never changes | Peg slots, walls and the catcher's path. Physics and base numbers. | `Layout`, `Tuning` |

- `Run` hands `BoardPlay` a working copy of `PlayerState` when a board starts and takes it back when the board ends. A clone copies the working copy, so a bot trying 32 aims cannot wear the real Glass or bank real coin.
- A hazard is an overlay on a peg and never replaces its type. A Bramble on a Glass peg mutes the Glass until it is cleared, and the pool entry under it is untouched. Only level and wear are written back. An overlay always covers an existing peg and clears together with it. It never lands on a Key or an Iron peg.
- The pool starts with 63 pegs: 60 plain and 3 signature. Keys belong to the layout and are not in the pool. The Key count is a placeholder of 10 a board until the bots set it in step F, which puts about 73 pegs on a board. A forge changes a peg's type and never the pool's size. If a layout has more slots than the pool has pegs, the spare slots stay empty. If it has fewer, a seeded draw picks which pegs are dealt.
- Per-peg state sits in packed arrays, which copy cheaply. `Array.duplicate` does not copy objects, so an array of peg objects would be shared between clones.

## Sim and rules meet at one port

The sim deals in ids and shapes. The rules deal in types and score. They meet in a short list.

- The sim reports, in order of time of impact: ball began touching a peg, ball touched a segment, ball passed a peg in a swing, caught, lost, stuck, no balls left. A touch is reported once and re-arms after the ball has moved clear, so a ball resting on Iron does not ring it 120 times a second.
- The rules may ask: where each ball is, and which pegs a ball is touching.
- The rules may command: add a ball, push a ball, start or end a swing, set a peg's bounce (normal, kick up, deaden), add or remove a peg or a segment, set a sideways force, set the catcher's width.

Picking pegs (within a radius, the nearest few, a patch, a line between two pegs, a free spot) is a Rules helper over `BoardState`. Peg positions have one owner, and the sim only receives changes as commands.

Tests for the rules run against a fake port that records commands, so scoring is tested with no physics. The fake and the real port share a `SimPort` base class.

## One throw

1. `BoardPlay.throw(aim)` checks a ball is free, takes it, clears `ThrowState` and launches. The aim is a whole-number target point, and the catcher's position at launch is stored with it.
2. Each step, the sim moves and returns its contacts.
3. `ring.gd` decides whether a contact rings: the first touch for most types, every touch for Iron up to a cap, and never while an overlay still needs hits. A ring lights the peg and runs effects in a fixed order: the peg's type, the class trait, charms left to right, the twist.
4. Effects run verbs. A verb changes state or sends a command through the port. A ring caused by a verb goes on a queue that is drained before the next contact, so a chain of Fuses cannot recurse. A queued ring has no ball, so its score and charge apply and its split, kick or swing does not.
5. `BoardPlay.press(input)` is accepted only while a ball is in flight. It spends the charge, then runs the ability's verbs on the ball nearest the cursor, and is stored with its step. Line's second press is a release and costs nothing. A swing left open lets go by itself after one turn.
6. In the step the last ball leaves, `throw_end.gd` runs in this order:
   1. throw-end effects
   2. score = Base x Mult
   3. the Meter pays balls, then coin
   4. lit pegs clear
   5. the board finishes if no Key is left
   6. the Favour is checked
   7. if the board is not finished, hazards tick and then a waiting attack lands
   8. the run is lost if the board is not finished and no ball is left

The order matters in three places. A last ball that clears the last Key finishes the board and is not a loss. A Bramble that was hit clears before it can spread. An attack never lands on a finished board.

## The vocabulary

| Part | Entries at the greybox |
|---|---|
| Triggers | board start, throw start, peg rung, peg cleared, Key cleared, wall hit, caught, lost, ball spawned, ball gained, charge gained, ability pressed, Meter filled, throw end, hazard tick, board end, stall buy, stall reroll, attack sent, attack received |
| Conditions | A list of (field, comparison, whole number), all of which must hold. Fields: peg type, level, overlay, ring cause, counts this throw or board, balls, coin and charges held, the charm's own counter. Also once per throw or board, and a seeded chance. |
| Verbs, score | add Base, add Mult, times Mult, add coin, add charge, add to the charm's counter, retrigger the current ring |
| Verbs, pegs | One verb: select, then act. Select by radius, nearest few, a patch, a line, or a filter. Act: ring, grow, convert, overlay, wear, remove unscored. |
| Verbs, ball | split, push (one verb covers a shove, a kick and a steady force), start swing, end swing |
| Verbs, board | add segment, set a stat |
| Stats | Read by code and set by traits, twists and charms: guide bounces, hits a Key needs, charge cap, ball cap, catcher width, reroll cost |

A value is a whole number plus an amount per counter ("reach 40, plus 12 per charge held"). Nothing nests: no condition inside a value and no verb inside a verb. That limit keeps the data from growing into a scripting language. A check at load refuses an unknown word, and refuses a score verb on a trigger that fires after the score is fixed.

## Every mechanic, traced

| Mechanic | Data | Code it needs |
|---|---|---|
| Plain, Bell, Brass, Key | A peg type with one score verb. Key carries a `key` flag. | None beyond the engine. |
| Glass | x2 Mult, then `wear`. At 3 wear in a run the pool entry turns plain. | `wear` verb, pool write-back. |
| Iron | Flags: rings on every touch, does not clear. | Two type flags read by `ring.gd`, with a cap per throw. |
| Stone | An overlay that needs 2 hits. No effects. | Overlay and hits in `BoardState`. |
| Bramble | An overlay. On hazard tick: select a neighbour, overlay it. | `hazards.gd`, a seeded pick, skips Keys and Iron pegs. |
| Tilt | Spring: bounce set to kick up, add charge. Shove: `push` to the pressed side. Trait: stat, guide bounces 2. | `guide.gd` traces on a sim clone, so it sees the kick. |
| Blast | Fuse: select by radius, ring, add charge. Burst: the same at the ball, reach plus an amount per charge held. | Ring queue, `selectors.gd`. |
| Fork | Prong and Split: `split`. Trait: on ball spawned, +1 Mult. | Many balls in the sim that pass through each other, one Mult in `ThrowState`. |
| Tender | Seed: select the nearest 3 plain, grow. Bloom: select where level is above 0, ring. A peg's Base adds 10 per level. | Level on the pool entry, written back when the board ends. |
| Sling | Hook: `start swing` for one turn. Line: a two-press ability. Trait: on a ring by swing, retrigger its Base. | Swing in the sim by a fixed rational turn, the current-ring record. |
| Charms | An effect list in a slot, with its own counter. | Slot order in `effects.gd`. The stall can sell and reorder. |
| Twist | Stat changes and an effect list. | `stats.gd`, read at board start. |
| Favour | A condition over board stats, and a reward. | `favour.gd`, checked after the finish check. |
| Meter, balls, coin | `data/rules.json`: cost per board, 10 held, how progress carries between boards. | `meter.gd` counts fills by division. |
| Stall | Offers drawn by seed. A forge converts pool entries. | `stall.gd`. |
| Duel attack | One attack per class: a select and an act, scaled by size. | `attacks.gd` picks the shape when it is sent, so it can be shown. `hazards.gd` lands it. |
| Guide and bots | None. | `guide.gd`, `BoardPlay.clone_for(seed)` and `read()`. |

Adding a class, a peg type, a charm, a twist, a favour or an attack is a JSON entry. It needs code only when it needs a verb the table lacks.

## Play API

| Object | Calls |
|---|---|
| `BoardPlay` | `options()`, `throw(aim)`, `step()`, `press(input)`, `take_events()`, `read()`, `clone_for(seed)` |
| `Guide` | `trace(board, aim)` |
| `Run` | `start(class, seed)`, `board()`, `finish_board()`, `stall()`, `next_board()`, `replay()` |
| `Stall` | `offers()`, `buy(i)`, `sell(i)`, `move_charm(from, to)`, `reroll()` |
| `Duel` | `active()`, `options()`, `throw(aim)`, `press(input)`, `step()`, `take_events()`, `read(n)`, `pending_attack(n)`, `winner()`, `clone_for(seed)` |

The view and the bots call only these.

- `read()` returns a read-only view of state, so nothing outside Play can throw out of turn or change a number.
- `clone_for(seed)` gives a copy whose later seeded draws differ from the real ones, so a bot cannot see a Bramble's next step before a player could.
- A duel is two `BoardPlay` objects and an attack queue, which works because `BoardPlay` holds no global state. Both sides get the same number of throws, and an attack is timed by the receiver's own throw count.

## Tests follow the seams

| Seam | Test |
|---|---|
| Sim alone | Physics worked out by hand, with no types involved. |
| Rules alone | Events fed to `effects.gd` with a fake port. Totals worked out by hand. |
| Content | Every JSON file loads. An unknown word, a fraction, or a score verb on a late trigger is refused. |
| One board | Small layouts through `BoardPlay`, including each ordering case in step 6 of "One throw". |
| Clones | A clone and a replay give the same events as the original. A clone leaves the run's numbers untouched. 1,000 clones made and dropped return the object count to where it started. |
| Run and duel | Scripted choices through `Run` and `Duel`. |

`tools/test.ps1` runs a headless import first, because a new `class_name` file is invisible to a headless script run until Godot has imported it.

## What the review changed

| Defect found | Fix |
|---|---|
| A bot's clones wrote to the real run: worn Glass, banked coin. | `BoardPlay` works on a copy of `PlayerState`, and `Run` commits it when the board ends. |
| A hazard could overwrite a forged peg and corrupt the pool. | Hazards are overlays. The type under one is untouched. |
| A ball resting on Iron would ring it every step. | A touch is reported once and re-arms after the ball moves clear. Iron has a cap per throw. |
| A replay missed the catcher's position, and angles needed trig. | The catcher's position is stored with the throw. Aim is a target point, and the direction comes from a square root. |
| Peg positions had two owners, and the rules could not see the ball. | `Layout` is shared and read-only, `BoardState` owns what changed, and the port reports ball positions. |
| The end of a throw ran in the wrong order in four places. | The order in step 6 of "One throw", with a test for each case. |
| `BoardPlay` was collecting every job. | Split into `ring.gd`, `throw_end.gd`, `hazards.gd`, `attacks.gd` and `guide.gd`. |
| The vocabulary had no stats, no charm counters and no retrigger. | Added, with the no-nesting limit. |
| Whole-number Mult could not hold x1.5, and 50 Glass would overflow. | Mult in hundredths, and a ceiling on the product. |
| A bot could read seeded draws before they happened. | `clone_for(seed)`. |

## Sim decisions

An Opus architecture pass checked these against the 4.6.2 exe.

- A custom fixed-step ball sim in `gutterfall/core/sim/ball_sim.gd`, with no RigidBody2D. Godot 4.6.2 has no way to step a 2D physics space by hand or run one ahead, so engine physics cannot give an exact guide line, headless bot sims or hand-checked tests.
- Sim rules: 1/120 s steps, swept time of impact (no tunnelling), segments treated as capsules (round corners), fixed launch power, a 32 px grid over pegs that clones share. Balls pass through each other. A ball that moves under 2 px in 1 s is stuck and the lit pegs it touches clear. If it is still stuck 1 second later with nothing left to clear, it is lost. Every throw has a 30 s cap.
- `core/` uses plain floats and ints, with no `Vector2` and no trig, so the same throw replays the same on any machine. Aim is a target point and its direction comes from a square root. A swing turns by a fixed rational step.
- A throw is an aim, the catcher's position at launch, and ability presses stamped with their step, so a replay is exact. A replay also stores a hash of the tuning numbers. F5 in the spike builds a new `Tuning` object and never edits a shared one.
- Randomness never enters the sim. Each seeded draw (the deal, stall offers, where a hazard lands, which neighbour a Bramble takes) derives its own stream from the run seed, the board and its purpose, so adding a draw in one place does not shift another.
- Boards are authored as one `.tscn` each (peg positions plus arc and line helpers) and exported to `data/boards/*.json` by a tool script. A test fails if a JSON file no longer matches its scene.
- Patterns to follow, written fresh: `gemellion/core/seed_mix.gd` (seeded RNG), `gemellion/tests/run_core.gd` (headless test runner), `gemellion/docs/testing.md` (test standard), `gemellion/tools/sim.ps1` (sim shards).
- No peg, pachinko or 2D ball code exists in the repo to reuse.

## Where art and sound sit in the code

- `core/` holds no art. A content entry is an id and rules.
- `data/skin.json` maps each content id to its sprite, its icon and its sound events. `data/audio.json` maps a sound event to its files, its pitch rule and its voice cap. Only the View reads them.
- A test fails when a content id has no skin entry, a skin entry names a missing file, or a file in `assets/` is missing from `SOURCES.md`.
- The peg's radius in the sim is 7 px and the ball's is 5 px, to match the 14 px orbs and the 10 px marble. Step A can change both.
- A plain peg hit plays one plucked sample, one scale step higher for each peg in the throw, capped at an octave and at 8 voices.
- The UI palette starts from the ten colours Gemellion settled on, since they come from the same Raven sheets. The mock can change it.

## Verification

- Docs: the `no-ai-tells` skill before writing, and the `.claude/hooks/ai_tells.py` hook reports no hits after.
- Art: `import_art.py` exits 1 when a crop has an opaque pixel on its edge or holds more than one object. Every file in `assets/` has a line in `SOURCES.md`. The orchestrator looks at each sheet and the mock at 1x and 6x before the owner sees them. The skin test passes.
- Step A: hand-worked physics cases through `tests/run_core.gd` (a ball at 100 px/s into a peg bounces at the step and speed worked out on paper, a 2000 px/s ball still hits a 1 px bar, a wall hit flips only vx). Over 50 seeds the same aim gives the same events, and the guide's first contact equals the sim's. The owner plays the spike in a window.
- Steps B to E: event lists fed to `effects.gd` give Base x Mult totals worked out by hand. A Bell before a Glass and a Glass before a Bell give different totals. The Meter gives a ball at each fill and a coin when 10 are held. The board ends on the throw that clears the last Key. A signature peg loads 1 charge and never a 4th, and an ability with no charge is refused. A Shove at step 200 replays to the same events.
- Duel spike: a throw with 3 Meter fills sends a size 3 attack and a throw with 1 fill sends none. An attack lands after the receiver's next throw and not before. A Crater removes pegs without adding score and never removes a Key. The same seed and inputs on both sides replay the same duel.
- Bot sims at 6 processes or fewer. The greedy bot tries 32 aims with a few pixels of seeded jitter on the target point, so it has no more precision than a hand.
- Gates (placeholder numbers, the owner's to set): 0 timeouts in 10,000 random throws (a timeout is a throw that reaches the 30 s cap), median throw 4 to 8 seconds, greedy bot scores at least 1.5x the random bot, greedy bot that buys nothing runs out of balls between boards 4 and 6, greedy bot that buys at random finishes the run 40% to 60% of the time, each peg type moves the greedy mean by 10% to 100%.
