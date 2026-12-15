extends "res://tests/support/test_case.gd"
## Golden scenarios (task 0C): small scripted duels that pin the rulings where modules meet.
## Pending until `Duel.IMPLEMENTED`; task G5a makes them pass. Every board, refill script and
## expected result was worked out by hand from the rulings. Seat 0 is Mason, seat 1 is Fencer,
## with the numbers of design doc section 7 built here from inline data (G4b writes the files).
## Boards are 5x5; row 0 is the top. Mana arrays are [red, blue, green, yellow].

const Dsl = preload("res://tests/support/board_dsl.gd")

const MASON: int = 0
const FENCER: int = 1

const MASON_DEF: Dictionary = {
	"id": "mason", "name": "Mason", "hp": 70, "affinity": ["green", "yellow"],
	"pattern": {"kind": "column_from_bottom", "length": 3},
	"passive": {"trigger": "surge", "text": "Surge: every enemy Stone's thaw count resets.",
		"steps": [{"verb": "reset_thaw", "board": "enemy"}]},
	"skills": [
		{"id": "wall", "name": "Wall", "slot": "engine", "text": "Convert Pattern to Stone. Per 10 green held: +1 Stone.",
			"cost": {"green": 6, "red": 4}, "cooldown": 0, "anchor": "enemy_cell",
			"steps": [{"verb": "convert", "board": "enemy", "area": {"kind": "pattern"}, "to": "stone",
				"riders": [{"kind": "per_held", "colour": "green", "per": 10, "adds": "cells", "amount": 1}]}]},
		{"id": "rubble", "name": "Rubble", "slot": "payoff", "text": "Shatter every enemy Stone. Strike 3 each.",
			"cost": {"yellow": 8, "blue": 4}, "cooldown": 0, "anchor": "none",
			"steps": [{"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}},
				{"verb": "strike", "target": "enemy", "amount": 0, "riders": [{"kind": "each", "adds": "amount", "amount": 3}]}]},
		{"id": "bulwark", "name": "Bulwark", "slot": "defence", "text": "Guard 8. Per 5 yellow held: +1.",
			"cost": {"yellow": 5, "green": 3}, "cooldown": 0, "anchor": "none",
			"steps": [{"verb": "guard", "target": "self", "amount": 8,
				"riders": [{"kind": "per_held", "colour": "yellow", "per": 5, "adds": "amount", "amount": 1}]}]},
		{"id": "quarry", "name": "Quarry", "slot": "flex", "text": "Harvest every green gem. Hold 15 green: Extra turn. Cooldown 2.",
			"cost": {"green": 4, "blue": 4}, "cooldown": 2, "anchor": "none",
			"steps": [{"verb": "harvest", "board": "own", "area": {"kind": "colour", "colour": "green"}},
				{"verb": "extra_turn", "target": "self", "riders": [{"kind": "hold", "colour": "green", "amount": 15}]}]},
	],
}

const FENCER_DEF: Dictionary = {
	"id": "fencer", "name": "Fencer", "hp": 60, "affinity": ["red", "yellow"],
	"pattern": {"kind": "row"},
	"passive": {"trigger": "surge", "text": "Surge: Extra turn.", "steps": [{"verb": "extra_turn", "target": "self"}]},
	"skills": [
		{"id": "edge", "name": "Edge", "slot": "engine", "text": "Convert red gems in Pattern to Skull. Cooldown 2.",
			"cost": {"red": 6, "green": 3}, "cooldown": 2, "anchor": "own_cell",
			"steps": [{"verb": "convert", "board": "own", "area": {"kind": "pattern", "colour": "red"}, "to": "skull"}]},
		{"id": "lunge", "name": "Lunge", "slot": "payoff", "text": "Strike 4. Per 8 red held: +1. Hold 15 yellow: Extra turn.",
			"cost": {"red": 5, "yellow": 4}, "cooldown": 0, "anchor": "none",
			"steps": [{"verb": "strike", "target": "enemy", "amount": 4,
				"riders": [{"kind": "per_held", "colour": "red", "per": 8, "adds": "amount", "amount": 1}]},
				{"verb": "extra_turn", "target": "self", "riders": [{"kind": "hold", "colour": "yellow", "amount": 15}]}]},
		{"id": "riposte", "name": "Riposte", "slot": "defence", "text": "Riposte. Lasts 3.",
			"cost": {"yellow": 5, "blue": 4}, "cooldown": 0, "anchor": "none",
			"steps": [{"verb": "riposte", "target": "self", "turns": 3}]},
		{"id": "feint", "name": "Feint", "slot": "flex", "text": "Daze. Cooldown 3.",
			"cost": {"yellow": 6, "green": 4}, "cooldown": 3, "anchor": "none",
			"steps": [{"verb": "daze", "target": "enemy"}]},
	],
}

# Mason's L board: swap (2,4)-(3,4) makes row 4 B B B and column 2 B B B, sharing (2,4).
const M2_START: Array[String] = ["R G Y R G", "G Y R Y R", "Y R B G Y", "R Y B R G", "B B G B Y"]
const M2_SCRIPTS: Array[String] = ["BG", "RB", "BRGY", "Y", "R"]
const M2_END: Array[String] = ["B R G R G", "R G R Y R", "G Y B G Y", "Y R Y R G", "R Y R G Y"]

# A quiet board: swap (2,4)-(3,4) makes a red 3 in row 4 and nothing else.
const Q_START: Array[String] = ["R B G Y B", "G Y R B G", "B R Y G R", "Y G B R Y", "R R B R G"]
const Q_SCRIPTS: Array[String] = ["S", "R", "Y", "", ""]
const Q_END: Array[String] = ["S R Y Y B", "R B G B G", "G Y R G R", "B R Y R Y", "Y G B B G"]
const Q_TWO_STONES: Array[String] = ["Rs1@4 B G Y B", "G Y R B G", "B R Y G Rs2@4", "Y G B R Y", "R R B R G"]
const Q_OLD_STONE: Array[String] = ["Rs3@2 B G Y B", "G Y R B G", "B R Y G R", "Y G B R Y", "R R B R G"]
const Q_THAWING_STONE: Array[String] = ["Rs1@2 B G Y B", "G Y R B G", "B R Y G R", "Y G B R Y", "R R B R G"]

# Swap (2,2)-(3,2): green 3 in column 2 (wave 1), then the refill makes a yellow 4 in row 1 (wave 2).
# The second swap (2,0)-(2,1) on the end board makes a red 3 and nothing else.
const M5_START: Array[String] = ["R B G R B", "Y Y G Y R", "B R R G Y", "G B R B G", "R G Y R B"]
const M5_SCRIPTS: Array[String] = ["Y", "G", "BYGRR", "YS", "G"]
const M5_END: Array[String] = ["Y G R Y B", "R B G R R", "B R B R Y", "G B R B G", "R G Y R B"]
const M5_SECOND_END: Array[String] = ["Y G R S G", "R B G Y B", "B R B R Y", "G B R B G", "R G Y R B"]

# Two greens at the top of column 2. Harvesting them lets a yellow fall into row 1: a yellow 4.
# The swap (0,1)-(1,1) on the end board makes a red 3 in column 1.
const M6_START: Array[String] = ["R B G R B", "Y Y G Y R", "B R Y B Y", "Y B R S R", "R S B R B"]
const M6_SCRIPTS: Array[String] = ["Y", "RGYG", "YSB", "Y", ""]
const M6_END: Array[String] = ["Y R B Y B", "R B S R R", "B R Y B Y", "Y B R S R", "R S B R B"]
const M6_SECOND_END: Array[String] = ["Y G B Y B", "B Y S R R", "B G Y B Y", "Y B R S R", "R S B R B"]

# Five scattered greens; harvesting them makes a blue 3 in row 2 and nothing more.
const E12_START: Array[String] = ["G R G Y G", "Y B S B R", "R G B G Y", "S Y R S B", "B S Y R S"]
const E12_SCRIPTS: Array[String] = ["S", "BR", "YG", "BS", "Y"]
const E12_END: Array[String] = ["S R G S Y", "Y B Y B R", "R R S Y Y", "S Y R S B", "B S Y R S"]

# Swap (2,2)-(3,2): green 3 (wave 1), yellow 3 (wave 2), red 3 (wave 3). No line of 4.
const M7_START: Array[String] = ["B Y G B S", "R R G Y Y", "Y B B G R", "S G R Y B", "R B S G Y"]
const M7_SCRIPTS: Array[String] = ["R", "G", "GYRBY", "S", "G"]
const M7_END: Array[String] = ["R G Y S G", "B Y B B S", "Y B G B R", "S G R Y B", "R B S G Y"]

# Swap (2,3)-(2,4): red 5 in row 4 (wave 1), yellow 3 (wave 2), green 3 (wave 3).
const M7_TWICE_START: Array[String] = ["B G Y S B", "Y S B G Y", "G B S Y G", "S Y R B S", "R R G R R"]
const M7_TWICE_SCRIPTS: Array[String] = ["YR", "YB", "YGR", "GY", "GY"]
const M7_TWICE_END: Array[String] = ["R B R Y Y", "B G Y S B", "Y S B G Y", "G B S Y G", "S Y G B S"]

# Swap (3,4)-(4,4): red 3 in column 3 beside the Stone at (2,4); the cracked green completes row 4.
const K4_START: Array[String] = ["B Y R B Y", "Y S B Y S", "S B Y R B", "B Y S R G", "G G Gs2 Y R"]
const K4_SCRIPTS: Array[String] = ["R", "G", "B", "RGS", ""]
const K4_END: Array[String] = ["R G B S Y", "B Y R G S", "Y S B R B", "S B Y B G", "B Y S Y Y"]

# The Locked blue at (2,2) can't move; swap (1,4)-(2,4) makes column 2 B B B through it.
const K5_START: Array[String] = ["R Y S R Y", "Y S G Y S", "G G Bl2 Y R", "S R B S G", "R B Y G B"]
const K5_SCRIPTS: Array[String] = ["", "", "RBG", "", ""]
const K5_END: Array[String] = ["R Y G R Y", "Y S B Y S", "G G R Y R", "S R S S G", "R Y G G B"]

# Swap (2,3)-(2,4) moves the Fused red into row 4: R R R.
const K6_START: Array[String] = ["B G Y S B", "G S B G Y", "Y B S Y G", "S G Rf2 S B", "R R Y B G"]
const K6_SCRIPTS: Array[String] = ["R", "Y", "G", "", ""]
const K6_END: Array[String] = ["R Y G S B", "B G Y G Y", "G S B Y G", "Y B S S B", "S G Y B G"]

# Fencer's boards. Swap (2,0)-(3,0) makes a yellow 3 in row 0, which moves nothing below it.
const K7_START: Array[String] = ["Y Y B Y S", "G R S G B", "S G Rf1@3 Bf3@3 Y", "B S G R G", "R B Y S R"]
const K7_SCRIPTS: Array[String] = ["R", "GY", "BYSG", "R", ""]
const K7_END: Array[String] = ["R Y G R S", "G G S B B", "S R Y G Y", "B S B R G", "R B Y S R"]
const K8_APART_START: Array[String] = ["Y Y B Y S", "G R S Rf1@3 B", "S G B G Y", "B Rf1@3 G S G", "R B Y R S"]
const K8_APART_SCRIPTS: Array[String] = ["RY", "GBYS", "YGR", "RBG", "B"]
const K8_BESIDE_START: Array[String] = ["Y Y B Y S", "G Rf1@3 Gf1@3 S B", "S G B G Y", "B S G S G", "R B Y R S"]
const K8_BESIDE_SCRIPTS: Array[String] = ["RG", "GRGY", "SR", "", ""]
const K11_START: Array[String] = ["Y Y B Y S", "G S G S B", "S G Y G Y", "R R Rs1@3 R G", "B Y G S B"]
const K11_SCRIPTS: Array[String] = ["RY", "BG", "SR", "Y", ""]
const K11_END: Array[String] = ["Y G R Y S", "R B S B B", "G S G S Y", "S G Y G G", "B Y G S B"]

# Two Stones at the top of column 2; shattering them lets a yellow complete row 1: a yellow 4.
const RUBBLE_START: Array[String] = ["R B Gs2 R B", "Y Y Bs1 Y R", "B R S B G", "S G R S B", "G S B G R"]
const RUBBLE_SCRIPTS: Array[String] = ["Y", "S", "YGR", "G", ""]
const RUBBLE_END: Array[String] = ["Y S R G B", "R B G R R", "B R S B G", "S G R S B", "G S B G R"]

# Swap (2,0)-(3,0) makes a skull 3 in row 0.
const SKULLS_START: Array[String] = ["S S B S Y", "G R Y G B", "B Y R B R", "Y G B R G", "R B G Y B"]
const SKULLS_LETHAL_END: Array[String] = [".. .. .. B Y", "G R Y G B", "B Y R B R", "Y G B R G", "R B G Y B"]

# Fencer's board. Edge on row 2 skulls the Locked red at (0,2) and the red at (3,2); the Stone over
# red at (1,2), the blue and the green stay. The new skull at (3,2) completes column 3: S S S.
const EDGE_START: Array[String] = ["G Y B G Y", "B G Y S R", "Rl2@7 Rs3@7 B R G", "Y B G S Y", "Y Y G Y B"]
const EDGE_SCRIPTS: Array[String] = ["", "", "", "RBY", ""]
const EDGE_END: Array[String] = ["G Y B Y Y", "B G Y B R", "Sl1@7 Rs2@7 B R G", "Y B G G Y", "Y Y G Y B"]

# No row or column holds a colour twice, so no swap is legal. A Stone, a Lock and a Fuse.
const M9_STUCK: Array[String] = ["R B G Y S", "G Ys2@6 S R B", "S R Bl1@6 G Y", "B G Y S Rf2@6", "Y S R B G"]

# Swap (2,0)-(2,1) makes a green 4 in row 0. The refill leaves M9_STUCK's gems with no marks: no legal swap.
const M9_EXTRA_START: Array[String] = ["G G S G S", "G Y G R B", "S R B G Y", "B G Y S R", "Y S R B G"]
const M9_EXTRA_SCRIPTS: Array[String] = ["R", "B", "G", "Y", ""]

# Swap (2,0)-(2,1) makes a blue 5 in row 0. The refill gives row 0 R R Y R R, so the same swap
# makes a red 5 in the Extra turn.
const M8A_START: Array[String] = ["B B R B B", "G Y B R S", "S R B G Y", "B G Y S R", "Y S R B G"]
const M8A_SCRIPTS: Array[String] = ["RG", "RB", "YS", "RY", "RG"]
const M8A_END: Array[String] = ["G B S Y G", "G Y Y R S", "S R B G Y", "B G Y S R", "Y S R B G"]

# Fencer's board. Swap (2,0)-(3,0) makes a yellow 3 in row 0. At run end the Fuse at (2,4) blasts
# (2,3), (1,4) and (3,4), and the greens from (1,3), (2,2) and (3,3) fall into row 4: G G G.
const K11_BLAST_START: Array[String] = ["Y Y B Y S", "G R S G B", "S B G Y Y", "R G Y G B", "B S Rf1@7 S R"]
const K11_BLAST_SCRIPTS: Array[String] = ["R", "YBG", "BRGY", "YB", ""]
const K11_BLAST_END: Array[String] = ["R G Y B S", "G B G Y B", "S Y R B Y", "R R B G B", "B B S Y R"]


# --- matching and cascades ------------------------------------------------------------------

func test_m2_l_of_five_scores_five_gems_without_extra_turn_or_surge() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	var matched: Array[GameEvent] = _of(ev, GameEvent.MATCHED)
	eq(matched.size(), 1, "M2: the row and the column share (2,4), so they clear as one record")
	eq(matched[0].data["cells"], [Vector2i(2, 2), Vector2i(2, 3), Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)], "the record holds all five gems in reading order")
	eq([matched[0].data["colour"], matched[0].data["size"]], [Gem.BLUE, 3], "M2: its size is the longest line, 3")
	eq(_data(_of(ev, GameEvent.MANA), "amount"), [5], "five blue gems give 5 blue, each gem once")
	eq(st.seats[MASON].mana, PackedInt32Array([0, 5, 0, 0]), "Mason should hold 5 blue")
	eq(_kinds(ev, [GameEvent.EXTRA_TURN, GameEvent.SURGE, GameEvent.PASSIVE]), [], "an L of five is not a 4- or 5-line: no Extra turn, no Surge")
	eq(_dump(st, MASON), _text(M2_END), "the board after the fall and refill")
	eq([st.active, st.run, st.turn], [FENCER, 6, 10], "play passes to Fencer in run 6, turn 10")


