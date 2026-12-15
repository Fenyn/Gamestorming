extends "res://tests/support/test_case.gd"
## Task G4b: ClassLoader, one test per row of the validation table in docs/api.md section 3.
## Each refusal starts from `_base()` (valid) and breaks one thing, then checks the error begins
## with the path of the broken key.

const Golden = preload("res://tests/integration/test_golden.gd")


# --- the real class files ------------------------------------------------------------------------------

func test_mason_file_loads_with_the_design_doc_numbers_that_change_play() -> void:
	var c: ClassDef = ClassLoader.load_class(&"mason")
	check(c != null, "data/classes/mason.json should load")
	if c == null:
		return
	eq(c.hp, 70, "Mason has 70 HP")
	eq(c.affinity, PackedInt32Array([Gem.GREEN, Gem.YELLOW]), "Mason's affinity is green and yellow")
	eq(c.pattern, {"kind": "column_from_bottom", "length": 3}, "Mason's Pattern is a column of 3 from the bottom")
	eq(c.skill(0).cost, PackedInt32Array([4, 0, 6, 0]), "Wall costs 6 green and 4 red")
	eq(c.skill(3).cooldown, 2, "Quarry has Cooldown 2")
	eq(c.skill(0).anchor, &"enemy_cell", "Wall is aimed at an enemy cell")


func test_fencer_file_loads_with_the_design_doc_numbers_that_change_play() -> void:
	var c: ClassDef = ClassLoader.load_class(&"fencer")
	check(c != null, "data/classes/fencer.json should load")
	if c == null:
		return
	eq(c.hp, 60, "Fencer has 60 HP")
	eq(c.affinity, PackedInt32Array([Gem.RED, Gem.YELLOW]), "Fencer's affinity is red and yellow")
	eq(c.pattern, {"kind": "row"}, "Fencer's Pattern is one full row")
	eq(c.skill(0).cooldown, 2, "Edge has Cooldown 2")
	eq(c.skill(3).cooldown, 3, "Feint has Cooldown 3")
	eq(c.skill(2).steps[0]["turns"], 3, "Riposte lasts 3")


func test_class_files_match_the_golden_fixture_step_for_step() -> void:
	var mason: ClassDef = ClassLoader.load_class(&"mason")
	var fencer: ClassDef = ClassLoader.load_class(&"fencer")
	check(mason != null and fencer != null, "both class files should load")
	if mason == null or fencer == null:
		return
	eq(mason.to_dict(), ClassDef.from_dict(Golden.MASON_DEF).to_dict(), "mason.json should parse to the golden fixture's Mason")
	eq(fencer.to_dict(), ClassDef.from_dict(Golden.FENCER_DEF).to_dict(), "fencer.json should parse to the golden fixture's Fencer")


func test_ids_lists_the_class_files_sorted() -> void:
	var ids: Array[StringName] = ClassLoader.ids()
	check(ids.has(&"fencer") and ids.has(&"mason"), "ids should list fencer and mason")
	check(ids.find(&"fencer") < ids.find(&"mason"), "ids are sorted, so fencer comes before mason")


func test_load_class_of_a_missing_file_logs_the_path_and_gives_null() -> void:
	expect_errors(1, "nobody.json")
	check(ClassLoader.load_class(&"nobody") == null, "a class with no file loads as null")


# --- the base class is valid -------------------------------------------------------------------------------

func test_base_class_used_by_the_refusal_tests_is_valid() -> void:
	eq(ClassLoader.validate(_base()), "", "the inline class every refusal test starts from must pass")


# --- numbers: whole only --------------------------------------------------------------------------------------

func test_hp_of_1_is_accepted_and_0_is_refused() -> void:
	var one: Dictionary = _base()
	one["hp"] = 1
	_accept(one, "hp 1 is the smallest allowed")
	var zero: Dictionary = _base()
	zero["hp"] = 0
	_refuse(zero, "hp", "hp 0 is below 1")


