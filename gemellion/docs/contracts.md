# Gemellion contracts

Status: frozen 2026-11-29 with the stubs from task 0C. The stub files hold the exact typed signatures and `docs/api.md` lists them, with the step vocabulary for class files and the joins between modules. This file holds what they mean. Where a name here differs from `docs/api.md` (its section 6 lists every case), `docs/api.md` and the stubs win. Only the orchestrator edits this file.

## 1. Layers

| Folder | Holds | May use |
|---|---|---|
| `core/` | Rules. RefCounted only. | `core/`, `data/` |
| `ai/` | Players that pick from the referee's options. RefCounted only. | `core/` through `Referee` |
| `scripts/`, `scenes/` | Screens. They hold a `Referee`, show a `SeatView`, play updates. | everything |
| `tests/unit/`, `tests/integration/`, `tests/property/` | Tests by level, found by `tests/run_core.gd`. One `test_<module>.gd` per module in `tests/unit/`. | `core/`, `ai/` |
| `data/` | `rules.json` (global numbers), `classes/<id>.json`. | |

Determinism: no global RNG, no `Time`, no floats in rules, and no rule may depend on Dictionary order. Loops over cells run in reading order: row 0 (top) first, column 0 (left) first.

## 2. Vocabulary

- Seats are 0 and 1. Board `i` belongs to seat `i`. "Enemy of s" is `1 - s`.
- A cell is `Vector2i(col, row)`. Row 0 is the top row; gems fall toward the last row.
- Gems: `NONE, RED, BLUE, GREEN, YELLOW, SKULL` as ints. Mana colours are the four non-skull gems.
- Marks: `NONE, STONE, LOCK, FUSE, FOG` as ints.
- Cause: a StringName saying what started an effect: `swap`, a skill id, `passive`, `tick`.
- Scorer: the seat that gains from a cascade, or -1 for nobody.

## 3. Frozen data classes (task 0C)

| Class | Fields |
|---|---|
| `Cell` | `gem`, `mark`, `turns` (mark count: Stone thaw, Lock, Fuse), `applied_run` (the duel run the mark was placed in). A Stone keeps the gem it covers in `gem`. |
| `BoardData` | `cols`, `rows`, `cells` (row-major `Array[Cell]`), one refill stream per column (a seed and a draw count each), `shuffle_seed`. `next_gem(col)` reads the next-gem row without drawing. `clone()`. Tests use small boards, so nothing assumes 8x8. |
| `SeatData` | `class_id`, `hp`, `max_hp`, `guard`, `mana` (4 ints by colour), `cooldowns` (4 ints by skill slot, with the run each was set in), `ward`, `riposte_turns`, `daze_turns`, `hex_colour`, `hex_turns`, the run each status was applied in, `passive_fired_turn`. `clone()`. |
| `GameEvent` | `type: StringName`, `seat`, `board`, `cause: StringName`, `wave`, `data: Dictionary`. `to_dict()`, `from_dict()`. |
| `MatchRecord` | `cells`, `colour`, `size` (the longest line, ruling M2), `wave`, `scorer`. |
| `ClassDef`, `SkillDef` | The parsed class JSON (section 8). |
| `ResolveCtx` | `duel`, `caster`, `target` (the seat that enemy-aimed steps hit; the caster when reflected), `skill`, `anchor`, `cause`, `reflected`, `events`, `grant_extra_turn`. |

Board DSL (`tests/support/board_dsl.gd`, task 0C): cells separated by spaces, rows by newlines. `R B G Y S` are gems and `..` is empty. A suffix adds a mark: `Rs3` a Stone over red with 3 turns left, `Rl2` a Lock, `Rf3` a Fuse. `parse(text) -> BoardData` and `dump(data) -> String` round-trip.

## 4. Events

Every rule change appends a `GameEvent`. Screens animate from events alone, so each carries what a screen needs to redraw.

| Type | `data` |
|---|---|
| `turn_start` | `turn`, `extra` |
| `swapped` | `a`, `b` |
| `matched` | `cells`, `colour`, `size` |
| `cracked` | `cell`, `gem` |
| `removed` | `cells`, `reason` (`match`, `harvest`, `shatter`, `blast`) |
| `fell` | `moves` (pairs of from and to), `spawned` (pairs of cell and gem), `next` (the new next-gem row) |
| `mana` | `colour`, `amount`, `total`, `lost` (over the cap), `from` (`match`, `harvest`, `gain`, `steal`, `hex`) |
| `damage` | `amount`, `absorbed`, `hp`, `source` (`skull`, `strike`, `blast`) |
| `guard`, `mend` | `amount`, `total` |
| `mark_placed` | `cell`, `mark`, `turns` |
| `mark_tick` | `cell`, `mark`, `turns` |
| `mark_expired` | `cell`, `mark`, `gem` |
| `fuse_blast` | `cell` |
| `reshuffle` | `cells` (the new gems, row-major) |
| `cast` | `skill`, `anchor`, `paid` |
| `blocked`, `reflected` | `skill` |
| `status` | `name`, `turns`, `on` (false when it ends) |
| `surge`, `passive` | `id` |
| `extra_turn` | `source` (`match`, `rider`, `passive`) |
| `turn_end` | `turn` |
| `duel_over` | `winner` (-1 for a draw), `reason` (`hp`, `turn_limit`) |

