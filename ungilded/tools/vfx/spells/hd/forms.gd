extends RefCounted
## More main shapes for the palette in shapes.gd. Each reads the material's own matter (what the cloud of it is) and
## accent (what flies off it), so the same shape differs between fire, water and silk. area is a radius in metres, 0 for one creature.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Recipes = preload("res://tools/vfx/spells/hd/recipes.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const WHITE: Color = Color(1, 1, 1)

static func matter(m: Dictionary, opacity: float = 0.75) -> Dictionary:
	var p: Array = m["light"]
	var s: Array = m["solid"]
	match String(m["matter"]):
		"flame": return {"ramp": Recipes.fire_ramp(), "energy": 1.7, "additive": 0.6, "erode_start": 0.0, "noise_scale": 0.5, "roughness_amount": 1.7, "burnout": 0.5, "lift": 1.0}
		"smoke": return {"ramp": Recipes.smoke_ramp((s[0] as Color) * 0.7, (s[1] as Color).lerp(p[1], 0.3)), "energy": 0.95, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.4, "roughness_amount": 1.6, "opacity": opacity, "lift": 1.0}
		"liquid": return {"ramp": Kit.ramp([[0.0, s[0]], [0.35, s[1]], [0.75, p[1]], [1.0, p[2]]]), "energy": 1.15, "additive": 0.1, "erode_start": 0.0, "noise_scale": 0.6, "roughness_amount": 1.9, "opacity": 0.9, "lift": 1.0}
	return {"ramp": Recipes.glow_ramp(p), "energy": 1.15, "additive": 0.45, "erode_start": 0.0, "noise_scale": 0.42, "roughness_amount": 1.6, "opacity": opacity, "lift": 1.0}

static func glyphs(first: int, choices: int, from: Array, recolour: float = 1.0, more: Dictionary = {}) -> Dictionary:
	var values: Dictionary = Shapes.colours(from)
	values.merge({"atlas": load("res://assets/sprites/fx/spell_glyphs.res"), "first": first, "choices": choices, "recolour": recolour})
	values.merge(more, true)
	return values

