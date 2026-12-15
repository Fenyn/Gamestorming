# Gemellion core API

Written by task 0C, 2026-11-29. The stub files hold the exact signatures; this file lists them, says how the modules join, and lists what differs from `docs/contracts.md`. Rulings ids refer to `docs/rulings.md`.

## 1. Classes

Data classes are complete and frozen. Logic modules are typed stubs whose bodies push an error.

| File | class_name | Owner |
|---|---|---|
| `core/gem.gd` | `Gem` | 0C |
| `core/mark.gd` | `Mark` | 0C |
| `core/seed_mix.gd` | `SeedMix` | 0C |
| `core/cell.gd` | `Cell` | 0C |
| `core/gem_stream.gd` | `GemStream` | 0C |
| `core/board_data.gd` | `BoardData` | 0C |
| `core/game_rules.gd` | `GameRules` | 0C |
| `core/game_event.gd` | `GameEvent` | 0C |
| `core/event_sink.gd` | `EventSink` | 0C |
| `core/match_record.gd` | `MatchRecord` | 0C |
| `core/cascade_result.gd` | `CascadeResult` | 0C |
| `core/cascade_scorer.gd` | `CascadeScorer` | 0C |
| `core/seat_data.gd` | `SeatData` | 0C |
| `core/skill_def.gd` | `SkillDef` | 0C |
| `core/class_def.gd` | `ClassDef` | 0C |
| `core/duel_state.gd` | `DuelState` | 0C |
| `core/resolve_ctx.gd` | `ResolveCtx` | 0C |
| `core/commands.gd` | `Commands` | 0C |
| `core/verb_registry.gd` | `VerbRegistry` | 0C, then the orchestrator |
| `core/board.gd` | `Board` | G1 |
| `core/matcher.gd` | `Matcher` | G1 |
| `core/refill.gd` | `Refill` | G1 |
| `core/marks.gd` | `Marks` | G1 |
| `core/economy.gd` | `Economy` | G3 |
| `core/statuses.gd` | `Statuses` | G3 |
| `core/verbs/convert.gd`, `harvest.gd`, `shatter.gd`, `strike.gd`, `guard.gd`, `extra_turn.gd`, `daze.gd`, `riposte.gd`, `reset_thaw.gd` | none, loaded by path through `VerbRegistry` | G4a |
| `core/areas.gd` | `Areas` | G4b |
| `core/riders.gd` | `Riders` | G4b |
| `core/class_loader.gd` | `ClassLoader` | G4b |
| `core/duel.gd` | `Duel` | G5a |
| `core/referee.gd` | `Referee` | G5b |
| `core/seat_view.gd` | `SeatView` | G5b |
| `ai/duel_player.gd` | `DuelPlayer` | 0C |
| `ai/random_player.gd` | `RandomPlayer` | G5b |
| `tests/support/board_dsl.gd` | none, loaded by path | 0C |

Every logic module (and `Referee`, `SeatView`, `RandomPlayer`) has `const IMPLEMENTED: bool = false`. Its owner sets it to true when the module's own tests pass. A test that calls another worker's module starts with `if not Board.IMPLEMENTED: pending("needs Board"); return`, so parallel work never fails on a neighbour's stub. The goldens wait on `Duel.IMPLEMENTED`.

## 2. Signatures

All static unless the class is `Duel`, `Referee`, `SeatView` or a player.

### Board (G1)

- `const FILL_REDRAWS: int = 32`, `const RESHUFFLE_TRIES: int = 100` (the bounds `create` and `reshuffle` state in their comments)
- `create(owner: int, seed_value: int, rules: GameRules) -> BoardData` (N3)
- `can_swap(data: BoardData, a: Vector2i, b: Vector2i, rules: GameRules) -> bool` (M3, K5, K6)
- `legal_swaps(data: BoardData, rules: GameRules) -> Array[Vector4i]` (M3)
- `has_legal_swap(data: BoardData, rules: GameRules) -> bool` (M9)
- `swap(data: BoardData, a: Vector2i, b: Vector2i, sink: EventSink) -> void` (K2)
- `remove(data: BoardData, cells: Array[Vector2i], reason: StringName, sink: EventSink) -> Array[Vector2i]` (K10)
- `collapse(data: BoardData, rules: GameRules, sink: EventSink) -> bool` (K2, N1)
- `reshuffle(data: BoardData, rules: GameRules, sink: EventSink) -> void` (M9)
- `cascade(data: BoardData, scorer: CascadeScorer, rules: GameRules, sink: EventSink) -> CascadeResult` (M1 to M7, K4, K6, K11, E17)