func test_m5_four_line_in_wave_two_grants_the_extra_turn() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M5_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M5_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_waves_and_sizes(_of(ev, GameEvent.MATCHED)), [[1, 3], [2, 4]], "a green 3 in wave 1, then a yellow 4 in wave 2")
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"match"], "M5: the wave-2 4-line gives one Extra turn from a match")
	eq(_kinds(ev, [GameEvent.EXTRA_TURN, GameEvent.SURGE, GameEvent.TURN_END, GameEvent.TURN_START]), ["extra_turn", "turn_end", "turn_start"],
		"the Extra turn is announced after the action and before the turn ends; no Surge")
	eq(_of(ev, GameEvent.TURN_START)[0].data["extra"], true, "the next turn is an Extra turn")
	eq(st.seats[MASON].mana, PackedInt32Array([0, 0, 6, 8]), "green 3 x 2 and yellow 4 x 2 (both affinity)")
	eq(_dump(st, MASON), _text(M5_END), "the board after both waves")
	eq([st.active, st.run, st.turn, st.turn_is_extra], [MASON, 5, 10, true], "Mason stays in run 5 for turn 10")


func test_m6_two_extra_turn_sources_give_one_extra_turn() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M6_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M6_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 4, 25, 0])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(3)), "", "Quarry should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_waves_and_sizes(_of(ev, GameEvent.MATCHED)), [[1, 4]], "the cascade after the Harvest makes a yellow 4 in wave 1")
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"match"], "M6: the 4-line and the Hold 15 green rider fire, but the turn gets one Extra turn, from the first source")
	eq(st.seats[MASON].mana, PackedInt32Array([0, 0, 25, 8]), "green 25 - 4 + 2 x 2 from the Harvest; blue spent; yellow 4 x 2")
	eq(_dump(st, MASON), _text(M6_END), "the board after the Harvest and its cascade")
	eq([st.active, st.run, st.turn_is_extra], [MASON, 5, true], "Mason takes the Extra turn in the same run")


