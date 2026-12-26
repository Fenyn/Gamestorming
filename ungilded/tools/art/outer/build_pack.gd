extends SceneTree
## Builds the pack the Player wears, set down on the ground, into assets/models/scenery/story/player_pack.res.
##   Godot --headless --path . -s tools/art/outer/build_pack.gd
## Colours and parts are those on his back (player_prologue): brown leather, a grey strip down the middle with studs, dark
## strap ends. The slump, the flap with two buckled straps and the loose shoulder straps follow the leather rucksacks in
## design/world/refs_pack_2 (5, 34 and 36). Metres, foot at y 0, front toward +z. One face is one flat colour cell.

const OUT := "res://assets/models/scenery/story/player_pack.res"
const LEATHER := [Color("4e3426"), Color("5f412d"), Color("7a5538"), Color("946b45"), Color("ab8155")]
const STRIP := [Color("35352f"), Color("48473e"), Color("5a5849"), Color("6d6a58")]
const STRAP := [Color("2c231d"), Color("3f2f25"), Color("57402f")]
const ROLL := [Color("5c5340"), Color("7b6f54"), Color("9a8c69"), Color("b9aa80")]
const METAL := [Color("8a8580"), Color("c0b9ae")]

var st := SurfaceTool.new()
var rnd := RandomNumberGenerator.new()


func _initialize() -> void:
	rnd.seed = 41
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	body()
	flap()
	strap(-0.075)
	strap(0.075)
	bedroll()
	loose(-1.0)
	loose(1.0)
	pocket()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	# The people beside it have a light of their own at night.
	m.emission_enabled = true
	m.emission = Color(0.075, 0.056, 0.042)
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	mesh.resource_name = "player_pack"
	ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	print("player_pack %d tris %s" % [mesh.surface_get_array_len(0) / 3, mesh.get_aabb()])
	quit()


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, colour: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-9: n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot(out) < 0.0: n = -n
	for p in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_color(colour)
		st.add_vertex(p)


func pick(ramp: Array, tone: float) -> Color:
	return ramp[clampi(int(tone * ramp.size() + rnd.randf_range(-0.35, 0.35)), 0, ramp.size() - 1)]


## The outline of the bag at a height: a box with round corners, wider and sagging near the foot.
func rim(t: float, i: int, sides := 20) -> Vector3:
	var a := TAU * i / sides
	var wide := lerpf(0.158, 0.128, t) + 0.016 * sin(PI * clampf(t * 1.6, 0.0, 1.0))
	var deep := lerpf(0.108, 0.082, t) + 0.018 * sin(PI * clampf(t * 1.5, 0.0, 1.0))
	if t < 0.06: wide *= 0.93; deep *= 0.9
	var c := cos(a)
	var s := sin(a)
	return Vector3(signf(c) * pow(absf(c), 0.55) * wide + 0.012 * t, t * 0.34, signf(s) * pow(absf(s), 0.55) * deep - 0.01 * t)


func body() -> void:
	var rows := 9
	for r in rows:
		for i in 20:
			var t0 := r / float(rows)
			var t1 := (r + 1) / float(rows)
			var a := rim(t0, i)
			var b := rim(t0, i + 1)
			var c := rim(t1, i + 1)
			var d := rim(t1, i)
			var mid := (a + b + c + d) / 4.0
			var tone := 0.3 + 0.4 * t0 + (0.1 if mid.z > 0.0 else -0.1)
			var ramp := STRIP if mid.z > 0.05 and absf(mid.x) < 0.028 else LEATHER
			if r == 0: tone = 0.12
			face(a, b, c, d, mid - Vector3(0, mid.y, 0), pick(ramp, tone))
	for i in 20:
		face(rim(1.0, i), rim(1.0, i + 1), Vector3(0.012, 0.345, -0.01), Vector3(0.012, 0.345, -0.01), Vector3.UP, pick(LEATHER, 0.6))


## The lid: over the top and halfway down the front, its lower edge a shallow curve.
func flap() -> void:
	var cols := 8
	var line := [Vector2(-0.085, 0.325), Vector2(-0.05, 0.362), Vector2(0.03, 0.366), Vector2(0.088, 0.345), Vector2(0.114, 0.29), Vector2(0.126, 0.22), Vector2(0.128, 0.172)]
	for k in line.size() - 1:
		for i in cols:
			var p := []
			for q in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var u: float = q[1] / float(cols) * 2.0 - 1.0
				var v: Vector2 = line[q[0]]
				var end: float = 0.02 * u * u if q[0] == line.size() - 1 else 0.0
				var round_off := 0.018 * pow(absf(u), 3.0)
				p.append(Vector3(u * (0.146 + 0.008 * minf(q[0], 4)) + 0.01, v.y + end - round_off * (1.0 if q[0] < 4 else 0.0), v.x - round_off * (1.0 if q[0] >= 3 else 0.0)))
			var tone := 0.95 - 0.09 * k
			if k == line.size() - 2: tone = 0.3
			face(p[0], p[1], p[2], p[3], Vector3(0, 1, 1), pick(LEATHER, tone))
	# The thickness of the lid's lower edge.
	for i in cols:
		var u0 := i / float(cols) * 2.0 - 1.0
		var u1 := (i + 1) / float(cols) * 2.0 - 1.0
		var a := Vector3(u0 * 0.178 + 0.01, 0.172 + 0.02 * u0 * u0, 0.128 - 0.018 * pow(absf(u0), 3.0))
		var b := Vector3(u1 * 0.178 + 0.01, 0.172 + 0.02 * u1 * u1, 0.128 - 0.018 * pow(absf(u1), 3.0))
		face(a, b, b + Vector3(0, 0.004, -0.02), a + Vector3(0, 0.004, -0.02), Vector3.DOWN, LEATHER[0])