func test_whole_number_written_as_float_is_accepted_and_a_fraction_refused() -> void:
	var whole: Dictionary = _base()
	whole["hp"] = 70.0
	_accept(whole, "JSON writes 70 as 70.0 and it is read as 70")
	var frac: Dictionary = _base()
	frac["hp"] = 70.5
	_refuse(frac, "hp", "hp 70.5 is refused, never truncated")


func test_number_written_as_a_string_or_bool_is_refused() -> void:
	var s: Dictionary = _base()
	s["hp"] = "70"
	_refuse(s, "hp", "hp as a string is refused")
	var b: Dictionary = _base()
	b["hp"] = true
	_refuse(b, "hp", "hp as a bool is refused")


# --- unknown and missing keys at every level -----------------------------------------------------------------

func test_unknown_class_key_is_refused() -> void:
	var d: Dictionary = _base()
	d["bogus"] = 1
	_refuse(d, "bogus", "an unknown key on the class")


func test_missing_class_key_is_refused() -> void:
	var d: Dictionary = _base()
	d.erase("hp")
	_refuse(d, "hp", "a class with no hp")


func test_unknown_pattern_key_is_refused() -> void:
	var d: Dictionary = _base()
	_pattern(d)["bogus"] = 1
	_refuse(d, "pattern.bogus", "an unknown key on the Pattern")


func test_unknown_passive_key_is_refused() -> void:
	var d: Dictionary = _base()
	_passive(d)["bogus"] = 1
	_refuse(d, "passive.bogus", "an unknown key on the passive")


func test_unknown_skill_key_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 2)["bogus"] = 1
	_refuse(d, "skills[2].bogus", "an unknown key on a skill")


func test_unknown_cost_key_is_refused() -> void:
	var d: Dictionary = _base()
	_cost(d, 0)["purple"] = 1
	_refuse(d, "skills[0].cost.purple", "a cost colour that is not a mana colour")


func test_unknown_step_key_is_refused() -> void:
	var d: Dictionary = _base()
	_st(d, 0, 0)["bogus"] = 1
	_refuse(d, "skills[0].steps[0].bogus", "an unknown key on a step")


func test_unknown_area_key_is_refused() -> void:
	var d: Dictionary = _base()
	_area(d, 0, 0)["bogus"] = 1
	_refuse(d, "skills[0].steps[0].area.bogus", "an unknown key on an area")


func test_unknown_rider_key_is_refused() -> void:
	var d: Dictionary = _base()
	_rd(d, 0, 0, 0)["bogus"] = 1
	_refuse(d, "skills[0].steps[0].riders[0].bogus", "an unknown key on a rider")


func test_missing_skill_cooldown_is_refused_even_when_it_would_be_0() -> void:
	var d: Dictionary = _base()
	_sk(d, 0).erase("cooldown")
	_refuse(d, "skills[0].cooldown", "a skill with no cooldown key")


# --- class fields -----------------------------------------------------------------------------------------------

func test_empty_class_id_and_name_are_refused() -> void:
	var a: Dictionary = _base()
	a["id"] = ""
	_refuse(a, "id", "an empty id")
	var b: Dictionary = _base()
	b["name"] = ""
	_refuse(b, "name", "an empty name")


func test_affinity_needs_exactly_two_different_mana_colours() -> void:
	var three: Dictionary = _base()
	three["affinity"] = ["red", "blue", "green"]
	_refuse(three, "affinity", "three colours")
	var one: Dictionary = _base()
	one["affinity"] = ["red"]
	_refuse(one, "affinity", "one colour")
	var same: Dictionary = _base()
	same["affinity"] = ["red", "red"]
	_refuse(same, "affinity[1]", "the same colour twice")
	var skull: Dictionary = _base()
	skull["affinity"] = ["red", "skull"]
	_refuse(skull, "affinity[1]", "skull is not a mana colour")
	var upper: Dictionary = _base()
	upper["affinity"] = ["Red", "blue"]
	_refuse(upper, "affinity[0]", "colour names are lower case and matched exactly")


