class_name MachineView
extends StaticBody3D
## Shows one MachineState. Reads sim state every frame and never writes it.

const GLOW_COLOR_COLD: Color = Color(0.55, 0.08, 0.03)
const GLOW_COLOR_HOT: Color = Color(1.0, 0.5, 0.12)
## Design doc 9.4: vessels glow dull red above 600 C and orange above 900 C.
const VESSEL_GLOW_START: float = 550.0
const VESSEL_GLOW_FULL: float = 900.0
const LAMP_COLORS: Dictionary = {
	MachineState.State.IDLE: Color(0.25, 0.25, 0.25),
	MachineState.State.READY: Color(0.85, 0.85, 0.8),
	MachineState.State.WORKING: Color(0.25, 0.95, 0.3),
	MachineState.State.TOO_COLD: Color(0.25, 0.5, 1.0),
	MachineState.State.TOO_HOT: Color(1.0, 0.15, 0.1),
	MachineState.State.OUTPUT_FULL: Color(1.0, 0.7, 0.1),
	MachineState.State.NO_COOLING: Color(0.3, 0.85, 1.0),
	MachineState.State.BLOCKED_PIPE: Color(0.95, 0.3, 0.9),
}
const PORT_IN_COLOR: Color = Color(0.2, 0.75, 0.7)
const PORT_OUT_COLOR: Color = Color(0.95, 0.6, 0.15)
const PORT_TWO_WAY_COLOR: Color = Color(0.6, 0.6, 0.6)
## Glass phase speed (metres a second) while the fluid inside moves.
const GLASS_SCROLL: float = 0.25

## Material whose emission follows the heat (local to scene, so each instance has its own).
@export var glow: MeshInstance3D
@export var light: OmniLight3D
@export var max_light_energy: float = 2.0
## Shown while the machine holds anything (only inputs when out_fill is set).
@export var fill: Node3D
## Shown while the output tray holds anything.
@export var out_fill: Node3D
## The output tray's reach, in this node's local space. Aim points inside it reach Port.OUTPUT.
@export var output_zone: AABB = AABB()
## Dial thermometer quad using shaders/dial.gdshader.
@export var dial: GeometryInstance3D
## Full scale of the dial in C.
@export var dial_max: float = 1000.0
## State lamp using shaders/status_lamp.gdshader.
@export var lamp: GeometryInstance3D
## Glass using shaders/fluid_glass.gdshader: a tank's fluid, or a machine's fluid inputs.
@export var glass: GeometryInstance3D

var state: MachineState
var data: GameData
## Set by MachineLayer, for views that show trade state (a pinned letter, letters on the board).
var sim: VesselSim
var room_temp: float = 18.0
var _glass_fill: float = 0.0
var _glass_phase: float = 0.0
## Temperature band (C) of the machine's heated recipe, marked on the dial.
var band: Vector2 = Vector2.ZERO
var _flicker: float = 0.0
## The MachineWork children: each part worked by hand.
var works: Array[MachineWork] = []


func _ready() -> void:
	for c: Node in get_children():
		if c is MachineWork:
			works.append(c as MachineWork)
	if dial != null:
		dial.set_instance_shader_parameter("band_lo", band.x / dial_max)
		dial.set_instance_shader_parameter("band_hi", band.y / dial_max)
	if state != null:
		_add_port_nubs()


## A short stub on each port: a wooden lip for belts, a copper spigot for pipes, a brass cap on a
## support. The collar shows the way: teal in, amber out, grey both.
func _add_port_nubs() -> void:
	for p: PortDef in state.def.ports:
		var collar: Color = PORT_TWO_WAY_COLOR
		if p.is_in():
			collar = PORT_IN_COLOR
		elif p.is_out():
			collar = PORT_OUT_COLOR
		var dir: Vector3 = p.dir.normalized()
		var basis: Basis = Basis.IDENTITY
		if dir != Vector3.ZERO:
			var side: Vector3 = Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
			var x: Vector3 = side.cross(dir).normalized()
			basis = Basis(x, dir, x.cross(dir).normalized())
		if p.kind == PortDef.Kind.JOINT:
			_nub(SphereMesh.new(), Vector3(0.07, 0.07, 0.07), p.pos, basis, Color(0.7, 0.53, 0.25), 0.8)
		elif p.is_belt():
			var lip: BoxMesh = BoxMesh.new()
			lip.size = Vector3(0.42, 0.14, 0.05)
			_nub(lip, Vector3.ONE, p.pos + dir * 0.07 + Vector3(0, -0.04, 0), basis, Color(0.5, 0.36, 0.22), 0.0)
			var dot: BoxMesh = BoxMesh.new()
			dot.size = Vector3(0.44, 0.03, 0.06)
			_nub(dot, Vector3.ONE, p.pos + dir * 0.07 + Vector3(0, 0.03, 0), basis, collar, 0.0)
		else:
			var stub: CylinderMesh = CylinderMesh.new()
			stub.top_radius = 0.075
			stub.bottom_radius = 0.075
			stub.height = 0.12
			_nub(stub, Vector3.ONE, p.pos + dir * 0.06, basis, Color(0.72, 0.42, 0.26), 0.8)
			var ring: CylinderMesh = CylinderMesh.new()
			ring.top_radius = 0.09
			ring.bottom_radius = 0.09
			ring.height = 0.035
			_nub(ring, Vector3.ONE, p.pos + dir * 0.03, basis, collar, 0.3)


