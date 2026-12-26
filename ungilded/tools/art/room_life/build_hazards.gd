extends "res://tools/art/room_life/build.gd"
## Models for the hazards of the Freeplay rooms (scenes/hazards), on the atlas and materials of build.gd. Run that one first after a change to them.
##   Godot --headless --path . -s res://tools/art/room_life/build_hazards.gd
## Origin at the middle of the hazard's square, the wall or tree it works from toward -Z.

const HAZARDS := ["plate_up", "plate_down", "dart_holes", "darts", "darts_spent", "snare_bent", "snare_up", "snare_floor", "gas_vent", "gas_bubble", "gas_plug",
	"column_foot", "column_shaft", "column_fall_a", "column_fall_b", "column_fall_c"]


func _initialize() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string(MY + "regions.json"))
	# "-- rock_ hive" builds only the models whose names begin so.
	var wanted := Array(OS.get_cmdline_user_args())
	for n: String in HAZARDS:
		if wanted.is_empty() or wanted.any(func(s: String) -> bool: return n.begins_with(s)): keep(n, "prop", Callable(self, n))
	quit()


# Dart plate

func plate(high: float) -> void:
	## The gap round it is dark, because dust has fallen through it for years.
	tint = 0.25
	box(Vector3(-0.44, 0, -0.44), Vector3(0.44, 0.012, 0.44), "void")
	tint = 1.0
	box(Vector3(-0.385, 0.0, -0.385), Vector3(0.385, high, 0.385), "crypt", "crypt_pale", 0.02)
	# A ring cut in the stone, worn by the feet of the builders.
	tint = 0.5
	for i in 8:
		put(Vector3.ZERO, TAU * i / 8)
		box(Vector3(-0.09, high, 0.21), Vector3(0.09, high + 0.004, 0.245), "crypt_dark")
	put(Vector3.ZERO)
	tint = 1.0


func plate_up() -> void: plate(0.075)
func plate_down() -> void: plate(0.02)


func dart_holes() -> void:
	## A carved face in the wall. Its eyes and mouth are the holes, and the dust under them is gone.
	box(Vector3(-0.42, 0.6, 0.0), Vector3(0.42, 1.3, 0.07), "crypt", "crypt_pale", 0.02)
	box(Vector3(-0.34, 0.68, 0.07), Vector3(0.34, 1.22, 0.1), "crypt_pale", "", 0.02)
	box(Vector3(-0.05, 0.86, 0.1), Vector3(0.05, 1.06, 0.15), "crypt_pale", "", 0.015)
	box(Vector3(-0.3, 1.1, 0.1), Vector3(0.3, 1.16, 0.135), "crypt", "", 0.01)
	tint = 0.3
	for at: Vector3 in [Vector3(-0.18, 1.0, 0.1), Vector3(0.18, 1.0, 0.1), Vector3(0, 0.78, 0.1)]:
		put(at)
		box(Vector3(-0.055, -0.045, 0), Vector3(0.055, 0.045, 0.006), "void")
	put(Vector3.ZERO)
	tint = 1.0


func dart(long := 0.42) -> void:
	## Points to +Z.
	tube([Vector3(0, 0, -long / 2), Vector3(0, 0, long / 2)], 0.014, "wood", 5)
	tube([Vector3(0, 0, long / 2), Vector3(0, 0, long / 2 + 0.05), Vector3(0, 0, long / 2 + 0.1)], 0.02, "iron", 4)
	for s in 3:
		var a := TAU * s / 3
		var out := Vector3(cos(a), sin(a), 0) * 0.055
		poly([Vector3(0, 0, -long / 2), Vector3(0, 0, -long / 2 + 0.13), out + Vector3(0, 0, -long / 2 + 0.07), out + Vector3(0, 0, -long / 2 - 0.02)], Vector3(-sin(a), cos(a), 0), "paint_red")


func darts() -> void:
	for at: Vector3 in [Vector3(-0.18, 1.0, 0.1), Vector3(0.18, 1.0, -0.12), Vector3(0, 0.78, 0.0)]:
		put(at)
		dart()


func darts_spent() -> void:
	for d: Array in [[-0.3, 0.42, 0.9], [0.36, 0.2, -0.5], [0.1, 0.62, 2.3]]:
		put(Vector3(d[0], 0.03, d[1]), d[2])
		dart(0.42 if d[0] < 0.3 else 0.26)


# Snare

const FOOT := Vector3(0.2, 0, -1.0)