### Matcher (G1)

- `find(data: BoardData, rules: GameRules) -> Array[MatchRecord]` (M1, M2)
- `has_match(data: BoardData, rules: GameRules) -> bool` (N3, M9)
- `would_match(data: BoardData, a: Vector2i, b: Vector2i, rules: GameRules) -> bool` (M3)

### Refill (G1)

- `setup(data: BoardData, seed_value: int, rules: GameRules) -> void` (N1, N2)
- `peek(data: BoardData, col: int) -> int` (N1)
- `draw(data: BoardData, col: int, rules: GameRules) -> int` (N1)
- `seeded_gem(stream_seed: int, index: int, rules: GameRules) -> int` (N2)
- `reseed_hidden(data: BoardData, sample_seed: int) -> void` (fair AI)

### Marks (G1)

- `can_swap(cell: Cell) -> bool` (K5, K6)
- `can_match(cell: Cell) -> bool` (K5, K6)
- `place(data: BoardData, v: Vector2i, mark: int, turns: int, run: int, sink: EventSink) -> void` (K9, T1)
- `crack_adjacent(data: BoardData, matched: Array[Vector2i], sink: EventSink) -> Array[Vector2i]` (K3, K4)
- `tick_run_end(data: BoardData, run: int, sink: EventSink) -> Array[Vector2i]` (K1, T1, K8)
- `blast(data: BoardData, v: Vector2i, sink: EventSink) -> Array[Vector2i]` (K7, K10)
- `reset_thaw(data: BoardData, turns: int, run: int, sink: EventSink) -> int` (E16, T1)

### Economy (G3)

- `score(state: DuelState, record: MatchRecord, sink: EventSink) -> void` (E1, E2, contracts 7)
- `score_gems(state: DuelState, seat: int, colour: int, count: int, from: StringName, sink: EventSink) -> void` (E1, E2, E12, Hex)
- `scorer(state: DuelState, seat: int) -> CascadeScorer` (contracts 7)
- `gain(state: DuelState, seat: int, colour: int, amount: int, from: StringName, sink: EventSink) -> int` (E1)
- `can_pay(seat: SeatData, cost: PackedInt32Array) -> bool`
- `pay(state: DuelState, seat: int, cost: PackedInt32Array) -> void` (E10, E13)
- `damage(state: DuelState, seat: int, amount: int, source: StringName, sink: EventSink) -> void` (E3, E17)
- `add_guard(state: DuelState, seat: int, amount: int, sink: EventSink) -> void` (E4)
- `mend(state: DuelState, seat: int, amount: int, sink: EventSink) -> void`
- `steal(state: DuelState, thief: int, colour: int, amount: int, sink: EventSink) -> int`
- `start_mana(state: DuelState, second: int, sink: EventSink) -> void` (E18)
- `cap_for(state: DuelState, seat: int, colour: int) -> int` (E1)

### Statuses (G3)

- `slot_open(state: DuelState, seat: int, slot: int) -> bool` (E5, E7)
- `start_cooldown(state: DuelState, seat: int, slot: int, turns: int, sink: EventSink) -> void` (E5, T1)
- `apply_daze(state: DuelState, seat: int, turns: int, sink: EventSink) -> void` (E7)
- `apply_riposte(state: DuelState, seat: int, turns: int, sink: EventSink) -> void` (E6)
- `apply_ward(state: DuelState, seat: int, sink: EventSink) -> void` (E8)
- `apply_hex(state: DuelState, seat: int, colour: int, turns: int, sink: EventSink) -> void`
- `use_ward(state: DuelState, seat: int, sink: EventSink) -> bool` (E8, E11)
- `use_riposte(state: DuelState, seat: int, sink: EventSink) -> bool` (E10)
- `tick_run_end(state: DuelState, seat: int, sink: EventSink) -> void` (T1, contracts 5 END OF RUN steps 1 and 2)

### Verbs (G4a)

Each file holds `static func apply(ctx: ResolveCtx, step: Dictionary) -> void`, reached through `VerbRegistry.apply(ctx, step)`.