func test_m7_cascade_reaching_wave_three_surges_and_fires_the_passive() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M7_START, Q_TWO_STONES, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M7_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_waves_and_sizes(_of(ev, GameEvent.MATCHED)), [[1, 3], [2, 3], [3, 3]], "three waves of 3-lines")
	eq(_data(_of(ev, GameEvent.SURGE), "id"), [&"mason"], "M7: wave 3 is a Surge")
	eq(_data(_of(ev, GameEvent.PASSIVE), "id"), [&"mason_passive"], "Mason's Surge passive fires")
	eq(_kinds(ev, [GameEvent.SURGE, GameEvent.PASSIVE, GameEvent.MARK_CHANGED, GameEvent.EXTRA_TURN, GameEvent.TURN_END]),
		["surge", "passive", "mark_changed", "mark_changed", "turn_end"], "the passive resets both enemy Stones after the action; no Extra turn")
	eq([st.boards[FENCER].at(Vector2i(0, 0)).turns, st.boards[FENCER].at(Vector2i(4, 2)).turns], [3, 3], "E16: both enemy Stones go back to 3")
	eq(st.seats[MASON].mana, PackedInt32Array([3, 0, 6, 6]), "red 3, green 3 x 2, yellow 3 x 2")
	eq(_dump(st, MASON), _text(M7_END), "the board after three waves")
	eq(st.active, FENCER, "a Surge without an Extra turn passes play")


func test_m7_two_surge_triggers_in_one_turn_fire_the_passive_once() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M7_TWICE_START, Q_TWO_STONES, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M7_TWICE_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 3), Vector2i(2, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_waves_and_sizes(_of(ev, GameEvent.MATCHED)), [[1, 5], [2, 3], [3, 3]], "a red 5 in wave 1 and a cascade that reaches wave 3")
	eq(_of(ev, GameEvent.SURGE).size(), 1, "M7: two Surge triggers in one turn are one Surge")
	eq(_of(ev, GameEvent.PASSIVE).size(), 1, "the passive fires once")
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"match"], "the 5-line also gives the Extra turn")
	eq(_dump(st, MASON), _text(M7_TWICE_END), "the board after three waves")
	eq([st.active, st.turn_is_extra], [MASON, true], "Mason takes the Extra turn")


func test_m8_fencer_surge_passive_grants_the_extra_turn() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, M7_START, FENCER, 9, 6)
	Dsl.script_columns(st.boards[FENCER], M7_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.PASSIVE), "id"), [&"fencer_passive"], "Fencer's Surge passive fires on a wave-3 Surge")
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"passive"], "its Extra turn is the turn's one Extra turn")
	eq(st.seats[FENCER].passive_fired_turn, 9, "the passive records the turn it fired in")
	eq([st.active, st.turn, st.turn_is_extra], [FENCER, 10, true], "Fencer takes turn 10 as an Extra turn")


func test_m8_passive_extra_turn_cannot_fire_on_the_turn_after_it_fired() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, M7_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[FENCER], M7_SCRIPTS)
	st.turn_is_extra = true
	st.seats[FENCER].passive_fired_turn = 9
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.PASSIVE).size(), 0, "M8: the passive fired in turn 9, so it can't fire in turn 10")
	eq(_of(ev, GameEvent.EXTRA_TURN).size(), 0, "with no other source there is no Extra turn")
	eq(_of(ev, GameEvent.SURGE).size(), 0, "M8a: no surge event when M8 stops the passive")
	eq([st.active, st.run, st.turn], [MASON, 7, 11], "play passes to Mason")


