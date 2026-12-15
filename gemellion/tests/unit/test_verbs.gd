extends "res://tests/support/test_case.gd"
## Task G4a: the nine verbs through `VerbRegistry.apply`, on small boards from the DSL.
## Seat 0's class has a column-from-bottom Pattern of 3, seat 1's a row Pattern. Both have green and
## yellow affinity and 50 HP. The duel is in run 5, so a placed mark shows `@5`. The context starts
## with `count` at 7, so a verb that forgets to call `touch` leaves a 7 behind.

const Dsl = preload("res://tests/support/board_dsl.gd")

const CELL: Dictionary = {"kind": "cell"}
const ROW: Dictionary = {"kind": "row"}
const PATTERN: Dictionary = {"kind": "pattern"}


# --- Convert to a mark (K9) -----------------------------------------------------------------

func test_k9_convert_to_stone_covers_the_row_with_the_rules_count() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R R\nB B B", "R G B\nY Y Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": ROW, "to": "stone"})
	eq(_dump(st, 1), "Rs3@5 Gs3@5 Bs3@5\nY Y Y", "Convert to Stone over the enemy's top row gives each gem a Stone of 3 placed in run 5")
	eq(_dump(st, 0), "R R R\nB B B", "the caster's own board is not touched")
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	eq(ctx.affected, want, "the verb reports the three cells it changed")
	eq([ctx.touched_board(0), ctx.touched_board(1)], [false, true], "only the enemy board is reported for a cascade")


func test_k1_convert_to_lock_uses_the_lock_count_not_the_stone_count() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "R G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(1, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": CELL, "to": "lock"})
	eq(_dump(st, 1), "R Gl2@5\nY Y", "Convert to Lock with no turns written takes the Lock count of 2")


func test_convert_to_fuse_takes_the_turns_written_on_the_step() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "R G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 1))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": CELL, "to": "fuse", "turns": 4})
	eq(_dump(st, 1), "R G\nYf4@5 Y", "Convert to Fuse with turns 4 sets a Fuse of 4 on the gem")


func test_k9_convert_to_stone_replaces_a_lock() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "Rl1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "enemy", "area": CELL, "to": "stone"})
	eq(_dump(st, 1), "Rs3@5 G\nY Y", "a Stone put on a Locked gem replaces the Lock, so the cell holds one mark")


func test_k9_convert_to_lock_replaces_a_fuse() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "Rf1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "enemy", "area": CELL, "to": "lock"})
	eq(_dump(st, 1), "Rl2@5 G\nY Y", "a Lock put on a Fused gem replaces the Fuse, with no blast")


func test_k9_convert_to_fuse_replaces_a_stone_and_keeps_the_covered_gem() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "Rs1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "enemy", "area": CELL, "to": "fuse", "turns": 3})
	eq(_dump(st, 1), "Rf3@5 G\nY Y", "a Fuse put on a Stone replaces it, and the red gem under the Stone stays")


func test_k9_convert_to_stone_resets_the_count_of_an_existing_stone() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", "Rs1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "enemy", "area": CELL, "to": "stone"})
	eq(_dump(st, 1), "Rs3@5 G\nY Y", "a Stone on a Stone starts over at 3 in run 5")


func test_convert_on_an_empty_area_changes_nothing_and_reports_zero_cells() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R\nB B", ".. G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": CELL, "to": "stone"})
	eq(_dump(st, 1), ".. G\nY Y", "an anchor on an empty cell converts nothing")
	eq(ctx.count, 0, "the verb still reports its cell count, 0, so an each rider reads 0")
	eq(ctx.touched_board(1), false, "an empty report asks for no cascade")
	eq(ctx.events.count(), 0, "nothing happened, so no event")