- `convert` (K9), `harvest` (E12, K10), `shatter` (K10), `strike` (E3, E17), `guard` (E4), `extra_turn` (M6), `daze` (E7), `riposte` (E6), `reset_thaw` (E16)
- `VerbRegistry.has_verb(id: StringName) -> bool`, `ids() -> Array[StringName]`, `apply(ctx: ResolveCtx, step: Dictionary) -> void`

### Areas (G4b)

- `cells(area: Dictionary, anchor: Vector2i, data: BoardData, pattern: Dictionary, extra_cells: int) -> Array[Vector2i]` (E14, E15)
- `pattern_cells(pattern: Dictionary, anchor: Vector2i, cols: int, rows: int, extra_cells: int) -> Array[Vector2i]` (E14, E15)
- `anchors(skill: SkillDef, pattern: Dictionary, data: BoardData) -> Array[Vector2i]`

### Riders (G4b)

- `resolve(step: Dictionary, ctx: ResolveCtx) -> Dictionary` (E13)
- `hold_met(rider: Dictionary, mana: PackedInt32Array) -> bool` (E13)
- `bonus(rider: Dictionary, ctx: ResolveCtx) -> int` (E13)

### ClassLoader (G4b)

- `const DIR: String = "res://data/classes/"`
- `load_class(id: StringName) -> ClassDef`
- `validate(d: Dictionary) -> String` (the table in section 3; "" or `"<path>: <what>"`)
- `ids() -> Array[StringName]`
- Helpers it may use, in `SkillDef` (0C): `is_whole(v: Variant) -> bool`, `fraction_at(v: Variant, path: String) -> String`, `const TRIGGERS`.

### Duel (G5a, instance)

- `const IMPLEMENTED: bool`, `var state: DuelState`, `var sink: EventSink`
- `setup(classes: Array[ClassDef], seed_value: int, rules: GameRules) -> void` (N3, E18)
- `setup_state(start: DuelState) -> void`
- `options(seat: int) -> Array[Dictionary]` (M3, E5, E7)
- `apply(seat: int, command: Dictionary) -> String` (contracts 5)
- `take_events() -> Array[GameEvent]`
- `is_over() -> bool`, `winner() -> int`, `active_seat() -> int`
- `clone() -> Duel`

### Referee, SeatView, players (G5b, instance)

- `Referee.setup(class_ids: Array[StringName], seed_value: int) -> void`, `setup_duel(prepared: Duel) -> void`
- `Referee.submit(seat: int, command: Dictionary) -> String`
- `Referee.take_updates(seat: int) -> Array[GameEvent]`
- `Referee.view_for(seat: int) -> SeatView`, `options_for(seat: int) -> Array[Dictionary]`
- `Referee.sim_for(seat: int, sample_seed: int) -> Duel`
- `Referee.is_over() -> bool`, `winner() -> int`, `active_seat() -> int`, `var history: Array[Dictionary]`
- `SeatView.build(state: DuelState, for_seat: int, seat_options: Array[Dictionary]) -> SeatView` (static), `to_dict() -> Dictionary`, `from_dict(d: Dictionary) -> SeatView` (static)
- `DuelPlayer.choose(referee: Referee, seat: int) -> Dictionary`; `RandomPlayer._init(player_seed: int = 0)` overrides it.

## 3. Class files: vocabulary and validation

Class files and the golden fixture (`MASON_DEF` and `FENCER_DEF` in `tests/integration/test_golden.gd`) use these words. G4b's `data/classes/mason.json` and `fencer.json` should match that fixture step for step. Both fixture classes pass every rule below.

### 3.1 What `ClassLoader.validate` checks

`validate` applies these tables and nothing else (R1 included). A rule that is not written here is not a reason to refuse a file.

General rules, at every level:

- A key that a table below does not list for that object is refused: class, Pattern, passive, skill, cost, step, area and rider objects alike.
- A required key that is missing is refused. An optional key that is missing takes the default the table gives.
- Every number is a whole number. JSON gives every number as a float, so `6.0` is read as 6 and `1.5` is refused, never truncated. A number written as a string (`"6"`) or a bool is refused. `SkillDef.is_whole` and `SkillDef.fraction_at` do these checks.
- Every name value (slots, anchors, colours, verbs, kinds, `board`, `target`, `to`, `mark`, `trigger`, `adds`) is a lower-case string from the lists below, matched exactly.
- `name` and `text` are non-empty strings. `id` is a non-empty string.
- Colour names: the mana colours are `red`, `blue`, `green`, `yellow`; the gem colours are those four and `skull`. Mark names: `stone`, `lock`, `fuse`, `fog`.
- The message is `"<path>: <what>"`, with the path written as the file nests it: `hp`, `pattern.length`, `skills[1].cost.red`, `skills[0].steps[0].riders[0].per`, `passive.steps[0].area`. List indices count the file's own order. Tests give each bad row one problem and check the path with `begins_with`.