func test_pattern_length_of_1_is_accepted_and_0_is_refused() -> void:
	var one: Dictionary = _base()
	_pattern(one)["length"] = 1
	_accept(one, "a Pattern of length 1")
	var zero: Dictionary = _base()
	_pattern(zero)["length"] = 0
	_refuse(zero, "pattern.length", "a Pattern of length 0")


func test_pattern_without_a_length_or_with_an_unknown_kind_is_refused() -> void:
	var no_length: Dictionary = _base()
	_pattern(no_length).erase("length")
	_refuse(no_length, "pattern.length", "column_from_bottom needs a length")
	var kind: Dictionary = _base()
	_pattern(kind)["kind"] = "plus"
	_refuse(kind, "pattern.kind", "a Pattern kind with no row in the table")


func test_row_pattern_takes_no_length() -> void:
	var d: Dictionary = _base()
	d["pattern"] = {"kind": "row", "length": 3}
	_refuse(d, "pattern.length", "a row Pattern has no length key")


# --- passive ------------------------------------------------------------------------------------------------------

func test_passive_without_text_or_with_an_unknown_trigger_is_refused() -> void:
	var text: Dictionary = _base()
	_passive(text).erase("text")
	_refuse(text, "passive.text", "a passive with no text")
	var trigger: Dictionary = _base()
	_passive(trigger)["trigger"] = "match"
	_refuse(trigger, "passive.trigger", "a trigger that is not surge")


func test_passive_with_no_steps_is_refused() -> void:
	var d: Dictionary = _base()
	_passive(d)["steps"] = []
	_refuse(d, "passive.steps", "a passive with an empty step list")


func test_passive_step_with_an_anchored_area_is_refused() -> void:
	var d: Dictionary = _base()
	_passive(d)["steps"] = [{"verb": "convert", "board": "enemy", "area": {"kind": "cell"}, "to": "lock"}]
	_refuse(d, "passive.steps[0].area", "a passive never asks for a target")


func test_passive_step_with_an_unanchored_area_is_accepted() -> void:
	var d: Dictionary = _base()
	_passive(d)["steps"] = [{"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}}]
	_accept(d, "an area that takes no anchor is fine in a passive")


func test_passive_id_default_and_optional_name_and_id_are_accepted() -> void:
	var d: Dictionary = _base()
	_passive(d)["id"] = "mason_surge"
	_passive(d)["name"] = "Hold Fast"
	_accept(d, "a passive may carry its own id and name")


func test_passive_id_equal_to_a_skill_id_is_refused() -> void:
	var d: Dictionary = _base()
	_passive(d)["id"] = "wall"
	_refuse(d, "skills[0].id", "the passive and Wall share an id")


# --- skills --------------------------------------------------------------------------------------------------------

func test_skills_need_exactly_four() -> void:
	var three: Dictionary = _base()
	var list3: Array = three["skills"]
	list3.pop_back()
	_refuse(three, "skills", "three skills")
	var five: Dictionary = _base()
	var list5: Array = five["skills"]
	list5.append(list5[0].duplicate(true))
	_refuse(five, "skills", "five skills")


func test_two_skills_in_one_slot_are_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 1)["slot"] = "engine"
	_refuse(d, "skills[1].slot", "Rubble moved into Wall's slot")


func test_unknown_slot_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["slot"] = "ultimate"
	_refuse(d, "skills[0].slot", "a slot that is not one of the four")


func test_slots_may_come_in_any_order() -> void:
	var d: Dictionary = _base()
	var list: Array = d["skills"]
	list.reverse()
	_accept(d, "the four slots listed backwards")


func test_two_skills_with_one_id_are_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 1)["id"] = "wall"
	_refuse(d, "skills[1].id", "Rubble given Wall's id")