func test_e10_reflected_convert_hits_the_casters_board_at_the_same_cells() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R R\nB B B\nG G G", "Y Y Y\nY Y Y\nY Y Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(1, 2))
	ctx.reflect()
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": PATTERN, "to": "stone"})
	eq(_dump(st, 0), "R Rs3@5 R\nB Bs3@5 B\nG Gs3@5 G", "the reflected Wall puts Stones in the caster's column 1, rows 0 to 2, from its own Pattern")
	eq(_dump(st, 1), "Y Y Y\nY Y Y\nY Y Y", "the enemy board is not touched")
	eq([ctx.touched_board(0), ctx.touched_board(1)], [true, false], "the caster's board is the one reported")


func test_convert_for_caster_seat_1_uses_its_own_row_pattern_on_board_0() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R R R\nB B B\nG G G", "Y Y Y\nY Y Y\nY Y Y")
	var ctx: ResolveCtx = _ctx(st, 1, Vector2i(2, 1))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": PATTERN, "to": "lock"})
	eq(_dump(st, 0), "R R R\nBl2@5 Bl2@5 Bl2@5\nG G G", "seat 1's row Pattern at row 1 locks seat 0's whole middle row, and the column Pattern of the target is not used")
	eq(_dump(st, 1), "Y Y Y\nY Y Y\nY Y Y", "seat 1's own board is not touched")


func test_convert_skipped_step_changes_nothing_and_touches_nothing() -> void:
	var st: DuelState = _state("R R\nB B", "R G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "enemy", "area": ROW, "to": "stone", "skip": true})
	eq(_dump(st, 1), "R G\nY Y", "a skipped Convert leaves the board as it was")
	eq([ctx.count, ctx.touched_board(1), ctx.events.count()], [7, false, 0], "a skipped Convert reports nothing and emits nothing")


# --- Convert to skull (K9) ------------------------------------------------------------------

func test_k9_convert_to_skull_turns_a_plain_gem_into_a_skull() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R B\nG Y", "Y Y\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "own", "area": CELL, "to": "skull"})
	eq(_dump(st, 0), "S B\nG Y", "a red gem converted to skull becomes a skull")
	var cells: Array[Vector2i] = [Vector2i(0, 0)]
	eq(ctx.affected, cells, "the changed cell is reported")
	var ev: Array[GameEvent] = ctx.events.of_type(GameEvent.CONVERTED)
	eq(ev.size(), 1, "one converted event")
	eq(ev[0].data["cells"], cells, "the converted event lists the changed cell")
	eq(ev[0].data["gem"], Gem.SKULL, "and names the skull as the new gem")
	eq(ev[0].seat, 0, "its seat is the board's owner")


func test_k9_convert_to_skull_keeps_a_lock() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("Rl2@3 B\nG Y", "Y Y\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "own", "area": CELL, "to": "skull"})
	eq(_dump(st, 0), "Sl2@3 B\nG Y", "a Locked red gem becomes a Locked skull with the same count")


func test_k9_convert_to_skull_keeps_a_fuse() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("Rf3@3 B\nG Y", "Y Y\nY Y")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "convert", "board": "own", "area": CELL, "to": "skull"})
	eq(_dump(st, 0), "Sf3@3 B\nG Y", "a Fused red gem becomes a Fused skull with the same count")


func test_k9_convert_to_skull_does_nothing_to_a_stone() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("Rs2@3 B\nG Y", "Y Y\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "own", "area": CELL, "to": "skull"})
	eq(_dump(st, 0), "Rs2@3 B\nG Y", "a Stone keeps its red gem and its count")
	eq([ctx.count, ctx.touched_board(0), ctx.events.count()], [0, false, 0], "nothing changed, so nothing is reported or emitted")


func test_convert_to_skull_on_a_mixed_row_changes_only_the_gems() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("R Rs2@3 Rl1@3\nB B B", "Y Y Y\nY Y Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "own", "area": ROW, "to": "skull"})
	eq(_dump(st, 0), "S Rs2@3 Sl1@3\nB B B", "the plain and Locked gems become skulls and the Stone stays")
	eq(ctx.count, 2, "two cells changed")


# --- Harvest (E12, K10) ---------------------------------------------------------------------

func test_k10_harvest_on_a_stone_removes_it_and_gives_nothing() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("Gs3@1 R\nB Y", "R R\nR R")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": CELL})
	eq(_dump(st, 0), ".. R\nB Y", "the Stone and the gem under it are gone")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 0, 0]), "a Stone gives no mana")
	eq(ctx.events.of_type(GameEvent.MANA).size(), 0, "no mana event")
	eq(ctx.count, 1, "the Stone's cell is reported as removed")