## The bits a material sheds, over a radius, from a moment on.
static func accent(k: Kit, m: Dictionary, label: String, at: float, radius: float, height: float = 0.7, count: int = 26) -> void:
	var p: Array = m["light"]
	var from: Dictionary = {"from": "ring", "radius": radius, "inner": radius * 0.2, "height": height, "offset": Vector3(0, height * 0.6, 0), "burst": 0.4}
	match String(m["accent"]):
		"embers": k.emit(label, count + 10, at, 0.85, Vector2(0.06, 0.15), k.motes(0, p[1], p[2], 2.6, 0.4), from.merged({"spread": 25.0, "speed": Vector2(0.8, 2.4), "turbulence": 1.4}, true))
		"drops": k.emit(label, count + 10, at, 0.7, Vector2(0.09, 0.22), k.motes(0, p[1], p[2], 1.7), from.merged({"spread": 45.0, "speed": Vector2(2.0, 4.4), "gravity": Vector3(0, -10, 0), "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]}, true))
		"bubbles": k.emit(label, count, at, 0.8, Vector2(0.1, 0.26), k.motes(0, p[1], p[2], 1.5), from.merged({"spread": 12.0, "speed": Vector2(0.4, 1.3), "scale": [[0, 0.1], [0.75, 1.0], [0.85, 1.35], [0.9, 0.0], [1, 0.0]]}, true))
		"grains": k.emit(label, count * 3, at, 0.8, Vector2(0.04, 0.1), k.motes(2, p[1], p[2], 1.3), from.merged({"spread": 60.0, "speed": Vector2(1.0, 3.0), "gravity": Vector3(0, -5, 0), "scale": [[0, 1.0], [0.8, 0.8], [1, 0.0]]}, true))
		"stars": k.emit(label, 10 + count / 4, at, 0.55, Vector2(0.3, 0.7), k.motes(1, p[1], WHITE, 2.4), from.merged({"spread": 10.0, "speed": Vector2(0.2, 0.8), "burst": 0.1, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]}, true))
		"streaks": k.emit(label, count, at, 0.5, Vector2(0.35, 0.8), k.motes(3, p[1], p[2], 2.0), from.merged({"spread": 4.0, "speed": Vector2(1.8, 4.2), "stretch": 9.0, "spin": false}, true))
		"wisps": k.emit(label, count, at, 0.9, Vector2(0.3, 0.75), k.motes(3, p[1], p[2], 1.7), from.merged({"spread": 14.0, "speed": Vector2(0.7, 1.9), "stretch": 5.0, "spin": false, "turbulence": 1.8}, true))
		"leaves": k.emit(label, count, at, 1.05, Vector2(0.16, 0.32), k.shader("glyph", glyphs(16, 4, p, 0.0, {"energy": 1.1, "flip": 0.7})), from.merged({"spread": 60.0, "speed": Vector2(0.8, 2.2), "damping": Vector2(1, 2), "gravity": Vector3(0, -1.6, 0), "turn": 220.0, "turbulence": 0.8, "scale": [[0, 0.3], [0.15, 1.0], [0.85, 0.9], [1, 0.0]]}, true))
		"rubble": k.emit(label, count, at, 0.85, Vector2(0.12, 0.3), k.shader("glyph", glyphs(15, 1, m["solid"])), from.merged({"spread": 30.0, "speed": Vector2(2.4, 5.2), "gravity": Vector3(0, -12, 0), "turn": 400.0, "scale": [[0, 1.0], [0.85, 1.0], [1, 0.0]]}, true))
		"bones": k.emit(label, count / 2, at, 0.95, Vector2(0.25, 0.42), k.shader("glyph", glyphs(8, 7, m["solid"], 0.8)), from.merged({"spread": 30.0, "speed": Vector2(2.6, 5.0), "gravity": Vector3(0, -11, 0), "turn": 400.0, "scale": [[0, 1.0], [0.88, 1.0], [1, 0.0]]}, true))
		"sparks":
			k.emit(label, count, at, 0.42, Vector2(0.3, 0.7), k.motes(3, p[1], p[2], 2.6), from.merged({"spread": 70.0, "speed": Vector2(2.6, 6.0), "gravity": Vector3(0, -9, 0), "stretch": 9.0, "spin": false}, true))
		"bolts":
			var values: Dictionary = glyphs(27, 1, p, 1.0, {"energy": 1.8})
			k.emit(label, 14, at, 0.22, Vector2(0.35, 0.85), k.shader("glyph", values), from.merged({"burst": 0.0, "speed": Vector2.ZERO, "scale": [[0, 1.0], [0.4, 0.7], [0.5, 1.0], [1, 0.6]]}, true))
		"notes":
			for index: int in 3:
				var ring: MeshInstance3D = k.band(label + str(index), radius, 0.05, p[1], p[2], 1.6, {"breakup": 0.05, "hard": 0.6})
				var start: float = at + index * 0.12
				ring.position.y = 0.25 + index * 0.45
				k.curve(ring, "scale", [[start, Vector3.ONE * 0.5, 0.5], [start + 0.45, Vector3.ONE * 1.35]])
				k.param(ring, "amount", [[0, 0.0], [start, 0.0], [start + 0.04, 0.9], [start + 0.45, 0.0]])
		"ticks":
			var dial: MeshInstance3D = k.band(label, maxf(0.8, radius * 0.9), 0.24, p[1], p[2], 1.9, {"ticks": 12.0, "breakup": 0.1, "hard": 0.8})
			dial.position.y = 0.06
			k.curve(dial, "rotation", [[0, Vector3.ZERO, 1.6], [1.4, Vector3(0, -6.0, 0)]])
			k.param(dial, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [0.9, 0.8], [1.35, 0.0]])
		"threads":
			k.emit(label, count, at, 0.8, Vector2(0.6, 1.3), k.motes(3, p[1], p[2], 1.3), from.merged({"spread": 80.0, "speed": Vector2(0.6, 1.8), "damping": Vector2(2, 3), "stretch": 26.0, "spin": false}, true))
		"prisms":
			for index: int in 3:
				var tint: Color = [Color(1.0, 0.45, 0.6), Color(0.5, 1.0, 0.8), Color(0.45, 0.6, 1.0)][index]
				k.emit(label + str(index), count / 3 + 2, at + index * 0.05, 0.75, Vector2(0.08, 0.19), k.motes(2, tint, WHITE, 2.0, 0.5), from.merged({"spread": 40.0, "speed": Vector2(0.5, 1.6), "turn": 200.0}, true))
		_:
			k.emit(label, count, at, 0.75, Vector2(0.09, 0.22), k.motes(int(m["mote"]), p[1], p[2], 2.1, 0.3), from.merged({"spread": 40.0, "speed": Vector2(0.5, 1.8), "turn": 200.0, "turbulence": 0.9}, true))

static func puffs(k: Kit, m: Dictionary, label: String, count: int, at: float, seconds: float, size: Vector2, options: Dictionary, opacity: float = 0.75) -> void:
	k.emit(label, count, at, seconds, size, k.shader("puff", matter(m, opacity)), {"scale": [[0, 0.4], [0.3, 1.0], [1, 1.15]]}.merged(options, true))

static func flash(k: Kit, m: Dictionary, label: String, radius: float, at: float, energy: float = 1.1, height: float = 0.8) -> void:
	var p: Array = m["light"]
	k.halo(label, radius, height, p[1], (p[2] as Color).lerp(WHITE, 0.4), energy, [[0, 0.0], [maxf(0.001, at - 0.01), 0.0], [at, 1.1], [at + 0.06, 0.9], [at + 0.22, 0.0, 0.5]], 2.4, 0.7, 0.7)

## Pictures, chunks or lights circle the creature. With an icon the pictures are that icon.
static func orbit(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(0.85, area * 0.72)
	var count: int = 5 if area <= 0.0 else 9
	Shapes.floor_light(k, m, maxf(1.5, area), 1.6, 0.9)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 31
	var pivot: Node3D = Node3D.new()
	pivot.name = "Orbit"
	k.root.add_child(pivot)
	k.curve(pivot, "rotation", [[0, Vector3.ZERO, 0.7], [1.6, Vector3(0, -9.5, 0)]])
	k.curve(pivot, "position", [[0, Vector3(0, 0.25, 0), 0.5], [0.45, Vector3(0, 0.75, 0)], [1.6, Vector3(0, 0.95, 0)]])
	k.curve(pivot, "scale", [[0, Vector3.ONE * 0.3, 0.4], [0.3, Vector3.ONE * 1.1], [0.42, Vector3.ONE], [1.2, Vector3.ONE], [1.55, Vector3.ONE * (0.25 if look.get("closing", false) else 1.3), 1.6]])
	for index: int in count:
		var angle: float = index * TAU / count
		var at: Vector3 = Vector3(cos(angle) * reach, 0.22 * sin(index * 2.4), sin(angle) * reach)
		var item: MeshInstance3D
		if look.has("icon"):
			var quad: QuadMesh = QuadMesh.new()
			quad.size = Vector2.ONE * 0.55
			item = k.add("Item" + str(index), quad, k.shader("glyph", glyphs(look["icon"], 1, m["solid"], 1.0, {"energy": 1.3})))
		elif m["hard"]:
			var values: Dictionary = Shapes.colours(m["solid"])
			values.merge({"vein": 0.1, "rim": 0.3})
			item = k.crystal("Item" + str(index), random.randf_range(0.28, 0.46), random.randf_range(0.11, 0.17), 40 + index, values, 5, true)
			item.rotation = Vector3(random.randf() * 3.0, random.randf() * 3.0, 0)
		else:
			item = k.halo("Item" + str(index), 0.42, 0.0, p[1], (p[2] as Color).lerp(WHITE, 0.6), 6.0, [[0, 0.0], [0.05, 1.0], [1.2, 1.0], [1.55, 0.0]], 3.2, 0.5, 0.1, pivot)
		if item.get_parent() != pivot:
			item.get_parent().remove_child(item)
			pivot.add_child(item)
		item.position = at
		if look.has("icon") or m["hard"]:
			k.curve(item, "scale", [[0, Vector3.ONE * 0.001], [0.04 + index * 0.02, Vector3.ONE * 0.001, 0.4], [0.2 + index * 0.02, Vector3.ONE * 1.2], [0.3 + index * 0.02, Vector3.ONE], [1.25, Vector3.ONE], [1.5, Vector3.ONE * 0.001, 2.0]])
	for index: int in 2:
		var path: MeshInstance3D = k.band("Path" + str(index), reach, 0.07, p[1], p[2], 1.4, {"taper": 1.0, "breakup": 0.5, "along_scale": 5.0, "cover": 0.4}, PI * 0.9, pivot)
		path.rotation.y = index * PI
		k.param(path, "amount", [[0, 0.0], [0.15, 0.9], [1.1, 0.7], [1.45, 0.0]])
	accent(k, m, "Shed", 0.15, reach, 0.8, 20)

## A sign over the head, a beam behind it and light that falls round the body.
static func crest(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.6, 0.9)
	var beam: MeshInstance3D = k.column("Beam", 1.3, 2.9, Recipes.glow_ramp(p), 0.7, {})
	k.param(beam, "amount", [[0, 0.0], [0.05, 0.0], [0.2, 1.0], [0.6, 0.6], [1.2, 0.0]])
	for index: int in 2:
		var hoop: MeshInstance3D = k.band("Fall" + str(index), 0.55, 0.09, p[1], p[2], 1.5, {"breakup": 0.7, "along_scale": 5.0, "hard": 0.4, "cover": 0.5})
		var at: float = 0.4 + index * 0.16
		k.curve(hoop, "position", [[at, Vector3(0, 2.2, 0), 1.4], [at + 0.5, Vector3(0, 0.1, 0)]])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 0.5], [at + 0.5, Vector3.ONE * 1.5]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [at + 0.35, 0.7], [at + 0.5, 0.0]])
	accent(k, m, "Shed", 0.42, 0.65, 1.2, 20)
	var area: float = look.get("area", 0.0)
	for index: int in (2 if area > 0.0 else 0):
		var reached: MeshInstance3D = k.band("Reach" + str(index), 1.0, 0.1, p[1], p[2], 1.7, {"breakup": 0.5, "along_scale": 7.0, "cover": 0.5})
		var start: float = 0.45 + index * 0.18
		reached.position.y = 0.08
		k.curve(reached, "scale", [[start, Vector3.ONE * 0.3, 0.5], [start + 0.55, Vector3.ONE * area]])
		k.param(reached, "amount", [[0, 0.0], [start, 0.0], [start + 0.04, 1.1], [start + 0.6, 0.8], [start + 0.95, 0.0]])
	if look.get("halo", false):
		var ring: MeshInstance3D = k.band("Halo", 0.36, 0.1, p[1], p[2], 2.4, {"breakup": 0.05, "hard": 0.7, "cover": 0.8})
		k.curve(ring, "position", [[0, Vector3(0, 2.6, 0), 0.5], [0.4, Vector3(0, 1.72, 0)], [1.5, Vector3(0, 1.78, 0)]])
		k.curve(ring, "rotation", [[0, Vector3(0.25, 0, 0.1)], [1.5, Vector3(0.25, 5.0, 0.1)]])
		k.param(ring, "amount", [[0, 0.0], [0.2, 1.0], [1.2, 1.0], [1.5, 0.0]])
		k.halo("HaloLight", 0.9, 1.75, p[1], p[2], 1.0, [[0, 0.0], [0.38, 0.0], [0.42, 1.2], [1.4, 0.0]], 2.2, 0.8, -0.2)