func leaves(at: Vector3, count: int, wide: float) -> void:
	for i in count:
		put(at + Vector3(rnd.randf_range(-wide, wide), rnd.randf_range(-wide, wide) * 0.6, rnd.randf_range(-wide, wide)), rnd.randf() * TAU, rnd.randf_range(-0.9, 0.9))
		tint = rnd.randf_range(0.85, 1.0)
		poly([Vector3(-0.1, 0, 0), Vector3(-0.02, 0.01, 0.04), Vector3(0.1, 0, 0), Vector3(-0.02, 0.01, -0.04)], Vector3.UP, "leaf")
	put(Vector3.ZERO)
	tint = 1.0


func stem(line: Array) -> void:
	var n := line.size() - 1
	for i in n: tube([line[i], line[i + 1]], lerpf(0.04, 0.012, float(i) / n), "wood", 6)


func noose(at: Vector3, r: float, turn: Basis) -> void:
	xf = Transform3D(turn, at)
	tube(arc(0, TAU, 12, func(a: float) -> Vector3: return Vector3(cos(a) * r, 0, sin(a) * r)), 0.02, "rope", 5, false)
	box(Vector3(-0.04, -0.03, -r - 0.05), Vector3(0.04, 0.035, -r + 0.03), "rope", "", 0.01)
	put(Vector3.ZERO)


func snare_bent() -> void:
	## A sapling held down by a cord. The cord runs to a peg with a notch, and the noose lies open round it.
	var line := arc(0, 1, 14, func(t: float) -> Vector3: return FOOT + Vector3(-0.2 * t, sin(t * 2.72) * 1.7, 1.02 * t ** 1.6))
	stem(line)
	var tip: Vector3 = line[-1]
	for t in [7, 9, 10, 11, 12, 13, 14]: leaves(line[t], 7, 0.09)
	tube([tip, Vector3(0, 0.16, 0.02)], 0.016, "rope", 5)
	plank(Vector3(0.0, 0, 0.02), Vector3(0.0, 0.2, 0.0), 0.06, 0.05, "wood")
	plank(Vector3(-0.13, 0.13, 0.02), Vector3(0.13, 0.15, 0.02), 0.045, 0.04, "wood")
	noose(Vector3(0, 0.035, 0.06), 0.34, Basis.IDENTITY)
	# The snare cord goes up along the other one.
	tube([Vector3(0, 0.04, -0.28), Vector3(0.02, 0.3, -0.1), tip], 0.013, "rope", 4)


func snare_up() -> void:
	## The same sapling upright, its foot at the origin, the empty noose at the end of the cord.
	stem(arc(0, 1, 9, func(t: float) -> Vector3: return Vector3(-0.08 * sin(t * 3.0), t * 1.95, 0.05 * t)))
	for y in [1.1, 1.3, 1.5, 1.7, 1.85, 1.95]: leaves(Vector3(-0.03, y, 0.05), 9, 0.1)
	tube([Vector3(0, 1.93, 0.05), Vector3(0.04, 1.5, 0.22), Vector3(0.03, 1.12, 0.24)], 0.014, "rope", 4)
	noose(Vector3(0.03, 0.9, 0.24), 0.19, Basis(Vector3.RIGHT, PI / 2))


func snare_floor() -> void:
	## What stays on the ground: brushwood on both sides that leaves one way through, and trodden leaves.
	for s in [-1, 1]:
		for i in 5:
			var a := rnd.randf_range(-0.25, 0.25)
			tint = rnd.randf_range(0.7, 1.0)
			plank(Vector3(s * 0.44 + a * 0.2, 0, -0.34 + i * 0.16), Vector3(s * (0.44 + rnd.randf_range(0.0, 0.12)), rnd.randf_range(0.22, 0.36), -0.34 + i * 0.16 + a), 0.035, 0.03, "bark")
	tint = 1.0
	for i in 12:
		put(Vector3(rnd.randf_range(-0.36, 0.36), 0.012 + i * 0.001, rnd.randf_range(-0.3, 0.42)), rnd.randf() * TAU)
		tint = rnd.randf_range(0.55, 0.85)
		poly([Vector3(-0.07, 0, -0.035), Vector3(0.07, 0, -0.035), Vector3(0.07, 0.01, 0.035), Vector3(-0.07, 0.01, 0.035)], Vector3.UP, "leaf")


# Gas

func gas_vent() -> void:
	## Paving that has heaved up round a crack.
	for i in 7:
		var a := TAU * i / 7 + rnd.randf_range(-0.2, 0.2)
		var far := rnd.randf_range(0.27, 0.36)
		tint = rnd.randf_range(0.6, 0.85)
		xf = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -rnd.randf_range(0.15, 0.4)), Vector3(cos(a) * far, 0.0, sin(a) * far))
		var s := rnd.randf_range(0.1, 0.16)
		box(Vector3(-s, -0.04, -s * 1.1), Vector3(s, 0.05, s * 1.1), "stone", "", 0.015)
	put(Vector3.ZERO)
	tint = 0.35
	turned([[0.012, 0.3], [0.012, 0.0]], "void", 10)