func test_k10_harvest_on_a_locked_gem_gives_its_mana() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("Rl2@1 R\nB Y", "R R\nR R")
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "harvest", "board": "own", "area": CELL})
	eq(_dump(st, 0), ".. R\nB Y", "the Locked gem is removed with its Lock")
	eq(st.seats[0].mana, PackedInt32Array([1, 0, 0, 0]), "a red gem is 1 mana, since red is not an affinity of seat 0")


func test_k10_harvest_on_a_fused_gem_gives_its_mana_and_does_not_blast() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("Gf3@1 R\nB Y", "R R\nR R")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": CELL})
	eq(_dump(st, 0), ".. R\nB Y", "the Fused gem is removed with its Fuse")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 2, 0]), "a green gem is 2 mana, since green is an affinity of seat 0")
	eq([ctx.events.of_type(GameEvent.FUSE_BLAST).size(), ctx.events.of_type(GameEvent.DAMAGE).size()], [0, 0], "no blast and no damage")
	eq(st.seats[0].hp, 50, "the owner of the Fuse takes nothing")


func test_e12_harvest_scores_gems_and_skulls_for_the_caster_and_skips_the_stone() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("G G S Rs3@1\nB Y B Y", "R R R R\nR R R R")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": ROW})
	eq(_dump(st, 0), ".. .. .. ..\nB Y B Y", "the whole top row is removed")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 4, 0]), "two green gems give 4 mana, 2 each with affinity")
	eq(st.seats[1].hp, 49, "the skull deals 1 damage to the enemy")
	eq(st.seats[0].hp, 50, "and none to the caster")
	eq(ctx.count, 4, "all four cells are reported as removed")
	eq(ctx.grant_extra_turn, false, "a Harvest is not a match and grants no Extra turn")


func test_e17_harvest_with_a_lethal_skull_ends_the_duel_for_the_caster() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("S G\nB B", "R R\nR R")
	st.seats[1].hp = 1
	VerbRegistry.apply(_ctx(st, 0, Vector2i(0, 0)), {"verb": "harvest", "board": "own", "area": ROW})
	eq([st.over, st.winner, st.seats[1].hp], [true, 0, 0], "a skull that takes the enemy from 1 HP to 0 ends the duel with the caster winning")


func test_convert_to_skull_leaves_a_skull_unreported() -> void:
	if not (Areas.IMPLEMENTED and Marks.IMPLEMENTED):
		pending("needs Areas, Marks")
		return
	var st: DuelState = _state("S R\nB B", "Y Y\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "convert", "board": "own", "area": CELL, "to": "skull"})
	eq([_dump(st, 0), ctx.count, ctx.touched_board(0), ctx.events.count()], ["S R\nB B", 0, false, 0], "a skull converted to skull is not a change: nothing reported, no cascade, no event")


func test_e12_harvest_for_caster_seat_1_scores_for_seat_1_on_board_1() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state("R R\nR R", "Y S\nB B")
	var ctx: ResolveCtx = _ctx(st, 1, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": ROW})
	eq(_dump(st, 1), ".. ..\nB B", "seat 1's board loses its top row")
	eq(_dump(st, 0), "R R\nR R", "seat 0's board is not touched")
	eq(st.seats[1].mana, PackedInt32Array([0, 0, 0, 2]), "a yellow gem is 2 mana for seat 1")
	eq([st.seats[0].hp, st.seats[1].hp], [49, 50], "the skull hurts seat 0")
	eq([ctx.touched_board(0), ctx.touched_board(1)], [false, true], "board 1 is the one reported")


func test_harvest_on_an_empty_area_gives_nothing_and_reports_zero_cells() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED and Economy.IMPLEMENTED):
		pending("needs Board, Areas, Economy")
		return
	var st: DuelState = _state(".. R\nB Y", "R R\nR R")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": CELL})
	eq(_dump(st, 0), ".. R\nB Y", "an empty cell stays empty and nothing else goes")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 0, 0]), "no mana")
	eq([ctx.count, ctx.touched_board(0), ctx.events.count()], [0, false, 0], "zero cells reported, no cascade asked for, no event")