func test_m8a_mason_passive_fires_on_surges_in_turns_in_a_row() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M8A_START, Q_TWO_STONES, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M8A_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))), "", "the turn-9 swap should be accepted")
	var first: Array[GameEvent] = duel.take_events()
	eq(_data(_of(first, GameEvent.PASSIVE), "id"), [&"mason_passive"], "the blue 5 in turn 9 is a Surge and fires Mason's passive")
	eq([st.active, st.turn, st.turn_is_extra], [MASON, 10, true], "the 5-line also gives Mason turn 10 as an Extra turn")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))), "", "the turn-10 swap should be accepted")
	var second: Array[GameEvent] = duel.take_events()
	eq(_kinds(second, [GameEvent.SURGE, GameEvent.PASSIVE, GameEvent.MARK_CHANGED, GameEvent.EXTRA_TURN]),
		["surge", "passive", "mark_changed", "mark_changed", "extra_turn"],
		"M8a: Mason's passive has no Extra turn step, so the red 5 in turn 10 fires it again the turn after it fired and resets both enemy Stones")
	eq(st.seats[MASON].passive_fired_turn, 10, "the passive records turn 10")
	eq(_dump(st, MASON), _text(M8A_END), "the board after both swaps")


func test_m9_stuck_board_reshuffles_when_its_turn_starts_and_marked_cells_stay() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M9_STUCK, Q_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Fencer's swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.TURN_END, GameEvent.RESHUFFLE, GameEvent.TURN_START]), ["turn_end", "reshuffle", "turn_start"],
		"M9: Mason's turn starts with no legal swap on its board, so the board reshuffles before turn_start")
	var shuffle: GameEvent = _of(ev, GameEvent.RESHUFFLE)[0]
	eq([shuffle.seat, shuffle.board], [MASON, MASON], "the reshuffle is on Mason's board, the seat whose turn starts")
	var b: BoardData = st.boards[MASON]
	eq([Dsl.token(b.at(Vector2i(1, 1))), Dsl.token(b.at(Vector2i(2, 2))), Dsl.token(b.at(Vector2i(4, 3)))], ["Ys2@6", "Bl1@6", "Rf2@6"],
		"M9: the Stone, the Lock and the Fuse stay in their cells with their gems, counts and runs")
	eq([Board.has_legal_swap(b, st.rules), Matcher.has_match(b, st.rules)], [true, false], "M9: after the reshuffle a swap is legal and no match stands")


func test_m9_reshuffle_check_runs_at_the_start_of_an_extra_turn() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M9_EXTRA_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M9_EXTRA_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"match"], "the green 4 in row 0 gives Mason an Extra turn")
	eq(_kinds(ev, [GameEvent.EXTRA_TURN, GameEvent.TURN_END, GameEvent.RESHUFFLE, GameEvent.TURN_START]), ["extra_turn", "turn_end", "reshuffle", "turn_start"],
		"M9: the refill leaves no legal swap, so the board reshuffles at the start of the Extra turn, before turn_start")
	eq(_of(ev, GameEvent.TURN_START)[0].data["extra"], true, "the turn that starts with the reshuffle is the Extra turn")
	var b: BoardData = st.boards[MASON]
	eq([Board.has_legal_swap(b, st.rules), Matcher.has_match(b, st.rules)], [true, false], "M9: after the reshuffle a swap is legal and no match stands")


# --- runs and counts --------------------------------------------------------------------------

func test_t1_quarry_cooldown_shuts_the_rest_of_its_run_and_skips_that_runs_tick() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M6_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M6_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 8, 25, 0])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(3)), "", "Quarry should be accepted")
	duel.take_events()
	eq(st.seats[MASON].cooldowns[3], 2, "Quarry's Cooldown 2 is set")
	check(not _has_option(duel, MASON, Commands.cast(3)), "E5: Quarry is shut for the rest of run 5, though Mason can pay for it again")
	eq(duel.apply(MASON, Commands.swap(Vector2i(0, 1), Vector2i(1, 1))), "", "the Extra-turn swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.COOLDOWN).size(), 0, "T1: no cooldown ticks at the end of the run it was set in")
	eq(st.seats[MASON].cooldowns[3], 2, "the count is still 2 when run 5 ends")
	eq(_dump(st, MASON), _text(M6_SECOND_END), "the board after the second swap")
	eq([st.active, st.run], [FENCER, 6], "play passes after the Extra turn")


func test_t1_cooldown_ticks_once_per_run_however_many_turns_it_holds() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M5_START, Q_START, MASON, 13, 7)
	Dsl.script_columns(st.boards[MASON], M5_SCRIPTS)
	st.seats[MASON].cooldowns[3] = 2
	st.seats[MASON].cooldown_runs[3] = 5
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the 4-line swap should be accepted")
	duel.take_events()
	eq([st.active, st.seats[MASON].cooldowns[3]], [MASON, 2], "T1: an Extra turn inside the run ticks nothing")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))), "", "the Extra-turn swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.COOLDOWN), "turns"), [1], "the run of two turns ticks the cooldown once")
	eq(_dump(st, MASON), _text(M5_SECOND_END), "the board after the second swap")
	eq([st.active, st.run], [FENCER, 8], "play passes after the run")


func test_e5_cooldown_two_is_shut_in_the_second_run_and_open_after_it() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 17, 9)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 4, 10, 0])
	st.seats[MASON].cooldowns[3] = 1
	st.seats[MASON].cooldown_runs[3] = 5
	var duel: Duel = _start(st)
	check(not _has_option(duel, MASON, Commands.cast(3)), "E5: cast in run 5 with Cooldown 2, Quarry is still shut in run 9 (R+2)")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.COOLDOWN)[0].data, {"slot": 3, "turns": 0}, "the end of run 9 brings the count to 0")
	eq(st.seats[MASON].cooldowns[3], 0, "Quarry is open from Mason's next run (R+3)")


func test_x1_lunge_with_its_extra_turn_is_cast_once_per_run() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([10, 0, 0, 19])
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(1)), "", "Lunge should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.EXTRA_TURN), "source"), [&"rider"], "Hold 15 yellow is met with exactly 15 left after paying 5R 4Y")
	eq([st.seats[MASON].hp, st.active, st.turn, st.turn_is_extra, st.seats[FENCER].mana], [66, FENCER, 11, true, PackedInt32Array([5, 0, 0, 15])],
		"Strike 4 (5 red is under 8) leaves Mason at 66, and Fencer takes turn 11 in run 6 holding 5 red and 15 yellow")
	check(not _has_option(duel, FENCER, Commands.cast(1)), "X1: Lunge has an Extra turn step, so it is shut for the rest of run 6 though Fencer can pay for it")
	var before: Dictionary = st.to_dict()
	check(duel.apply(FENCER, Commands.cast(1)) != "", "a second Lunge sent anyway is refused")
	eq([duel.take_events().size(), st.to_dict() == before], [0, true], "the refusal emits nothing and changes nothing")
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Fencer's swap in the Extra turn should be accepted, ending run 6")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Mason's swap should be accepted, ending run 7")
	eq([st.active, st.run, st.seats[FENCER].mana], [FENCER, 8, PackedInt32Array([11, 0, 0, 15])], "Fencer's run 8, with 6 more red from the red 3 it swapped")
	check(_has_option(duel, FENCER, Commands.cast(1)), "X1: Lunge opens again when Fencer's next run starts")


func test_k1_enemy_run_end_does_not_tick_the_owners_stone() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_OLD_STONE, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.MARK_TICK).size(), 0, "K1: Mason's run end ticks nothing on Fencer's board")
	eq([st.boards[FENCER].mark_at(Vector2i(0, 0)), st.boards[FENCER].at(Vector2i(0, 0)).turns], [Mark.STONE, 3], "the Stone placed in run 2 still has 3")


