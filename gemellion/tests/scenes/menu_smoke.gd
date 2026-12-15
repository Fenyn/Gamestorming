extends Node
## Scene smoke for the menu screens. Tests drive the screens through their buttons' signals and
## their public methods; no input event is pushed. Run:
##   godot --headless --path gemellion res://tests/scenes/menu_smoke.tscn
## It prints `N checks, M failures` and `SPIKE RESULT: PASS` or `SPIKE RESULT: FAIL <n>`, then quits.

const SETUP: PackedScene = preload("res://scenes/menu/setup.tscn")
const SETTINGS: PackedScene = preload("res://scenes/menu/settings.tscn")
const Seat = preload("res://scripts/menu/setup_seat.gd")
const SettingsStore = preload("res://scripts/menu/settings_store.gd")
const SkillCard = preload("res://scripts/ui/skill_card.gd")

const MASON: StringName = &"mason"
const FENCER: StringName = &"fencer"

var checks: int = 0
var failures: Array[String] = []


func _ready() -> void:
	var names: Array[String] = []
	for m: Dictionary in get_script().get_script_method_list():
		var n: String = str(m["name"])
		if n.begins_with("test_"):
			names.append(n)
	for n: String in names:
		await call(n)
	print("%d checks, %d failures" % [checks, failures.size()])
	for f: String in failures:
		print("FAIL ", f)
	if failures.is_empty():
		print("SPIKE RESULT: PASS")
	else:
		print("SPIKE RESULT: FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


# --- helpers -----------------------------------------------------------------------------------

func eq(actual: Variant, expected: Variant, msg: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


## Session as a fresh launch leaves it: Mason as Player on the left, Fencer as Computer on the right.
func reset_session() -> void:
	var ids: Array[StringName] = [MASON, FENCER]
	var who: Array[StringName] = [Session.HUMAN, Session.AI]
	Session.class_ids = ids
	Session.players = who
	Session.seed_value = 0


func setup_screen() -> Control:
	reset_session()
	var s: Control = SETUP.instantiate()
	add_child(s)
	return s


func seat(s: Control, side: String) -> Seat:
	return s.get_node("Seat" + side)


func press(s: Control, path: String) -> void:
	var b: Button = s.get_node(path)
	b.pressed.emit()


func seed_field(s: Control) -> LineEdit:
	return s.get_node("Seed")


# --- class arrows ------------------------------------------------------------------------------

## Bug: the arrows are not wired to the real roster, so the seat never leaves its first class.
func test_next_arrow_shows_the_second_class_then_wraps_to_the_first() -> void:
	var s: Control = setup_screen()
	var left: Seat = seat(s, "Left")
	eq(left.class_id(), MASON, "the left seat starts on Mason")
	press(s, "SeatLeft/Next")
	eq(left.class_id(), FENCER, "Next moves from Mason to Fencer")
	press(s, "SeatLeft/Next")
	eq(left.class_id(), MASON, "Next from the last class wraps to the first")
	s.free()


## Bug: Prev steps the same way as Next, or does not wrap below the first class. Three entries tell
## the two directions apart; the roster holds two.
func test_arrows_step_one_place_each_way_and_wrap_at_both_ends() -> void:
	var s: Control = setup_screen()
	var left: Seat = seat(s, "Left")
	left.roster = [MASON, FENCER, MASON]
	left.select_class(MASON)
	eq(left.roster_index, 0, "the walk starts at index 0")
	press(s, "SeatLeft/Next")
	eq(left.roster_index, 1, "Next: 0 to 1")
	press(s, "SeatLeft/Next")
	eq(left.roster_index, 2, "Next: 1 to 2")
	press(s, "SeatLeft/Next")
	eq(left.roster_index, 0, "Next from the last index wraps to 0")
	press(s, "SeatLeft/Prev")
	eq(left.roster_index, 2, "Prev from index 0 wraps to the last")
	press(s, "SeatLeft/Prev")
	eq(left.roster_index, 1, "Prev: 2 to 1")
	s.free()


## Bug: the two seats share one class index.
func test_stepping_one_seat_leaves_the_other_seat_alone() -> void:
	var s: Control = setup_screen()
	press(s, "SeatLeft/Next")
	eq(seat(s, "Left").class_id(), FENCER, "the left seat moved to Fencer")
	eq(seat(s, "Right").class_id(), FENCER, "the right seat is still on Fencer")
	press(s, "SeatRight/Next")
	eq(seat(s, "Left").class_id(), FENCER, "the left seat did not follow the right seat to Mason")
	eq(seat(s, "Right").class_id(), MASON, "the right seat wrapped to Mason")
	s.free()


# --- Start -------------------------------------------------------------------------------------

## Bug: Start writes the default choice, or one seat's value to both seats, or drops the seed.
func test_start_writes_the_chosen_classes_players_and_seed() -> void:
	var s: Control = setup_screen()
	press(s, "SeatLeft/Next")
	press(s, "SeatRight/Next")
	seat(s, "Left").set_player(Session.RANDOM)
	seat(s, "Right").set_player(Session.HUMAN)
	seed_field(s).text = "4242"
	eq(s.commit(), true, "a valid choice is accepted")
	eq(Session.class_ids, [FENCER, MASON] as Array[StringName], "the left seat chose Fencer and the right Mason")
	eq(Session.players, [Session.RANDOM, Session.HUMAN] as Array[StringName], "left plays as Computer (random), right as Player")
	eq(Session.seed_value, 4242, "the typed seed is the duel seed")
	s.free()


## Bug: an empty field writes junk, or leaves the last seed in place so every duel repeats.
func test_empty_seed_writes_zero_over_an_older_seed() -> void:
	var s: Control = setup_screen()
	Session.seed_value = 77
	eq(s.commit(), true, "an empty seed is accepted")
	eq(Session.seed_value, 0, "an empty seed is written as 0")
	s.free()


## Bug: a seed at the digit limit is refused, or one past it is cut or wrapped to a wrong number.
func test_seed_of_fifteen_digits_is_accepted_and_sixteen_is_refused() -> void:
	var s: Control = setup_screen()
	seed_field(s).text = "123456789012345"
	eq(s.commit(), true, "15 digits are accepted")
	eq(Session.seed_value, 123456789012345, "all 15 digits are kept")
	eq(s.parse_seed("1234567890123456"), -1, "16 digits are refused (the field itself stops at 15)")
	s.free()


## Bug: junk in the seed field crashes, or is half-parsed ("12x" as 12, "-5" as 5), or still
## overwrites the classes and players.
func test_junk_seed_is_refused_and_leaves_session_unchanged() -> void:
	var s: Control = setup_screen()
	var kept: Array[StringName] = [FENCER, FENCER]
	var who: Array[StringName] = [Session.RANDOM, Session.RANDOM]
	Session.class_ids = kept
	Session.players = who
	Session.seed_value = 77
	seed_field(s).text = "12x"
	eq(s.commit(), false, "12x is refused")
	seed_field(s).text = "-5"
	eq(s.commit(), false, "-5 is refused")
	seed_field(s).text = "1.5"
	eq(s.commit(), false, "1.5 is refused")
	seed_field(s).text = "abc"
	eq(s.commit(), false, "abc is refused")
	eq(Session.seed_value, 77, "the seed is unchanged after four refusals")
	eq(Session.class_ids, [FENCER, FENCER] as Array[StringName], "the classes are unchanged")
	eq(Session.players, [Session.RANDOM, Session.RANDOM] as Array[StringName], "the players are unchanged")
	s.free()


## Bug: the screen forbids, or silently swaps, the same class in both seats.
func test_same_class_in_both_seats_is_accepted() -> void:
	var s: Control = setup_screen()
	press(s, "SeatRight/Next")
	eq(seat(s, "Right").class_id(), MASON, "the right seat now shows Mason")
	eq(s.commit(), true, "Mason against Mason is accepted")
	eq(Session.class_ids, [MASON, MASON] as Array[StringName], "both seats are Mason")
	s.free()


## Bug: letters typed into the seed field stay there.
func test_typing_letters_in_the_seed_field_keeps_only_the_digits() -> void:
	var s: Control = setup_screen()
	var field: LineEdit = seed_field(s)
	field.text = "1a2"
	field.text_changed.emit("1a2")
	eq(field.text, "12", "the letter is removed")
	s.free()


# --- skill card --------------------------------------------------------------------------------

func skill_card(s: Control) -> SkillCard:
	return s.get_node("SkillCard")


## Bug: the card shows another skill's text, live numbers with no seat behind them, or the keyword
## rules at rest. Mason's Bulwark (slot 2): "Guard 8. Per 5 yellow held: +1." uses Guard, then Per held.
func test_hovering_a_skill_shows_its_card_with_no_live_numbers_and_rules_only_on_alt() -> void:
	var s: Control = setup_screen()
	var button: Button = s.get_node("SeatLeft/Skill2")
	button.mouse_entered.emit()
	var c: SkillCard = skill_card(s)
	eq(c.visible, true, "the card shows while Bulwark is hovered")
	eq(c.body_text(), "Guard 8. Per 5 yellow held: +1.", "the body is Bulwark's text")
	eq(c.outcome_count(), 0, "no seat holds mana here, so no outcome chips")
	eq(c.keys_visible(), false, "the keyword rules wait for Alt")
	s.on_alt(true)
	eq(c.key_names(), ["Guard", "Per held"] as Array[String], "Alt shows Guard, then Per held")
	eq(c.keys_visible(), true, "the keyword box is open")
	s.on_alt(false)
	eq(c.keys_visible(), false, "letting go of Alt closes it")
	button.mouse_exited.emit()
	eq(c.visible, false, "the card hides when the mouse leaves")
	s.free()


## Bug: the keyword box opens over the Start button or off the screen.
func test_setup_keyword_box_opens_below_the_card_inside_the_screen() -> void:
	var s: Control = setup_screen()
	var button: Button = s.get_node("SeatLeft/Skill0")
	button.mouse_entered.emit()
	s.on_alt(true)
	var c: SkillCard = skill_card(s)
	var keys: Control = c.get_node("Keys")
	var rect: Rect2 = Rect2(keys.global_position, keys.size)
	eq(rect.position.y >= c.position.y + c.size.y, true, "the box %s starts below the card" % str(rect))
	eq(rect.end.y <= 360.0, true, "the box %s ends inside the screen" % str(rect))
	s.free()


# --- settings ----------------------------------------------------------------------------------

func temp_path() -> String:
	return OS.get_temp_dir().path_join("gemellion_menu_smoke_settings.cfg")


## Bug: a value is lost or changed on the way through the file.
func test_settings_saved_to_a_file_load_back_the_same() -> void:
	var path: String = temp_path()
	eq(SettingsStore.save_to(path, {"fullscreen": true, "scale": 4}), true, "the file was written")
	var back: Dictionary = SettingsStore.load_from(path)
	eq(back["fullscreen"], true, "fullscreen came back on")
	eq(back["scale"], 4, "the 4x window size came back")
	SettingsStore.save_to(path, {"fullscreen": false, "scale": 3})
	var again: Dictionary = SettingsStore.load_from(path)
	eq(again["fullscreen"], false, "a second save turned fullscreen off")
	eq(again["scale"], 3, "a second save changed the size to 3x")
	DirAccess.remove_absolute(path)


## Bug: a hand-edited or old file with a size that is not 2x, 3x or 4x sets a window of that size.
func test_settings_file_with_an_unlisted_size_loads_the_default_size() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"fullscreen": true, "scale": 7})
	var back: Dictionary = SettingsStore.load_from(path)
	eq(back["scale"], 2, "7x is not offered, so the size falls back to 2x")
	eq(back["fullscreen"], true, "the valid key in the same file is kept")
	DirAccess.remove_absolute(path)


