extends RefCounted
## Second parts: small layers that ride on a main shape from shapes.gd or forms.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const WHITE: Color = Color(1, 1, 1)
const PETALS: Array = [Color(0.55, 0.1, 0.3), Color(0.98, 0.5, 0.72), Color(1.0, 0.92, 0.96)]

static func reach(look: Dictionary, single: float) -> float:
	return maxf(single, look.get("area", 0.0))

static func falling(k: Kit, label: String, material: ShaderMaterial, look: Dictionary, count: int, size: Vector2) -> void:
	k.emit(label, count, 0.12, 1.25, size, material, {"from": "ring", "radius": reach(look, 0.95), "inner": 0.1, "height": 0.6, "offset": Vector3(0, 1.7, 0), "direction": Vector3.DOWN, "spread": 40.0, "speed": Vector2(0.5, 1.2), "gravity": Vector3(0, -0.5, 0), "turn": 160.0, "burst": 0.3, "turbulence": 1.0, "scale": [[0, 0.0], [0.12, 1.0], [0.85, 0.9], [1, 0.0]]})

static func part_petals(k: Kit, m: Dictionary, look: Dictionary) -> void:
	falling(k, "Petals", k.shader("glyph", Forms.glyphs(16, 2, PETALS, 1.0, {"flip": 0.8, "energy": 1.1})), look, 30, Vector2(0.13, 0.24))

static func part_feathers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	falling(k, "Feathers", k.shader("glyph", Forms.glyphs(36, 1, [Color(0.4, 0.42, 0.5), Color(0.82, 0.84, 0.9), WHITE], 1.0, {"flip": 0.5})), look, 20, Vector2(0.26, 0.42))