Class object:

| Key | Required | Value |
|---|---|---|
| `id` | yes | string. `load_class(id)` also refuses a file whose `id` is not its file name. |
| `name` | yes | non-empty string |
| `hp` | yes | whole number, 1 or more |
| `affinity` | yes | a list of exactly two different mana colours |
| `pattern` | yes | a Pattern object (3.3) |
| `passive` | yes | a passive object |
| `skills` | yes | a list of exactly four skill objects whose slots are `engine`, `payoff`, `defence` and `flex`, each once, in any order. Skill ids differ from each other and from the passive's id. |

Passive object:

| Key | Required | Value |
|---|---|---|
| `trigger` | yes | `surge` |
| `text` | yes | non-empty string |
| `steps` | yes | a list of one or more steps (3.2). No step may have an anchored area, because a passive never asks for a target (design rule 8). |
| `id` | no | string; default `<class id>_passive` |
| `name` | no | non-empty string |

Skill object:

| Key | Required | Value |
|---|---|---|
| `id` | yes | string, not `swap`, `passive` or `tick` (those are event causes) |
| `name` | yes | non-empty string |
| `slot` | yes | `engine`, `payoff`, `defence` or `flex` |
| `text` | yes | non-empty string |
| `cost` | yes | an object of one or more mana colours, each a whole number, 1 or more |
| `cooldown` | yes | whole number, 0 or more. Required even when 0, so a forgotten cooldown is an error and not a free skill. |
| `anchor` | yes | `none`, `enemy_cell` or `own_cell` |
| `steps` | yes | a list of one or more steps (3.2) |

The anchor rule. A step is anchored when its `area.kind` is `pattern`, `cell`, `row` or `column`. With `anchor` `none`, no step is anchored. With `enemy_cell` or `own_cell`, at least one step is anchored, and the first anchored step's `board` is `enemy` for `enemy_cell` and `own` for `own_cell`.

### 3.2 Steps, per verb

Every step has `verb`, a `VerbRegistry` id with a row here (a registered verb with no row is refused until its task adds the row). It may also have `riders`, a list of rider objects (3.4). Every key not in its row is refused, so `amount` on a `convert` or `board` on a `strike` is an error.

| Verb | Required | Optional | Values |
|---|---|---|---|
| `convert` | `board`, `area`, `to` | `turns`, `riders` | `board` `own` or `enemy`; `to` `stone`, `lock`, `fuse` or `skull`. `turns` is required when `to` is `fuse`, optional for `stone` and `lock` (`rules.mark_turns` fills it), and refused for `skull`. |
| `harvest` | `board`, `area` | `riders` | `board` `own` (Harvest works on your own board) |
| `shatter` | `board`, `area` | `riders` | `board` `enemy` (Shatter works on the enemy board) |
| `strike` | `target`, `amount` | `riders` | `target` `enemy`; `amount` 0 or more (Rubble writes 0 and adds with a rider) |
| `guard` | `target`, `amount` | `riders` | `target` `self`; `amount` 0 or more |
| `riposte` | `target`, `turns` | `riders` | `target` `self`; `turns` 1 or more (Lasts N) |
| `daze` | `target` | `turns`, `riders` | `target` `enemy`; `turns` 1 or more, default `rules.daze_turns` |
| `extra_turn` | `target` | `riders` | `target` `self` |
| `reset_thaw` | `board` | `riders` | `board` `own` or `enemy` |

Every `turns` is a whole number, 1 or more.

### 3.3 Areas and Patterns

Area object, on `convert`, `harvest` and `shatter`:

| `kind` | Other keys | Anchored | Covers |
|---|---|---|---|
| `pattern` | `colour` optional | yes | the caster's Pattern at the anchor |
| `cell` | `colour` optional | yes | the anchor cell |
| `row` | `colour` optional | yes | the anchor's row |
| `column` | `colour` optional | yes | the anchor's column |
| `colour` | `colour` required | no | every gem of that colour on the board |
| `mark` | `mark` required | no | every cell holding that mark |

