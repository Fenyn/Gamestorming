class_name Interactor
extends Node
## Machine use, one button per hand: Q or LMB is the left hand, E or RMB the right.
## A press acts on the aimed part of the machine (VesselSim.Port). An empty hand at a work part
## starts that part's MachineWork, which holds the camera: mouse motion and the left button go to
## the work, and Q, E, S, A, D or Esc leave. The wheel sets a firebox damper or the crate
## selection. In build mode LMB and RMB belong to the build tool; Q and E still work.

## A hand pressed at the order desk or the letter board.
signal opened(m: MachineState)

const REACH: float = 3.5
const DAMPER_STEP: int = 10
## Seconds a work must have nothing left to do before the view leaves it by itself.
const DONE_PAUSE: float = 0.6

var sim: VesselSim
var player: Player
## The machine under the crosshair within reach, or null. While working, the worked machine.
var target: MachineState = null
var target_view: MachineView = null
## The part of the target under the crosshair.
var target_port: VesselSim.Port = VesselSim.Port.BODY
## The work part under the crosshair, or null.
var target_work: MachineWork = null
## The work holding the camera, or null.
var working: MachineWork = null
## The belt or pipe under the crosshair within reach, for the inspect panel.
var target_link: LinkState = null
var _done_for: float = 0.0


func bind(s: VesselSim, p: Player) -> void:
	sim = s
	player = p


func _process(delta: float) -> void:
	if sim == null:
		return
	if working != null:
		if not is_instance_valid(working) or not working.active:
			working = null
			return
		# Nothing left to do: leave by itself after a short pause, so the last throw or pull lands.
		_done_for = _done_for + delta if working.finished() else 0.0
		if _done_for >= DONE_PAUSE:
			stop_work()
		return
	_done_for = 0.0
	target_view = player.aimed_view(REACH)
	target = target_view.state if target_view != null else null
	var lv: LinkView = player.aimed_link(REACH)
	target_link = lv.link if lv != null else null
	target_port = VesselSim.Port.BODY
	target_work = null
	if target_view != null:
		var p: Vector3 = player.aimed_point()
		target_port = target_view.port_at(p)
		target_work = target_view.work_at(p)


func _unhandled_input(event: InputEvent) -> void:
	if sim == null or player.screen:
		return
	if working != null:
		_working_input(event)
		return
	if target == null:
		return
	var mouse: bool = not player.build_tool.active \
		and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or player.free_mouse)
	var h: int = -1
	if event.is_action_pressed("use_left") or (mouse and event.is_action_pressed("place")):
		h = 0
	elif event.is_action_pressed("use_right") or (mouse and event.is_action_pressed("remove")):
		h = 1
	if h >= 0:
		if target.def.kind == MachineDef.Kind.DESK or target.def.kind == MachineDef.Kind.BOARD:
			opened.emit(target)
			get_viewport().set_input_as_handled()
		elif target_work != null and not player.build_tool.active \
				and target_work.can_start(sim, target, h) and target_work.has_work(sim, target):
			# Hand work is driven by mouse motion, so it takes the mouse back from free mode.
			if player.free_mouse:
				player.set_free_mouse(false)
			working = target_work
			working.begin(sim, target, player, h)
		else:
			sim.interact(target, h, target_port)
		return
	if not mouse:
		return
	var dir: int = 0
	if event.is_action_pressed("adjust_up"):
		dir = 1
	elif event.is_action_pressed("adjust_down"):
		dir = -1
	if dir == 0:
		return
	if target.def.kind == MachineDef.Kind.FIREBOX:
		sim.set_damper(target, target.damper_pct + dir * DAMPER_STEP)
	elif target.def.kind == MachineDef.Kind.CRATE:
		sim.cycle_crate(target, dir)


func _working_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_instance_valid(working):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not player.is_settling():
			working.motion((event as InputEventMouseMotion).relative)
		return
	if not is_instance_valid(working):
		working = null
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured and (event.is_action_pressed("place") or event.is_action_released("place")):
		working.primary(event.is_action_pressed("place"))
		get_viewport().set_input_as_handled()
		return
	var leave: bool = event.is_action_pressed("use_left") or event.is_action_pressed("use_right") \
		or event.is_action_pressed("move_back") or event.is_action_pressed("move_left") \
		or event.is_action_pressed("move_right") or event.is_action_pressed("pause")
	if not leave:
		return
	working.end()
	working = null
	# Esc goes on to the player so it also frees the mouse.
	if not event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()


## Ends any work in progress (the machine was removed, or the game is leaving).
func stop_work() -> void:
	if working != null:
		working.end()
		working = null