`seat` is the seat the event is about (the gainer for `mana`, the one hurt for `damage`). `board` is the board it happened on, or -1.

Task 0C added three types and a few fields, all listed in `docs/api.md` section 6: `converted` {cells, gem}, `mark_changed` {cell, mark, turns}, `cooldown` {slot, turns}; `turn_start` carries `run`, `damage` carries `guard`, `cast` carries `slot`, and `reshuffle` carries `gems`. In event data a name is a StringName, a cell list is `Array[Vector2i]` and an int list is `PackedInt32Array`. A module that emits a String or a float where those belong fails the golden tests.

## 5. The turn

One action per turn: a swap or a cast. Pseudo-code, in order. Rulings in brackets.

```
submit(seat, command)
  refuse unless seat is the active seat and the command is in options(seat)

  SWAP a, b                                     cause = swap
    swap the two cells, emit swapped
    cascade(own board, scorer = seat)

  CAST skill, anchor                            cause = skill id
    pay the cost, start the cooldown [E5], emit cast
    if the skill is hostile [E9]:
      enemy has Ward      -> use it up, emit blocked, run no steps [E10, E11]
      enemy has Riposte   -> use it up, emit reflected, ctx.target = caster, ctx.reflected = true
    for each step in order:
      resolve the riders against the caster's mana after paying [E13]
      run the verb
      if the verb removed or changed cells on a board:
        cascade(that board, scorer = caster if it is the caster's own board and the step was not reflected, else -1)

  AFTER THE ACTION
    if a Surge happened this turn [M7] and the passive may fire [M8]: emit surge, run the passive's steps
    if any Extra turn source fired [M5, M6]: emit extra_turn once

  END OF TURN
    emit turn_end
    if an Extra turn was granted: the active seat stays, go to NEXT TURN. Nothing ticks [T1].

  END OF RUN for the active seat, in this order. Nothing ticks in the run it was applied in.
    1. statuses on the active seat: Daze, Riposte and Hex count down and end at 0
    2. the active seat's cooldowns count down
    3. marks on the active seat's board, in two passes:
       a. every mark counts down, reading order; a Stone or Lock at 0 expires
       b. then each Fuse at 0 blasts, reading order, skipping any Fuse an earlier blast removed [K7, K8]
    4. if a Stone thawed or a Fuse blast removed gems: cascade(that board, scorer = -1) [K11]
    play passes, run number + 1

  NEXT TURN
    turn number + 1, per-turn flags clear
    if the active seat's board has no legal swap: reshuffle [M9]
    emit turn_start
```

The duel ends the moment a `damage` event takes a seat to 0 HP [E17]. Nothing after it resolves.

```
cascade(board, scorer)
  wave = 0
  loop
    records = Matcher.find(board)               one record per colour group [M1, M2], reading order
    if none: stop
    wave += 1
    for each record: set wave and scorer, emit matched
    crack every Stone orthogonally next to a matched cell [K4], emit cracked
    remove the matched cells (a Fuse on one goes with it), emit removed
    if scorer >= 0, for each record: Economy.score(record)   mana, Hex, skull damage
    if scorer >= 0: a line of 4+ sets the Extra turn flag, a line of 5+ or wave 3 sets the Surge flag
    collapse: everything falls, each column refills from its stream, emit fell
```

Worked counts, with one seat's own runs numbered R, R+1, ... A run is that seat's turns in a row, Extra turns included.

- Cooldown 2, cast in R: the count is 2 at the end of R (no tick in the run it was set), 1 after R+1, 0 after R+2. Blocked for the rest of R and in R+1 and R+2, open in R+3.
- Riposte, Lasts 3, cast in R: 3 at the end of R, 2 after R+1, 1 after R+2, gone after R+3. It covers the three enemy runs that follow R, R+1 and R+2.
- Stone 3 placed by the enemy: 2 after the owner's next run, 1 after the one after, a gem again after the third.
- Daze, applied by the enemy: the dazed seat can't cast in its next run, however many Extra turns that run has, and it ends when that run ends.

## 6. Module contracts

Names here are the intent. The stubs from task 0C are the exact signatures, and `docs/api.md` section 2 copies them. Two changes matter for ownership: cooldowns, Ward, Riposte, Daze, Hex and their end-of-run ticks moved from `Economy` to a new module, `Statuses` (`core/statuses.gd`, task G3), and the draw rule for a column lives in `GemStream.draw`, which `Refill` wraps.

Every logic module has `const IMPLEMENTED: bool`. Its owner sets it to true when the module is done. A test that needs another worker's module calls `pending()` while that flag is false, so a wave is not finished while any test still pends on a module that wave delivered.

