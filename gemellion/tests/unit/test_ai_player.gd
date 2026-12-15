extends "res://tests/support/test_case.gd"
## Task G6: the AI's choice in small positions with one right answer, through `choose` on a
## `Referee`. Seat 0 is Mason and seat 1 is Fencer, built from the golden fixture, so tuning the
## class files never moves a test; the AI plays the profiles in `data/ai/`. Mana arrays are
## [red, blue, green, yellow]; row 0 is the top. Every board below was checked by hand swap by
## swap, and every column a choice can refill is scripted, so the next-gem row (which every sim
## keeps) decides each refill and no sample seed can change a result.

const Dsl = preload("res://tests/support/board_dsl.gd")
const Golden = preload("res://tests/integration/test_golden.gd")
const AiPlayer = preload("res://ai/ai_player.gd")

const MASON: int = 0
const FENCER: int = 1
const AI_SEED: int = 31

# Exactly three legal swaps, in option order: (2,0)-(3,0) makes green 3 in row 0, (2,0)-(2,1)
# makes green 4 in row 0, (1,2)-(1,3) makes skull 3 in row 3. After either green swap the
# scripted refill B R Y B leaves no match: B R Y B Y / R Y B R B (or R Y G R B) / B S R Y G /
# Y B S S R.
const LETHAL: Array[String] = ["G G B G Y", "R Y G R B", "B S R Y G", "Y B S S R"]
const REFILL: Array[String] = ["B", "R", "Y", "B", "G"]
# LETHAL without skulls: only (2,0)-(3,0), green 3, and (2,0)-(2,1), green 4, are legal. After the
# green 4 the refill gives B R Y B Y / R Y B R B / B R Y B G / Y B R Y R, with no match and the
# legal swap (3,0)-(3,1), so the Extra turn starts with no reshuffle.
const GREENS: Array[String] = ["G G B G Y", "R Y G R B", "B R Y B G", "Y B R Y R"]
# A Fuse at 1 on the blue gem at (0,2), placed in run 3. Exactly two legal swaps: (2,0)-(3,0)
# makes green 3 in row 0 (Mason's affinity, 6 mana) and leaves the Fuse; (2,2)-(3,2) makes blue 3
# in row 2 and takes the fused gem. The refill Y R B leaves no match after either.
const FUSE_AT_ONE: Array[String] = ["G G Y G R", "R Y R B B", "Bf1@3 B R B Y", "Y G Y G R"]
const FUSE_REFILL: Array[String] = ["Y", "R", "B", "Y", "G"]
# Mirror images left to right, with exactly two legal swaps: (2,0)-(2,1) makes green 3 in columns
# 0 to 2, (4,0)-(4,1) green 3 in columns 4 to 6. The mirrored refill leaves mirrored boards, so
# every number the AI reads comes out the same for both.
const MIRROR: Array[String] = ["G G Y R Y G G", "B R G B G R B", "Y B R Y R B Y"]
const MIRROR_REFILL: Array[String] = ["R", "B", "R", "Y", "R", "B", "R"]
# More legal swaps than the five a profile simulates. In option order: blue 3, red 3, red 3, red 3
# (Mason's two weakest colours), skull 3 down column 4 at (4,2)-(4,3), red 3, then skull 4 down
# column 4 at (4,3)-(5,3), then blue 3.
const MANY: Array[String] = ["B B Y G R R", "G R B R G R", "R R Y B S G", "Y G R G B S", "B Y B R S G", "G B Y G S Y"]
const MANY_REFILL: Array[String] = ["Y", "G", "Y", "G", "Y", "G"]
# GREENS with two Stones on Mason's own board, in row 3, where neither green swap reaches them.
const GREENS_STONES: Array[String] = ["G G B G Y", "R Y G R B", "B R Y B G", "Ys2@4 B R Y Rs2@4"]
# SMALL with a Stone on each cell of row 2, which its one legal swap leaves alone.
const SMALL_STONES: Array[String] = ["R R B", "G B R", "Bs2@4 Gs2@4 Gs2@4"]
# Fencer's board with exactly two legal swaps: (2,2)-(2,3) makes skull 3 in row 3, and (3,2)-(4,2)
# makes blue 3 down column 4. Wall's Pattern is the anchor and the two cells above it, so a Wall
# anchored at (0,3), (1,3), (2,2) or (2,3) puts a Stone where the skull line needs a gem and stops
# it. Every such Wall leaves the blue swap, so Fencer's turn starts with no reshuffle.
const SKULL_THREAT: Array[String] = ["G Y R G B", "R G Y R B", "Y R S B G", "S S Y R Y"]
# The enemy's 3x3 board, with one legal swap so its turn starts with no reshuffle.
const SMALL: Array[String] = ["R R B", "G B R", "B G G"]
const SMALL_REFILL: Array[String] = ["R", "B", "G"]


