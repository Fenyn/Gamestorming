extends SceneTree

const ScreenParse = preload("res://tools/world/screen_parse.gd")

const SCREENS_DIR := "res://assets/world/screens"
const LEAVE_TARGET := "title"


func _initialize() -> void:
	quit(_run())


func _run() -> int:
	var screens := {}
	var ids: Array = []
	for file_name in DirAccess.get_files_at(SCREENS_DIR):
		if not file_name.ends_with(".txt"):
			continue
		var path := "%s/%s" % [SCREENS_DIR, file_name]
		var data := ScreenParse.parse(FileAccess.get_file_as_string(path))
		if data.error != "":
			printerr("LINK FAIL %s (%s)" % [file_name, data.error])
			return 1
		screens[data.screen] = data
		ids.append(data.screen)
	ids.sort()

	for id in ids:
		var data: Dictionary = screens[id]
		var exit_texts: Array = []
		for e in data.exits:
			var target: String = e.target_screen
			if e.target_exit != "":
				target += ":" + e.target_exit
			exit_texts.append("%s->%s" % [e.id, target])
		var spot_texts: Array = []
		for s in data.spots:
			spot_texts.append("%s:%s:%s" % [s.id, s.kind, s.beat])
		print("%s %dx%d exits %s spots %s" % [id, data.rows[0].length(), data.rows.size(), ", ".join(exit_texts), ", ".join(spot_texts)])

	var failed := false
	for id in ids:
		for e in screens[id].exits:
			if e.target_screen == LEAVE_TARGET and e.target_exit == "":
				continue
			var link := "%s %s -> %s:%s" % [id, e.id, e.target_screen, e.target_exit]
			if not screens.has(e.target_screen):
				print("LINK PENDING " + link)
				continue
			var reason := _link_problem(screens[e.target_screen], id, e)
			if reason != "":
				print("LINK FAIL %s (%s)" % [link, reason])
				failed = true
			elif screens[id].floor != screens[e.target_screen].floor:
				print("LINK FLOOR %s:%s -> %s:%s" % [id, e.id, e.target_screen, e.target_exit])
	return 1 if failed else 0


func _link_problem(target: Dictionary, from_id: String, e: Dictionary) -> String:
	if e.target_exit == "":
		return "target exit missing"
	for t in target.exits:
		if t.id != e.target_exit:
			continue
		if t.target_screen != from_id or t.target_exit != e.id:
			return "%s %s points to %s:%s, not %s:%s" % [target.screen, t.id, t.target_screen, t.target_exit, from_id, e.id]
		if t.get("stairs", false) != e.get("stairs", false):
			return "stairs mismatch: %s %s %s, %s %s %s" % [from_id, e.id, "stairs" if e.get("stairs", false) else "plain", target.screen, t.id, "stairs" if t.get("stairs", false) else "plain"]
		return ""
	return "%s has no exit %s" % [target.screen, e.target_exit]
