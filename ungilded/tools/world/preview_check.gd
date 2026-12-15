@tool
extends SceneTree

## Opens a field screen in the editor, presses its "Rebuild preview" and "Show cells" buttons and
## prints what the stage holds after each. Run headless from ungilded/:
##   Godot_v4.6.2-stable_mono_win64_console.exe --headless --editor --path . -s res://tools/world/preview_check.gd -- <screen id>
## Prints PREVIEW CHECK: PASS or FAIL and quits.

const SCREEN_DIR := "res://scenes/world/screens/"
const MAX_WAIT_FRAMES := 3000

var _screen_id := "s1_drop_tunnel"
var _frames := 0
var _done := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_screen_id = args[0]


func _process(_delta: float) -> bool:
	if _done:
		return true
	_frames += 1
	if _frames > MAX_WAIT_FRAMES:
		_finish(false, "editor never became ready")
		return true
	if not Engine.is_editor_hint() or EditorInterface.get_resource_filesystem().is_scanning():
		return false
	if _frames < 30:
		return false
	_run()
	return true


func _run() -> void:
	_done = true
	var path := SCREEN_DIR + _screen_id + ".tscn"
	EditorInterface.open_scene_from_path(path)
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != path:
		_finish(false, "could not open %s" % path)
		return
	print("editor hint: %s, edited root: %s (%s)" % [Engine.is_editor_hint(), root.name, root.get_class()])

	var stage := root.get_node_or_null("%Stage")
	var cells := root.get_node_or_null("%Cells")
	if stage == null or cells == null:
		_finish(false, "screen has no %Stage or %Cells")
		return
	print("before Rebuild preview: %s" % _summary(stage))

	var rebuild: Callable = root.get("RebuildPreviewButton")
	var show: Callable = root.get("ShowCellsButton")
	if not rebuild.is_valid() or not show.is_valid():
		_finish(false, "tool buttons are not Callables (script is a placeholder?)")
		return

	rebuild.call()
	var built := _summary(stage)
	var owned := _owned_by(stage, root)
	print("after Rebuild preview: %s; cells visible %s; nodes owned by the screen %d" % [built, cells.visible, owned])
	rebuild.call()
	var rebuilt := _summary(stage)
	print("after a second Rebuild preview: %s" % rebuilt)

	show.call()
	print("after Show cells: %s; cells visible %s" % [_summary(stage), cells.visible])

	var ok: bool = built.contains("MapView") and rebuilt == built and owned == 0 and cells.visible
	_finish(ok, "")


func _summary(stage: Node) -> String:
	var counts := {}
	for child in stage.get_children():
		if child.is_queued_for_deletion():
			continue
		var key: String = child.name if child.get_script() == null else child.get_script().resource_path.get_file().get_basename()
		counts[key] = counts.get(key, 0) + 1
	var keys := counts.keys()
	keys.sort()
	var parts := PackedStringArray()
	for key in keys:
		parts.append("%s:%d" % [key, counts[key]])
	return " ".join(parts)


func _owned_by(node: Node, owner_root: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child.owner == owner_root:
			count += 1
		count += _owned_by(child, owner_root)
	return count


func _finish(ok: bool, reason: String) -> void:
	if reason != "":
		print("reason: " + reason)
	print("PREVIEW CHECK: " + ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