# --- winning ------------------------------------------------------------------------------------

func test_e17_it_takes_the_skull_match_that_wins_over_a_green_four() -> void:
	var st: DuelState = _state(LETHAL, SMALL, MASON)
	st.seats[FENCER].hp = 3

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(1, 2), Vector2i(1, 3)),
		"three skulls take Fencer from 3 to 0; the earlier green 4 would only give mana and an Extra turn")


func test_e17_a_first_look_that_keeps_one_swap_keeps_the_winning_skull_line() -> void:
	var st: DuelState = _state(LETHAL, SMALL, MASON)
	st.seats[FENCER].hp = 3

	var pick: Dictionary = AiPlayer.new(AI_SEED, {"swap_candidates": 1}).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(1, 2), Vector2i(1, 3)),
		"with one swap simulated, the first look must rank three skulls that take Fencer's last 3 HP above a green 4's mana and Extra turn")


func test_e17_it_casts_a_strike_that_wins_when_it_can_pay() -> void:
	var st: DuelState = _state(SMALL, GREENS, FENCER)
	Dsl.script_columns(st.boards[FENCER], REFILL)
	st.seats[FENCER].mana = PackedInt32Array([5, 0, 0, 4])
	st.seats[MASON].hp = 4

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), FENCER)

	eq(pick, Commands.cast(1), "Lunge, paid with exactly 5 red and 4 yellow, strikes 4 and takes Mason from 4 to 0; both swaps come first in the options")


# --- swaps --------------------------------------------------------------------------------------

func test_m5_it_takes_a_four_line_over_a_three_line_of_the_same_colour() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 0), Vector2i(2, 1)), "green 4 gives 8 mana and an Extra turn; the green 3 listed before it gives 6")


func test_it_still_takes_the_four_line_when_far_behind_on_hp() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)
	st.seats[MASON].hp = 5

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 0), Vector2i(2, 1)), "at 5 HP against Fencer's 60 every position is a bad one, and green 4 is still better than the green 3 listed first")


func test_k7_it_matches_its_own_fuse_at_one_over_a_richer_line() -> void:
	var st: DuelState = _state(FUSE_AT_ONE, SMALL, MASON)
	Dsl.script_columns(st.boards[MASON], FUSE_REFILL)

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 2), Vector2i(3, 2)),
		"the blue 3 takes the Fuse; the green 3 is worth 6 mana but leaves the Fuse to blast for 6 at the end of Mason's run")


func test_it_finds_the_skull_four_among_more_swaps_than_it_simulates() -> void:
	var st: DuelState = _state(MANY, SMALL, MASON)
	Dsl.script_columns(st.boards[MASON], MANY_REFILL)

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(4, 3), Vector2i(5, 3)),
		"skull 4 deals 4 and gives an Extra turn; it is the 7th of 8 swaps, behind a skull 3 and five red and blue 3s, so only a first look that ranks lines finds it")


func test_a_tie_goes_to_the_earlier_option() -> void:
	var st: DuelState = _state(MIRROR, SMALL, MASON)
	Dsl.script_columns(st.boards[MASON], MIRROR_REFILL)

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 0), Vector2i(2, 1)), "the two green 3s leave mirror-image positions; the one listed first is taken")


# --- casts that do nothing ----------------------------------------------------------------------

func test_e4_it_swaps_rather_than_cast_a_guard_smaller_than_the_guard_it_has() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)
	st.seats[MASON].guard = 20
	st.seats[MASON].mana = PackedInt32Array([0, 0, 3, 5])

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	check(Commands.is_swap(pick), "E4: Bulwark, paid with exactly 5 yellow and 3 green, offers Guard 8 against the 20 Mason has, so it changes nothing; the AI picked %s" % pick)