## Bug: a missing file crashes the title screen on first launch.
func test_missing_settings_file_loads_windowed_at_2x() -> void:
	var back: Dictionary = SettingsStore.load_from(temp_path() + ".missing")
	eq(back["fullscreen"], false, "no file: windowed")
	eq(back["scale"], 2, "no file: 2x")


## Bug: the Animation choice is lost on the way through the file, or one choice is saved as another.
func test_animation_setting_saved_to_a_file_loads_back_the_same() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"fullscreen": false, "scale": 2, "animation": "off"})
	eq(SettingsStore.load_from(path)["animation"], "off", "Off came back")
	SettingsStore.save_to(path, {"fullscreen": false, "scale": 2, "animation": "fast"})
	eq(SettingsStore.load_from(path)["animation"], "fast", "Fast came back")
	DirAccess.remove_absolute(path)


## Bug: a hand-edited file with an Animation value that is not offered, or a file from before the
## setting existed, loads as no animation or crashes the duel.
func test_animation_setting_missing_or_unlisted_loads_normal() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"fullscreen": true, "scale": 3, "animation": "slow"})
	var back: Dictionary = SettingsStore.load_from(path)
	eq(back["animation"], "normal", "slow is not offered, so Normal")
	eq(back["scale"], 3, "the valid keys in the same file are kept")
	eq(SettingsStore.load_from(path + ".missing")["animation"], "normal", "no file: Normal")
	DirAccess.remove_absolute(path)