func test_k1_wall_stones_count_three_then_two_after_the_owners_next_run() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([4, 0, 12, 0])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(0, Vector2i(4, 4))), "", "Wall at (4,4) should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.MARK_PLACED), "cell"), [Vector2i(4, 2), Vector2i(4, 3), Vector2i(4, 4)], "a column of 3 from the bottom at (4,4)")
	eq(_of(ev, GameEvent.MARK_PLACED)[0].cause, &"wall", "the Stones carry Wall as their cause")
	eq(_dump(st, FENCER), _text(["R B G Y B", "G Y R B G", "B R Y G Rs3@5", "Y G B R Ys3@5", "R R B R Gs3@5"]),
		"three Stones with 3 left, placed in run 5, untouched by Mason's run end")
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Fencer's swap should be accepted")
	ev = duel.take_events()
	eq(_data(_of(ev, GameEvent.MARK_TICK), "turns"), [2, 2, 2], "K1: each Stone ticks once at the end of its owner's run")
	eq(_dump(st, FENCER), _text(["S R Y Y B", "R B G B G", "G Y R G Rs2@5", "B R Y R Ys2@5", "Y G B B Gs2@5"]),
		"Fencer's board after its swap and the tick")
	eq([st.active, st.run], [MASON, 7], "play returns to Mason")


func test_k1_k3_stone_at_one_thaws_into_the_gem_it_covers() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_THAWING_STONE, FENCER, 10, 6)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.MARK_TICK)[0].data, {"cell": Vector2i(0, 1), "mark": Mark.STONE, "turns": 0}, "K2: the Stone fell to (0,1) with its count, then ticked to 0")
	eq(_of(ev, GameEvent.MARK_EXPIRED)[0].data, {"cell": Vector2i(0, 1), "mark": Mark.STONE, "gem": Gem.RED}, "K3: it thaws into the red it covered")
	eq(_dump(st, FENCER), _text(Q_END), "the board is plain gems, the red back at (0,1)")


# --- marks --------------------------------------------------------------------------------------

func test_k4_stone_cracks_beside_a_match_and_matches_from_the_next_wave() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K4_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[FENCER], K4_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(3, 4), Vector2i(4, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.MATCHED, GameEvent.CRACKED]), ["matched", "cracked", "matched"], "match, crack, then the next wave's match")
	eq(_of(ev, GameEvent.CRACKED)[0].data, {"cell": Vector2i(2, 4), "gem": Gem.GREEN}, "K3, K4: the Stone beside (3,4) cracks into its green")
	var matched: Array[GameEvent] = _of(ev, GameEvent.MATCHED)
	eq(matched[0].data["cells"], [Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4)], "wave 1 is the red column only: the Stone could not match")
	eq([matched[1].wave, matched[1].data["cells"]], [2, [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)]], "K4: the cracked green matches in wave 2")
	eq(_dump(st, FENCER), _text(K4_END), "the board after both waves")


func test_k5_swap_of_a_locked_gem_is_refused_and_changes_nothing() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(K5_START, Q_START, MASON, 9, 5)
	var duel: Duel = _start(st)
	var locked: Dictionary = Commands.swap(Vector2i(2, 1), Vector2i(2, 2))
	check(not _has_option(duel, MASON, locked), "K5: the Locked gem can't be half of a swap, though the swap would make G G G")
	check(duel.apply(MASON, locked) != "", "applying it anyway should be refused")
	eq(duel.take_events().size(), 0, "a refusal emits nothing")
	eq(_dump(st, MASON), _text(K5_START), "a refusal changes nothing")
	eq([st.active, st.turn], [MASON, 9], "and it is still Mason's turn 9")


func test_k5_locked_gem_still_matches_and_leaves_with_its_lock() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(K5_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], K5_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(1, 4), Vector2i(2, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.MATCHED), "cells"), [[Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4)]], "K5: the Locked blue is part of the blue 3")
	eq(st.boards[MASON].count_mark(Mark.LOCK), 0, "the Lock leaves with its gem")
	eq(_dump(st, MASON), _text(K5_END), "the board after the fall and refill")


func test_k6_matching_a_fused_gem_defuses_it() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(K6_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], K6_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 3), Vector2i(2, 4))), "", "K6: a Fused gem can be swapped")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.MATCHED), "cells"), [[Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)]], "the Fused red matches in row 4")
	eq(_kinds(ev, [GameEvent.FUSE_BLAST, GameEvent.DAMAGE]), [], "a defused Fuse never blasts")
	eq(st.boards[MASON].count_mark(Mark.FUSE), 0, "K6: matching the gem removed its Fuse, so nothing is left to tick")
	eq(st.seats[MASON].hp, 70, "Mason takes no damage")
	eq(_dump(st, MASON), _text(K6_END), "the board after the fall and refill")


func test_k9_edge_skulls_the_reds_in_its_row_and_its_cascade_scores_for_fencer() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, EDGE_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], EDGE_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([6, 0, 3, 0])
	st.seats[MASON].guard = 2
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(0, Vector2i(0, 2))), "", "Edge on row 2 should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.CONVERTED)[0].data, {"cells": [Vector2i(0, 2), Vector2i(3, 2)], "gem": Gem.SKULL},
		"Edge: only the red gems in row 2 become skulls, the Locked one included; the Stone over red, the blue and the green do not")
	var matched: Array[GameEvent] = _of(ev, GameEvent.MATCHED)
	eq([matched.size(), matched[0].wave, matched[0].seat, matched[0].data["cells"]], [1, 1, FENCER, [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)]],
		"M4, contracts 7: the skull 3 the conversion completes in column 3 is wave 1 and scores for Fencer")
	eq(_of(ev, GameEvent.DAMAGE)[0].data, {"amount": 3, "absorbed": 2, "hp": 69, "guard": 0, "source": &"skull"}, "E2, E3: three skulls deal 3 to Mason, Guard 2 first")
	eq(_dump(st, FENCER), _text(EDGE_END),
		"K9: (0,2) is a Locked skull and (1,2) still a Stone over red, each one count lower after Fencer's run end; column 3 fell and refilled")


func test_k7_fuse_blast_hits_through_guard_and_shatters_its_neighbours() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K7_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], K7_SCRIPTS)
	st.seats[FENCER].guard = 4
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.MARK_TICK), "turns"), [0, 2], "at Fencer's run end the Fuses tick in reading order: (2,2) to 0, (3,2) to 2")
	eq(_data(_of(ev, GameEvent.FUSE_BLAST), "cell"), [Vector2i(2, 2)], "K7: only the Fuse at 0 blasts; its neighbour Fuse goes without a blast")
	eq(_of(ev, GameEvent.FUSE_BLAST)[0].cause, &"tick", "a blast comes from the run-end tick")
	eq(_of(ev, GameEvent.DAMAGE)[0].data, {"amount": 6, "absorbed": 4, "hp": 58, "guard": 0, "source": &"blast"}, "E3, K7: 6 damage to the board's owner, Guard 4 first")
	eq(_removed_by(ev, &"blast"), [[Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]], "the Fuse's own gem and its four neighbours go")
	eq(st.boards[FENCER].count_mark(Mark.FUSE), 0, "no Fuse is left")
	eq(_dump(st, FENCER), _text(K7_END), "the board after the blast, the fall and the refill")
	eq([st.seats[FENCER].hp, st.seats[FENCER].guard, st.active], [58, 0, MASON], "Fencer at 58 with no Guard; Mason's turn")


func test_k8_fuses_at_zero_blast_in_reading_order() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K8_APART_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], K8_APART_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.FUSE_BLAST), "cell"), [Vector2i(3, 1), Vector2i(1, 3)], "K8: row 1 blasts before row 3")
	eq(_data(_of(ev, GameEvent.DAMAGE), "hp"), [54, 48], "each blast deals 6 to Fencer")
	eq(st.seats[FENCER].hp, 48, "Fencer ends at 48")


