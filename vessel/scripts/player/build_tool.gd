class_name BuildTool
extends Node
## Build mode. 1-4 pick a tab (Machines, Logistics, Storage, Rooms), and the open tab's key again
## moves to its next group (Heat, Vessels, Benches). The wheel picks a piece, running on from one
## group into the next.
## Rooms: LMB buys the picked upgrade.
## Machines: a ghost on the aimed 1 m cell, LMB places, R turns it 90 degrees.
## Belts and pipes: LMB on a port or post starts one, LMB on open floor or a wall adds a bend
## point at the bend height (the wheel raises or lowers it), LMB on a second port or post ends it.
## RMB drops the last bend, or the start. With nothing started, RMB removes the aimed piece.

enum Tab { MACHINES, LOGISTICS, STORAGE, ROOMS }

const TAB_NAMES: Array[String] = ["Machines", "Logistics", "Storage", "Rooms"]
## Per tab: its groups, in order. A tab with one group shows no group row. Pressing a tab's key
## again moves to its next group.
const GROUP_NAMES: Array = [["Heat", "Vessels", "Benches"], ["Lines", "Fittings"], ["Storage"], ["Rooms"]]
const REACH: float = 6.0
const OK_COLOR: Color = Color(0.3, 0.95, 0.4, 0.35)
const BAD_COLOR: Color = Color(1.0, 0.25, 0.2, 0.35)
const OPEN_COLOR: Color = Color(0.9, 0.9, 0.9, 0.3)
## How near the crosshair must land to a port or post to pick it (m).
const ANCHOR_RADIUS: float = 0.4
const BEND_STEP: float = 0.25
const BEND_MIN: float = 0.2
## Bends stay this far under the highest a link may run (the top cell layer plus CEILING_MARGIN).
const BEND_HEADROOM: float = 0.2
const WALL_MARGIN: float = 0.3

@onready var ghost: MeshInstance3D = %Ghost

var active: bool = false
var tab: Tab = Tab.MACHINES
## Per tab: the ids in it, machines, links and upgrades mixed.
var tabs: Array = [[], [], [], []]
var selected: Array[int] = [0, 0, 0, 0]
var rot: int = 0
var has_cell: bool = false
var cell: Vector3i = Vector3i.ZERO
var fit: VesselSim.Fit = VesselSim.Fit.OK
var blocked_by_player: bool = false
## Placeable machine under the crosshair, the one RMB removes.
var remove_target: MachineState = null
## Belt or pipe under the crosshair, the one RMB removes.
var remove_link: LinkState = null

# Belts and pipes
## The anchor the path starts from ({"m", "port"}), or empty.
var link_start: Dictionary = {}
var bends: PackedVector3Array = PackedVector3Array()
var bend_height: float = 1.0
## The port or post under the crosshair that the selected link could use, or empty.
var aim_anchor: Dictionary = {}
## sim.plan_link() toward aim_anchor, or empty.
var link_plan: Dictionary = {}
## World point a new bend would go to; valid when has_bend_point.
var bend_point: Vector3 = Vector3.ZERO
var has_bend_point: bool = false

var sim: VesselSim
var player: Player
var _ghost_mat: StandardMaterial3D
var _path_ghost: MeshInstance3D
var _path_mat: StandardMaterial3D
var _anchor_mark: MeshInstance3D
var _path_key: String = ""