`colour` is a gem colour. On an anchored kind it keeps only gems of that colour (Edge); a Stone is never a gem of any colour. `mark` is a mark name.

Pattern object, the class `pattern`:

| `kind` | Other keys | Shape |
|---|---|---|
| `column_from_bottom` | `length` required, whole number, 1 or more | Any cell may be the anchor (P1). The shape is the anchor and the `length - 1` cells straight above it; extra cells continue up the same column (E14). Cells above row 0 are dropped (E15). On an 8x8 board all 64 cells are anchors, each with its own cell set: with length 3 an anchor in row 2 or below covers three cells, one in row 1 covers two, and one in row 0 covers one. |
| `row` | none | the anchor's whole row; extra cells add nothing |

Sapper's X, Thief's square, Binder's plus and Seer's ring are added with their classes.

### 3.4 Riders

| `kind` | Required | Values | Bonus |
|---|---|---|---|
| `per_held` | `colour`, `per`, `amount`, `adds` | `colour` a mana colour; `per` and `amount` 1 or more | `floor(ctx.mana[colour] / per) * amount` (E13) |
| `hold` | `colour`, `amount` | `colour` a mana colour; `amount` 1 or more; no `adds` | none: the step is skipped unless `ctx.mana[colour] >= amount` |
| `each` | `amount`, `adds` | `amount` 1 or more; the skill has an earlier step with an `area` | `ctx.count * amount`, the cells the last board step changed (Rubble) |

Other rider kinds (`per_mark`, `per_gem` for later kits) are refused until their task adds a row.

`adds` names the field the bonus goes to, and it must fit the step:

| `adds` | Raises | Allowed when |
|---|---|---|
| `amount` | `amount` | the verb is `strike` or `guard` |
| `cells` | `extra_cells` | the step's `area.kind` is `pattern` and the class Pattern kind is `column_from_bottom` (a `row` Pattern takes no extra cells) |
| `turns` | `turns` | the verb is `riposte` or `daze`, or `convert` with `to` `stone`, `lock` or `fuse`, and the step writes `turns` itself (R1) |

`Riders.resolve` removes `riders` from the step, adds each bonus to its field, and sets `skip: true` when a Hold fails.

### 3.5 Anchors

`Areas.anchors` keeps, for each distinct set of cells the anchored area covers before any colour filter, the first anchor in reading order. A column-from-bottom Pattern keeps every cell, because clipping at the top edge gives each anchor a different cell set (P1). A full-row Pattern keeps column 0 of each row, so a client maps a click anywhere in a row to that option.

## 4. Joins

**A verb and the cascade.** A verb changes cells, then calls `ctx.touch(board, cells)` with what it changed, even an empty list. After each step the engine cascades each board in seat order 0, 1 that `ctx.touched_board(b)` reports. The scorer is `Economy.scorer(state, ctx.scorer_for(step))` for the step's own board and nobody otherwise. `ctx.count` survives `begin_step`, so an `each` rider on the next step reads the last board step.

**Board.cascade, CascadeScorer and CascadeResult.** The engine hands `Board.cascade` a `CascadeScorer`: `CascadeScorer.nobody()` for enemy boards, reflected steps, thaws and blasts, or `Economy.scorer(state, seat)` for a seat's own action. The cascade copies `scorer.seat` into each record, and only when it is a seat calls `scorer.score(record, sink)` and sets `extra_turn` (a line of 4) and `surge` (a line of 5 or wave 3) on the `CascadeResult`. When `score` returns false the duel has ended (E17): the result has `stopped` set and nothing more happens. The wave's matched cells are already gone and nothing falls (E17a). A board with no empty cell and no standing match returns `waves` 0 with no events, so the engine may cascade after any step or tick.

**Economy.score and its state.** `Economy.scorer` returns an inner class that holds the `DuelState`; its `score` calls `Economy.score(state, record, sink)` and returns `not state.over`. Board code never sees seat data. `score_gems` handles caps, affinity, the Hex redirect and skull damage, and Harvest calls it directly with from `harvest`.

