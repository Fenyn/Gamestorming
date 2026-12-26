extends "kit.gd"
## Sizes, materials, saving, and the small parts that several street props share.
## Every size that the ward's plan may change stands here.
const SIZE := {
	"pump_plinth": 1.9, "pump_post": 1.62, "trough": Vector3(1.6, 0.5, 0.78),
	"stall": Vector3(2.0, 1.7, 1.0), "counter": 0.475,
	"bench": Vector3(1.54, 0.2, 0.8), "wash_trough": Vector3(3.0, 0.52, 1.0),
	"barrel": Vector2(0.72, 0.86), "bucket": Vector2(0.34, 0.31),
	"kerb": Vector3(1.0, 0.15, 0.36),
	"bridge": Vector3(5.0, 0.9, 1.0), "room_bridge": Vector3(5.0, 2.4, 2.2), "lines": [4.0, 5.0], "cables": [3.0, 5.0], "hoist": Vector2(1.7, 2.6),
	"lamp": 2.2, "pipe_thick": 0.3, "pipe_thin": 0.15, "pipe_length": 2.0,
}
var here: String = get_script().resource_path.get_base_dir() + "/"
var out := "res://assets/models/scenery/ward/"
var lamps := {}
var lit: Material
var shining: Material

func materials() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(here + "atlas.png"))
	ResourceSaver.save(ImageTexture.create_from_image(image), out + "atlas_street.res", ResourceSaver.FLAG_COMPRESS)
	for shines in [false, true]:
		var m := StandardMaterial3D.new()
		m.albedo_texture = ResourceLoader.load(out + "atlas_street.res")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Soot, damp and washing have holes in the paint.
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		if shines: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var path := out + ("street_glow.tres" if shines else "street.tres")
		ResourceSaver.save(m, path)
		if shines: shining = ResourceLoader.load(path)
		else: lit = ResourceLoader.load(path)


func save(name: String, build: Callable) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow = SurfaceTool.new()
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	glows = 0
	tris = 0
	xf = Transform3D.IDENTITY
	lip = "kerb_lip" if name.begins_with("kerb") else ""
	lip_axis = 0
	rnd.seed = hash(name)
	lamps[name] = []
	build.call()
	if lamps[name].is_empty(): lamps.erase(name)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, lit)
	if glows > 0:
		glow.index()
		glow.commit(mesh)
		mesh.surface_set_material(1, shining)
	mesh.resource_name = name
	ResourceSaver.save(mesh, out + name + ".res", ResourceSaver.FLAG_COMPRESS)
	var box := mesh.get_aabb()
	print("%-20s %5d tris  %.2f x %.2f x %.2f  from %.2f" % [name, tris, box.size.x, box.size.y, box.size.z, box.position.y])


func lamp_at(p: Vector3) -> void:
	var q := xf * p
	lamps[lamps.keys()[-1]].append([snappedf(q.x, 0.01), snappedf(q.y, 0.01), snappedf(q.z, 0.01)])

# ---------------------------------------------------------------- small parts

func bolt(p: Vector3, n: Vector3, r := 0.022) -> void:
	tube([p, p + n * r * 0.9], [r, r * 0.6], "iron_edge", 4, Vector3.UP, false)
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.BACK).normalized() * r * 0.45
	var up := n.cross(side)
	lay([p + n * r * 0.9 + side + up, p + n * r * 0.9 - side + up, p + n * r * 0.9 - side - up, p + n * r * 0.9 + side - up], n, "iron_edge", side.normalized())


## A whole region of the atlas on a flat piece: soot, damp, a window, a shirt. o is its top left corner.
func picture(o: Vector3, x: Vector3, down: Vector3, region: String, shines := false) -> void:
	var r: Array = regions[region]
	poly([o, o + x, o + x + down, o + down], down.cross(x).normalized(), region, [Vector2(0, 0), Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])], shines)


## A stain on the wall at z 0, hanging from the point p.
func soot(p: Vector3, wide := 0.5, tall := 0.75, region := "soot") -> void:
	picture(p + Vector3(-wide / 2, 0, 0), Vector3(wide, 0, 0), Vector3(0, -tall, 0), region)


## A carved bracket: three steps of a thick timber that carry a beam. It stands out along +X from the point, its top at y 0.
func corbel(out: float, tall: float, wide: float) -> void:
	for i in 3:
		var t := i / 3.0
		block(Vector3(-0.02, -tall * (t + 0.34), -wide / 2), Vector3(out * (1.0 - t * 0.8), -tall * t, wide / 2), "timber_a" if i % 2 == 0 else "timber_b", 0.03, 0.006)


## A flat iron strap bent round a post: four plates with a bolt on the front.
func band(y: float, half: float, h := 0.07) -> void:
	var t := 0.014
	for s in 4:
		at(Vector3(0, y, 0), func() -> void:
			block(Vector3(-half - t, 0, half - 0.004), Vector3(half + t, h, half + t), "iron", 0.008, 0.002)
			bolt(Vector3(0, h / 2, half + t), Vector3.BACK), Vector3(0, s * PI / 2, 0))