func test_skill_id_that_is_an_event_cause_is_refused() -> void:
	for reserved: String in ["swap", "passive", "tick"]:
		var d: Dictionary = _base()
		_sk(d, 1)["id"] = reserved
		_refuse(d, "skills[1].id", "'%s' is an event cause" % reserved)


func test_cooldown_of_0_is_accepted_and_minus_1_is_refused() -> void:
	var zero: Dictionary = _base()
	_sk(zero, 0)["cooldown"] = 0
	_accept(zero, "cooldown 0")
	var neg: Dictionary = _base()
	_sk(neg, 0)["cooldown"] = -1
	_refuse(neg, "skills[0].cooldown", "cooldown -1")
	var frac: Dictionary = _base()
	_sk(frac, 0)["cooldown"] = 1.5
	_refuse(frac, "skills[0].cooldown", "cooldown 1.5")
	var whole: Dictionary = _base()
	_sk(whole, 0)["cooldown"] = 2.0
	_accept(whole, "cooldown 2.0 reads as 2")


func test_cost_of_1_is_accepted_and_0_is_refused() -> void:
	var one: Dictionary = _base()
	_sk(one, 0)["cost"] = {"red": 1}
	_accept(one, "a cost of 1 red")
	var zero: Dictionary = _base()
	_sk(zero, 0)["cost"] = {"red": 0}
	_refuse(zero, "skills[0].cost.red", "a cost of 0 red")


func test_empty_cost_and_skull_cost_are_refused() -> void:
	var empty: Dictionary = _base()
	_sk(empty, 0)["cost"] = {}
	_refuse(empty, "skills[0].cost", "a skill that costs nothing")
	var skull: Dictionary = _base()
	_sk(skull, 0)["cost"] = {"skull": 2}
	_refuse(skull, "skills[0].cost.skull", "skull is not a mana colour")
	var text: Dictionary = _base()
	_sk(text, 0)["cost"] = {"red": "4"}
	_refuse(text, "skills[0].cost.red", "a cost written as a string")


func test_empty_skill_text_and_name_are_refused() -> void:
	var text: Dictionary = _base()
	_sk(text, 0)["text"] = ""
	_refuse(text, "skills[0].text", "an empty skill text")
	var name: Dictionary = _base()
	_sk(name, 0)["name"] = ""
	_refuse(name, "skills[0].name", "an empty skill name")


# --- anchor rule ---------------------------------------------------------------------------------------------------------

func test_unknown_anchor_name_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["anchor"] = "any_cell"
	_refuse(d, "skills[0].anchor", "an anchor name not in the list")


func test_anchor_none_with_an_anchored_step_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["anchor"] = "none"
	_refuse(d, "skills[0].anchor", "Wall has a pattern area but claims no anchor")


func test_anchor_cell_with_no_anchored_step_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 1)["anchor"] = "enemy_cell"
	_refuse(d, "skills[1].anchor", "Rubble's steps take no anchor but the skill asks for one")


func test_enemy_cell_anchor_with_an_own_board_step_is_refused() -> void:
	var d: Dictionary = _base()
	_st(d, 0, 0)["board"] = "own"
	_refuse(d, "skills[0].anchor", "enemy_cell but the first anchored step is on the own board")


func test_own_cell_anchor_with_an_enemy_board_step_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["anchor"] = "own_cell"
	_refuse(d, "skills[0].anchor", "own_cell but the first anchored step is on the enemy board")


func test_only_the_first_anchored_step_sets_the_anchor_board() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["steps"] = [
		{"verb": "convert", "board": "enemy", "area": {"kind": "cell"}, "to": "lock"},
		{"verb": "convert", "board": "own", "area": {"kind": "cell"}, "to": "lock"}]
	_accept(d, "a second anchored step on the other board does not matter")