func test_k8_a_fuse_shattered_by_an_earlier_blast_does_not_blast() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K8_BESIDE_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], K8_BESIDE_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.MARK_TICK), "turns"), [0, 0], "both Fuses reach 0")
	eq(_data(_of(ev, GameEvent.FUSE_BLAST), "cell"), [Vector2i(1, 1)], "K7, K8: (1,1) blasts first and shatters (2,1), which then does not blast")
	eq(_data(_of(ev, GameEvent.DAMAGE), "amount"), [6], "one blast, one 6")
	eq(st.boards[FENCER].count_mark(Mark.FUSE), 0, "no Fuse is left")


func test_k11_thaw_that_completes_a_line_clears_for_nobody() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K11_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], K11_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.MATCHED, GameEvent.MANA, GameEvent.TURN_END, GameEvent.MARK_EXPIRED, GameEvent.EXTRA_TURN, GameEvent.TURN_START]),
		["matched", "mana", "turn_end", "mark_expired", "matched", "turn_start"], "the thaw comes at run end, after turn_end, and its match before the next turn")
	var thaw_match: GameEvent = _of(ev, GameEvent.MATCHED)[1]
	eq([thaw_match.seat, thaw_match.data["size"], thaw_match.data["cells"]], [-1, 4, [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)]],
		"K11: the red 4 the thaw completes scores for nobody")
	eq([st.seats[FENCER].mana, st.seats[MASON].mana], [PackedInt32Array([0, 0, 0, 6]), PackedInt32Array([0, 0, 0, 0])], "only the swap's yellow 3 scored")
	eq(_dump(st, FENCER), _text(K11_END), "the board after the thaw cascade")
	eq(st.active, MASON, "K11: a 4-line for nobody gives no Extra turn")


func test_k11_blast_that_drops_gems_into_a_line_clears_it_for_nobody() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, K11_BLAST_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], K11_BLAST_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.MATCHED, GameEvent.MANA, GameEvent.TURN_END, GameEvent.FUSE_BLAST, GameEvent.EXTRA_TURN, GameEvent.SURGE, GameEvent.TURN_START]),
		["matched", "mana", "turn_end", "fuse_blast", "matched", "turn_start"],
		"the Fuse blasts at run end, after turn_end, and the line it makes clears before Mason's turn with no mana, Extra turn or Surge")
	var blast_match: GameEvent = _of(ev, GameEvent.MATCHED)[1]
	eq([blast_match.seat, blast_match.wave, blast_match.data["size"], blast_match.data["cells"]], [-1, 1, 3, [Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]],
		"K11: the green 3 that falls together after the blast is wave 1 and scores for nobody")
	eq([st.seats[FENCER].mana, st.seats[MASON].mana], [PackedInt32Array([0, 0, 0, 6]), PackedInt32Array([0, 0, 0, 0])],
		"only the swap's yellow 3 scored; the green 3 gave neither seat mana")
	eq(_dump(st, FENCER), _text(K11_BLAST_END), "the board after the swap, the blast and its cascade")


# --- economy and statuses -------------------------------------------------------------------

func test_e4_new_guard_replaces_a_smaller_guard() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	st.seats[MASON].guard = 5
	st.seats[MASON].mana = PackedInt32Array([0, 0, 3, 14])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(2)), "", "Bulwark should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.GUARD)[0].data, {"amount": 9, "total": 9}, "Guard 8 plus 1 for 9 yellow held after paying (E13) replaces Guard 5")
	eq(st.seats[MASON].guard, 9, "Mason's Guard is 9")


func test_e4_smaller_guard_neither_replaces_nor_stacks() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	st.seats[MASON].guard = 12
	st.seats[MASON].mana = PackedInt32Array([0, 0, 3, 14])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(2)), "", "Bulwark should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.GUARD)[0].data, {"amount": 9, "total": 12}, "E4: Guard 9 against Guard 12 keeps 12")
	eq([st.seats[MASON].guard, st.seats[MASON].mana], [12, PackedInt32Array([0, 0, 0, 9])], "Guard stays 12 and the cost is paid")


func test_e6_riposte_counts_three_at_fencers_own_run_ends() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([0, 4, 0, 5])
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(2)), "", "Riposte should be accepted")
	eq(st.seats[FENCER].riposte_turns, 3, "E6: 3 at the end of the run it was cast in")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Mason's swap should be accepted")
	eq(st.seats[FENCER].riposte_turns, 3, "Mason's run end does not count Fencer's Riposte")
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Fencer's swap should be accepted")
	eq(st.seats[FENCER].riposte_turns, 2, "2 after Fencer's next run")


func test_e6_riposte_at_one_ends_at_its_owners_run_end() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 12, 8)
	Dsl.script_columns(st.boards[FENCER], Q_SCRIPTS)
	st.seats[FENCER].riposte_turns = 1
	st.seats[FENCER].riposte_run = 4
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.STATUS)[0].data, {"name": &"riposte", "turns": 0, "on": false}, "Riposte at 1 ends when Fencer's run ends")
	eq(st.seats[FENCER].riposte_turns, 0, "no Riposte is left")


func test_e7_daze_blocks_casting_for_the_dazed_seats_whole_next_run() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M5_START, Q_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[MASON], M5_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([0, 0, 4, 6])
	st.seats[MASON].mana = PackedInt32Array([0, 0, 3, 5])
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(3)), "", "Feint should be accepted")
	duel.take_events()
	eq([st.seats[MASON].daze_turns, st.seats[FENCER].cooldowns[3]], [1, 3], "Mason is dazed and Feint is on Cooldown 3")
	check(not _has_option(duel, MASON, Commands.cast(2)), "E7: dazed Mason can't cast Bulwark though it can pay")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "a dazed seat can still swap")
	duel.take_events()
	check(not _has_option(duel, MASON, Commands.cast(2)), "E7: the Daze holds through Mason's Extra turn")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))), "", "the Extra-turn swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.STATUS), "on"), [false], "the Daze ends when Mason's run ends")
	eq([st.seats[MASON].daze_turns, st.active], [0, FENCER], "no Daze left; Fencer's turn")


func test_e9_ward_blocks_wall_and_the_cost_is_still_paid() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	st.seats[MASON].mana = PackedInt32Array([4, 0, 12, 0])
	st.seats[FENCER].ward = true
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(0, Vector2i(4, 4))), "", "Wall should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.CAST, GameEvent.STATUS, GameEvent.BLOCKED, GameEvent.REFLECTED, GameEvent.MARK_PLACED]), ["cast", "status", "blocked"],
		"E8, E10: the cast is paid, the Ward is used up, the skill is blocked and no step runs")
	eq(st.seats[MASON].mana, PackedInt32Array([0, 0, 6, 0]), "Mason still paid 6G 4R")
	eq([st.seats[FENCER].ward, _dump(st, FENCER)], [false, _text(Q_START)], "the Ward is gone and Fencer's board is untouched")


func test_e9_ward_does_not_block_a_passive() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M7_START, Q_TWO_STONES, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M7_SCRIPTS)
	st.seats[FENCER].ward = true
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.BLOCKED, GameEvent.REFLECTED]), [], "E9: a passive is not a skill, so the Ward does not catch it")
	eq([st.boards[FENCER].at(Vector2i(0, 0)).turns, st.seats[FENCER].ward], [3, true], "the Stones reset and the Ward is still up")


func test_e10_blocked_feint_still_starts_its_cooldown() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 10, 6)
	st.seats[FENCER].mana = PackedInt32Array([0, 0, 4, 6])
	st.seats[MASON].ward = true
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(3)), "", "Feint should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_data(_of(ev, GameEvent.BLOCKED), "skill"), [&"feint"], "Mason's Ward blocks Feint")
	eq([st.seats[FENCER].cooldowns[3], st.seats[FENCER].mana], [3, PackedInt32Array([0, 0, 0, 0])], "E10: the caster still pays and starts Cooldown 3")
	eq([st.seats[MASON].daze_turns, st.seats[MASON].ward], [0, false], "Mason is not dazed and its Ward is spent")