static func part_spores(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.emit("Spores", 44, 0.1, 1.3, Vector2(0.07, 0.16), k.motes(0, Color(0.7, 0.85, 0.25), Color(1.0, 1.0, 0.7), 1.7, 0.5), {"from": "ring", "radius": reach(look, 0.9), "inner": 0.1, "height": 0.5, "offset": Vector3(0, 0.4, 0), "spread": 50.0, "speed": Vector2(0.3, 1.0), "turbulence": 1.6, "burst": 0.3})

static func part_embers(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.emit("Embers", 40, 0.1, 1.0, Vector2(0.06, 0.15), k.motes(0, Color(1.0, 0.42, 0.08), Color(1.0, 0.9, 0.5), 2.6, 0.4), {"from": "ring", "radius": reach(look, 0.8), "inner": 0.1, "offset": Vector3(0, 0.2, 0), "spread": 25.0, "speed": Vector2(0.8, 2.6), "turbulence": 1.4, "burst": 0.2})

static func part_rubble(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.accent(k, Shapes.material("earth"), "Rubble", 0.05, reach(look, 0.7), 0.4, 24)

static func part_blood(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.accent(k, Shapes.material("blood"), "Blood", 0.2, reach(look, 0.5), 0.8, 26)

static func part_frost(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = Recipes.PALETTES["frost"]
	k.mark("Rime", reach(look, 1.2), Color(0.42, 0.68, 0.85), p[1], 1.0, [[0, 0.0], [0.08, 0.0], [0.2, 0.8], [1.1, 0.7], [1.6, 0.0]], [[0, 0.0], [0.12, 0.8], [0.8, 0.0]], {"cover": 0.45, "grain": 0.9})
	Forms.puffs(k, Shapes.material("frost"), "Cold", 18, 0.1, 1.0, Vector2(0.35, 0.7), {"from": "ring", "radius": reach(look, 0.9), "inner": 0.3, "offset": Vector3(0, 0.15, 0), "spread": 30.0, "speed": Vector2(0.1, 0.4)}, 0.5)

static func part_storm(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.accent(k, Shapes.material("storm"), "Bolts", 0.12, reach(look, 0.9), 1.2, 14)

static func part_scorch(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.mark("Scorch", reach(look, 1.1), Color(0.04, 0.025, 0.02), Color(1.0, 0.4, 0.08), 1.8, [[0, 0.0], [0.04, 0.0], [0.12, 0.95], [1.1, 0.85], [1.65, 0.0]], [[0, 0.0], [0.08, 1.3], [1.0, 0.0]], {"cover": 0.8})

static func part_pool(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.mark("Pool", reach(look, 1.15), (m["solid"][0] as Color).lerp(m["solid"][1], 0.35), m["light"][1], 0.9, [[0, 0.0], [0.08, 0.0], [0.3, 0.9], [1.1, 0.8], [1.65, 0.0]], [[0, 0.0], [0.2, 0.7], [1.0, 0.0]], {"cover": 0.8, "grain": 0.45})

static func part_waves(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 2:
		var ring: MeshInstance3D = k.band("Ringing" + str(index), 1.0, 0.1, m["light"][1], m["light"][2], 1.8, {"breakup": 0.35, "hard": 0.4})
		var at: float = 0.34 + index * 0.24
		ring.position.y = 0.08
		k.curve(ring, "scale", [[at, Vector3.ONE * 0.3, 0.45], [at + 0.5, Vector3.ONE * reach(look, 1.6)]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.0], [at + 0.3, 0.7], [at + 0.5, 0.0]])

static func part_burst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.flash(k, m, "Pop", 0.95, 0.7, 1.2)
	k.emit("PopRays", 30, 0.7, 0.34, Vector2(0.4, 0.9), k.motes(3, m["light"][1], m["light"][2], 2.4), {"radius": 0.1, "offset": Vector3(0, 0.8, 0), "speed": Vector2(3.5, 7.0), "damping": Vector2(8, 12), "stretch": 8.0, "spin": false})

static func part_shatter(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.emit("Splinters", 34, 0.62, 0.7, Vector2(0.12, 0.28), k.motes(2, m["light"][1], m["light"][2], 2.2), {"radius": 0.5, "offset": Vector3(0, 0.85, 0), "speed": Vector2(2.0, 4.6), "gravity": Vector3(0, -7, 0), "turn": 400.0})
	Forms.flash(k, m, "Crack", 0.9, 0.62, 1.1)

static func part_slash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 2:
		var arc: MeshInstance3D = k.band("Swipe" + str(index), 0.9, 0.34, m["light"][1], WHITE, 2.0, {"taper": 1.0, "breakup": 0.25, "hard": 0.5, "cover": 0.5, "upright": 1.0, "tilt": [0.8, -0.8][index], "camera_pull": 0.9, "through": 0.8}, PI * 0.95)
		var at: float = 0.42 + index * 0.14
		arc.position = Vector3(0, 0.85, 0)
		k.param(arc, "head", [[0, 0.0], [at, 0.0, 0.5], [at + 0.09, 1.0]])
		k.param(arc, "tail", [[0, 0.0], [at + 0.07, 0.0], [at + 0.3, 1.0]])
		k.param(arc, "amount", [[0, 0.0], [at, 1.2], [at + 0.16, 1.0], [at + 0.32, 0.0]])

static func part_shell(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 1.95
	var pane: MeshInstance3D = k.add("Ward", quad, k.shader("shell", {"deep": m["light"][0], "tint": m["light"][1], "core": m["light"][2], "energy": 1.1, "fill": 0.12}))
	pane.position.y = 0.82
	k.param(pane, "amount", [[0, 0.0], [0.5, 0.0], [0.6, 0.9], [1.1, 0.7], [1.5, 0.0]])
	k.param(pane, "built", [[0, 0.0], [0.5, 0.0, 0.8], [0.85, 1.0]])
	k.param(pane, "broken", [[0, 0.0], [1.15, 0.0], [1.5, 1.05]])

static func part_coil(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 3:
		var hoop: MeshInstance3D = k.band("Bind" + str(index), 0.62, 0.1, m["light"][1], m["light"][2], 1.6, {"breakup": 0.3, "along_scale": 5.0, "hard": 0.7, "cover": 0.8})
		var at: float = 0.3 + index * 0.08
		var lean: float = [0.3, -0.35, 0.15][index]
		k.curve(hoop, "position", [[0, Vector3(0, 0.35 + index * 0.38, 0)]])
		k.curve(hoop, "rotation", [[0, Vector3(lean, 0, lean * 0.7)], [1.4, Vector3(lean, 3.0 * signf(lean), lean * 0.7)]])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 2.2, 1.8], [at + 0.16, Vector3.ONE * 0.9], [at + 0.24, Vector3.ONE], [1.4, Vector3.ONE * 0.95]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.08, 1.0], [1.05, 0.9], [1.4, 0.0]])

static func part_orbit(k: Kit, m: Dictionary, look: Dictionary) -> void:
	for index: int in 3:
		var path: MeshInstance3D = k.band("Circling" + str(index), 0.95, 0.08, m["light"][1], m["light"][2], 2.0, {"taper": 1.0, "breakup": 0.2, "hard": 0.4}, PI * 0.8)
		var lean: Vector3 = Vector3(0.35 * (index - 1), index * 2.1, 0.25 * (1 - index))
		path.position.y = 0.55 + index * 0.25
		k.curve(path, "rotation", [[0.1, lean], [1.4, lean + Vector3(0, 10.0, 0)]])
		k.param(path, "amount", [[0, 0.0], [0.15, 0.0], [0.25, 1.0], [1.1, 0.8], [1.4, 0.0]])

static func part_light(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = Recipes.PALETTES["light"]
	var beam: MeshInstance3D = k.column("Moonbeam", 1.5, 3.4, Recipes.glow_ramp([p[0], (p[1] as Color).lerp(m["light"][1], 0.5), p[2]]), 0.9, {"shift": 0.7})
	k.param(beam, "amount", [[0, 0.0], [0.1, 1.0], [0.8, 0.7], [1.3, 0.0]])
	Forms.accent(k, Shapes.material("light"), "Sparkle", 0.25, 0.8, 1.2, 24)

static func part_fade(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.accent(k, Shapes.material("illusion"), "Flake", 0.4, 0.55, 1.2, 24)

static func part_pull(k: Kit, m: Dictionary, look: Dictionary) -> void:
	k.emit("Inward", 34, 0.5, 0.4, Vector2(0.35, 0.8), k.motes(3, m["light"][1], m["light"][2], 2.0), {"from": "shell", "radius": 1.4, "offset": Vector3(0, 0.8, 0), "radial": Vector2(-3.8, -3.0), "speed": Vector2(0.01, 0.02), "stretch": 8.0, "spin": false, "burst": 0.3, "scale": [[0, 0.3], [0.6, 1.0], [1, 0.3]]})
	Forms.flash(k, m, "Gone", 0.8, 0.95, 1.0)

static func part_cloud(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Forms.puffs(k, m, "Fumes", 24, 0.2, 1.2, Vector2(0.5, 1.0), {"from": "ring", "radius": reach(look, 1.0), "inner": 0.1, "offset": Vector3(0, 0.35, 0), "spread": 40.0, "speed": Vector2(0.2, 0.7), "burst": 0.4, "turbulence": 0.7}, 0.45)

## Small flyers pour out with the rest. flyer names the picture.
static func part_swarm(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var half: float = look.get("area", 1.0)
	var forward: bool = look["shape"] == "breath"
	k.emit("Swarm", 60, 0.0, 1.1, Vector2(0.18, 0.32), k.shader("glyph", Forms.glyphs(look["flyer"], 1, m["solid"], 1.0, {"energy": 1.1, "flip": 0.8})), {"radius": 0.2, "offset": Vector3(0, 0.8, -half if forward else 0.0), "direction": Vector3(0, 0.05, 1) if forward else Vector3.UP, "spread": 22.0 if forward else 90.0, "speed": Vector2(1.6, 3.2) * maxf(1.0, half), "damping": Vector2(0.6, 1.4) * maxf(1.0, half), "turbulence": 2.4, "spin": false, "burst": 0.3, "scale": [[0, 0.0], [0.1, 1.0], [0.85, 1.0], [1, 0.0]]})