**Counts by run.** `DuelState.run` goes up by one each time play passes (T1). Every count stores the run it was set in: `Cell.applied_run` for marks, `SeatData.cooldown_runs`, `riposte_run`, `daze_run` and `hex_run`. `Marks.place`, `Marks.reset_thaw` and every `Statuses.apply_*` and `start_cooldown` record `state.run`. `Statuses.tick_run_end` and `Marks.tick_run_end` run only at END OF RUN, and they skip any count whose run equals the run that is ending. Extra turns never reach END OF RUN, so they tick nothing.

**A reflected skill (E10).** On Riposte the engine calls `ctx.reflect()`, so `target` becomes the caster. `board_for` and `seat_for` then send enemy-aimed steps to the caster's board and the caster; `scorer_for` still gives -1 for them, and steps aimed at the caster resolve and score as usual. The anchor and `ctx.pattern()` (the caster's) stay, so a Pattern lands on the same cells. Riders read `ctx.mana`, the caster's mana after paying. The engine checks only the enemy's Ward and Riposte, once, so a reflected skill can't be blocked or reflected again.

**sim_for and hidden refills.** `GemStream` keeps the shown gem in `next` and draws it first (N1). `GemStream.reseed_hidden(seed)` keeps `next`, drops the scripted queue and restarts seeded draws from the new seed. `Refill.reseed_hidden(board, sample_seed)` does that for every column with a different derived seed, and re-seeds the reshuffle source. `Referee.sim_for` clones the duel, calls it with `SeedMix.derive(sample_seed, b)` for board b, and sets the clone's `state.seed_value` to `sample_seed`. That last step matters: `Duel.setup` and `Refill.setup` derive every stream from the duel seed, so a sim that kept the real seed would let a player rebuild every future refill. Nothing in a sim may let a caller derive the real future, so the AI sees the next-gem row and nothing past it. `SeatView` carries no seed of any kind, and `BoardData.public_copy` zeroes stream seeds, draw counts, queues and the reshuffle source. `DuelState.to_dict` and `BoardData.to_dict` are full-state forms with the hidden parts, for saves and the referee only; a client gets `SeatView.to_dict`. `Referee.duel` is the real duel: a player never reads it, and calls `sim_for` instead.

**Extra turn and Surge flags.** `DuelState.turn_extra`, `turn_extra_source` and `turn_surge` clear at each turn start. The first Extra turn source to fire sets the source (M6). After the action the engine checks `turn_surge` once and fires the passive unless `passive.grants_extra_turn()` and `passive_fired_turn == turn - 1` (M8, M8a), then emits `extra_turn` once. `surge`, `passive` and `extra_turn` carry the cause of the action, `swap` or the skill id (C1); the passive's own steps run under cause `passive`. After turn `rules.turn_limit` the Extra turn is dropped, END OF RUN runs, and the duel ends as a draw (M10a).

**Stopping on a win (E17).** `Economy.damage` is the only place HP falls; at 0 it sets `state.over` and emits `duel_over`. Every caller of something that can deal damage checks `state.over` and stops. Nothing follows `duel_over`.

## 5. Tasks

Every test path below is under `tests/unit/`, `tests/integration/` or `tests/property/`, as `docs/testing.md` section 2 lays out.

