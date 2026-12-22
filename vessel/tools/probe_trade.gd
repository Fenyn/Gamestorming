extends SceneTree
## Milestone 3 smoke run of main.tscn, off-screen and unfocused: courtyard, garden, well, hatches,
## desk and letter screens, the Tonic line, the water bath and bellows. Prints checks, saves shots.
## Run: Godot.exe --path vessel --position -4000,-4000 -s res://tools/probe_trade.gd -- --no-capture --out=<dir>

var _out: String = ""
var _main: Node = null
var _fails: int = 0


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _run() -> void:
	await create_timer(1.0).timeout
	var sim: Object = _main.get("sim")
	var player: Node3D = _main.get_node("%Player") as Node3D
	var interactor: Object = player.get("interactor")
	var hud: Node = _main.get_node("%Hud")
	var hands: Object = sim.get("hands")

	# Courtyard from under the arcade.
	player.global_position = Vector3(8.0, 0.05, 9.5)
	await _look(player, Vector3(8.0, 0.6, 17.0))
	_shot("20_courtyard")

	# Garden bed: aim, then pick by work.
	var bed: Object = sim.call("at", Vector3i(2, 0, 17))
	_check(bed != null and (bed.get("def") as Object).get("id") == &"garden_bed", "garden bed at (2,0,17)")
	player.global_position = Vector3(3.0, 0.05, 15.3)
	await _look(player, Vector3(3.0, 0.3, 17.5))
	_check(interactor.get("target") == bed, "garden bed aimed, got %s" % _name(interactor.get("target")))
	var pick: Object = interactor.get("target_work")
	_check(pick != null, "garden bed has a work")
	_shot("21_garden")
	if pick != null:
		await _begin(interactor, pick, sim, bed, player, 0)
		_shot("21a_garden_work")
		pick.call("primary", true)
		pick.call("primary", false)
		await create_timer(0.2).timeout
		# Leaving a work: look and walking stay off until the camera is back and the keys are let go.
		pick.call("end")
		interactor.set("working", null)
		_check(bool(player.call("is_settling")), "mouse look held off while the camera returns")
		_check(bool(player.get("_hold_moves")), "held movement keys ignored after leaving")
		await create_timer(0.5).timeout
		_check(not bool(player.call("is_settling")), "mouse look back after the camera returns")
		# A bare bed has nothing left to pick, so the view leaves it by itself.
		hands.call("take", 0, int((hands.get("counts") as Array)[0]))
		await _begin(interactor, pick, sim, bed, player, 0)
		_check(interactor.get("working") == pick, "back at the bed")
		while bool(sim.call("harvest", bed, 1)):
			pass
		await create_timer(0.9).timeout
		_check(interactor.get("working") == null and not bool(player.get("locked")), "a bare bed lets go of the view")
		hands.call("take", 1, int((hands.get("counts") as Array)[1]))
		# With both hands full of something else, the bed offers no work at all.
		var full_bed: Object = sim.call("at", Vector3i(4, 0, 17))
		hands.call("add", 0, &"salt", 99)
		hands.call("add", 1, &"wood", 99)
		_check(not bool(pick.call("has_work", sim, full_bed)), "full hands: no work at the bed")
		hands.call("take", 0, 99)
		hands.call("take", 1, 99)
		_check(bool(pick.call("has_work", sim, full_bed)), "empty hands: work at the bed")
	hands.call("take", 0, int((hands.get("counts") as Array)[0]))

	# Well: crank work at the windlass.
	var well: Object = sim.call("at", Vector3i(7, 0, 14))
	player.global_position = Vector3(8.0, 0.05, 12.4)
	await _look(player, Vector3(8.0, 1.0, 15.0))
	_check(interactor.get("target") == well, "well aimed, got %s" % _name(interactor.get("target")))
	_shot("22_well")
	player.global_position = Vector3(10.6, 0.05, 13.4)
	await _look(player, Vector3(8.8, 1.55, 15.0))
	var crank: Object = interactor.get("target_work")
	_check(crank != null, "well has a work")
	if crank != null:
		await _begin(interactor, crank, sim, well, player, 0)
		var a: float = 0.0
		for i: int in 200:
			a += 0.15
			crank.call("motion", Vector2(-sin(a), cos(a)) * 30.0)
			await process_frame
		_shot("22a_well_crank")
		await _end(interactor, crank)
	var drawn: int = int((sim.get("stats") as Dictionary).get("made:water", 0))
	_check(drawn >= 1, "cranking drew water, made %d, work %.2f, out %s" % [drawn, float(well.get("work")), str(well.get("outputs"))])

	# Delivery hatch and an order.
	var dhatch: Object = sim.call("at", Vector3i(0, 0, 4))
	player.global_position = Vector3(3.0, 0.05, 5.0)
	await _look(player, Vector3(0.5, 0.5, 5.0))
	_check(interactor.get("target") == dhatch, "delivery hatch aimed")
	_shot("23_delivery_hatch")
	var desk: Object = sim.call("at", Vector3i(12, 0, 0))
	player.global_position = Vector3(13.0, 0.05, 2.8)
	await _look(player, Vector3(13.0, 0.6, 0.5))
	_check(interactor.get("target") == desk, "order desk aimed")
	_shot("24_order_desk")
	var screen: Object = hud.call("open_screen_for", desk)
	player.call("open_screen")
	await create_timer(0.3).timeout
	_check(screen != null and (screen as Control).visible, "desk screen open")
	_shot("24a_desk_screen")
	screen.call("close")
	await create_timer(0.2).timeout
	_check(not bool(player.get("screen")), "screen closed gives the view back")
	var wood_before: int = int((dhatch.get("stock") as Dictionary).get(&"wood", 0))
	_check(bool(sim.call("order", {&"wood": 5})), "ordered 5 wood")
	sim.call("run_seconds", 21.0)
	_check(int((dhatch.get("stock") as Dictionary).get(&"wood", 0)) == wood_before + 5, "wood arrived")

	# Letters: run past the first letter, read and pin it.
	sim.call("run_seconds", 110.0)
	_check((sim.get("letters") as Array).size() >= 1, "a letter arrived")
	var board: Object = sim.call("at", Vector3i(15, 0, 4))
	player.global_position = Vector3(13.0, 0.05, 4.5)
	await _look(player, Vector3(15.5, 1.2, 4.5))
	_check(interactor.get("target") == board, "letter board aimed")
	_shot("25_letter_board")
	screen = hud.call("open_screen_for", board)
	player.call("open_screen")
	await create_timer(0.3).timeout
	_shot("25a_letters_screen")
	screen.call("close")
	await create_timer(0.2).timeout
	var letter: Object = (sim.get("letters") as Array)[0]
	sim.call("pin", letter)

	# Turning hatch: sell salt by hand, the drum turns, the pinned paper shows.
	var thatch: Object = sim.call("at", Vector3i(15, 0, 6))
	player.global_position = Vector3(13.2, 0.05, 6.5)
	await _look(player, Vector3(15.5, 1.0, 6.5))
	_check(interactor.get("target") == thatch, "turning hatch aimed")
	hands.call("add", 0, &"salt", 5)
	var coin: int = int(sim.get("coin"))
	_check(bool(sim.call("interact", thatch, 0)), "salt sold at the hatch")
	_check(int(sim.get("coin")) == coin and int((letter.get("got") as Dictionary).get(&"salt", 0)) == 5,
		"the pinned letter took the salt")
	await create_timer(0.15).timeout
	_shot("26_turning_hatch")

	await _look(player, Vector3(15.5, 0.6, 8.5))
	_shot("27_contract_crate")

	await _tonic_line(sim, player, interactor)
	print("PROBE %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)


## The layout from test_tonic.gd, plus a calcinator on a water bath on a firebox with bellows.
func _tonic_line(sim: Object, player: Node3D, interactor: Object) -> void:
	sim.set("coin", 3000)
	_check(bool(sim.call("buy_upgrade", &"high_ceiling")), "high ceiling bought")
	await create_timer(0.2).timeout
	var well: Object = sim.call("at", Vector3i(7, 0, 14))
	var mortar: Object = sim.call("place", &"mortar_bench", Vector3i(3, 0, 13), 0)
	var ferm: Object = sim.call("place", &"fermenter", Vector3i(4, 0, 8), 0)
	var lamp: Object = sim.call("place", &"spirit_lamp_2x3", Vector3i(9, 0, 7), 0)
	var al: Object = sim.call("place", &"alembic", Vector3i(9, 1, 7), 0)
	var bottler: Object = sim.call("place", &"bottler", Vector3i(13, 0, 7), 1)
	var cool: Object = sim.call("place", &"tank", Vector3i(6, 0, 5), 1)
	var fb: Object = sim.call("place", &"firebox_2x2", Vector3i(1, 0, 8), 0)
	var bath: Object = sim.call("place", &"water_bath_2x2", Vector3i(1, 1, 8), 0)
	var calc: Object = sim.call("place", &"calcinator", Vector3i(1, 2, 8), 0)
	var bellows: Object = sim.call("place", &"bellows", Vector3i(3, 0, 8), 0)
	for m: Object in [mortar, ferm, lamp, al, bottler, cool, fb, bath, calc, bellows]:
		_check(m != null, "placed")
	if _fails > 0:
		return
	_link(sim, &"glass_pipe", well, 0, ferm, 1)
	_link(sim, &"glass_pipe", ferm, 2, al, 0)
	_link(sim, &"glass_pipe", cool, 0, al, 3)
	_link(sim, &"glass_pipe", al, 4, cool, 1)
	_link(sim, &"glass_pipe", al, 1, bottler, 0)
	(cool.get("tank") as Object).call("add", &"water", 20.0)
	(lamp.get("tank") as Object).call("add", &"spirit_of_wine", 2.0)
	sim.call("set_damper", lamp, 50)
	(bath.get("tank") as Object).call("add", &"water", 4.0)
	fb.set("fuel", &"wood")
	fb.set("fuel_count", 10)
	sim.call("set_damper", fb, 100)
	var hands: Object = sim.get("hands")
	hands.call("add", 0, &"crushed_herb", 4)
	sim.call("interact", ferm, 0)
	hands.call("take", 0, int((hands.get("counts") as Array)[0]))
	sim.call("run_seconds", 30.0)
	print("tonic line: ferm %s %s %.0f C, al %.0f C state %d %s, calc %.0f C, bath %.0f C %.1f" % [
		str(ferm.get("inputs")), str(ferm.get("outputs")), float(ferm.get("temp")),
		float(al.get("temp")), int(al.get("state")), str(al.get("inputs")),
		float(calc.get("temp")), float(bath.get("temp")), float((bath.get("tank") as Object).get("amount"))])
	_check(float(calc.get("temp")) <= 100.5, "bath holds the calcinator at or below 100 C")
	_check(int(sim.call("pump", bellows)) > 0 or float(fb.get("boost_left")) > 0.0, "bellows pumped the firebox")

	player.global_position = Vector3(8.0, 0.05, 11.5)
	await _look(player, Vector3(8.0, 1.2, 7.5))
	_shot("28_tonic_line")
	player.global_position = Vector3(10.0, 0.05, 11.0)
	await _look(player, Vector3(10.0, 0.4, 8.5))
	_shot("29_spirit_lamp")
	player.global_position = Vector3(14.0, 0.05, 11.0)
	await _look(player, Vector3(14.0, 0.8, 8.0))
	_check(interactor.get("target") == bottler, "bottler aimed, got %s" % _name(interactor.get("target")))
	_shot("30_bottler")
	player.global_position = Vector3(3.6, 0.05, 13.2)
	await _look(player, Vector3(2.2, 1.6, 9.0))
	_shot("31_bath_bellows")
	player.global_position = Vector3(3.5, 0.05, 10.6)
	await _look(player, Vector3(3.5, 0.5, 8.5))
	_check(interactor.get("target") == bellows, "bellows aimed, got %s" % _name(interactor.get("target")))
	var pumpw: Object = interactor.get("target_work")
	_check(pumpw != null, "bellows has a work")
	_shot("31a_bellows_inspect")


func _name(m: Variant) -> String:
	if m == null:
		return "nothing"
	return str(((m as Object).get("def") as Object).get("id"))


func _link(sim: Object, id: StringName, a: Object, ai: int, b: Object, bi: int) -> void:
	var fit: int = int(sim.call("can_link", id, a, ai, b, bi, PackedVector3Array()))
	if fit == 0:
		sim.call("add_link", id, a, ai, b, bi, PackedVector3Array())
	_check(fit == 0, "%s %s:%d -> %s:%d (fit %d)" % [id, _name(a), ai, _name(b), bi, fit])


func _begin(interactor: Object, work: Object, sim: Object, m: Object, player: Object, h: int) -> void:
	work.call("begin", sim, m, player, h)
	interactor.set("working", work)
	await create_timer(0.4).timeout


func _end(interactor: Object, work: Object) -> void:
	work.call("end")
	interactor.set("working", null)
	await create_timer(0.45).timeout


func _look(player: Node3D, at: Vector3) -> void:
	var head: Node3D = player.get_node("%Head") as Node3D
	var eye: Vector3 = player.global_position + Vector3(0.0, 1.6, 0.0)
	var d: Vector3 = at - eye
	player.rotation.y = atan2(-d.x, -d.z)
	head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await create_timer(0.25).timeout


func _check(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "FAIL ") + msg)
	if not cond:
		_fails += 1


func _shot(name: String) -> void:
	if _out == "":
		return
	var img: Image = root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
