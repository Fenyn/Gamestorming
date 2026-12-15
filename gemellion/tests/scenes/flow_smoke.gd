extends Node
## Walks the real scenes the way a player does: title, setup, duel, pause, title, setup, a computer
## duel. It calls buttons' `pressed` and the duel screen's handlers and pushes no input event. The
## scene opened by the command is only a launcher: it starts a runner under the root, which survives
## the scene changes, then changes to the title scene. Run:
##   godot --headless --path gemellion res://tests/scenes/flow_smoke.tscn
## It prints `N checks, M failures` and `SPIKE RESULT: PASS` or `SPIKE RESULT: FAIL <n>`.

const SettingsStore = preload("res://scripts/menu/settings_store.gd")

const WAIT_STEP: float = 0.05
const SCENE_WAIT: float = 10.0
const COMPUTER_WAIT: float = 30.0
const AUTO_WAIT: float = 90.0
const LEFT: int = MOUSE_BUTTON_LEFT

var checks: int = 0
var failures: Array[String] = []


func _ready() -> void:
	if not has_meta("flow_runner"):
		var runner: Node = Node.new()
		runner.set_script(get_script())
		runner.name = "FlowRunner"
		runner.set_meta("flow_runner", true)
		get_tree().root.add_child.call_deferred(runner)
		Session.goto.call_deferred(Session.TITLE_SCENE)
		return
	await _run()
	print("%d checks, %d failures" % [checks, failures.size()])
	for f: String in failures:
		print("FAIL ", f)
	if failures.is_empty():
		print("SPIKE RESULT: PASS")
	else:
		print("SPIKE RESULT: FAIL ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)


func eq(actual: Variant, expected: Variant, msg: String) -> void:
	checks += 1
	if actual != expected:
		failures.append("%s (expected %s, got %s)" % [msg, str(expected), str(actual)])


func is_true(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


## Waits for the scene at `path` to be the current scene. False, with a failure noted, after `SCENE_WAIT`.
func wait_for_scene(path: String) -> bool:
	var waited: float = 0.0
	while waited <= SCENE_WAIT:
		var cur: Node = get_tree().current_scene
		if cur != null and cur.scene_file_path == path and cur.is_node_ready():
			return true
		await get_tree().create_timer(WAIT_STEP).timeout
		waited += WAIT_STEP
	is_true(false, "the scene %s did not open within %d s" % [path, int(SCENE_WAIT)])
	return false


func press(scene: Node, path: String) -> void:
	var b: Button = scene.get_node(path)
	b.pressed.emit()


## The duel scenes read the Animation setting from the real settings file, so the walk runs with Fast
## and puts the file back as it found it.
func _run() -> void:
	var had_file: bool = FileAccess.file_exists(SettingsStore.PATH)
	var kept: PackedByteArray = FileAccess.get_file_as_bytes(SettingsStore.PATH) if had_file else PackedByteArray()
	SettingsStore.save_to(SettingsStore.PATH, {"fullscreen": false, "scale": 2, "animation": "fast"})
	await _walk()
	if had_file:
		var file: FileAccess = FileAccess.open(SettingsStore.PATH, FileAccess.WRITE)
		file.store_buffer(kept)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SettingsStore.PATH))