## Bug: the Animation option reports the wrong entry, or does not save the other keys beside it.
func test_animation_option_reports_the_picked_entry() -> void:
	var s: Control = SETTINGS.instantiate()
	s.dev = true
	add_child(s)
	var option: OptionButton = s.get_node("Animation")
	eq(option.get_item_text(0) + "/" + option.get_item_text(1) + "/" + option.get_item_text(2), "Normal/Fast/Off", "the entries read Normal, Fast, Off")
	option.select(2)
	option.item_selected.emit(2)
	eq(s.current()["animation"], "off", "the third entry is Off")
	option.select(1)
	option.item_selected.emit(1)
	eq(s.current()["animation"], "fast", "the second entry is Fast")
	s.free()


## Bug: Window size stays open under Fullscreen, or stays shut after Fullscreen is turned off.
func test_window_size_is_shut_while_fullscreen_is_on() -> void:
	var s: Control = SETTINGS.instantiate()
	s.dev = true
	add_child(s)
	var full: CheckBox = s.get_node("Fullscreen")
	var size: OptionButton = s.get_node("Size")
	eq(size.disabled, false, "windowed: the size can be changed")
	full.button_pressed = true
	eq(size.disabled, true, "fullscreen on: the size is shut")
	full.button_pressed = false
	eq(size.disabled, false, "fullscreen off: the size opens again")
	s.free()