## Rings roll out over the floor, one after another, with the material riding on them.
static func waves(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.5, area)
	Shapes.floor_light(k, m, reach * 1.1, 1.4, 1.0)
	# The way it rolls out is the material's: gusts turn, stone breaks up, thought beats twice, the rest ring.
	var style: String = {"streaks": "gust", "rubble": "broken", "notes": "ring", "wisps": "gust", "leaves": "broken"}.get(m["accent"], "ring")
	if m["mote"] == 0 and m["accent"] == "motes":
		style = "beat"
	for index: int in {"gust": 6, "broken": 3, "beat": 4}.get(style, 4):
		var ring: MeshInstance3D
		match style:
			"gust":
				ring = k.band("Wave" + str(index), 1.0 - (index % 3) * 0.16, 0.3, p[1], p[2], 1.6, {"taper": 1.0, "breakup": 0.6, "along_scale": 2.0, "cover": 0.45}, PI * 0.75)
			"broken":
				ring = k.band("Wave" + str(index), 1.0, 0.34 - index * 0.05, p[1], p[2], 1.5, {"breakup": 1.3, "along_scale": 9.0, "hard": 0.8, "cover": 0.8})
			"beat":
				ring = k.band("Wave" + str(index), 1.0, 0.3 if index % 2 == 0 else 0.1, p[1], p[2], 1.6, {"breakup": 0.25, "along_scale": 4.0, "hard": 0.2, "cover": 0.5})
			_:
				ring = k.band("Wave" + str(index), 1.0, 0.24 - index * 0.03, p[1], p[2], 1.7, {"breakup": 0.45 + index * 0.12, "along_scale": 6.0, "hard": 0.4, "cover": 0.5})
		var at: float = 0.03 + index * 0.17
		if style == "gust":
			at = 0.03 + index * 0.08
			k.curve(ring, "rotation", [[at, Vector3(0, index * 2.1, 0), 0.6], [at + 0.62, Vector3(0, index * 2.1 - 2.6, 0)]])
		elif style == "beat":
			at = 0.03 + (index / 2) * 0.42 + (index % 2) * 0.1
		ring.position.y = 0.07 + index * 0.015
		k.curve(ring, "scale", [[at, Vector3.ONE * 0.2, 0.5], [at + 0.62, Vector3.ONE * reach]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.03, 1.1], [at + 0.35, 0.8], [at + 0.62, 0.0]])
	flash(k, m, "Start", 0.85, 0.05, 0.9)
	puffs(k, m, "Roll", 26, 0.06, 0.75, Vector2(0.35, 0.7) * minf(1.5, maxf(1.0, reach * 0.4)), {"from": "ring", "radius": 0.3, "inner": 0.2, "offset": Vector3(0, 0.16, 0), "spread": 15.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.6, 2.6) * reach * 0.8, "radial_curve": [[0, 1.0], [0.5, 0.4], [1, 0.05]]}, 0.55)
	accent(k, m, "Shed", 0.12, reach * 0.75, 0.6, 26)

## Everything leaves the middle at once.
static func burst(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.1, area)
	var h: float = 0.75
	Shapes.floor_light(k, m, reach * 1.4, 1.2, 1.5)
	flash(k, m, "Flash", 0.95 * sqrt(reach), 0.03, 1.4, h)
	puffs(k, m, "Core", 26, 0.02, 0.5, Vector2(0.5, 1.0) * sqrt(reach), {"radius": 0.15, "offset": Vector3(0, h, 0), "speed": Vector2(1.6, 4.2) * sqrt(reach), "damping": Vector2(4, 7)}, 0.9)
	puffs(k, m, "Skirt", 24, 0.05, 0.8, Vector2(0.4, 0.8), {"from": "ring", "radius": 0.3, "offset": Vector3(0, 0.15, 0), "spread": 15.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(2.0, 3.6) * reach * 0.7, "radial_curve": [[0, 1.0], [0.4, 0.35], [1, 0.03]]}, 0.55)
	var ring: MeshInstance3D = k.band("Ring", 1.0, 0.14, p[1], p[2], 2.0, {"breakup": 0.5, "along_scale": 6.0})
	ring.position.y = 0.08
	k.curve(ring, "scale", [[0.03, Vector3.ONE * 0.2, 0.35], [0.36, Vector3.ONE * reach * 1.15]])
	k.param(ring, "amount", [[0, 0.0], [0.03, 1.2], [0.2, 0.8], [0.38, 0.0]])
	k.emit("Rays", 34, 0.02, 0.34, Vector2(0.5, 1.1), k.motes(3, p[1], p[2], 2.4), {"radius": 0.1, "offset": Vector3(0, h, 0), "speed": Vector2(4.0, 8.5) * sqrt(reach), "damping": Vector2(9, 14), "stretch": 9.0, "spin": false})
	accent(k, m, "Shed", 0.05, reach * 0.6, 0.9, 30)