**G1** owns `core/board.gd`, `matcher.gd`, `refill.gd`, `marks.gd`, and `tests/support/gen.gd` (seeded generators; a generator that would build an input the test can't use filters it out and says so). Unit tests: `tests/unit/test_board.gd`, `tests/unit/test_matcher.gd`, `tests/unit/test_refill.gd`, `tests/unit/test_marks.gd`; `test_marks.gd` pins K7a's first pass (every mark ticks and a Stone or Lock at 0 expires, while a Fuse at 0 keeps its mark and comes back without blasting). Property tests in `tests/property/`, each printing its seed on failure: after any cascade no match stands and no cell is empty; `Matcher.find` agrees with a brute-force scan written in the test; `legal_swaps` agrees with trying every adjacent pair through `can_swap`. It may assume every data class, `GemStream.draw` and `upcoming`, `SeedMix` and the board DSL. It tests cascades with a `CascadeScorer` subclass written in the test, so it needs nothing from G3. Its work unblocks the goldens M2, M5, M6, M7 (both), M8 (both), T1 (both), E5, K1 (all three), K4, K5 (both), K6, K7, K8 (both), K11, E12, Rubble, E17 skull and N1.

**G3** owns `core/economy.gd` and `core/statuses.gd`. The tracker lists `core/seat.gd`; no such file exists, and `SeatData` is frozen. Tests: `tests/unit/test_economy.gd`, `tests/unit/test_statuses.gd`. `test_economy.gd` pins E1a: an offer of 0 emits nothing; an offer the cap cuts emits one `mana` with the kept amount and the rest as `lost`; an offer at a full cap emits one `mana` with amount 0 and `lost` equal to the offer. `test_statuses.gd` pins E7a: a Daze applied in the run that is ending does not tick at its end. It may assume every data class and the `CascadeScorer` base. Its work unblocks the mana, damage and status checks in M2, M5, M6, M7, T1 (both), E4 (both), E5, E6 (both), E7, E9 to E11, E12, K7, K8, Rubble and E17 (both).

**G4a** owns the nine files in `core/verbs/`. Test: `tests/unit/test_verbs.gd`. It may assume `ResolveCtx`, `VerbRegistry` and the data classes. Verbs call Board, Marks, Economy, Statuses and Areas, so G4a starts in parallel with G1, G3 and G4b and each of its tests pends on the `IMPLEMENTED` flags it needs (`extra_turn` needs none). Once those modules land, G4a is resumed for a fix pass that turns every pending test on, because the wave is not done while a test pends on a delivered module. Its work unblocks every golden that casts: M6, M7 (passive), M8, T1 (Quarry), K1 (Wall), E4, E6, E7, E9 to E12, Rubble, E17 strike.

**G4b** owns `core/riders.gd`, `areas.gd`, `class_loader.gd`, `data/classes/mason.json` and `fencer.json`. Tests: `tests/unit/test_riders.gd`, `tests/unit/test_areas.gd`, `tests/unit/test_class_loader.gd`. `test_areas.gd` pins P1 with a column-from-bottom Pattern of length 3: an anchor in row 1 gives two cells (rows 0 and 1), an anchor in row 0 gives one, and `anchors` lists every cell of the board. `test_class_loader.gd` works through section 3.1 to 3.4 as table rows, each limit at the edge and one past it (a `per` of 1 and 0, a `cooldown` of 0 and -1, `1.0` accepted and `1.5` refused, an unknown key at each level, R1 with and without `turns`), and checks that both class files load and parse to the same classes as the golden fixture. It may assume the data classes, `ResolveCtx`, `VerbRegistry.has_verb` and the board DSL; it needs no other worker. Its work unblocks Wall (K1, E9, E10, E11, E14), Rubble, Bulwark (E4), Quarry (M6, T1, E12), Lunge (E17) and Feint (E7, E10).

**G5a** owns `core/duel.gd`. Test: `tests/unit/test_duel.gd` for what the goldens do not cover: setup, options order, refusals, and these rulings. M10a, with a small `turn_limit` from `GameRules.from_dict`: when the limit turn earns an Extra turn, `extra_turn` and `turn_end` come, then the end-of-run ticks, then `duel_over` {winner -1, reason turn_limit} and no `turn_start`; a blast in that end of run that takes a seat to 0 ends the duel on HP instead. C1: `surge`, `passive` and `extra_turn` carry `swap` after a swap and the skill id after a cast. M9: the reshuffle check runs at every turn start, Extra turns and the first turn of `setup` and `setup_state` included; marked cells stay where they are; a board with a legal swap is left alone. And `winner()` is -1 mid-duel. It assumes G1, G3, G4a and G4b with their flags set, and sets `Duel.IMPLEMENTED` when `tests/integration/test_golden.gd` passes. It reports a golden it thinks is wrong rather than editing it. Its work unblocks every golden.

**G5b** owns `core/referee.gd`, `seat_view.gd` and `ai/random_player.gd`. Tests: `tests/unit/test_referee.gd`, `tests/unit/test_seat_view.gd`, `tests/unit/test_random_player.gd`, and in `tests/property/` the determinism check (a referee replayed from its seed and `history` gives the same events), the fuzz run `test_fuzz_duels.gd` at the size its brief gives, and the no-leak test. The no-leak test checks that two sims of one duel with different sample seeds agree on both boards' next-gem rows and differ after them (each column's `upcoming` past the shown gem), that one sample seed twice gives the same sim, that the sim's `state.seed_value` is not the real duel's, and that a `SeatView` holds nothing past the next-gem row. It assumes a working `Duel` and the class files. No golden waits on it.