func gas_bubble() -> void:
	## A dome of slime, its foot at the origin.
	turned([[0.0, 0.1], [0.045, 0.092], [0.08, 0.062], [0.1, 0.0]], "moss_patch_0", 8)


func gas_plug() -> void:
	## Clay and a board over the crack, with two stones on it.
	turned([[0.0, 0.4], [0.06, 0.3], [0.09, 0.0]], "clay", 10, 1.0, 0.12)
	plank(Vector3(-0.36, 0.1, 0.05), Vector3(0.36, 0.1, -0.05), 0.26, 0.04, "wood", Vector3.UP)
	for x in [-0.2, 0.22]:
		put(Vector3(x, 0.12, 0), x * 4)
		box(Vector3(-0.1, 0, -0.08), Vector3(0.1, 0.12, 0.08), "stone", "", 0.02)


# Cracked column

func column_foot() -> void:
	box(Vector3(-0.38, 0, -0.38), Vector3(0.38, 0.16, 0.38), "crypt", "", 0.02)
	box(Vector3(-0.3, 0.16, -0.3), Vector3(0.3, 0.27, 0.3), "crypt", "crypt_pale", 0.03)
	turned([[0.27, 0.255], [0.34, 0.25], [0.37, 0.1], [0.34, 0.0]], "crypt", 8, 1.0, 0.05)
	for c in [[0.5, 0.26, 0.09], [0.44, -0.3, 0.07], [-0.5, 0.3, 0.1], [-0.2, 0.55, 0.06], [0.18, -0.52, 0.08]]:
		put(Vector3(c[0], 0, c[1]), c[0] * 5)
		box(Vector3(-c[2], 0, -c[2] * 0.7), Vector3(c[2], c[2] * 1.1, c[2] * 0.7), "cracked", "crypt_pale", c[2] * 0.3)


func column_shaft() -> void:
	## Eaten through just over the foot, so that it stands on a waist. Foot at the origin, which is the top of column_foot.
	turned([[0.0, 0.1], [0.05, 0.15], [0.12, 0.2], [0.3, 0.24], [1.1, 0.23]], "cracked", 8, 1.0, 0.06)
	xf = Transform3D(Basis(Vector3.BACK, 0.05), Vector3(-0.02, 1.1, 0.01))
	turned([[0.0, 0.2], [0.03, 0.23], [1.0, 0.215], [1.04, 0.26], [1.1, 0.26]], "cracked", 8, 1.0, 0.02)
	box(Vector3(-0.35, 1.1, -0.35), Vector3(0.35, 1.3, 0.35), "crypt", "crypt_pale", 0.02)
	put(Vector3.ZERO)


func drum(z: float, long: float, r: float, turn: float, roll := 0.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, roll), Vector3(rnd.randf_range(-0.07, 0.07), r * 0.9, z))
	turned([[-long / 2, 0.0], [-long / 2 + 0.02, r * 0.8], [-long / 2 + 0.07, r], [long / 2 - 0.06, r], [long / 2, r * 0.75], [long / 2 - 0.03, 0.0]], "cracked", 8, 1.0, 0.06)
	put(Vector3.ZERO)


func broken(count: int) -> void:
	for i in count:
		var s := rnd.randf_range(0.06, 0.16)
		tint = rnd.randf_range(0.85, 1.0)
		put(Vector3(rnd.randf_range(-0.42, 0.42), 0, rnd.randf_range(-0.42, 0.42)), rnd.randf() * TAU)
		box(Vector3(-s, 0, -s * 0.7), Vector3(s, s * 1.1, s * 0.7), "crypt", "crypt_pale", s * 0.35)
	put(Vector3.ZERO)
	tint = 1.0


func column_fall_a() -> void:
	drum(-0.02, 0.78, 0.29, 0.1)
	broken(7)


func column_fall_b() -> void:
	drum(-0.18, 0.5, 0.28, -0.16, 0.6)
	drum(0.3, 0.32, 0.26, 0.5, 1.2)
	broken(8)


func column_fall_c() -> void:
	drum(-0.22, 0.42, 0.28, 0.12, 0.3)
	xf = Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.25), Vector3(0.02, 0.02, 0.24))
	box(Vector3(-0.32, 0, -0.11), Vector3(0.32, 0.38, 0.11), "crypt", "crypt_pale", 0.02)
	broken(7)