## A shaft of the material stands over the creature.
static func pillar(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(0.75, area)
	Shapes.floor_light(k, m, reach * 1.8, 1.5, 1.4)
	var flame: float = 0.8 if m["matter"] == "flame" else 0.0
	for index: int in (7 if area > 0.0 else 0):
		var place: float = index * 2.39996
		var beam: MeshInstance3D = k.column("Beam" + str(index), 1.5, 2.2 + 0.5 * (index % 3), Recipes.fire_ramp() if flame > 0.0 else Recipes.glow_ramp(p), 0.75, {"flame": flame, "shift": index * 0.23})
		beam.position = Vector3(cos(place), 0, sin(place)) * area * 0.85 * sqrt((index + 0.4) / 7.0)
		var start: float = 0.04 + index * 0.05
		k.curve(beam, "scale", [[start, Vector3(0.2, 1.0, 1.0), 0.4], [start + 0.14, Vector3.ONE], [1.35, Vector3(0.35, 1.0, 1.0), 1.8]])
		k.param(beam, "amount", [[0, 0.0], [start, 0.0], [start + 0.08, 1.1], [0.95, 0.8], [1.4, 0.0]])
		k.param(beam, "age", [[0, 0.0], [1.4, 1.4]])
	for index: int in (2 if area <= 0.0 else 0):
		var shaft: MeshInstance3D = k.column("Shaft" + str(index), reach * [2.3, 1.2][index], [3.4, 4.2][index], Recipes.fire_ramp() if flame > 0.0 else Recipes.glow_ramp(p), [0.6, 0.7][index], {"flame": flame, "shift": index * 0.37})
		k.curve(shaft, "scale", [[0.02, Vector3(0.2, 1.0, 1.0), 0.4], [0.16, Vector3(1.15, 1.0, 1.0)], [0.3, Vector3.ONE], [1.35, Vector3(0.35, 1.0, 1.0), 1.8]])
		k.param(shaft, "amount", [[0, 0.0], [0.03, 0.9], [0.1, 1.3], [0.9, 0.9], [1.4, 0.0]])
		k.param(shaft, "age", [[0, 0.0], [1.4, 1.4]])
	for index: int in 3:
		var ring: MeshInstance3D = k.band("Climb" + str(index), reach, 0.1, p[1], p[2], 1.7, {"breakup": 0.6, "along_scale": 5.0, "cover": 0.4})
		var at: float = 0.12 + index * 0.24
		k.curve(ring, "position", [[at, Vector3(0, 0.05, 0), 0.7], [at + 0.6, Vector3(0, 2.3, 0)]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.05, 1.0], [at + 0.35, 0.7], [at + 0.6, 0.0]])
	puffs(k, m, "Foot", 20, 0.05, 0.8, Vector2(0.3, 0.65), {"from": "ring", "radius": reach, "inner": reach * 0.8, "offset": Vector3(0, 0.14, 0), "spread": 25.0, "speed": Vector2(0.2, 0.8), "radial": Vector2(0.6, 1.6)}, 0.6)
	accent(k, m, "Shed", 0.15, reach * 0.8, 1.2, 26)

## A funnel turns round the creature, narrow at the feet.
static func swirl(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(0.85, area * 0.6)
	Shapes.floor_light(k, m, reach * 1.8, 1.6, 0.9)
	var pivot: Node3D = Node3D.new()
	pivot.name = "Funnel"
	k.root.add_child(pivot)
	k.curve(pivot, "scale", [[0, Vector3(0.3, 0.2, 0.3), 0.5], [0.3, Vector3(1.08, 1.05, 1.08)], [1.1, Vector3.ONE], [1.55, Vector3(1.5, 1.25, 1.5)]])
	for index: int in 7:
		var up: float = index / 6.0
		var hoop: MeshInstance3D = k.band("Turn" + str(index), reach * (0.42 + up * 0.75), 0.24 + up * 0.1, p[1], p[2], 1.35, {"taper": 0.9, "breakup": 0.75, "along_scale": 4.0, "cover": 0.5}, TAU * 0.8, pivot)
		var lean: Vector3 = Vector3(0.2 * sin(index * 1.9), 0, 0.2 * cos(index * 1.3))
		hoop.position.y = 0.1 + up * 1.75
		k.curve(hoop, "rotation", [[0, lean + Vector3(0, index * 1.1, 0)], [1.55, lean + Vector3(0, index * 1.1 - 15.0 + up * 5.0, 0)]])
		k.param(hoop, "amount", [[0, 0.0], [0.03 + up * 0.18, 0.0], [0.12 + up * 0.18, 1.0], [1.05, 0.85], [1.5, 0.0]])
	puffs(k, m, "Foot", 24, 0.04, 0.9, Vector2(0.3, 0.6), {"from": "ring", "radius": reach * 0.7, "inner": reach * 0.4, "offset": Vector3(0, 0.12, 0), "spread": 30.0, "speed": Vector2(0.3, 1.0), "radial": Vector2(0.8, 1.8), "burst": 0.3}, 0.5)
	accent(k, m, "Shed", 0.1, reach, 1.4, 34)

## The creature swells: hoops climb and widen, light presses out of the body.
static func grow(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.6, 1.5, 1.2)
	k.halo("Body", 0.85, 0.75, p[1], p[2], 0.9, [[0, 0.0], [0.12, 0.7], [0.4, 0.4], [0.5, 1.2], [1.2, 0.0]], 2.2, 0.0, -0.4)
	for index: int in 5:
		var hoop: MeshInstance3D = k.band("Climb" + str(index), 0.5, 0.13, p[1], p[2], 1.6, {"breakup": 0.5, "along_scale": 4.0, "hard": 0.5, "cover": 0.5})
		var at: float = 0.04 + index * 0.1
		k.curve(hoop, "position", [[at, Vector3(0, 0.05, 0), 0.6], [at + 0.62, Vector3(0, 2.1, 0)]])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 0.8, 1.4], [at + 0.62, Vector3.ONE * (1.6 + index * 0.18)]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [at + 0.4, 0.8], [at + 0.62, 0.0]])
	k.emit("Gather", 26, 0.0, 0.4, Vector2(0.25, 0.5), k.motes(3, p[1], p[2], 2.0), {"from": "shell", "radius": 1.3, "offset": Vector3(0, 0.75, 0), "radial": Vector2(-3.4, -2.6), "speed": Vector2(0.01, 0.02), "stretch": 7.0, "spin": false, "burst": 0.4, "scale": [[0, 0.3], [0.5, 1.0], [1, 0.4]]})
	puffs(k, m, "Swell", 22, 0.46, 0.7, Vector2(0.35, 0.75), {"from": "shell", "radius": 0.5, "offset": Vector3(0, 0.75, 0), "radial": Vector2(1.4, 2.6), "radial_curve": [[0, 1.0], [0.5, 0.3], [1, 0.0]], "speed": Vector2(0.05, 0.1)}, 0.6)
	flash(k, m, "Peak", 1.1, 0.5, 1.0)
	accent(k, m, "Shed", 0.5, 0.8, 1.1, 26)