func _walk() -> void:
	# Title, then Duel leads to setup.
	if not await wait_for_scene(Session.TITLE_SCENE):
		return
	press(get_tree().current_scene, "Duel")
	if not await wait_for_scene(Session.SETUP_SCENE):
		return

	# Setup with the defaults, then Start leads to the duel.
	var setup: Node = get_tree().current_scene
	var left: Node = setup.get_node("SeatLeft")
	var right: Node = setup.get_node("SeatRight")
	eq([left.class_id(), right.class_id()], [&"mason", &"fencer"], "setup opens with Mason on the left and Fencer on the right")
	eq([left.player(), right.player()], [Session.HUMAN, Session.AI], "setup opens with Player on the left and Computer on the right")
	press(setup, "Start")
	if not await wait_for_scene(Session.DUEL_SCENE):
		return
	var duel: Node = get_tree().current_scene
	eq([duel.defs[0].id, duel.defs[1].id], [&"mason", &"fencer"], "the duel has Mason on the left and Fencer on the right")
	eq(duel.kinds, [Session.HUMAN, Session.AI] as Array[StringName], "the left seat is a player and the right seat the computer")
	is_true(Session.seed_value != 0, "a seed was picked and written to Session")
	eq(duel.seed_value, Session.seed_value, "the duel plays the seed Session holds")

	# A human swap through the click handler, answered by the computer through the real timer.
	var waited: float = 0.0
	while (duel.referee.active_seat() != 0 or duel.is_busy()) and waited <= COMPUTER_WAIT:
		await get_tree().create_timer(WAIT_STEP).timeout
		waited += WAIT_STEP
	eq(duel.referee.active_seat(), 0, "the player's turn came within %d s (the computer may move first)" % int(COMPUTER_WAIT))
	eq(duel.is_busy(), false, "and the screen is open for input")
	eq(duel.presenter.speed, 2.0, "the Fast setting reached the presenter")
	var before: int = duel.referee.history.size()
	var opt: Dictionary = {}
	for o: Dictionary in duel.referee.options_for(0):
		if Commands.is_swap(o):
			opt = o
			break
	is_true(not opt.is_empty(), "the player has a legal swap")
	duel.on_cell(0, Commands.cell(opt, "a"), LEFT)
	duel.on_cell(0, Commands.cell(opt, "b"), LEFT)
	eq(duel.referee.history.size(), before + 1, "the swap reached the referee")
	# Checked every frame, so the walk catches the computer's answer while it still plays.
	var start: int = Time.get_ticks_msec()
	while duel.referee.history.size() < before + 2 and Time.get_ticks_msec() - start <= int(COMPUTER_WAIT * 1000.0):
		await get_tree().process_frame
	is_true(duel.referee.history.size() >= before + 2, "the computer answered within %d s" % int(COMPUTER_WAIT))
	eq(int(duel.referee.history[before + 1]["seat"]), 1, "the answer came from the computer seat")

	# Escape opens the pause panel over the answer still playing, and Title returns to the title scene
	# mid-play, leaving no node of the duel behind.
	eq(duel.is_busy(), true, "the computer's answer is still playing")
	duel.on_escape()
	var pause: Control = duel.get_node("PausePanel")
	eq(pause.visible, true, "Escape opened the pause panel")
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	press(duel, "PausePanel/Box/Title")
	if not await wait_for_scene(Session.TITLE_SCENE):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	is_true(after <= orphans, "leaving mid-play left no node behind (%d nodes outside the tree, %d before)" % [after, orphans])

	# Second pass: both seats Computer, classes swapped, and the duel plays by itself.
	press(get_tree().current_scene, "Duel")
	if not await wait_for_scene(Session.SETUP_SCENE):
		return
	setup = get_tree().current_scene
	left = setup.get_node("SeatLeft")
	right = setup.get_node("SeatRight")
	left.select_class(&"fencer")
	right.select_class(&"mason")
	left.set_player(Session.AI)
	right.set_player(Session.AI)
	press(setup, "Start")
	if not await wait_for_scene(Session.DUEL_SCENE):
		return
	duel = get_tree().current_scene
	eq([duel.defs[0].id, duel.defs[1].id], [&"fencer", &"mason"], "the second duel has Fencer on the left and Mason on the right")
	eq(duel.kinds, [Session.AI, Session.AI] as Array[StringName], "both seats are the computer")
	waited = 0.0
	while duel.referee.history.size() < 10 and not duel.referee.is_over() and waited <= AUTO_WAIT:
		await get_tree().create_timer(WAIT_STEP).timeout
		waited += WAIT_STEP
	is_true(duel.referee.history.size() >= 10 or duel.referee.is_over(), "the computers played ten commands within %d s (played %d)" % [int(AUTO_WAIT), duel.referee.history.size()])
	# Stop between two plays, so no animation is half drawn when the walk ends.
	var timer: Timer = duel.get_node("ComputerTimer")
	waited = 0.0
	while not (duel.is_at_rest() and duel.referee.active_seat() >= 0) and waited <= COMPUTER_WAIT:
		await get_tree().create_timer(WAIT_STEP).timeout
		waited += WAIT_STEP
	timer.stop()
	duel.set_process(false)
