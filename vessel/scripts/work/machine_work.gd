class_name MachineWork
extends Node3D
## One part of a machine worked by hand. A MachineView can hold several, each with its own zone.
## The Interactor starts one when a hand presses inside its zone and can_start() agrees: the
## camera moves to the CameraPoint child, mouse motion goes to motion(), and the left mouse button
## to primary(). Q, E, S, A, D and Esc leave. Subclasses make the sim calls and move the parts.

## Name of the work in the prompt, after the hand key ("Q  Grind").
@export var verb: String = "Work"
## Where aiming starts this work, in the parent MachineView's local space.
@export var zone: AABB = AABB()
@export var fov: float = 50.0
## Point the locked camera looks at, in this node's local space.
@export var look_at_point: Vector3 = Vector3.ZERO
## While the left button is held, primary_tick() repeats this often (s). 0 means once per click.
@export var repeat_every: float = 0.0

var sim: VesselSim = null
var state: MachineState = null
var player: Player = null
## The hand whose button started the work.
var hand: int = 0
var active: bool = false
var _held: bool = false
var _repeat: float = 0.0

@onready var camera_point: Marker3D = $CameraPoint as Marker3D


## True when hand h may start this work. Work takes an empty hand; the other hand brings the
## items (herb for the bowl, wood for the fire).
func can_start(s: VesselSim, m: MachineState, h: int) -> bool:
	return s.can_work(m, h, VesselSim.Port.WORK)


func begin(s: VesselSim, m: MachineState, p: Player, h: int) -> void:
	sim = s
	state = m
	player = p
	hand = h
	active = true
	_held = false
	var view: Transform3D = camera_point.global_transform.looking_at(to_global(look_at_point), Vector3.UP)
	player.lock_view(view, fov)
	_on_begin()


func end() -> void:
	if not active:
		return
	active = false
	_held = false
	_on_end()
	player.unlock_view()


func _exit_tree() -> void:
	end()


## Mouse motion in pixels while the work holds the camera.
func motion(_rel: Vector2) -> void:
	pass


## Left mouse button down or up while the work holds the camera.
func primary(pressed: bool) -> void:
	_held = pressed
	_repeat = 0.0
	if pressed:
		primary_tick()


## One click's worth of the work's action (drop a herb, throw a log, scoop the ash).
func primary_tick() -> void:
	pass


## False when the work has nothing to do on machine m (the bowl is ground and no hand holds more
## herb, the bed is bare, both hands are full). The Interactor does not start it then.
func has_work(_s: VesselSim, _m: MachineState) -> bool:
	return true


## True when the work has nothing left to do. The Interactor then leaves it after a short pause.
func finished() -> bool:
	return not has_work(sim, state)


## Key labels and actions shown while working, one line each.
func prompt() -> String:
	return ""


## 0..1 progress of the current job for the HUD bar, or -1 to hide it.
func progress() -> float:
	return -1.0


func _on_begin() -> void:
	pass


func _on_end() -> void:
	pass


## Call from a subclass _process. Repeats primary_tick() while the button is held.
func _repeat_primary(delta: float) -> void:
	if not active or not _held or repeat_every <= 0.0:
		return
	_repeat += delta
	while _repeat >= repeat_every:
		_repeat -= repeat_every
		primary_tick()


## A small mesh that arcs from `from` to `to` (local points) and then frees itself.
func _toss(mesh: Mesh, from: Vector3, to: Vector3, height: float, seconds: float, done: Callable = Callable(), turn: Vector3 = Vector3.ZERO) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	add_child(m)
	m.position = from
	m.rotation = turn
	var t: Tween = create_tween()
	t.tween_method(func(k: float) -> void:
		m.position = from.lerp(to, k) + Vector3(0.0, sin(k * PI) * height, 0.0), 0.0, 1.0, seconds)
	if done.is_valid():
		t.tween_callback(done)
	t.tween_callback(m.queue_free)


static func _lump(radius: float, color: Color) -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.5
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	return mesh