func test_harvest_skipped_step_changes_nothing_and_touches_nothing() -> void:
	var st: DuelState = _state("G G\nB B", "R R\nR R")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "harvest", "board": "own", "area": ROW, "skip": true})
	eq(_dump(st, 0), "G G\nB B", "a skipped Harvest leaves the board as it was")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 0, 0]), "and gives no mana")
	eq([ctx.count, ctx.touched_board(0), ctx.events.count()], [7, false, 0], "and reports and emits nothing")


# --- Shatter (K10) --------------------------------------------------------------------------

func test_k10_shatter_removes_stone_locked_and_fused_cells_and_scores_for_nobody() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED):
		pending("needs Board, Areas")
		return
	var st: DuelState = _state("R R R\nB B B", "Gs3@1 Gl2@1 Gf3@1\nB B B")
	var ctx: ResolveCtx = _ctx(st, 0, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "shatter", "board": "enemy", "area": ROW})
	eq(_dump(st, 1), ".. .. ..\nB B B", "the Stone, the Locked gem and the Fused gem are all removed and the row below stays")
	eq(st.seats[0].mana, PackedInt32Array([0, 0, 0, 0]), "the caster gains no mana from a Shatter")
	eq([st.seats[0].hp, st.seats[1].hp], [50, 50], "no damage to either seat, and the Fuse does not blast")
	eq(ctx.events.of_type(GameEvent.FUSE_BLAST).size(), 0, "no fuse_blast event")
	var removed: Array[GameEvent] = ctx.events.of_type(GameEvent.REMOVED)
	eq(removed.size(), 1, "one removed event")
	eq(removed[0].data["reason"], GameEvent.REMOVED_SHATTER, "its reason is shatter")
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	eq(ctx.affected, cells, "the three removed cells are reported, for an each rider to count")
	eq(ctx.count, 3, "Strike 3 each would count 3")
	eq([ctx.touched_board(0), ctx.touched_board(1)], [false, true], "the enemy board is the one reported")