func bind(s: VesselSim, p: Player) -> void:
	sim = s
	player = p
	for id: StringName in sim.data.machines:
		var def: MachineDef = sim.data.machines[id] as MachineDef
		if def.placeable:
			(tabs[_tab_of(def)] as Array).append(id)
	for id: StringName in sim.data.links:
		(tabs[Tab.LOGISTICS] as Array).append(id)
	for id: StringName in sim.data.upgrades:
		(tabs[Tab.ROOMS] as Array).append(id)
	for t: Array in tabs:
		t.sort_custom(func(a: StringName, b: StringName) -> bool:
			var ga: int = group_of(a)
			var gb: int = group_of(b)
			return ga < gb if ga != gb else _name(a) < _name(b))
	_path_mat = StandardMaterial3D.new()
	_path_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_path_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_path_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_path_ghost = MeshInstance3D.new()
	_path_ghost.top_level = true
	_path_ghost.material_override = _path_mat
	_path_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(_path_ghost)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	_anchor_mark = MeshInstance3D.new()
	_anchor_mark.top_level = true
	_anchor_mark.mesh = ball
	_anchor_mark.material_override = _path_mat
	player.add_child(_anchor_mark)


static func _tab_of(def: MachineDef) -> Tab:
	match def.kind:
		MachineDef.Kind.CRATE, MachineDef.Kind.TANK:
			return Tab.STORAGE
		MachineDef.Kind.JUNCTION, MachineDef.Kind.VALVE, MachineDef.Kind.DRAIN, MachineDef.Kind.SUPPORT:
			return Tab.LOGISTICS
	return Tab.MACHINES


## The piece's group inside its tab, an index into GROUP_NAMES[tab].
func group_of(id: StringName) -> int:
	if sim.data.links.has(id):
		return 0
	var def: MachineDef = sim.data.machines.get(id) as MachineDef
	if def == null:
		return 0
	match def.kind:
		MachineDef.Kind.FIREBOX, MachineDef.Kind.BATH, MachineDef.Kind.BELLOWS:
			return 0
		MachineDef.Kind.VESSEL:
			return 1
		MachineDef.Kind.BENCH:
			return 2
		MachineDef.Kind.JUNCTION, MachineDef.Kind.VALVE, MachineDef.Kind.DRAIN, MachineDef.Kind.SUPPORT:
			return 1
	return 0


## The group the picked piece is in.
func group() -> int:
	return group_of(selected_id())


## First and one-past-last index of a group in the open tab's list.
func group_range(g: int) -> Vector2i:
	var list: Array = choices()
	var lo: int = list.size()
	var hi: int = 0
	for i: int in list.size():
		if group_of(list[i]) == g:
			lo = mini(lo, i)
			hi = i + 1
	return Vector2i(lo, maxi(lo, hi))


## Opens a tab, keeping that tab's last pick.
func open_tab(t: int) -> void:
	tab = t as Tab
	_cancel_link()


## Picks a piece of the open tab by index (a click on its card).
func pick(i: int) -> void:
	selected[tab] = clampi(i, 0, choices().size() - 1)
	_cancel_link()


## Picks the first piece of a group in the open tab.
func open_group(g: int) -> void:
	var r: Vector2i = group_range(g)
	if r.x < r.y:
		pick(r.x)


func _name(id: StringName) -> String:
	if sim.data.links.has(id):
		return (sim.data.links[id] as LinkDef).display_name
	if sim.data.upgrades.has(id):
		return (sim.data.upgrades[id] as UpgradeDef).display_name
	return (sim.data.machines[id] as MachineDef).display_name


func _ready() -> void:
	_ghost_mat = ghost.get_active_material(0) as StandardMaterial3D
	ghost.visible = false


func choices() -> Array:
	return tabs[tab] as Array


func selected_id() -> StringName:
	var list: Array = choices()
	return list[clampi(selected[tab], 0, list.size() - 1)] as StringName


func selected_def() -> MachineDef:
	return sim.data.machines.get(selected_id()) as MachineDef


func selected_link() -> LinkDef:
	return sim.data.links.get(selected_id()) as LinkDef


func selected_upgrade() -> UpgradeDef:
	return sim.data.upgrades.get(selected_id()) as UpgradeDef


func bend_max() -> float:
	return sim.size.y + VesselSim.CEILING_MARGIN - BEND_HEADROOM


func can_place_here() -> bool:
	return has_cell and fit == VesselSim.Fit.OK and not blocked_by_player