func test_it_swaps_rather_than_cast_rubble_with_no_enemy_stone() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([0, 4, 0, 8])

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	check(Commands.is_swap(pick), "Rubble, paid with exactly 8 yellow and 4 blue, shatters no Stone on Fencer's board and strikes 0; the AI picked %s" % pick)


func test_it_walls_off_the_skull_line_that_would_kill_it_next_turn() -> void:
	var st: DuelState = _state(SMALL, SKULL_THREAT, MASON)
	st.seats[MASON].hp = 3
	st.seats[MASON].mana = PackedInt32Array([4, 0, 6, 0])

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	var blocking: Array[Dictionary] = [Commands.cast(0, Vector2i(2, 2)), Commands.cast(0, Vector2i(0, 3)),
		Commands.cast(0, Vector2i(1, 3)), Commands.cast(0, Vector2i(2, 3))]
	check(blocking.has(pick),
		"Fencer's skull 3 would take Mason's last 3 HP; Wall, paid with exactly 6 green and 4 red, stops it only from 4 of its 20 anchors, and the red 3 does nothing about it; the AI picked %s" % pick)


func test_e10_it_does_not_cast_into_a_riposte_that_would_strike_it_dead() -> void:
	var st: DuelState = _state(GREENS_STONES, SMALL_STONES, MASON)
	st.seats[MASON].hp = 6
	st.seats[MASON].mana = PackedInt32Array([0, 4, 0, 8])
	st.seats[FENCER].riposte_turns = 3
	st.seats[FENCER].riposte_run = 4

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	check(Commands.is_swap(pick),
		"E10, E10a: Rubble would shatter Fencer's three Stones for 9, but Riposte turns it on Mason's own two Stones and strikes Mason 6 of his 6 HP; the AI picked %s" % pick)


# --- the player's contract ----------------------------------------------------------------------

func test_it_picks_nothing_for_the_seat_whose_turn_it_is_not() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)
	st.seats[FENCER].mana = PackedInt32Array([5, 0, 0, 4])

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), FENCER)

	eq(pick, {}, "Fencer has a legal swap and can pay for Lunge, but it is Mason's turn")


func test_the_same_player_asked_twice_in_one_position_gives_the_same_choice() -> void:
	var ref: Referee = _real_referee(7)
	var seat: int = ref.active_seat()
	var ai: DuelPlayer = AiPlayer.new(AI_SEED)

	var first: Dictionary = ai.choose(ref, seat)
	var second: Dictionary = ai.choose(ref, seat)
	var other: Dictionary = AiPlayer.new(AI_SEED).choose(ref, seat)

	eq([second, other], [first, first], "a second ask, and a new player with the same seed, pick what the first ask picked")


# --- profiles -----------------------------------------------------------------------------------

func test_a_class_with_no_profile_file_plays_on_the_default_profile() -> void:
	var tinker: Dictionary = Golden.MASON_DEF.duplicate(true)
	tinker["id"] = "tinker"
	var st: DuelState = _state(GREENS, SMALL, MASON, ClassDef.from_dict(tinker))

	var pick: Dictionary = AiPlayer.new(AI_SEED).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 0), Vector2i(2, 1)),
		"with no data/ai/tinker.json the default numbers still prefer green 4; with no numbers at all every option would tie and the green 3 listed first would win")


func test_a_profile_given_to_the_player_keeps_the_default_numbers_it_leaves_out() -> void:
	var st: DuelState = _state(GREENS, SMALL, MASON)

	var pick: Dictionary = AiPlayer.new(AI_SEED, {"samples": 1}).choose(_referee(st), MASON)

	eq(pick, Commands.swap(Vector2i(2, 0), Vector2i(2, 1)),
		"a profile that sets only samples still values mana and the Extra turn; on its own it would value nothing and take the first option")