## The floor turns and drags everything to the middle, which snaps shut.
static func pull(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.5, area)
	Shapes.floor_light(k, m, reach * 1.2, 1.5, 1.0)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * reach * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var hole: MeshInstance3D = k.add("Turning", quad, k.shader("whirl", {"deep": (m["solid"][0] as Color) * 0.7, "tint": (m["solid"][1] as Color).lerp(p[1], 0.5), "core": p[2], "energy": 1.0, "cells": reach * 44.0, "arms": 4.0, "twist": 9.0, "cover": 0.65}))
	hole.position.y = 0.045
	k.param(hole, "amount", [[0, 0.0], [0.05, 0.9], [0.95, 0.9], [1.4, 0.0]])
	k.param(hole, "open", [[0, 0.3, 0.5], [0.25, 1.0], [0.8, 0.95], [1.3, 0.1, 1.8]])
	k.param(hole, "turn", [[0, 0.0], [1.4, -2.2]])
	for index: int in 3:
		var ring: MeshInstance3D = k.band("Close" + str(index), 1.0, 0.12, p[1], p[2], 1.7, {"breakup": 0.6, "along_scale": 6.0, "cover": 0.4})
		var at: float = 0.05 + index * 0.2
		ring.position.y = 0.1 + index * 0.25
		k.curve(ring, "scale", [[at, Vector3.ONE * reach, 1.8], [at + 0.45, Vector3.ONE * 0.3]])
		k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.1, 0.9], [at + 0.4, 1.1], [at + 0.45, 0.0]])
	k.emit("Drag", 44, 0.0, 0.42, Vector2(0.35, 0.8), k.motes(3, p[1], p[2], 2.0), {"from": "ring", "radius": reach, "inner": reach * 0.75, "height": 0.8, "offset": Vector3(0, 0.6, 0), "speed": Vector2(0.01, 0.02), "radial": Vector2(-2.4, -1.8) * reach, "stretch": 8.0, "spin": false, "burst": 0.1, "scale": [[0, 0.2], [0.6, 1.0], [1, 0.2]]})
	puffs(k, m, "Haze", 22, 0.05, 0.8, Vector2(0.35, 0.7), {"from": "ring", "radius": reach, "inner": reach * 0.7, "offset": Vector3(0, 0.15, 0), "speed": Vector2(0.05, 0.2), "radial": Vector2(-1.1, -0.7) * reach, "burst": 0.3}, 0.55)
	flash(k, m, "Snap", 0.95, 0.72, 1.2)
	accent(k, m, "Shed", 0.72, 0.6, 0.8, 22)