func test_unanchored_step_before_the_anchored_one_is_skipped_by_the_anchor_rule() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["steps"] = [
		{"verb": "harvest", "board": "own", "area": {"kind": "colour", "colour": "green"}},
		{"verb": "convert", "board": "enemy", "area": {"kind": "row"}, "to": "lock"}]
	_accept(d, "the harvest takes no anchor, the row convert on the enemy board does")


# --- steps ------------------------------------------------------------------------------------------------------------------

func test_empty_step_list_is_refused() -> void:
	var d: Dictionary = _base()
	_sk(d, 0)["steps"] = []
	_refuse(d, "skills[0].steps", "a skill with no steps")


func test_unknown_verb_and_missing_verb_are_refused() -> void:
	var unknown: Dictionary = _base()
	_st(unknown, 0, 0)["verb"] = "teleport"
	_refuse(unknown, "skills[0].steps[0].verb", "a verb the registry does not have")
	var missing: Dictionary = _base()
	_st(missing, 0, 0).erase("verb")
	_refuse(missing, "skills[0].steps[0].verb", "a step with no verb")


func test_key_that_belongs_to_another_verb_is_refused() -> void:
	var amount: Dictionary = _base()
	_st(amount, 0, 0)["amount"] = 2
	_refuse(amount, "skills[0].steps[0].amount", "amount on a convert")
	var board: Dictionary = _base()
	_st(board, 1, 1)["board"] = "enemy"
	_refuse(board, "skills[1].steps[1].board", "board on a strike")


func test_missing_required_step_key_is_refused() -> void:
	var d: Dictionary = _base()
	_st(d, 0, 0).erase("to")
	_refuse(d, "skills[0].steps[0].to", "a convert with no target mark")


func test_convert_to_fuse_needs_turns() -> void:
	var with_turns: Dictionary = _base()
	_sk(with_turns, 0)["steps"] = [_fuse_step(3)]
	_accept(with_turns, "Fuse 3")
	var without: Dictionary = _base()
	var step: Dictionary = _fuse_step(3)
	step.erase("turns")
	_sk(without, 0)["steps"] = [step]
	_refuse(without, "skills[0].steps[0].turns", "a Fuse with no count")


func test_convert_to_skull_refuses_turns_and_stone_may_take_them() -> void:
	var skull: Dictionary = _base()
	_st(skull, 0, 0)["to"] = "skull"
	_st(skull, 0, 0)["turns"] = 2
	_refuse(skull, "skills[0].steps[0].turns", "a Skull has no count")
	var stone: Dictionary = _base()
	_st(stone, 0, 0)["turns"] = 2
	_accept(stone, "Stone 2 is allowed")


func test_turns_of_1_is_accepted_and_0_is_refused() -> void:
	var one: Dictionary = _base()
	_st(one, 0, 0)["turns"] = 1
	_accept(one, "turns 1")
	var zero: Dictionary = _base()
	_st(zero, 0, 0)["turns"] = 0
	_refuse(zero, "skills[0].steps[0].turns", "turns 0")


func test_convert_to_an_unknown_mark_is_refused() -> void:
	var d: Dictionary = _base()
	_st(d, 0, 0)["to"] = "fog"
	_refuse(d, "skills[0].steps[0].to", "convert to fog is not in the table")


func test_strike_amount_of_0_is_accepted_and_minus_1_is_refused() -> void:
	var zero: Dictionary = _base()
	_st(zero, 1, 1)["amount"] = 0
	_accept(zero, "Strike 0, as Rubble writes it")
	var neg: Dictionary = _base()
	_st(neg, 1, 1)["amount"] = -1
	_refuse(neg, "skills[1].steps[1].amount", "Strike -1")