func _nub(mesh: PrimitiveMesh, s: Vector3, at: Vector3, basis: Basis, color: Color, metal: float) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = 0.45
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(basis.scaled(s), at)
	add_child(mi)


## The work whose zone holds world point p, or null.
func work_at(p: Vector3) -> MachineWork:
	var local: Vector3 = to_local(p)
	for w: MachineWork in works:
		if w.zone.has_volume() and w.zone.grow(0.001).has_point(local):
			return w
	return null


## The part of the machine at world point p.
func port_at(p: Vector3) -> VesselSim.Port:
	if work_at(p) != null:
		return VesselSim.Port.WORK
	if output_zone.has_volume() and output_zone.grow(0.001).has_point(to_local(p)):
		return VesselSim.Port.OUTPUT
	return VesselSim.Port.BODY


func _process(delta: float) -> void:
	if state == null:
		return
	var t: float = 0.0
	if state.def.kind == MachineDef.Kind.FIREBOX:
		t = clampf((state.fire_temp - room_temp) / (700.0 - room_temp), 0.0, 1.0)
	else:
		t = clampf((state.temp - VESSEL_GLOW_START) / (VESSEL_GLOW_FULL - VESSEL_GLOW_START), 0.0, 1.0)
	if glow != null:
		var mat: StandardMaterial3D = glow.get_active_material(0) as StandardMaterial3D
		if mat != null:
			mat.emission = GLOW_COLOR_COLD.lerp(GLOW_COLOR_HOT, t)
			mat.emission_energy_multiplier = t * t * 1.6
	if light != null:
		_flicker += delta * 9.0
		var wobble: float = 0.85 + 0.15 * sin(_flicker) * sin(_flicker * 1.7)
		light.light_energy = max_light_energy * t * wobble
		light.visible = t > 0.01
	if fill != null:
		fill.visible = not state.inputs.is_empty() or state.fuel_count > 0 \
			or not state.stock.is_empty() or (out_fill == null and not state.outputs.is_empty())
	if out_fill != null:
		out_fill.visible = not state.outputs.is_empty()
	if dial != null:
		dial.set_instance_shader_parameter("temp_frac", state.temp / dial_max)
	if lamp != null:
		var c: Color = LAMP_COLORS.get(state.state, Color(0.25, 0.25, 0.25))
		lamp.set_instance_shader_parameter("lamp_color", c)
	if glass != null and data != null:
		_show_glass(delta)
	if sim != null:
		_show_trade()


## The turning hatch shows the pinned letter; the board shows one paper per open letter.
func _show_trade() -> void:
	match state.def.kind:
		MachineDef.Kind.HATCH:
			var paper: Node3D = get_node_or_null("Paper") as Node3D
			if paper != null:
				paper.visible = sim.pinned != null
		MachineDef.Kind.BOARD:
			for i: int in 3:
				var letter: Node3D = get_node_or_null("Letter%d" % (i + 1)) as Node3D
				if letter != null:
					letter.visible = i < sim.letters.size()


## Turns the hatch drum a full turn, as a sale goes through.
func spin() -> void:
	var drum: Node3D = get_node_or_null("Drum") as Node3D
	if drum == null:
		return
	var t: Tween = create_tween()
	t.tween_property(drum, "rotation:y", drum.rotation.y + TAU * 0.5, 0.35).set_trans(Tween.TRANS_SINE)


func _show_glass(delta: float) -> void:
	var fluid: StringName = &""
	var target: float = 0.0
	var moving: bool = false
	if state.tank != null:
		fluid = state.tank.fluid
		target = state.tank.fill()
		for on: Array in state.links:
			for l: LinkState in on:
				moving = moving or absf(l.flow) > 0.01
	else:
		for k: StringName in state.inputs:
			var s: SubstanceDef = data.substances.get(k) as SubstanceDef
			if s != null and s.fluid:
				fluid = k
				target = float(state.inputs[k]) / state.def.slot_capacity
				break
		moving = state.state == MachineState.State.WORKING
	_glass_fill = lerpf(_glass_fill, target, minf(1.0, delta * 6.0))
	if moving:
		_glass_phase += delta * GLASS_SCROLL
	glass.set_instance_shader_parameter("fill", _glass_fill if fluid != &"" else 0.0)
	glass.set_instance_shader_parameter("phase", _glass_phase)
	if fluid != &"":
		var sd: SubstanceDef = data.substances.get(fluid) as SubstanceDef
		glass.set_instance_shader_parameter("fluid_color", sd.color)