func test_e10_riposte_turns_wall_onto_the_casters_board_at_the_same_cells() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	st.seats[MASON].mana = PackedInt32Array([4, 0, 16, 0])
	st.seats[FENCER].riposte_turns = 2
	st.seats[FENCER].riposte_run = 4
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(0, Vector2i(2, 4))), "", "Wall at (2,4) should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.CAST, GameEvent.BLOCKED, GameEvent.REFLECTED]), ["cast", "reflected"], "Fencer's Riposte reflects Wall")
	var placed: Array[GameEvent] = _of(ev, GameEvent.MARK_PLACED)
	eq(_data(placed, "cell"), [Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4)], "E14: the column of 3 plus 1 for 10 green held after paying, at the same cells")
	eq(_boards(placed), [MASON, MASON, MASON, MASON], "E10: every Stone lands on the caster's own board")
	eq(_dump(st, MASON), _text(["R G Y R G", "G Y Rs3@5 Y R", "Y R Bs3@5 G Y", "R Y Bs3@5 R G", "B B Gs3@5 B Y"]),
		"Mason's board holds the Stones, with 3 left after Mason's own run end (T1)")
	eq(_dump(st, FENCER), _text(Q_START), "Fencer's board is untouched")
	eq([st.seats[FENCER].riposte_turns, _of(ev, GameEvent.MANA).size()], [0, 0], "Riposte is used up and nobody scores")


func test_e10_reflected_feint_dazes_the_caster_through_its_next_run() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 10, 6)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([0, 4, 4, 11])
	st.seats[MASON].riposte_turns = 1
	st.seats[MASON].riposte_run = 5
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(3)), "", "Feint should be accepted")
	eq([st.seats[FENCER].daze_turns, st.seats[MASON].daze_turns, st.seats[MASON].riposte_turns], [1, 0, 0],
		"E10: Mason's Riposte turns the Daze onto Fencer and is used up")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "Mason's swap should be accepted")
	check(not _has_option(duel, FENCER, Commands.cast(2)),
		"E7a: a Daze reflected in Fencer's own run 6 lasts the rest of it and all of run 8, so Fencer can't cast Riposte in run 8 though it can pay")


func test_e10_reflected_rubble_shatters_the_casters_own_stones() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var mason_rows: Array[String] = ["Rs2 G Y R G", "G Y R Y R", "Y R B G Y", "R Y B R G", "B B G B Y"]
	var st: DuelState = _state(mason_rows, Q_TWO_STONES, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], ["Y", "", "", "", ""])
	st.seats[MASON].mana = PackedInt32Array([0, 4, 0, 8])
	st.seats[FENCER].riposte_turns = 1
	st.seats[FENCER].riposte_run = 4
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(1)), "", "Rubble should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq([_removed_by(ev, &"shatter"), _boards(_of(ev, GameEvent.REMOVED))], [[[Vector2i(0, 0)]], [MASON]],
		"E10a: reflected, \"every enemy Stone\" reads the caster's own board")
	eq(_of(ev, GameEvent.DAMAGE)[0].data, {"amount": 3, "absorbed": 0, "hp": 67, "guard": 0, "source": &"strike"}, "Strike 3 for its one Stone hits Mason")
	eq(st.boards[FENCER].count_mark(Mark.STONE), 2, "Fencer's Stones are untouched")
	eq(_dump(st, MASON), _text(["Y G Y R G", "G Y R Y R", "Y R B G Y", "R Y B R G", "B B G B Y"]), "a yellow refills (0,0); nothing matches")


func test_e11_ward_is_used_before_riposte() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	st.seats[MASON].mana = PackedInt32Array([4, 0, 12, 0])
	st.seats[FENCER].ward = true
	st.seats[FENCER].riposte_turns = 2
	st.seats[FENCER].riposte_run = 4
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(0, Vector2i(4, 4))), "", "Wall should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.BLOCKED, GameEvent.REFLECTED, GameEvent.MARK_PLACED]), ["blocked"], "E11: the Ward blocks; Riposte does not reflect")
	eq([st.seats[FENCER].ward, st.seats[FENCER].riposte_turns], [false, 2], "the Ward is spent and Riposte still has 2")


func test_e12_harvest_scores_then_its_cascade_counts_from_wave_one() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(E12_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], E12_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 4, 10, 0])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(3)), "", "Quarry should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	var removed: Array[GameEvent] = _of(ev, GameEvent.REMOVED)
	eq([removed[0].data["reason"], removed[0].wave, removed[0].data["cells"]], [&"harvest", 0, [Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 0), Vector2i(1, 2), Vector2i(3, 2)]],
		"the Harvest removes all five greens outside any wave")
	eq(_mana_rows(ev), [[Gem.GREEN, 10, &"harvest"], [Gem.BLUE, 3, &"match"]], "E12: five greens give 10 as in a match, then the blue 3 scores")
	eq(_waves_and_sizes(_of(ev, GameEvent.MATCHED)), [[1, 3]], "M4, E12: the cascade after the Harvest starts at wave 1")
	eq(_kinds(ev, [GameEvent.EXTRA_TURN, GameEvent.SURGE]), [],
		"removing five gems is not a 5-match; Hold 15 green fails because riders read the 6 held right after paying, not the 16 after the Harvest (E13a)")
	eq(_dump(st, MASON), _text(E12_END), "the board after the Harvest and its cascade")
	eq([st.seats[MASON].mana, st.seats[MASON].cooldowns[3], st.active], [PackedInt32Array([0, 3, 16, 0]), 2, FENCER], "mana, Quarry's cooldown, and Fencer's turn")


func test_rubble_cascade_on_the_enemy_board_scores_for_nobody() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, RUBBLE_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[FENCER], RUBBLE_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 4, 0, 8])
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.cast(1)), "", "Rubble should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_removed_by(ev, &"shatter"), [[Vector2i(2, 0), Vector2i(2, 1)]], "both enemy Stones are shattered")
	var matched: Array[GameEvent] = _of(ev, GameEvent.MATCHED)
	eq([matched.size(), matched[0].seat, matched[0].data["size"]], [1, -1, 4], "contracts 7: the yellow 4 on the enemy board scores for nobody")
	eq(_of(ev, GameEvent.MANA).size(), 0, "nobody gains mana")
	eq(_of(ev, GameEvent.EXTRA_TURN).size(), 0, "a 4-line for nobody gives no Extra turn")
	eq(_of(ev, GameEvent.DAMAGE)[0].data, {"amount": 6, "absorbed": 0, "hp": 54, "guard": 0, "source": &"strike"}, "Strike 3 for each of the two Stones")
	eq(_dump(st, FENCER), _text(RUBBLE_END), "Fencer's board after the cascade")
	eq(st.active, FENCER, "Fencer's turn")


func test_e17_lethal_strike_ends_the_duel_before_the_extra_turn() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, FENCER, 10, 6)
	st.seats[FENCER].mana = PackedInt32Array([13, 0, 0, 19])
	st.seats[MASON].hp = 5
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(1)), "", "Lunge should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.DAMAGE)[0].data["amount"], 5, "Strike 4 plus 1 for 8 red held after paying")
	eq(_kinds(ev, [GameEvent.DAMAGE, GameEvent.DUEL_OVER, GameEvent.EXTRA_TURN, GameEvent.TURN_END, GameEvent.TURN_START]), ["damage", "duel_over"],
		"E17: 5 damage at 5 HP ends the duel; the met Hold 15 yellow never grants its Extra turn")
	eq(ev[ev.size() - 1].data, {"winner": FENCER, "reason": &"hp"}, "duel_over is the last event")
	eq([duel.is_over(), duel.winner(), st.seats[MASON].hp], [true, FENCER, 0], "Fencer wins with Mason at 0")