func _unhandled_input(event: InputEvent) -> void:
	if sim == null or player.locked:
		return
	if event.is_action_pressed("build_mode"):
		active = not active
		_cancel_link()
		if active:
			rot = posmod(-roundi(player.rotation.y / (PI / 2.0)) - 2, 4)
		return
	if not active:
		return
	for i: int in TAB_NAMES.size():
		if event.is_action_pressed("slot_%d" % (i + 1)):
			if tab == i and (GROUP_NAMES[i] as Array).size() > 1:
				_next_group()
			else:
				open_tab(i)
	var linking: bool = selected_link() != null and not link_start.is_empty()
	if event.is_action_pressed("adjust_up"):
		if linking:
			bend_height = minf(bend_max(), bend_height + BEND_STEP)
		else:
			step(-1)
	elif event.is_action_pressed("adjust_down"):
		if linking:
			bend_height = maxf(BEND_MIN, bend_height - BEND_STEP)
		else:
			step(1)
	elif event.is_action_pressed("rotate"):
		rot = (rot + 1) % 4
	elif event.is_action_pressed("place"):
		if selected_link() != null:
			_link_click()
		elif selected_upgrade() != null:
			sim.buy_upgrade(selected_id())
		elif can_place_here():
			sim.place(selected_id(), cell, rot)
	elif event.is_action_pressed("remove"):
		if not link_start.is_empty():
			if bends.is_empty():
				link_start = {}
			else:
				bends.remove_at(bends.size() - 1)
		elif remove_link != null:
			sim.remove_link(remove_link)
		elif remove_target != null:
			sim.remove(remove_target.cell)


## The next group of the open tab that has pieces, wrapping round.
func _next_group() -> void:
	var count: int = (GROUP_NAMES[tab] as Array).size()
	for k: int in range(1, count + 1):
		var g: int = (group() + k) % count
		var r: Vector2i = group_range(g)
		if r.x < r.y:
			open_group(g)
			return


func step(dir: int) -> void:
	selected[tab] = posmod(selected[tab] + dir, choices().size())
	_cancel_link()


func _cancel_link() -> void:
	link_start = {}
	bends = PackedVector3Array()


func _link_click() -> void:
	if link_start.is_empty():
		if not aim_anchor.is_empty():
			link_start = aim_anchor
			bend_height = sim.port_world(link_start["m"], link_start["port"]).y
		return
	if not aim_anchor.is_empty():
		if not link_plan.is_empty() and link_plan["fit"] == VesselSim.Fit.OK:
			sim.add_link(selected_id(), link_start["m"], link_start["port"], aim_anchor["m"], aim_anchor["port"], bends)
			_cancel_link()
		return
	if has_bend_point:
		bends.append(bend_point)


func _process(_delta: float) -> void:
	has_cell = false
	remove_target = null
	remove_link = null
	aim_anchor = {}
	link_plan = {}
	has_bend_point = false
	ghost.visible = false
	if _path_ghost != null:
		_path_ghost.visible = false
		_anchor_mark.visible = false
	if not active or sim == null:
		return
	var ray: RayCast3D = player.ray
	var hit: bool = ray.is_colliding() and player.camera.global_position.distance_to(ray.get_collision_point()) <= REACH
	var point: Vector3 = ray.get_collision_point() if hit else Vector3.ZERO
	if hit:
		var view: MachineView = ray.get_collider() as MachineView
		if view != null and view.state.def.placeable:
			remove_target = view.state
		var lv: LinkView = player.aimed_link(REACH)
		if lv != null:
			remove_link = lv.link
			remove_target = null
	if selected_link() != null:
		_process_link(hit, point)
		return
	if not hit or selected_upgrade() != null:
		return
	var normal: Vector3 = ray.get_collision_normal()
	var hit_cell: Vector3i = Vector3i((point - normal * 0.01).floor())
	cell = hit_cell + Vector3i(normal.round())
	has_cell = true
	var def: MachineDef = selected_def()
	fit = sim.can_place(def.id, cell, rot)
	blocked_by_player = _overlaps_player(def, cell)
	var fp: Vector3i = VesselSim.rotated_footprint(def, rot)
	ghost.global_position = MachineLayer.cell_to_world(def, cell, rot) + Vector3(0.0, fp.y * 0.5, 0.0)
	ghost.global_rotation = Vector3(0.0, MachineLayer.rot_to_yaw(rot), 0.0)
	ghost.scale = Vector3(def.footprint)
	_ghost_mat.albedo_color = OK_COLOR if can_place_here() else BAD_COLOR
	ghost.visible = true