func test_verbs_refuse_a_board_or_target_the_table_does_not_give_them() -> void:
	var harvest: Dictionary = _base()
	_st(harvest, 3, 0)["board"] = "enemy"
	_refuse(harvest, "skills[3].steps[0].board", "Harvest on the enemy board")
	var shatter: Dictionary = _base()
	_st(shatter, 1, 0)["board"] = "own"
	_refuse(shatter, "skills[1].steps[0].board", "Shatter on the own board")
	var guard: Dictionary = _base()
	_st(guard, 2, 0)["target"] = "enemy"
	_refuse(guard, "skills[2].steps[0].target", "Guard on the enemy")
	var strike: Dictionary = _base()
	_st(strike, 1, 1)["target"] = "self"
	_refuse(strike, "skills[1].steps[1].target", "Strike on yourself")
	var extra: Dictionary = _base()
	_st(extra, 3, 1)["target"] = "enemy"
	_refuse(extra, "skills[3].steps[1].target", "Extra turn on the enemy")


func test_riposte_needs_turns_of_1_or_more() -> void:
	var one: Dictionary = _base()
	_sk(one, 2)["steps"] = [{"verb": "riposte", "target": "self", "turns": 1}]
	_accept(one, "Riposte lasting 1")
	var zero: Dictionary = _base()
	_sk(zero, 2)["steps"] = [{"verb": "riposte", "target": "self", "turns": 0}]
	_refuse(zero, "skills[2].steps[0].turns", "Riposte lasting 0")
	var missing: Dictionary = _base()
	_sk(missing, 2)["steps"] = [{"verb": "riposte", "target": "self"}]
	_refuse(missing, "skills[2].steps[0].turns", "Riposte with no turns")


func test_daze_turns_are_optional_and_1_or_more() -> void:
	var plain: Dictionary = _base()
	_sk(plain, 2)["steps"] = [{"verb": "daze", "target": "enemy"}]
	_accept(plain, "Daze with the default length")
	var zero: Dictionary = _base()
	_sk(zero, 2)["steps"] = [{"verb": "daze", "target": "enemy", "turns": 0}]
	_refuse(zero, "skills[2].steps[0].turns", "Daze for 0 turns")


func test_reset_thaw_takes_either_board() -> void:
	var own: Dictionary = _base()
	_passive(own)["steps"] = [{"verb": "reset_thaw", "board": "own"}]
	_accept(own, "reset_thaw on the own board")
	var bad: Dictionary = _base()
	_passive(bad)["steps"] = [{"verb": "reset_thaw", "board": "both"}]
	_refuse(bad, "passive.steps[0].board", "reset_thaw on a board that is not own or enemy")


# --- areas ----------------------------------------------------------------------------------------------------------------------

func test_unknown_area_kind_is_refused() -> void:
	var d: Dictionary = _base()
	_area(d, 0, 0)["kind"] = "ring"
	_refuse(d, "skills[0].steps[0].area.kind", "an area kind with no row")


func test_colour_area_needs_a_colour_and_mark_area_needs_a_mark() -> void:
	var colour: Dictionary = _base()
	_area(colour, 3, 0).erase("colour")
	_refuse(colour, "skills[3].steps[0].area.colour", "a colour area with no colour")
	var mark: Dictionary = _base()
	_area(mark, 1, 0).erase("mark")
	_refuse(mark, "skills[1].steps[0].area.mark", "a mark area with no mark")


func test_area_colour_and_mark_names_are_checked() -> void:
	var colour: Dictionary = _base()
	_area(colour, 3, 0)["colour"] = "purple"
	_refuse(colour, "skills[3].steps[0].area.colour", "purple is not a gem colour")
	var skull: Dictionary = _base()
	_area(skull, 3, 0)["colour"] = "skull"
	_accept(skull, "skull is a gem colour")
	var mark: Dictionary = _base()
	_area(mark, 1, 0)["mark"] = "crack"
	_refuse(mark, "skills[1].steps[0].area.mark", "crack is not a mark")