func test_e17_lethal_skull_wave_stops_the_cascade() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, SKULLS_START, FENCER, 10, 6)
	st.seats[MASON].hp = 3
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(3, 0))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_of(ev, GameEvent.DAMAGE)[0].data["source"], &"skull", "three skulls deal 3 to Mason")
	eq(String(ev[ev.size() - 1].type), "duel_over", "E17: the duel ends at once")
	eq(_removed_by(ev, &"match"), [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]], "E17a: the lethal wave's three skulls are removed")
	eq(_of(ev, GameEvent.FELL).size(), 0, "nothing falls after the lethal wave")
	eq(_dump(st, FENCER), _text(SKULLS_LETHAL_END), "E17a: (0,0) to (2,0) stay empty and every other cell is as the swap left it")
	eq([duel.is_over(), duel.winner()], [true, FENCER], "Fencer wins")


# --- refill --------------------------------------------------------------------------------------

func test_n1_refill_draws_the_shown_next_gem_first_and_lowest() -> void:
	if not Duel.IMPLEMENTED:
		pending("needs Duel")
		return
	var st: DuelState = _state(M2_START, Q_START, MASON, 9, 5)
	Dsl.script_columns(st.boards[MASON], M2_SCRIPTS)
	var duel: Duel = _start(st)
	eq(Dsl.next_row(st.boards[MASON]), "B R B Y R", "the next-gem row before the swap")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 4), Vector2i(3, 4))), "", "the swap should be accepted")
	var fell: Array[GameEvent] = _of(duel.take_events(), GameEvent.FELL)
	eq(fell[0].data["spawned"], [[Vector2i(0, 0), Gem.BLUE], [Vector2i(1, 0), Gem.RED], [Vector2i(2, 0), Gem.GREEN], [Vector2i(2, 1), Gem.RED], [Vector2i(2, 2), Gem.BLUE]],
		"N1: each column's shown gem comes first and lands lowest; column 2 draws B, R, G bottom to top")
	eq(fell[0].data["next"], PackedInt32Array([Gem.GREEN, Gem.BLUE, Gem.YELLOW, Gem.YELLOW, Gem.RED]), "the fell event carries the new next-gem row")
	eq(Dsl.next_row(st.boards[MASON]), "G B Y Y R", "columns that drew show their next scripted gem; the others keep theirs")


# --- fixture -------------------------------------------------------------------------------------

## Runs now, before Duel exists: a typo in a golden board or class would otherwise surface only
## when G5a turns the goldens on, as a failure that looks like an engine bug.
func test_fixture_boards_and_classes_parse() -> void:
	var boards: Array = [M2_START, M2_END, Q_START, Q_END, Q_TWO_STONES, Q_OLD_STONE, Q_THAWING_STONE, M5_START, M5_END,
		M5_SECOND_END, M6_START, M6_END, M6_SECOND_END, E12_START, E12_END, M7_START, M7_END, M7_TWICE_START, M7_TWICE_END,
		K4_START, K4_END, K5_START, K5_END, K6_START, K6_END, K7_START, K7_END, K8_APART_START, K8_BESIDE_START,
		K11_START, K11_END, RUBBLE_START, RUBBLE_END, SKULLS_START, SKULLS_LETHAL_END, EDGE_START, EDGE_END, M9_STUCK,
		M9_EXTRA_START, M8A_START, M8A_END, K11_BLAST_START, K11_BLAST_END]
	eq(_fixture_board_problems(boards), [], "every golden board should be a valid 5x5 DSL board")
	var mason: ClassDef = ClassDef.from_dict(MASON_DEF)
	var fencer: ClassDef = ClassDef.from_dict(FENCER_DEF)
	eq([mason.skill(0).id, mason.skill(1).id, mason.skill(2).id, mason.skill(3).id], [&"wall", &"rubble", &"bulwark", &"quarry"], "Mason's kit by slot")
	eq([fencer.skill(0).id, fencer.skill(1).id, fencer.skill(2).id, fencer.skill(3).id], [&"edge", &"lunge", &"riposte", &"feint"], "Fencer's kit by slot")
	eq([mason.passive.id, mason.passive.grants_extra_turn(), fencer.passive.id, fencer.passive.grants_extra_turn()],
		[&"mason_passive", false, &"fencer_passive", true], "both passives, and only Fencer's is held back by M8")


func _fixture_board_problems(boards: Array) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in boards:
		var rows: Array[String] = []
		rows.assign(v)
		var err: String = Dsl.error(_text(rows))
		if err != "":
			out.append("%s: %s" % [rows, err])
			continue
		var b: BoardData = Dsl.parse(_text(rows))
		if b.cols != 5 or b.rows != 5:
			out.append("%s: %dx%d" % [rows, b.cols, b.rows])
	return out


## A duel state with Mason's and Fencer's boards as given, `active` to move in `turn` and `run`.
func _state(mason_rows: Array[String], fencer_rows: Array[String], active: int, turn: int, run: int) -> DuelState:
	var classes: Array[ClassDef] = [ClassDef.from_dict(MASON_DEF), ClassDef.from_dict(FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse(_text(mason_rows), MASON), Dsl.parse(_text(fencer_rows), FENCER)]
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var st: DuelState = DuelState.make(classes, boards, seats, _rules())
	st.first = MASON
	st.active = active
	st.turn = turn
	st.run = run
	return st


## The design numbers, fixed here so tuning `data/rules.json` never moves a golden.
func _rules() -> GameRules:
	return GameRules.from_dict({"board_cols": 5, "board_rows": 5, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": 300, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


func _start(st: DuelState) -> Duel:
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	duel.take_events()
	return duel


func _text(rows: Array[String]) -> String:
	return "\n".join(PackedStringArray(rows))


func _dump(st: DuelState, seat: int) -> String:
	return Dsl.dump(st.boards[seat])


func _has_option(duel: Duel, seat: int, cmd: Dictionary) -> bool:
	for opt: Dictionary in duel.options(seat):
		if Commands.same(opt, cmd):
			return true
	return false


func _of(events: Array[GameEvent], type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type == type:
			out.append(e)
	return out


## The types of the events whose type is in `wanted`, in order, as Strings.
func _kinds(events: Array[GameEvent], wanted: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in events:
		if wanted.has(e.type):
			out.append(String(e.type))
	return out


func _data(events: Array[GameEvent], key: String) -> Array:
	var out: Array = []
	for e: GameEvent in events:
		out.append(e.data.get(key))
	return out


func _boards(events: Array[GameEvent]) -> Array[int]:
	var out: Array[int] = []
	for e: GameEvent in events:
		out.append(e.board)
	return out


func _waves_and_sizes(matched: Array[GameEvent]) -> Array:
	var out: Array = []
	for e: GameEvent in matched:
		out.append([e.wave, e.data.get("size")])
	return out


func _removed_by(events: Array[GameEvent], reason: StringName) -> Array:
	var out: Array = []
	for e: GameEvent in _of(events, GameEvent.REMOVED):
		if e.data.get("reason") == reason:
			out.append(e.data.get("cells"))
	return out


func _mana_rows(events: Array[GameEvent]) -> Array:
	var out: Array = []
	for e: GameEvent in _of(events, GameEvent.MANA):
		out.append([e.data.get("colour"), e.data.get("amount"), e.data.get("from")])
	return out