## Bug: a volume is lost on the way through the file, or Music and Sound swap.
func test_volume_settings_saved_to_a_file_load_back_the_same() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"music": 3, "sound": 0})
	var back: Dictionary = SettingsStore.load_from(path)
	eq(back["music"], 3, "Music 3 came back")
	eq(back["sound"], 0, "Sound 0 (muted) came back")
	SettingsStore.save_to(path, {"music": 0, "sound": 10})
	var again: Dictionary = SettingsStore.load_from(path)
	eq(again["music"], 0, "Music 0 came back")
	eq(again["sound"], 10, "Sound 10 came back")
	DirAccess.remove_absolute(path)


## Bug: a hand-edited volume of 11 or -1 sets a bus above full or below nothing; a file from before the
## setting existed loads silent.
func test_volume_outside_0_to_10_or_missing_loads_the_default_7_and_8() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"music": 11, "sound": -1})
	var back: Dictionary = SettingsStore.load_from(path)
	eq(back["music"], 7, "Music 11 is past 10, so the default 7")
	eq(back["sound"], 8, "Sound -1 is below 0, so the default 8")
	var missing: Dictionary = SettingsStore.load_from(path + ".missing")
	eq(missing["music"], 7, "no file: Music 7")
	eq(missing["sound"], 8, "no file: Sound 8")
	DirAccess.remove_absolute(path)


## Bug: the + and - buttons step the wrong row, step by more than one, or run past 0 or 10.
func test_volume_buttons_step_by_one_and_stop_at_0_and_10() -> void:
	var s: Control = SETTINGS.instantiate()
	s.dev = true
	add_child(s)
	press(s, "MusicUp")
	eq(s.current()["music"], 8, "Music + from the default 7 gives 8")
	eq(s.current()["sound"], 8, "Sound is untouched")
	press(s, "MusicUp")
	press(s, "MusicUp")
	press(s, "MusicUp")
	eq(s.current()["music"], 10, "Music reaches 10")
	eq(s.get_node("MusicValue").text, "10", "the row shows 10")
	for i: int in range(11):
		press(s, "MusicDown")
	eq(s.current()["music"], 0, "Music reaches 0 and stays there")
	press(s, "SoundDown")
	eq(s.current()["sound"], 7, "Sound - from the default 8 gives 7")
	eq(s.current()["music"], 0, "Music is untouched")
	s.free()


## Bug: a step is shown but not saved, or saved but the bus level does not follow.
func test_a_volume_step_is_saved_and_sets_the_bus() -> void:
	var path: String = temp_path()
	SettingsStore.save_to(path, {"music": 7, "sound": 8})
	var s: Control = SETTINGS.instantiate()
	s.path = path
	add_child(s)
	press(s, "MusicDown")
	eq(SettingsStore.load_from(path)["music"], 6, "Music 6 was saved")
	var bus: int = AudioServer.get_bus_index("Music")
	eq(snappedf(AudioServer.get_bus_volume_db(bus), 0.01), -4.44, "Music 6 is 0.6 of full amplitude, -4.44 dB")
	for i: int in range(6):
		press(s, "MusicDown")
	eq(AudioServer.is_bus_mute(bus), true, "Music at 0 is muted")
	s.free()
	SettingsStore.apply_audio(SettingsStore.defaults())
	DirAccess.remove_absolute(path)


## Bug: picking 4x in the option reports another size.
func test_window_size_option_reports_the_picked_size() -> void:
	var s: Control = SETTINGS.instantiate()
	s.dev = true
	add_child(s)
	var size: OptionButton = s.get_node("Size")
	size.select(2)
	size.item_selected.emit(2)
	eq(s.current()["scale"], 4, "the third entry is 4x")
	size.select(1)
	size.item_selected.emit(1)
	eq(s.current()["scale"], 3, "the second entry is 3x")
	s.free()