func test_merged_lays_nested_groups_key_by_key_and_changes_neither_input() -> void:
	var base: Dictionary = {"mana": 2, "marks_on_enemy": {"stone": 10, "lock": 4}}
	var over: Dictionary = {"marks_on_enemy": {"stone": 12}, "surge": 6}

	var out: Dictionary = AiPlayer.merged(base, over)

	eq(out, {"mana": 2, "marks_on_enemy": {"stone": 12, "lock": 4}, "surge": 6}, "a class that sets the Stone weight keeps the default Lock weight beside it")
	eq([base, over], [{"mana": 2, "marks_on_enemy": {"stone": 10, "lock": 4}}, {"marks_on_enemy": {"stone": 12}, "surge": 6}], "both inputs are as they were")


func test_ai_code_names_no_class_and_no_skill() -> void:
	eq(_named_in_ai_code(), [] as Array[String],
		"ai/ code holds no class id or name and no skill id or name; playstyle is profile data (words the engine also uses for a verb, mark, slot or status are allowed)")


# --- fixture ------------------------------------------------------------------------------------

## The design numbers, fixed here so tuning `data/rules.json` never moves a test.
func _rules() -> GameRules:
	return GameRules.from_dict({"board_cols": 8, "board_rows": 8, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": 300, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


## Mason (or `mason_class`) and Fencer from the golden fixture on the boards given, `active` to
## move in turn 9 of run 5. Mason's columns get `REFILL` and Fencer's `SMALL_REFILL`; a test
## scripts its own when the board needs others.
func _state(mason_rows: Array[String], fencer_rows: Array[String], active: int, mason_class: ClassDef = null) -> DuelState:
	var mason: ClassDef = mason_class if mason_class != null else ClassDef.from_dict(Golden.MASON_DEF)
	var classes: Array[ClassDef] = [mason, ClassDef.from_dict(Golden.FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse(_text(mason_rows), MASON), Dsl.parse(_text(fencer_rows), FENCER)]
	Dsl.script_columns(boards[MASON], REFILL.slice(0, boards[MASON].cols))
	Dsl.script_columns(boards[FENCER], SMALL_REFILL.slice(0, boards[FENCER].cols))
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var st: DuelState = DuelState.make(classes, boards, seats, _rules())
	st.first = MASON
	st.active = active
	st.turn = 9
	st.run = 5
	return st


func _referee(st: DuelState) -> Referee:
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	var ref: Referee = Referee.new()
	ref.setup_duel(duel)
	return ref


## A real 8x8 duel from the class files, after ten seeded random picks.
func _real_referee(seed_value: int) -> Referee:
	var ref: Referee = Referee.new()
	ref.setup([&"mason", &"fencer"] as Array[StringName], seed_value)
	var picker: RandomPlayer = RandomPlayer.new(seed_value)
	for k: int in range(10):
		ref.submit(ref.active_seat(), picker.choose(ref, ref.active_seat()))
	return ref


func _text(rows: Array[String]) -> String:
	return "\n".join(PackedStringArray(rows))


## Each class id and name, passive id, and skill id and name from the class files that appears as a
## word in the code of `res://ai/`, comments left out, unless the engine uses the same word for a
## verb, mark, slot or status.
func _named_in_ai_code() -> Array[String]:
	var allowed: Array[String] = []
	for v: StringName in VerbRegistry.ids():
		allowed.append(String(v))
	for m: String in Mark.NAMES:
		allowed.append(m)
	for s: StringName in SkillDef.SLOTS:
		allowed.append(String(s))
	for s: StringName in [GameEvent.STATUS_DAZE, GameEvent.STATUS_RIPOSTE, GameEvent.STATUS_HEX, GameEvent.STATUS_WARD]:
		allowed.append(String(s))
	var words: Array[String] = []
	for id: StringName in ClassLoader.ids():
		var def: ClassDef = ClassLoader.load_class(id)
		var found: Array[String] = [String(def.id), def.name, String(def.passive.id)]
		for sk: SkillDef in def.skills:
			found.append(String(sk.id))
			found.append(sk.name)
		for w: String in found:
			if not allowed.has(w.to_lower()) and not words.has(w.to_lower()):
				words.append(w.to_lower())
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open("res://ai/")
	for f: String in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string("res://ai/" + f).split("\n")
		for n: int in range(lines.size()):
			var code: String = lines[n].get_slice("#", 0).to_lower()
			for w: String in words:
				if RegEx.create_from_string("\\b%s\\b" % w).search(code) != null:
					out.append("ai/%s:%d: %s" % [f, n + 1, w])
	return out