func test_k10_shatter_by_caster_seat_1_hits_board_0() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED):
		pending("needs Board, Areas")
		return
	var st: DuelState = _state("Rs3@1 R\nB B", "Gs3@1 G\nB B")
	var ctx: ResolveCtx = _ctx(st, 1, Vector2i(0, 0))
	VerbRegistry.apply(ctx, {"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}})
	eq(_dump(st, 0), ".. R\nB B", "seat 1's Shatter removes the Stone on seat 0's board")
	eq(_dump(st, 1), "Gs3@1 G\nB B", "and leaves seat 1's own Stone")


func test_e10a_reflected_shatter_of_every_stone_reads_the_casters_own_board() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED):
		pending("needs Board, Areas")
		return
	var st: DuelState = _state("Rs3@1 R\nBs2@1 B", "Gs3@1 G\nYs3@1 Y")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	ctx.reflect()
	VerbRegistry.apply(ctx, {"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}})
	eq(_dump(st, 0), ".. R\n.. B", "the reflected Rubble shatters the caster's own Stones")
	eq(_dump(st, 1), "Gs3@1 G\nYs3@1 Y", "the enemy's Stones stay")
	eq(ctx.count, 2, "two cells are reported, so Strike 3 each hits the caster for 6")
	eq([ctx.touched_board(0), ctx.touched_board(1)], [true, false], "the caster's board is the one reported")


func test_shatter_on_an_empty_area_reports_zero_cells() -> void:
	if not (Board.IMPLEMENTED and Areas.IMPLEMENTED):
		pending("needs Board, Areas")
		return
	var st: DuelState = _state("R R\nB B", "G G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}})
	eq(_dump(st, 1), "G G\nY Y", "a board with no Stone loses nothing")
	eq([ctx.count, ctx.touched_board(1), ctx.events.count()], [0, false, 0], "zero cells reported (Rubble strikes for 0), no cascade, no event")


func test_shatter_skipped_step_changes_nothing_and_touches_nothing() -> void:
	var st: DuelState = _state("R R\nB B", "Gs3@1 G\nY Y")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}, "skip": true})
	eq(_dump(st, 1), "Gs3@1 G\nY Y", "a skipped Shatter leaves the Stone")
	eq([ctx.count, ctx.touched_board(1), ctx.events.count()], [7, false, 0], "and reports and emits nothing")


# --- Strike (E3, E17) -----------------------------------------------------------------------

func test_strike_hurts_the_enemy_seat_by_the_amount() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "strike", "target": "enemy", "amount": 4})
	eq([st.seats[0].hp, st.seats[1].hp], [50, 46], "Strike 4 takes 4 HP from seat 1 and none from the caster")
	var ev: Array[GameEvent] = ctx.events.of_type(GameEvent.DAMAGE)
	eq(ev.size(), 1, "one damage event")
	eq(ev[0].data["source"], GameEvent.DAMAGE_STRIKE, "its source is strike")


func test_e3_strike_goes_through_guard_first() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	st.seats[1].guard = 3
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "strike", "target": "enemy", "amount": 4})
	eq([st.seats[1].guard, st.seats[1].hp], [0, 49], "Guard 3 absorbs 3 of the 4, so 1 HP is lost")


func test_strike_for_caster_seat_1_hurts_seat_0() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 1, ResolveCtx.NO_ANCHOR), {"verb": "strike", "target": "enemy", "amount": 4})
	eq([st.seats[0].hp, st.seats[1].hp], [46, 50], "seat 1's Strike hits seat 0")


func test_e10_reflected_strike_hurts_the_caster() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	ctx.reflect()
	VerbRegistry.apply(ctx, {"verb": "strike", "target": "enemy", "amount": 4})
	eq([st.seats[0].hp, st.seats[1].hp], [46, 50], "a reflected Strike 4 takes 4 HP from the caster")


func test_strike_skipped_step_does_no_damage() -> void:
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "strike", "target": "enemy", "amount": 4, "skip": true})
	eq([st.seats[0].hp, st.seats[1].hp, ctx.events.count()], [50, 50, 0], "a skipped Strike leaves both HP and emits nothing")


# --- Guard (E4) -----------------------------------------------------------------------------

func test_guard_goes_to_the_caster() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 1, ResolveCtx.NO_ANCHOR), {"verb": "guard", "target": "self", "amount": 8})
	eq([st.seats[0].guard, st.seats[1].guard], [0, 8], "seat 1's Guard 8 lands on seat 1")


func test_e4_guard_does_not_stack_a_smaller_guard_onto_a_larger_one() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	st.seats[0].guard = 10
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "guard", "target": "self", "amount": 8})
	eq(st.seats[0].guard, 10, "Guard 8 on a Guard of 10 leaves 10, not 18")