func test_anchored_area_takes_an_optional_colour_but_not_a_mark_key() -> void:
	var colour: Dictionary = _base()
	_area(colour, 0, 0)["colour"] = "red"
	_accept(colour, "a pattern area with a colour filter")
	var mark: Dictionary = _base()
	_area(mark, 0, 0)["mark"] = "stone"
	_refuse(mark, "skills[0].steps[0].area.mark", "a pattern area has no mark key")


# --- riders ----------------------------------------------------------------------------------------------------------------------

func test_per_of_1_is_accepted_and_0_is_refused() -> void:
	var one: Dictionary = _base()
	_rd(one, 0, 0, 0)["per"] = 1
	_accept(one, "per 1")
	var zero: Dictionary = _base()
	_rd(zero, 0, 0, 0)["per"] = 0
	_refuse(zero, "skills[0].steps[0].riders[0].per", "per 0")
	var frac: Dictionary = _base()
	_rd(frac, 0, 0, 0)["per"] = 1.5
	_refuse(frac, "skills[0].steps[0].riders[0].per", "per 1.5")
	var whole: Dictionary = _base()
	_rd(whole, 0, 0, 0)["per"] = 10.0
	_accept(whole, "per 10.0 reads as 10")


func test_rider_amount_of_1_is_accepted_and_0_is_refused() -> void:
	var zero: Dictionary = _base()
	_rd(zero, 0, 0, 0)["amount"] = 0
	_refuse(zero, "skills[0].steps[0].riders[0].amount", "rider amount 0")
	var hold: Dictionary = _base()
	_rd(hold, 3, 1, 0)["amount"] = 0
	_refuse(hold, "skills[3].steps[1].riders[0].amount", "Hold 0")


func test_rider_kind_unknown_or_missing_is_refused() -> void:
	var unknown: Dictionary = _base()
	_rd(unknown, 0, 0, 0)["kind"] = "per_mark"
	_refuse(unknown, "skills[0].steps[0].riders[0].kind", "a rider kind with no row yet")
	var missing: Dictionary = _base()
	_rd(missing, 0, 0, 0).erase("kind")
	_refuse(missing, "skills[0].steps[0].riders[0].kind", "a rider with no kind")


func test_rider_colour_must_be_a_mana_colour() -> void:
	var d: Dictionary = _base()
	_rd(d, 0, 0, 0)["colour"] = "skull"
	_refuse(d, "skills[0].steps[0].riders[0].colour", "a rider that counts skull mana")


func test_per_held_without_adds_is_refused_and_hold_with_adds_is_refused() -> void:
	var per: Dictionary = _base()
	_rd(per, 0, 0, 0).erase("adds")
	_refuse(per, "skills[0].steps[0].riders[0].adds", "per_held with no adds")
	var hold: Dictionary = _base()
	_rd(hold, 3, 1, 0)["adds"] = "amount"
	_refuse(hold, "skills[3].steps[1].riders[0].adds", "Hold has no adds")


func test_rider_adds_name_that_is_not_in_the_list_is_refused() -> void:
	var d: Dictionary = _base()
	_rd(d, 0, 0, 0)["adds"] = "damage"
	_refuse(d, "skills[0].steps[0].riders[0].adds", "adds damage")


func test_each_rider_needs_an_earlier_step_with_an_area() -> void:
	var d: Dictionary = _base()
	_sk(d, 1)["steps"] = [_st(d, 1, 1)]
	_refuse(d, "skills[1].steps[0].riders[0].kind", "Rubble's strike with no shatter before it")


func test_adds_amount_fits_only_strike_and_guard() -> void:
	var on_convert: Dictionary = _base()
	_rd(on_convert, 0, 0, 0)["adds"] = "amount"
	_refuse(on_convert, "skills[0].steps[0].riders[0].adds", "amount added to a convert")
	var on_guard: Dictionary = _base()
	_accept(on_guard, "Bulwark's per_held adds to a guard amount")