## A barrier rises across the line, plank by plank. length runs along x; a line spell turns it to the aim.
static func wall(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var length: float = look.get("length", 4.0)
	var along_aim: bool = look.has("length")
	var count: int = int(clampf(length * 2.2, 8.0, 22.0))
	var flat: bool = look.get("paving", false)
	Shapes.floor_light(k, m, length * 0.55, 1.7, 0.9)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var glowing: bool = m["matter"] == "mist" and m["accent"] == "stars"
	var living: bool = m["accent"] == "leaves"
	if look.get("trench", false):
		var cut: MeshInstance3D = k.mark("Trench", length * 0.55, Color(0.015, 0.01, 0.01), p[1], 1.0, [[0, 0.0], [0.03, 0.0], [0.2, 1.0], [1.35, 1.0], [1.7, 0.0]], [[0, 0.0], [0.1, 1.2], [0.8, 0.0]], {"cover": 0.97, "grain": 0.35})
		k.curve(cut, "scale", [[0.02, Vector3(0.1, 1, 0.2), 0.5], [0.3, Vector3(1.0, 1.0, 0.42)]])
		count = 0
		for side: int in 2:
			for index: int in 9:
				var bank: MeshInstance3D = Shapes.fang(k, "Bank" + str(side) + str(index), random.randf_range(0.3, 0.6), random.randf_range(0.2, 0.32), random, Shapes.colours(m["solid"]).merged({"vein": 0.1, "rim": 0.2}))
				bank.position = Vector3((index - 4) * length * 0.115, 0, (0.72 if side == 0 else -0.72) + random.randf_range(-0.08, 0.08))
				var up: float = 0.06 + absf(index - 4) * 0.035
				k.curve(bank, "scale", [[0, Vector3.ONE * 0.001], [up, Vector3(1.0, 0.001, 1.0), 0.4], [up + 0.12, Vector3(1.0, 1.15, 1.0)], [up + 0.2, Vector3.ONE], [1.3, Vector3.ONE], [1.6, Vector3(1.0, 0.02, 1.0), 2.0]])
	for index: int in (count * 2 if living else count):
		var t: float = (index + 0.5) / (count * 2 if living else count) - 0.5
		var spot: Vector3 = Vector3(t * length, 0, random.randf_range(-0.1, 0.1))
		if along_aim:
			spot = Vector3(spot.z, 0, spot.x)
		var at: float = 0.03 + (absf(t) if not along_aim else t + 0.5) * 0.4
		if living:
			var points: Array[Vector3] = []
			var way: float = index * 1.9
			var tall: float = random.randf_range(0.9, 1.5)
			for step: int in 14:
				var u: float = step / 13.0
				points.append(Vector3(cos(way + u * 4.0), 0, sin(way + u * 4.0)) * (0.1 + 0.28 * sin(u * PI)) + Vector3.UP * (tall * sin(u * 1.75) - 0.06))
			var stem: MeshInstance3D = k.add("Stem" + str(index), Shapes.tube(points, 0.085, 5), k.shader("strand", Shapes.colours(m["solid"]).merged({"thick": 0.085, "energy": 0.95})))
			stem.position = spot
			k.param(stem, "head", [[0, 0.0], [at, 0.0, 0.6], [at + 0.3, 1.15]])
			k.param(stem, "dissolve", [[0, 0.0], [1.25, 0.0], [1.6, 1.05]])
			if index % 2 == 0:
				k.emit("Bush" + str(index / 2), 9, at + 0.12, 1.35 - at, Vector2(0.3, 0.52), k.shader("glyph", glyphs(16, 4, p, 0.0, {"energy": 1.0})), {"from": "shell", "radius": 0.34, "offset": spot + Vector3(0, tall * 0.55, 0), "burst": 0.9, "scale": [[0, 0.0], [0.12, 1.1], [0.2, 1.0], [0.85, 1.0], [1, 0.0]]})
		elif m["hard"]:
			var values: Dictionary = Shapes.colours(m["solid"])
			values.merge({"vein": 0.1, "rim": 0.25})
			if flat:
				for tone: String in ["dark", "mid", "bright"]:
					values[tone] = (values[tone] as Color) * [0.55, 0.72, 0.5][index % 3]
			var slab: MeshInstance3D = Shapes.fang(k, "Slab" + str(index), random.randf_range(1.2, 1.75) if not flat else 0.22, length / count * (0.95 if not flat else 1.3), random, values)
			slab.position = spot
			k.curve(slab, "scale", [[0, Vector3.ONE * 0.001], [at, Vector3(1.0, 0.001, 1.0), 0.4], [at + 0.12, Vector3(1.0, 1.15, 1.0)], [at + 0.2, Vector3.ONE], [1.3, Vector3.ONE], [1.6, Vector3(1.0, 0.02, 1.0), 2.0]])
			k.param(slab, "dissolve", [[0, 0.0], [1.25, 0.0], [1.6, 1.05]])
		else:
			var sheet: MeshInstance3D = k.column("Sheet" + str(index), length / count * 3.0, random.randf_range(1.9, 2.6), Recipes.fire_ramp() if m["matter"] == "flame" else (matter(m)["ramp"] if m["matter"] == "smoke" else Recipes.glow_ramp(p)), 1.0 if m["matter"] != "smoke" else 1.3, {"flame": 0.0 if glowing else 0.55, "shift": index * 0.31, "additive": 0.0 if m["matter"] == "smoke" else 0.75})
			sheet.position = spot
			k.param(sheet, "amount", [[0, 0.0], [at, 0.0], [at + 0.12, 1.2], [1.2, 0.95], [1.6, 0.0]])
			k.param(sheet, "age", [[0, 0.0], [1.6, 1.8]])
	for index: int in 3:
		var spot: Vector3 = Vector3((index - 1) * length * 0.33, 0.12, 0)
		if along_aim:
			spot = Vector3(0, 0.12, spot.x)
		puffs(k, m, "Base" + str(index), 14, 0.05, 0.9, Vector2(0.35, 0.75), {"radius": length * 0.17, "offset": spot, "spread": 60.0, "speed": Vector2(0.3, 1.1), "damping": Vector2(1, 2)}, 0.95 if m["matter"] == "smoke" and not m["hard"] else 0.6)
	accent(k, m, "Shed", 0.1, 0.9, 1.0, 24)

## The material hangs in the air and rolls.
static func cloud(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.0, area)
	Shapes.floor_light(k, m, reach * 1.2, 1.8, 0.7)
	var big: float = sqrt(reach) * float(look.get("puff", 1.0))
	puffs(k, m, "Low", 40, 0.02, 1.5, Vector2(0.7, 1.35) * big, {"from": "ring", "radius": reach * 0.85, "inner": 0.05, "height": 0.2, "offset": Vector3(0, 0.3, 0), "spread": 60.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(0.1, 0.5), "burst": 0.7, "turbulence": 0.6}, 0.42 * float(look.get("dim", 1.0)))
	puffs(k, m, "High", 26, 0.12, 1.4, Vector2(0.5, 1.05) * big, {"from": "ring", "radius": reach * 0.6, "inner": 0.05, "height": 0.8, "offset": Vector3(0, 0.95, 0), "spread": 60.0, "speed": Vector2(0.1, 0.4), "burst": 0.6, "turbulence": 0.6}, 0.28 * float(look.get("dim", 1.0)))
	for label: String in ["Low", "High"]:
		var haze: ShaderMaterial = (k.root.get_node(label) as GPUParticles3D).material_override
		haze.set_shader_parameter("energy", float(haze.get_shader_parameter("energy")) * (0.75 if m["matter"] == "mist" else 1.0) * float(look.get("dim", 1.0)))
		if m["matter"] == "mist":
			haze.set_shader_parameter("additive", 0.12)
	accent(k, m, "Shed", 0.3, reach * 0.8, 0.9, 34)

## Crescents cut across the creature. With a sword the sword makes the cut.
static func slash(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.4, 1.0, 1.1)
	for index: int in 3:
		var arc: MeshInstance3D = k.band("Cut" + str(index), 0.95, 0.42 - index * 0.06, p[1], p[2], 2.2, {"taper": 1.0, "breakup": 0.25, "hard": 0.5, "cover": 0.6, "upright": 1.0, "tilt": [1.0, -1.0, 0.1][index], "camera_pull": 0.9, "through": 0.85}, PI * 0.95)
		var at: float = 0.02 + index * 0.1
		arc.position = Vector3(0, [0.95, 0.75, 0.85][index], 0)
		k.curve(arc, "scale", [[at, Vector3.ONE * 0.8, 0.4], [at + 0.3, Vector3.ONE * 1.25]])
		k.param(arc, "head", [[0, 0.0], [at, 0.0, 0.5], [at + 0.09, 1.0]])
		k.param(arc, "tail", [[0, 0.0], [at + 0.07, 0.0], [at + 0.3, 1.0]])
		k.param(arc, "amount", [[0, 0.0], [at, 1.3], [at + 0.16, 1.0], [at + 0.32, 0.0]])
		flash(k, m, "Hit" + str(index), 0.6, at + 0.06, 0.8)
	k.emit("Rays", 26, 0.05, 0.3, Vector2(0.4, 0.9), k.motes(3, p[1], p[2], 2.4), {"radius": 0.1, "offset": Vector3(0, 0.8, 0), "speed": Vector2(4.0, 8.0), "damping": Vector2(9, 14), "stretch": 9.0, "spin": false, "burst": 0.4})
	accent(k, m, "Shed", 0.08, 0.5, 0.8, 22)

## A shell of plates stands for an instant and breaks.
static func shatter(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	Shapes.floor_light(k, m, 1.7, 1.3, 1.3)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 2.1
	var pane: MeshInstance3D = k.add("Pane", quad, k.shader("shell", {"deep": p[0], "tint": p[1], "core": p[2], "energy": 1.4, "fill": 0.3, "plates": 2.4}))
	pane.position.y = 0.82
	k.param(pane, "amount", [[0, 0.0], [0.04, 1.0], [0.55, 1.0], [0.8, 0.0]])
	k.param(pane, "sweep", [[0, -0.4], [0.3, 1.3]])
	k.param(pane, "broken", [[0, 0.0], [0.32, 0.0], [0.62, 1.05, 0.6]])
	k.curve(pane, "scale", [[0, Vector3.ONE * 1.25, 0.4], [0.12, Vector3.ONE], [0.3, Vector3.ONE * 0.93], [0.36, Vector3.ONE * 1.15, 0.4], [0.7, Vector3.ONE * 1.5]])
	flash(k, m, "Break", 1.2, 0.33, 1.3)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 91
	for index: int in 14:
		var way: Vector3 = Vector3(random.randf_range(-1, 1), random.randf_range(-0.25, 1), random.randf_range(-1, 1)).normalized()
		var values: Dictionary = Shapes.colours(m["solid"])
		values.merge({"energy": 1.2, "vein": 0.2, "rim": 0.6, "veil": 0.95})
		var shard: MeshInstance3D = k.crystal("Shard" + str(index), random.randf_range(0.25, 0.5), random.randf_range(0.06, 0.12), index, values, 3, true)
		var from: Vector3 = Vector3(0, 0.8, 0) + way * 0.75
		k.curve(shard, "scale", [[0, Vector3.ONE * 0.001], [0.32, Vector3.ONE * 0.001], [0.34, Vector3.ONE], [0.75, Vector3.ONE * 0.8], [1.05, Vector3.ONE * 0.001]])
		k.curve(shard, "position", [[0.32, from, 0.6], [0.65, from + way * 1.1 + Vector3(0, 0.15, 0), 1.6], [1.05, Vector3(from.x + way.x * 1.8, 0.05, from.z + way.z * 1.8)]])
		k.curve(shard, "rotation", [[0.32, way * 3.0], [1.05, way * 11.0]])
	accent(k, m, "Shed", 0.34, 0.9, 0.9, 26)

## The material spreads over the floor and stays.
static func pool(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var area: float = look.get("area", 0.0)
	var reach: float = maxf(1.35, area)
	Shapes.floor_light(k, m, reach * 1.2, 1.8, 0.8)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * reach * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var sheet: MeshInstance3D = k.add("Sheet", quad, k.shader("whirl", {"deep": (m["solid"][0] as Color).lerp(p[1], 0.3), "tint": (m["solid"][1] as Color).lerp(p[1], 0.5), "core": p[2], "energy": 0.8, "cells": reach * 44.0, "arms": 5.0, "twist": 2.0, "cover": 0.35}))
	sheet.position.y = 0.045
	k.param(sheet, "amount", [[0, 0.0], [0.03, 0.75], [1.25, 0.68], [1.75, 0.0]])
	k.param(sheet, "open", [[0, 0.05, 0.4], [0.35, 1.0], [1.75, 0.94]])
	k.param(sheet, "turn", [[0, 0.0], [1.75, 0.45]])
	puffs(k, m, "Splash", 24, 0.02, 0.6, Vector2(0.3, 0.7), {"from": "ring", "radius": 0.4, "offset": Vector3(0, 0.12, 0), "spread": 25.0, "speed": Vector2(0.5, 1.6), "radial": Vector2(1.4, 2.4) * reach * 0.7, "radial_curve": [[0, 1.0], [0.5, 0.35], [1, 0.0]]}, 0.7)
	accent(k, m, "Shed", 0.3, reach * 0.8, 0.25, 34)

## Strands run out from the middle and rings of silk join them.
static func web(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var reach: float = maxf(1.4, look.get("area", 0.0))
	Shapes.floor_light(k, m, reach, 1.8, 0.6)
	var spokes: int = 11
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 3
	var ends: Array[Vector3] = []
	for index: int in spokes:
		var angle: float = (index + random.randf_range(-0.22, 0.22)) * TAU / spokes
		ends.append(Vector3(cos(angle), 0, sin(angle)) * reach * random.randf_range(0.85, 1.08))
	var values: Dictionary = {"dark": Color(0.55, 0.57, 0.64), "mid": Color(0.82, 0.84, 0.9), "bright": WHITE, "energy": 1.1}
	for index: int in spokes:
		var strand: Array[Vector3] = [Vector3(0, 0.1, 0)]
		for step: int in 6:
			strand.append(ends[index] * (step + 1) / 6.0 + Vector3(0, 0.1 - 0.05 * sin((step + 1) / 6.0 * PI), 0))
		var line: MeshInstance3D = k.add("Spoke" + str(index), Shapes.tube(strand, 0.035, 4), k.shader("strand", values.merged({"thick": 0.03})))
		k.param(line, "head", [[0, 0.0], [0.03, 0.0, 0.5], [0.22, 1.2]])
		k.param(line, "dissolve", [[0, 0.0], [1.35, 0.0], [1.7, 1.05]])
	for ring: int in 6:
		var out: float = (ring + 1) / 6.5
		var loop: Array[Vector3] = []
		for index: int in spokes + 1:
			var here: Vector3 = ends[index % spokes] * out
			var next: Vector3 = ends[(index + 1) % spokes] * out
			loop.append(here + Vector3(0, 0.09, 0))
			if index < spokes:
				loop.append((here + next) * 0.5 * 0.9 + Vector3(0, 0.05, 0))
		var thread: MeshInstance3D = k.add("Ring" + str(ring), Shapes.tube(loop, 0.028, 4), k.shader("strand", values.merged({"thick": 0.02})))
		k.param(thread, "head", [[0, 0.0], [0.16 + ring * 0.05, 0.0, 0.6], [0.4 + ring * 0.06, 1.2]])
		k.param(thread, "dissolve", [[0, 0.0], [1.35, 0.0], [1.7, 1.05]])
	flash(k, m, "Start", 0.8, 0.05, 0.7, 0.3)
	accent(k, m, "Shed", 0.1, reach * 0.7, 0.4, 20)

## Feathers of light open on both sides of the back.
static func wings(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.8, 1.0)
	for side: int in 2:
		var way: float = 1.0 if side == 0 else -1.0
		var pivot: Node3D = Node3D.new()
		pivot.name = "Wing" + str(side)
		k.root.add_child(pivot)
		pivot.rotation.y = PI * 0.25
		k.curve(pivot, "position", [[0, Vector3(0, 0.7, 0)], [0.4, Vector3(0, 0.95, 0)], [1.7, Vector3(0, 1.1, 0)]])
		k.curve(pivot, "scale", [[0, Vector3(0.05, 0.3, 1.0)], [0.08, Vector3(0.05, 0.3, 1.0), 0.4], [0.34, Vector3(1.12, 1.1, 1.0)], [0.5, Vector3(0.92, 0.95, 1.0)], [0.72, Vector3(1.05, 1.05, 1.0)], [0.95, Vector3(0.95, 0.97, 1.0)], [1.25, Vector3.ONE]])
		for index: int in 8:
			var t: float = index / 7.0
			var points: Array[Vector3] = []
			var length: float = lerpf(1.25, 0.55, t)
			var angle: float = lerpf(1.05, -0.75, t)
			for step: int in 10:
				var u: float = step / 9.0
				var bend: float = angle - u * 0.55
				points.append(Vector3(way * (0.12 + cos(bend) * length * u), sin(bend) * length * u + 0.1 - t * 0.15, -0.02 * index))
			var values: Dictionary = Shapes.colours(m["light"])
			values.merge({"thick": 0.075, "energy": 1.15})
			var feather: MeshInstance3D = k.add("Feather" + str(side) + str(index), Shapes.tube(points, 0.075, 4), k.shader("strand", values), pivot)
			k.param(feather, "head", [[0, 0.0], [0.08 + t * 0.12, 0.0, 0.5], [0.3 + t * 0.12, 1.15]])
			k.param(feather, "dissolve", [[0, 0.0], [1.2, 0.0], [1.6, 1.05]])
	k.halo("Back", 1.1, 0.95, m["light"][1], m["light"][2], 0.7, [[0, 0.0], [0.1, 1.0], [0.9, 0.6], [1.5, 0.0]], 2.1, 0.6, -0.4)
	accent(k, m, "Shed", 0.3, 0.9, 1.0, 20)

## Two rows of teeth shut on the creature.
static func maw(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.6, 1.3, 1.0)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	for jaw: int in 2:
		var pivot: Node3D = Node3D.new()
		pivot.name = "Jaw" + str(jaw)
		k.root.add_child(pivot)
		var top: bool = jaw == 1
		pivot.rotation.x = PI if top else 0.0
		k.curve(pivot, "position", [[0, Vector3(0, 2.9 if top else -0.9, 0)], [0.1, Vector3(0, 2.7 if top else -0.3, 0), 2.6], [0.24, Vector3(0, 1.35 if top else 0.0, 0)], [0.32, Vector3(0, 1.55 if top else 0.0, 0), 1.8], [0.42, Vector3(0, 1.4 if top else 0.0, 0)], [0.9, Vector3(0, 1.5 if top else 0.0, 0)], [1.3, Vector3(0, 2.6 if top else -0.9, 0)]])
		for index: int in 11:
			var angle: float = index * TAU / 11.0 + jaw * 0.28
			var values: Dictionary = Shapes.colours(Shapes.material("bone")["solid"])
			values.merge({"vein": 0.05, "rim": 0.35})
			var tooth: MeshInstance3D = Shapes.fang(k, "Tooth" + str(jaw) + str(index), random.randf_range(0.6, 0.95), 0.13, random, values)
			k.root.remove_child(tooth)
			pivot.add_child(tooth)
			tooth.position = Vector3(cos(angle), 0, sin(angle)) * 0.8
			k.param(tooth, "dissolve", [[0, 0.0], [0.85, 0.0], [1.25, 1.05]])
		var gum: MeshInstance3D = k.band("Gum" + str(jaw), 0.8, 0.34, m["solid"][1], m["light"][1], 0.9, {"breakup": 0.3, "hard": 0.9, "cover": 1.0}, TAU, pivot)
		k.param(gum, "amount", [[0, 0.0], [0.08, 1.0], [0.9, 1.0], [1.25, 0.0]])
	flash(k, m, "Bite", 1.0, 0.24, 1.2)
	puffs(k, m, "Breath", 20, 0.1, 0.9, Vector2(0.35, 0.7), {"from": "ring", "radius": 0.8, "inner": 0.4, "offset": Vector3(0, 0.15, 0), "spread": 25.0, "speed": Vector2(0.2, 0.8), "radial": Vector2(0.5, 1.4)}, 0.6)
	accent(k, m, "Shed", 0.24, 0.6, 0.8, 26)

## Long fingers come out of the floor and close.
static func grasp(k: Kit, m: Dictionary, look: Dictionary) -> void:
	Shapes.floor_light(k, m, 1.5, 1.6, 1.1)
	for index: int in 5:
		var angle: float = index * TAU / 5.0 + 0.5
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var points: Array[Vector3] = []
		var tall: float = 1.5 if index != 0 else 1.05
		for step: int in 16:
			var t: float = step / 15.0
			points.append(out * (0.85 + 0.35 * sin(t * 2.6) - 0.85 * t * t) + Vector3.UP * (tall * sin(t * 1.75) - 0.1))
		var values: Dictionary = Shapes.colours(m["light"])
		values.merge({"thick": 0.13, "energy": 0.95})
		var finger: MeshInstance3D = k.add("Finger" + str(index), Shapes.tube(points, 0.13, 6), k.shader("strand", values))
		k.param(finger, "head", [[0, 0.0], [0.03 + index * 0.02, 0.0, 0.5], [0.24 + index * 0.02, 1.15]])
		k.param(finger, "dissolve", [[0, 0.0], [1.05, 0.0], [1.4, 1.05]])
		k.curve(finger, "scale", [[0, Vector3(1.35, 0.9, 1.35)], [0.3, Vector3(1.2, 1.0, 1.2), 2.0], [0.4, Vector3(0.82, 0.95, 0.82)], [0.55, Vector3(0.92, 1.0, 0.92)], [0.85, Vector3(0.8, 0.92, 0.8)]])
	flash(k, m, "Close", 0.8, 0.4, 0.9)
	puffs(k, m, "Splash", 18, 0.03, 0.6, Vector2(0.3, 0.6), {"from": "ring", "radius": 0.9, "inner": 0.7, "offset": Vector3(0, 0.1, 0), "spread": 25.0, "speed": Vector2(0.8, 2.0), "gravity": Vector3(0, -5, 0)}, 0.8)
	accent(k, m, "Shed", 0.4, 0.6, 0.9, 26)

## Thrown forward from the caster: local +z is the aim and the middle of the cone is the origin.
static func breath(k: Kit, m: Dictionary, look: Dictionary) -> void:
	var p: Array = m["light"]
	var half: float = look["area"]
	var mouth: Vector3 = Vector3(0, 0.75, -half)
	Shapes.floor_light(k, m, half * 1.2, 1.3, 1.3)
	var run: float = half * 2.0
	puffs(k, m, "Stream", 60, 0.0, 0.62, Vector2(0.6, 1.25) * sqrt(half * 0.7), {"radius": 0.12, "offset": mouth, "direction": Vector3(0, -0.05, 1), "spread": 24.0, "speed": Vector2(1.3, 2.3) * run, "damping": Vector2(1.0, 1.8) * run, "burst": 0.35, "scale": [[0, 0.25], [0.6, 1.0], [1, 1.2]]}, 0.8)
	k.emit("Rush", 46, 0.0, 0.42, Vector2(0.5, 1.2), k.motes(3, p[1], p[2], 2.2), {"radius": 0.1, "offset": mouth, "direction": Vector3(0, 0, 1), "spread": 24.0, "speed": Vector2(1.8, 3.2) * run, "damping": Vector2(1.6, 2.6) * run, "stretch": 9.0, "spin": false, "burst": 0.35})
	k.halo("Mouth", 0.7, 0.75, p[1], WHITE, 1.3, [[0, 1.2], [0.3, 0.9], [0.5, 0.0]], 2.4, 0.6, 0.6).position = mouth
	for index: int in 3:
		var arc: MeshInstance3D = k.band("Front" + str(index), 1.0, 0.16, p[1], p[2], 1.6, {"taper": 0.8, "breakup": 0.6, "along_scale": 3.0, "cover": 0.4}, PI * 0.42)
		var at: float = 0.02 + index * 0.13
		arc.position = Vector3(0, 0.12 + index * 0.2, -half)
		arc.rotation.y = -PI * 0.29
		k.curve(arc, "scale", [[at, Vector3.ONE * 0.2, 0.6], [at + 0.42, Vector3.ONE * run]])
		k.param(arc, "amount", [[0, 0.0], [at, 0.0], [at + 0.04, 1.1], [at + 0.42, 0.0]])
	accent(k, m, "Shed", 0.15, half * 0.8, 0.8, 34)
