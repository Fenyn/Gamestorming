extends SceneTree
## Puts the camera move of shots.gd into the finished view without building the set again, and takes stills of it.
##   Godot --path . --position -4000,-4000 -s tools/art/vista/aurenthal/camera.gd -- <folder> [save] [<second> ...]
const Shots := preload("res://tools/art/vista/aurenthal/shots.gd")
const GAME := "res://assets/world/vista/aurenthal.scn"

var port: SubViewport
var view: Node3D
var folder := ""
var times := []
var frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	times = Array(args.slice(1)).filter(func(a): return a != "save").map(func(a): return float(a))
	var shot: Dictionary = Shots.ALL["road"]
	view = load(GAME).instantiate()
	if "save" in args:
		var boys := view.find_children("*", "Sprite3D", true, false)
		boys.sort_custom(func(a, b): return a.position.x < b.position.x)
		for i in 2:
			boys[i].name = Shots.SPEAKERS[i]
		view.get_node("Anim").get_animation_library("").add_animation("arrive", Shots.arrive(shot))
		var scene := PackedScene.new()
		scene.pack(view)
		print("saved: %d" % ResourceSaver.save(scene, GAME, ResourceSaver.FLAG_COMPRESS))
	port = SubViewport.new()
	port.size = Vector2i(1920, 1080)
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	port.add_child(view)
	aim()


func aim() -> void:
	if times:
		view.get_node("Camera").transform = Shots.move(Shots.ALL["road"], times[0])


func _process(_delta: float) -> bool:
	frame += 1
	if times.is_empty():
		return true
	if frame % 12 == 0:
		port.get_texture().get_image().save_png("%s/view_%04.1f.png" % [folder, times.pop_front()])
		aim()
	return false