func test_adds_cells_fits_only_a_pattern_area_on_a_column_pattern() -> void:
	var row_class: Dictionary = _base()
	row_class["pattern"] = {"kind": "row"}
	_refuse(row_class, "skills[0].steps[0].riders[0].adds", "a row Pattern takes no extra cells")
	var cell_area: Dictionary = _base()
	_area(cell_area, 0, 0)["kind"] = "cell"
	_refuse(cell_area, "skills[0].steps[0].riders[0].adds", "a cell area takes no extra cells")


func test_r1_adds_turns_needs_the_step_to_write_turns() -> void:
	var without: Dictionary = _base()
	_rd(without, 0, 0, 0)["adds"] = "turns"
	_refuse(without, "skills[0].steps[0].riders[0].adds", "a rider adds turns to a convert that writes none")
	var with_turns: Dictionary = _base()
	_rd(with_turns, 0, 0, 0)["adds"] = "turns"
	_st(with_turns, 0, 0)["turns"] = 2
	_accept(with_turns, "the same rider once the convert writes turns")


func test_adds_turns_fits_riposte_but_not_strike_or_a_skull_convert() -> void:
	var riposte: Dictionary = _base()
	_sk(riposte, 2)["steps"] = [{"verb": "riposte", "target": "self", "turns": 2,
		"riders": [{"kind": "per_held", "colour": "yellow", "per": 5, "adds": "turns", "amount": 1}]}]
	_accept(riposte, "Lasts +1 per 5 yellow on a riposte that writes turns")
	var strike: Dictionary = _base()
	_rd(strike, 1, 1, 0)["adds"] = "turns"
	_refuse(strike, "skills[1].steps[1].riders[0].adds", "turns added to a strike")
	var skull: Dictionary = _base()
	_st(skull, 0, 0)["to"] = "skull"
	_rd(skull, 0, 0, 0)["adds"] = "turns"
	_refuse(skull, "skills[0].steps[0].riders[0].adds", "turns added to a convert to skull")


# --- helpers -----------------------------------------------------------------------------------------------------------------------

func _refuse(d: Dictionary, path: String, what: String) -> void:
	var got: String = ClassLoader.validate(d)
	check(got.begins_with(path + ":"), "%s should be refused with an error starting '%s:' (got '%s')" % [what, path, got])


func _accept(d: Dictionary, what: String) -> void:
	eq(ClassLoader.validate(d), "", "%s should be accepted" % what)


func _pattern(d: Dictionary) -> Dictionary:
	var p: Dictionary = d["pattern"]
	return p


func _passive(d: Dictionary) -> Dictionary:
	var p: Dictionary = d["passive"]
	return p


func _sk(d: Dictionary, i: int) -> Dictionary:
	var list: Array = d["skills"]
	var s: Dictionary = list[i]
	return s


func _cost(d: Dictionary, i: int) -> Dictionary:
	var c: Dictionary = _sk(d, i)["cost"]
	return c


func _st(d: Dictionary, i: int, j: int) -> Dictionary:
	var list: Array = _sk(d, i)["steps"]
	var s: Dictionary = list[j]
	return s


func _area(d: Dictionary, i: int, j: int) -> Dictionary:
	var a: Dictionary = _st(d, i, j)["area"]
	return a


func _rd(d: Dictionary, i: int, j: int, k: int) -> Dictionary:
	var list: Array = _st(d, i, j)["riders"]
	var r: Dictionary = list[k]
	return r


func _fuse_step(turns: int) -> Dictionary:
	return {"verb": "convert", "board": "enemy", "area": {"kind": "cell"}, "to": "fuse", "turns": turns}


## A valid class shaped like Mason: Wall (anchored, a per_held rider), Rubble (an each rider),
## Bulwark (a guard rider) and Quarry (a hold rider). Every test breaks one thing in a fresh copy.
func _base() -> Dictionary:
	return {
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