func _process_link(hit: bool, point: Vector3) -> void:
	var def: LinkDef = selected_link()
	var eye: Vector3 = player.camera.global_position
	var look: Vector3 = player.aim_dir()
	var max_t: float = eye.distance_to(point) + ANCHOR_RADIUS if hit else REACH
	aim_anchor = sim.anchor_on_ray(eye, look, max_t, ANCHOR_RADIUS, def.kind)
	if hit:
		if not link_start.is_empty() and not aim_anchor.is_empty() \
				and aim_anchor["m"] == link_start["m"] and aim_anchor["port"] == link_start["port"]:
			aim_anchor = {}
		if aim_anchor.is_empty() and not link_start.is_empty():
			bend_point = Vector3(
				clampf(point.x, WALL_MARGIN, sim.size.x - WALL_MARGIN), bend_height,
				clampf(point.z, WALL_MARGIN, sim.size.z - WALL_MARGIN))
			has_bend_point = true
	if not aim_anchor.is_empty():
		_anchor_mark.global_position = sim.port_world(aim_anchor["m"], aim_anchor["port"])
		_anchor_mark.visible = true
	if link_start.is_empty():
		_path_mat.albedo_color = OPEN_COLOR
		return
	var a: MachineState = link_start["m"]
	var ai: int = link_start["port"]
	var c: Curve3D = null
	var color: Color = OPEN_COLOR
	if not aim_anchor.is_empty():
		link_plan = sim.plan_link(def.id, a, ai, aim_anchor["m"], aim_anchor["port"], bends)
		c = link_plan["curve"] as Curve3D
		color = OK_COLOR if link_plan["fit"] == VesselSim.Fit.OK else BAD_COLOR
		if c == null:
			c = LinkPath.make(sim.port_world(a, ai), sim.port_dir(a, ai), bends,
				sim.port_world(aim_anchor["m"], aim_anchor["port"]), Vector3.ZERO)
	else:
		var pts: PackedVector3Array = bends.duplicate()
		if has_bend_point:
			pts.append(bend_point)
		if pts.is_empty():
			return
		var end: Vector3 = pts[pts.size() - 1]
		pts.remove_at(pts.size() - 1)
		c = LinkPath.make(sim.port_world(a, ai), sim.port_dir(a, ai), pts, end, Vector3.ZERO)
	_path_mat.albedo_color = Color(color, 0.55)
	var key: String = "%s|%s" % [str(c.get_baked_points().size()), str(c.sample_baked(c.get_baked_length()))]
	key += str(bends) + str(c.get_baked_length())
	if key != _path_key:
		_path_key = key
		_path_ghost.mesh = LinkMesh.pipe(c, 0.05)
	_path_ghost.visible = true


func _overlaps_player(def: MachineDef, at: Vector3i) -> bool:
	var fp: Vector3i = VesselSim.rotated_footprint(def, rot)
	var box: AABB = AABB(Vector3(at), Vector3(fp))
	var p: Vector3 = player.global_position
	var body: AABB = AABB(p - Vector3(Player.RADIUS, 0.0, Player.RADIUS),
		Vector3(Player.RADIUS * 2.0, Player.HEIGHT, Player.RADIUS * 2.0))
	return box.intersects(body)