func rope(points: Array, r := 0.018) -> void:
	tube(points, r, "rope", 5)

# ---------------------------------------------------------------- lamps

## A caged lantern that hangs from the origin. k is its size: 1 is 0.42 m high.
func lantern(k := 1.0, n := 6) -> void:
	var held := xf
	xf = xf * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)
	tube(arc(Vector3(0, -0.035, 0), Vector3(0.032, 0, 0), Vector3(0, 0.035, 0), 0, TAU, 4), 0.012, "iron_edge", 3, Vector3.BACK, false)
	turned([[-0.16, 0.132], [-0.075, 0.05], [-0.05, 0.0]], "iron", "", n, true)
	turned([[-0.36, 0.062], [-0.16, 0.085]], "glass", "", n, false, 0.0, true)
	turned([[-0.42, 0.045], [-0.365, 0.1], [-0.345, 0.1], [-0.344, 0.06]], "iron", "", n, true)
	for s in n:
		var d := spoke(s, n)
		tube([d * 0.083 + Vector3(0, -0.355, 0), d * 0.106 + Vector3(0, -0.155, 0)], 0.015, "iron_edge", 3, d, false)
	turned([[-0.262, 0.089], [-0.24, 0.092]], "iron_edge", "", n)
	lamp_at(Vector3(0, -0.26, 0))
	xf = held


## A stout iron post on a stone foot. The arm bends over to +X and the lantern hangs clear of the post.
func street_lamp() -> void:
	var h: float = SIZE.lamp
	picture(Vector3(-0.55, 0.012, -0.45), Vector3(1.1, 0, 0), Vector3(0, 0, 0.95), "wet_small")
	block(Vector3(-0.27, 0, -0.27), Vector3(0.27, 0.2, 0.27), "stone_a", 0.06, 0.016)
	turned([[0.18, 0.2], [0.29, 0.2], [0.34, 0.14], [0.62, 0.105]], "iron", "", 6, true)
	turned([[0.62, 0.14], [0.72, 0.14], [0.73, 0.09]], "iron_edge", "", 6, true)
	turned([[0.72, 0.1], [h - 0.36, 0.08]], "iron", "", 6)
	var top := Vector3(0, h - 0.36, 0)
	var bend := arc(top + Vector3(0.3, 0, 0), Vector3(0.3, 0, 0), Vector3(0, 0.33, 0), PI, 0.35, 4)
	tube([top + Vector3(0, -0.04, 0)] + bend + [bend[-1] + Vector3(-0.05, -0.12, 0)], [0.08, 0.078, 0.074, 0.068, 0.06, 0.05, 0.03], "iron", 4, Vector3.UP, false)
	# A strut, tied on with a strap where the arm has bent.
	tube([Vector3(0.03, h - 0.7, 0), Vector3(0.32, h - 0.07, 0)], 0.04, "iron_edge", 4, Vector3.BACK, false)
	turned([[h - 0.78, 0.12], [h - 0.67, 0.12], [h - 0.66, 0.08]], "iron_edge", "", 6, true)
	at(bend[-1] + Vector3(-0.05, -0.1, 0), lantern.bind(1.4, 5), Vector3(0, 0.2, 0.03))


## Fixed to the wall at the origin: a riveted plate, a curled bracket and the lantern under it. Soot over it, damp under it.
func wall_lantern() -> void:
	soot(Vector3(0.02, -0.1, 0.006), 0.42, 1.1)
	block(Vector3(-0.06, -0.2, 0), Vector3(0.06, 0.14, 0.035), "iron", 0.012, 0.003)
	for y in [-0.16, 0.1]: bolt(Vector3(0, y, 0.035), Vector3.BACK, 0.026)
	var bend := arc(Vector3(0, 0.0, 0.13), Vector3(0, 0, -0.12), Vector3(0, 0.15, 0), 0, PI - 0.3, 5)
	tube(bend + [bend[-1] + Vector3(0, -0.035, -0.015)], 0.03, "iron_edge", 4, Vector3.RIGHT, false)
	tube([Vector3(0, -0.12, 0.02), Vector3(0, 0.12, 0.11)], 0.018, "iron_edge", 4, Vector3.RIGHT, false)
	at(bend[-1] + Vector3(0, -0.03, -0.01), lantern.bind(1.1))


## Stands on the ground, 0.35 m with its handle.
func hand_lantern() -> void:
	at(Vector3(0, 0.3, 0), lantern.bind(0.7))
	tube(arc(Vector3(0, 0.25, 0), Vector3(0.075, 0, 0), Vector3(0, 0.12, 0), 0, PI, 6), 0.012, "iron_edge", 3, Vector3.BACK, false)