func test_e4_guard_replaces_a_smaller_guard() -> void:
	if not Economy.IMPLEMENTED:
		pending("needs Economy")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	st.seats[0].guard = 5
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "guard", "target": "self", "amount": 8})
	eq(st.seats[0].guard, 8, "Guard 8 on a Guard of 5 leaves 8, not 13")


func test_guard_skipped_step_adds_nothing() -> void:
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "guard", "target": "self", "amount": 8, "skip": true})
	eq([st.seats[0].guard, ctx.events.count()], [0, 0], "a skipped Guard leaves Guard at 0 and emits nothing")


# --- Extra turn (M6) ------------------------------------------------------------------------

func test_extra_turn_grants_the_turns_extra_turn_and_emits_nothing() -> void:
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "extra_turn", "target": "self"})
	eq(ctx.grant_extra_turn, true, "the verb asks for an Extra turn")
	eq(ctx.events.count(), 0, "the engine emits the extra_turn event, not the verb")
	eq(st.turn_extra, false, "the verb leaves the turn flags to the engine")


func test_extra_turn_skipped_step_grants_nothing() -> void:
	var ctx: ResolveCtx = _ctx(_state("R R\nB B", "R R\nB B"), 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "extra_turn", "target": "self", "skip": true})
	eq(ctx.grant_extra_turn, false, "a failed Hold leaves no Extra turn")


# --- Daze (E7) ------------------------------------------------------------------------------

func test_e7_daze_with_no_turns_dazes_the_enemy_for_the_rules_count() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "daze", "target": "enemy"})
	eq([st.seats[0].daze_turns, st.seats[1].daze_turns], [0, 1], "Daze with no turns written dazes seat 1 for 1 run")
	eq(st.seats[1].daze_run, 5, "the Daze records the run it was applied in")


func test_e7_daze_uses_the_turns_written_on_the_step() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "daze", "target": "enemy", "turns": 2})
	eq(st.seats[1].daze_turns, 2, "Daze with turns 2 lasts 2 runs")


func test_daze_for_caster_seat_1_dazes_seat_0() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 1, ResolveCtx.NO_ANCHOR), {"verb": "daze", "target": "enemy"})
	eq([st.seats[0].daze_turns, st.seats[1].daze_turns], [1, 0], "seat 1's Daze lands on seat 0")


func test_e7a_reflected_daze_dazes_the_caster() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	ctx.reflect()
	VerbRegistry.apply(ctx, {"verb": "daze", "target": "enemy"})
	eq([st.seats[0].daze_turns, st.seats[1].daze_turns], [1, 0], "a reflected Feint dazes the caster, not the enemy")


func test_daze_skipped_step_dazes_nobody() -> void:
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "daze", "target": "enemy", "skip": true})
	eq([st.seats[0].daze_turns, st.seats[1].daze_turns, ctx.events.count()], [0, 0, 0], "a skipped Daze changes no status and emits nothing")


# --- Riposte (E6) ---------------------------------------------------------------------------

func test_e6_riposte_lasts_the_turns_written_on_the_caster() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "riposte", "target": "self", "turns": 3})
	eq([st.seats[0].riposte_turns, st.seats[1].riposte_turns], [3, 0], "Riposte, Lasts 3, puts 3 on the caster only")
	eq(st.seats[0].riposte_run, 5, "the Riposte records the run it was cast in")


func test_riposte_for_caster_seat_1_lands_on_seat_1() -> void:
	if not Statuses.IMPLEMENTED:
		pending("needs Statuses")
		return
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	VerbRegistry.apply(_ctx(st, 1, ResolveCtx.NO_ANCHOR), {"verb": "riposte", "target": "self", "turns": 2})
	eq([st.seats[0].riposte_turns, st.seats[1].riposte_turns], [0, 2], "seat 1's Riposte lands on seat 1")


func test_riposte_skipped_step_sets_nothing() -> void:
	var st: DuelState = _state("R R\nB B", "R R\nB B")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "riposte", "target": "self", "turns": 3, "skip": true})
	eq([st.seats[0].riposte_turns, ctx.events.count()], [0, 0], "a skipped Riposte sets no status and emits nothing")