## A buckled strap from the lid to the foot.
func strap(x: float) -> void:
	var line := [Vector2(0.095, 0.349), Vector2(0.121, 0.29), Vector2(0.134, 0.22), Vector2(0.136, 0.165), Vector2(0.134, 0.115), Vector2(0.128, 0.085)]
	for k in line.size() - 1:
		block(Vector3(x, (line[k].y + line[k + 1].y) / 2.0, (line[k].x + line[k + 1].x) / 2.0), Vector3(0.026, line[k].y - line[k + 1].y + 0.004, 0.01), STRAP, 0.5 if k % 2 == 0 else 0.8)
	block(Vector3(x, 0.135, 0.141), Vector3(0.042, 0.034, 0.008), METAL, 0.9)
	block(Vector3(x, 0.135, 0.146), Vector3(0.022, 0.016, 0.006), STRAP, 0.1)


func block(at: Vector3, size: Vector3, ramp: Array, tone: float) -> void:
	var h := size / 2.0
	var c := []
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]: c.append(at + Vector3(x, y, z) * h)
	face(c[1], c[5], c[7], c[3], Vector3.BACK, pick(ramp, tone))
	face(c[0], c[4], c[6], c[2], Vector3.FORWARD, pick(ramp, tone * 0.6))
	face(c[2], c[6], c[7], c[3], Vector3.UP, pick(ramp, tone + 0.2))
	face(c[0], c[4], c[5], c[1], Vector3.DOWN, pick(ramp, 0.0))
	face(c[0], c[1], c[3], c[2], Vector3.LEFT, pick(ramp, tone * 0.8))
	face(c[4], c[5], c[7], c[6], Vector3.RIGHT, pick(ramp, tone * 0.8))


## A blanket rolled up on the lid, a little longer than the bag is wide, with its end rings showing.
func bedroll() -> void:
	var sides := 12
	var mid := Vector3(0.01, 0.408, -0.005)
	var cuts := [-0.2, -0.13, -0.105, -0.05, 0.03, 0.085, 0.11, 0.2]
	for k in cuts.size() - 1:
		var tied: bool = k == 1 or k == 5
		var r := 0.047 if tied else 0.052
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(0, sin(a0), cos(a0)) * r
			var d1 := Vector3(0, sin(a1), cos(a1)) * r
			var tone := 0.5 + 0.4 * sin((a0 + a1) / 2.0)
			face(mid + d0 + Vector3.RIGHT * cuts[k], mid + d1 + Vector3.RIGHT * cuts[k], mid + d1 + Vector3.RIGHT * cuts[k + 1], mid + d0 + Vector3.RIGHT * cuts[k + 1],
				d0 + d1, pick(STRAP if tied else ROLL, tone))
	for side in [-1.0, 1.0]:
		for ring in 3:
			var r0 := 0.052 - ring * 0.017
			var r1 := r0 - 0.017
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var e: Vector3 = mid + Vector3.RIGHT * side * 0.2
				face(e + Vector3(0, sin(a0), cos(a0)) * r0, e + Vector3(0, sin(a1), cos(a1)) * r0, e + Vector3(0, sin(a1), cos(a1)) * r1, e + Vector3(0, sin(a0), cos(a0)) * r1,
					Vector3.RIGHT * side, ROLL[[1, 3, 0][ring]])


## A shoulder strap that has slid down beside the bag and lies in a loop on the grass.
func loose(side: float) -> void:
	var line := [Vector3(0.12, 0.3, -0.06), Vector3(0.18, 0.21, -0.05), Vector3(0.2, 0.1, -0.02), Vector3(0.225, 0.02, 0.04), Vector3(0.2, 0.012, 0.11), Vector3(0.15, 0.03, 0.115)]
	for k in line.size() - 1:
		var a: Vector3 = line[k] * Vector3(side, 1, 1)
		var b: Vector3 = line[k + 1] * Vector3(side, 1, 1)
		var w := Vector3(0, 0, 0.014) if k < 3 else Vector3(0.014, 0, 0.006)
		face(a - w, a + w, b + w, b - w, Vector3(side, 0.6, 0.2), pick(STRAP, 0.6 + 0.1 * (k % 2)))


func pocket() -> void:
	block(Vector3(-0.172, 0.09, 0.0), Vector3(0.04, 0.12, 0.1), LEATHER, 0.5)
	block(Vector3(-0.175, 0.145, 0.0), Vector3(0.05, 0.025, 0.108), LEATHER, 0.8)