## 6. Differences from contracts.md

- Section 3, `ResolveCtx`: the field is `state` (a `DuelState`), not `duel`. Added `mana`, `touched`, `affected`, `count`, `begin_step`, `touch`, `touched_board`, `reflect`, `board_for`, `seat_for`, `data_for`, `scorer_for`, `pattern`, `enemy`, `aims_enemy`, `NO_ANCHOR`.
- Section 3, `BoardData`: streams are `GemStream` objects (`seed_value`, `drawn`, `next`, `queue`) and hold the shown next gem; added `owner` and `shuffle_count`. The draw mechanics live in `GemStream.draw`, not in `Refill`.
- Section 3, `SeatData`: added `affinity` and `cooldown_runs`; the runs are `riposte_run`, `daze_run`, `hex_run`; `ward` is a bool.
- Section 3, board DSL: also `Ro2` (Fog) and `@n` (the run a mark was placed in), plus `error`, `token`, `gems`, `script_column`, `script_columns`, `next_row`.
- Section 4, events: `turn_start` adds `run`; `damage` adds `guard`; `cast` adds `slot` and carries `anchor` only for a targeted skill; `reshuffle` carries `gems`, not `cells`; `status.name` can be `ward`; `surge.id` is the class id and `passive.id` the passive id; a stolen amount shows as a negative `mana.amount` for the victim. New types: `converted` {cells, gem}, `mark_changed` {cell, mark, turns}, `cooldown` {slot, turns}. Int lists are `PackedInt32Array` and cell lists `Array[Vector2i]`.
- Section 5: emits `passive` {id} after `surge`; emits neither when M8 stops the passive; the first Extra turn source to fire is the reported one; the turn limit ends the duel after the limit-th turn's end of run, even when that turn earned an Extra turn (M10a); turn bookkeeping events carry an empty cause.
- Section 6, Board: `cascade(data, scorer: CascadeScorer, rules, sink) -> CascadeResult` instead of `cascade(scorer_hook)`; `remove` returns the emptied cells; added `create`, `has_legal_swap`, `FILL_REDRAWS` and `RESHUFFLE_TRIES`. Matcher takes `rules` and adds `has_match`. Refill: `setup`, `peek(data, col)`, `draw(data, col, rules)`, `seeded_gem`, `reseed_hidden`.
- Section 6, Marks: `tick_owner_turn_end(data, turn, events)` is `tick_run_end(data, run, sink)`; `place` takes `run` and `sink`; `reset_thaw(data)` is `reset_thaw(data, turns, run, sink) -> int`; added `blast`.
- Section 6, Economy: `score(record, duel, events)` is `score(state, record, sink)`; `guard` is `add_guard`; `start_mana(duel)` is `start_mana(state, second, sink)`; added `score_gems`, `scorer`, `cap_for`. Cooldowns, Daze, Riposte, Ward, Hex and `tick_seat_turn_end` moved to a new module, `Statuses`, as `tick_run_end(state, seat, sink)`.
- Section 6, Riders: `resolve(step, seat)` is `resolve(step, ctx)`; `hold_met(rider, seat)` is `hold_met(rider, mana)`; added `bonus`. Areas: `cells` takes `extra_cells`; added `pattern_cells` and `anchors`.
- Section 6, Duel: `setup(classes, seed_value, rules)`, and added `setup_state`, `winner`, `active_seat`, `IMPLEMENTED`. Referee: `take_updates(seat)` keeps one queue per seat (the contract has `take_updates()`); added `setup_duel`, `is_over`, `winner`, `active_seat`. `sim_for` also sets the clone's `state.seed_value` to the sample seed and re-seeds each board's reshuffle source, besides the refill streams. Players share the `DuelPlayer` base class.
- Section 8: `anchor` values are `none`, `enemy_cell`, `own_cell`; the step vocabulary and the class-file rules `ClassLoader` enforces (more than unknown fields) are section 3 above. `SkillDef` and `ClassDef` refuse a number that is not whole instead of truncating it, and `SkillDef` gained `is_whole`, `fraction_at` and `TRIGGERS`.
- Every logic module carries `const IMPLEMENTED: bool`.
- `rules.json` also holds `match_line`, `fog_turns`, `hex_turns`, `daze_turns` and `long_duel_turns`.