| Module | Task | Gives |
|---|---|---|
| `Board` (`core/board.gd`) | G1 | `can_swap`, `legal_swaps`, `swap`, `remove`, `collapse`, `reshuffle`, `cascade(scorer_hook)`. Marks travel with their cell's content. |
| `Matcher` | G1 | `find(data) -> Array[MatchRecord]`, `would_match(data, a, b)`. Stones never match; Locked and Fused gems do. |
| `Refill` | G1 | Per-column streams: `peek(col)`, `draw(col)`. Weights from `rules.json`. |
| `Marks` | G1 | `can_swap(cell)`, `can_match(cell)`, `place(data, cell, mark, turns, turn)`, `crack_adjacent(data, cells, events)`, `tick_owner_turn_end(data, turn, events) -> Array[Vector2i]` (cells that blast), `reset_thaw(data)`. |
| `Economy` (`core/economy.gd`) | G3 | `score(record, duel, events)`, `can_pay`, `pay`, `gain`, `steal`, `damage(duel, seat, amount, source, events)`, `guard`, `mend`, `tick_seat_turn_end(duel, seat, events)`, `start_mana(duel)`. Hex redirect and caps live here. |
| Verbs (`core/verbs/<verb>.gd`) | G4a | No `class_name`. `static func apply(ctx: ResolveCtx, step: Dictionary) -> void`. Looked up through `VerbRegistry` (orchestrator-owned). A verb changes state and appends events; it never starts a cascade itself. |
| `Areas` | G4b | `cells(area, anchor, data, pattern) -> Array[Vector2i]`, clipped at the edge [E15], reading order. |
| `Riders` | G4b | `resolve(step, seat) -> Dictionary` (the step with its numbers filled in), `hold_met(rider, seat)`. |
| `ClassLoader` | G4b | `load_class(id) -> ClassDef`. Refuses unknown fields. |
| `Duel` (`core/duel.gd`) | G5a | The state and section 5: `setup`, `options(seat)`, `apply(seat, command)`, `take_events`, `is_over`, `clone`. |
| `Referee`, `SeatView` | G5b | `setup(class_ids, seed)`, `submit(seat, command) -> String` ("" when accepted), `take_updates()`, `view_for(seat)`, `options_for(seat)`, `sim_for(seat, sample_seed) -> Duel` (refill streams past the next-gem row re-seeded), `history`. |
| Players (`ai/`) | G5b, G6 | `choose(referee, seat) -> Dictionary`, one of `options_for(seat)`. |

Commands are Dictionaries: `{"type": "swap", "a": [c, r], "b": [c, r]}` and `{"type": "cast", "slot": 0..3, "anchor": [c, r]}`. `anchor` is left out for a skill with no target. `{"type": "pass"}` is offered only when the seat can neither swap nor cast (ruling M9a), and it emits a `passed` event with no data.

## 7. Scoring

- Own action, own board: the acting seat scores every wave.
- Enemy board, reflected steps, thaws and blasts: nobody scores, and no Extra turn or Surge comes of it.
- `Economy.score` gives 1 mana per gem (2 for affinity), cuts it at the cap, and sends a hexed colour to the hexer. Skulls give 1 damage each to the scorer's enemy, Guard first.

## 8. Class data

`data/classes/<id>.json`. Names and card text are the user's words from the design doc, section 7. Code never names a class or a skill.

```json
{
  "id": "mason",
  "name": "Mason",
  "hp": 70,
  "affinity": ["green", "yellow"],
  "pattern": {"kind": "column_from_bottom", "length": 3},
  "passive": {"trigger": "surge", "text": "Surge: every enemy Stone's thaw count resets.",
              "steps": [{"verb": "reset_thaw", "board": "enemy"}]},
  "skills": [
    {"id": "wall", "name": "Wall", "slot": "engine",
     "text": "Convert Pattern to Stone. Per 10 green held: +1 Stone.",
     "cost": {"green": 6, "red": 4}, "cooldown": 0, "anchor": "enemy_cell",
     "steps": [{"verb": "convert", "board": "enemy", "area": {"kind": "pattern"}, "to": "stone",
                "riders": [{"kind": "per_held", "colour": "green", "per": 10, "adds": "cells", "amount": 1}]}]}
  ]
}
```

`data/rules.json` holds every global number: board size, mana per gem, caps, Stone, Lock and Fuse counts, blast damage, gem weights, second-player mana, the turn limit.

## 9. Tests

`docs/testing.md` is the standard. What the contract fixes:

- Unit tests: one file per module, `tests/unit/test_<module>.gd`, `extends "res://tests/support/test_case.gd"`, methods named `test_*`. The module's owner writes them.
- Integration tests: the golden scenarios in `tests/integration/`, written in task 0C. Each is a board, one or more commands, and the rule-relevant outcome. They call `pending()` until the turn engine exists, and task G5a makes them pass. A golden test is never edited to make it pass; if one is wrong, the worker reports it.
- Property tests: `tests/property/`, seeded, with the seed in every failure message. Generators live in `tests/support/gen.gd`.
- Build boards with the DSL. Name a test after the ruling it pins, for example `test_k4_stone_cracks_beside_match`.