# --- Reset thaw (E16) -----------------------------------------------------------------------

func test_e16_reset_thaw_sends_every_enemy_stone_back_to_3_and_leaves_other_marks() -> void:
	if not Marks.IMPLEMENTED:
		pending("needs Marks")
		return
	var st: DuelState = _state("R R\nB B", "Rs1@2 Gl1@2\nYs2@2 Bf1@2")
	var ctx: ResolveCtx = _ctx(st, 0, ResolveCtx.NO_ANCHOR)
	VerbRegistry.apply(ctx, {"verb": "reset_thaw", "board": "enemy"})
	eq(_dump(st, 1), "Rs3@5 Gl1@2\nYs3@5 Bf1@2", "both Stones go to 3 in run 5; the Lock and the Fuse keep their counts")
	eq(_dump(st, 0), "R R\nB B", "the caster's board is not touched")
	eq([ctx.count, ctx.touched_board(1)], [7, false], "counts only change, so nothing is reported and no cascade follows")


func test_e16_reset_thaw_for_caster_seat_1_hits_board_0() -> void:
	if not Marks.IMPLEMENTED:
		pending("needs Marks")
		return
	var st: DuelState = _state("Rs1@2 R\nB B", "Gs1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 1, ResolveCtx.NO_ANCHOR), {"verb": "reset_thaw", "board": "enemy"})
	eq(_dump(st, 0), "Rs3@5 R\nB B", "seat 1's reset reaches seat 0's Stone")
	eq(_dump(st, 1), "Gs1@2 G\nY Y", "and not its own")


func test_reset_thaw_skipped_step_leaves_the_stone_count() -> void:
	var st: DuelState = _state("R R\nB B", "Rs1@2 G\nY Y")
	VerbRegistry.apply(_ctx(st, 0, ResolveCtx.NO_ANCHOR), {"verb": "reset_thaw", "board": "enemy", "skip": true})
	eq(_dump(st, 1), "Rs1@2 G\nY Y", "a skipped reset leaves the Stone at 1")


# --- Helpers --------------------------------------------------------------------------------

func _dump(st: DuelState, seat: int) -> String:
	return Dsl.dump(st.boards[seat])


func _ctx(st: DuelState, caster: int, anchor: Vector2i) -> ResolveCtx:
	var ctx: ResolveCtx = ResolveCtx.make(st, caster, null, anchor, &"test", EventSink.new())
	ctx.begin_step()
	ctx.count = 7
	return ctx


func _class_def(id: String, pattern: Dictionary) -> ClassDef:
	var skills: Array = []
	for slot: String in ["engine", "payoff", "defence", "flex"]:
		skills.append({"id": "s_" + slot, "name": slot, "slot": slot, "text": "Guard 1.", "cost": {"green": 1, "yellow": 1},
			"cooldown": 0, "anchor": "none", "steps": [{"verb": "guard", "target": "self", "amount": 1}]})
	return ClassDef.from_dict({"id": id, "name": id, "hp": 50, "affinity": ["green", "yellow"], "pattern": pattern,
		"passive": {"trigger": "surge", "text": "", "steps": [{"verb": "extra_turn", "target": "self"}]}, "skills": skills})


func _state(text0: String, text1: String) -> DuelState:
	var classes: Array[ClassDef] = [
		_class_def("column", {"kind": "column_from_bottom", "length": 3}),
		_class_def("row", {"kind": "row"}),
	]
	var boards: Array[BoardData] = [Dsl.parse(text0, 0), Dsl.parse(text1, 1)]
	var seats: Array[SeatData] = [SeatData.from_class(classes[0]), SeatData.from_class(classes[1])]
	var st: DuelState = DuelState.make(classes, boards, seats, GameRules.new())
	st.run = 5
	return st
