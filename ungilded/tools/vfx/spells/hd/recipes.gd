extends RefCounted
## One function per effect. Origin is the target's feet, or the caster's for a casting effect.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const WHITE: Color = Color(1, 1, 1)
## Element: [edge, main, core]. Casting and travel share these.
const PALETTES: Dictionary = {
	"fire": [Color(0.75, 0.08, 0.02), Color(1.0, 0.38, 0.06), Color(1.0, 0.9, 0.55)],
	"frost": [Color(0.05, 0.22, 0.7), Color(0.25, 0.65, 1.0), Color(0.9, 1.0, 1.0)],
	"force": [Color(0.28, 0.12, 0.8), Color(0.6, 0.45, 1.0), Color(0.96, 0.93, 1.0)],
	"vitality": [Color(0.1, 0.45, 0.12), Color(0.45, 1.0, 0.45), Color(1.0, 1.0, 0.8)],
	"holy": [Color(0.7, 0.35, 0.05), Color(1.0, 0.75, 0.25), Color(1.0, 0.97, 0.8)],
	"earth": [Color(0.3, 0.16, 0.07), Color(0.85, 0.55, 0.25), Color(1.0, 0.9, 0.65)],
	"time": [Color(0.55, 0.25, 0.04), Color(1.0, 0.72, 0.2), Color(1.0, 0.98, 0.85)],
	# One for each tradition.
	"arcane": [Color(0.05, 0.08, 0.6), Color(0.22, 0.42, 1.0), Color(0.9, 0.95, 1.0)],
	"divine": [Color(0.7, 0.35, 0.05), Color(1.0, 0.75, 0.25), Color(1.0, 0.97, 0.8)],
	"occult": [Color(0.2, 0.0, 0.2), Color(0.68, 0.07, 0.46), Color(1.0, 0.72, 0.9)],
	"primal": [Color(0.07, 0.26, 0.03), Color(0.5, 0.9, 0.16), Color(0.97, 1.0, 0.7)],
	"acid": [Color(0.16, 0.28, 0.01), Color(0.72, 0.95, 0.08), Color(1.0, 1.0, 0.7)],
	"void": [Color(0.08, 0.02, 0.14), Color(0.42, 0.14, 0.6), Color(0.86, 0.72, 0.95)],
	# The casting light of materials in shapes.gd.
	"mind": [Color(0.45, 0.02, 0.3), Color(1.0, 0.3, 0.72), Color(1.0, 0.9, 0.97)],
	"illusion": [Color(0.2, 0.25, 0.7), Color(0.55, 0.8, 1.0), Color(1.0, 0.95, 1.0)],
	"blood": [Color(0.3, 0.0, 0.02), Color(0.9, 0.05, 0.08), Color(1.0, 0.62, 0.5)],
	"wood": [Color(0.08, 0.25, 0.04), Color(0.45, 0.8, 0.18), Color(0.95, 1.0, 0.65)],
	"water": [Color(0.03, 0.16, 0.5), Color(0.15, 0.55, 0.95), Color(0.85, 0.98, 1.0)],
	"wind": [Color(0.2, 0.42, 0.42), Color(0.62, 0.95, 0.88), Color(0.96, 1.0, 1.0)],
	"storm": [Color(0.12, 0.14, 0.5), Color(0.5, 0.62, 1.0), Color(1.0, 1.0, 0.75)],
	"sand": [Color(0.4, 0.26, 0.08), Color(0.92, 0.72, 0.36), Color(1.0, 0.95, 0.7)],
	"sound": [Color(0.08, 0.3, 0.42), Color(0.3, 0.88, 0.9), Color(0.95, 1.0, 0.9)],
	"light": [Color(0.62, 0.5, 0.16), Color(1.0, 0.92, 0.55), Color(1.0, 1.0, 0.95)],
	"shadow": [Color(0.03, 0.03, 0.08), Color(0.2, 0.2, 0.42), Color(0.62, 0.66, 0.9)],
	"spirit": [Color(0.1, 0.32, 0.4), Color(0.5, 0.9, 0.95), Color(0.95, 1.0, 1.0)],
	"silk": [Color(0.4, 0.4, 0.46), Color(0.84, 0.86, 0.92), Color(1.0, 1.0, 1.0)],
	"bone": [Color(0.3, 0.22, 0.12), Color(0.85, 0.75, 0.5), Color(1.0, 0.97, 0.85)],
	"metal": [Color(0.5, 0.28, 0.04), Color(1.0, 0.72, 0.2), Color(1.0, 0.97, 0.75)],
}

static func fire_ramp() -> GradientTexture1D:
	return Kit.ramp([[0.0, Color(0.22, 0.02, 0.01)], [0.16, Color(0.75, 0.09, 0.02)], [0.42, Color(1.0, 0.36, 0.05)], [0.7, Color(1.0, 0.7, 0.2)], [1.0, Color(1.0, 0.95, 0.7)]])

static func smoke_ramp(dark: Color, light: Color) -> GradientTexture1D:
	return Kit.ramp([[0.0, dark], [0.5, dark.lerp(light, 0.6)], [1.0, light]])

static func glow_ramp(p: Array) -> GradientTexture1D:
	return Kit.ramp([[0.0, p[0]], [0.4, p[1]], [1.0, p[2]]])

static func fireball(k: Kit) -> void:
	# The burst covers a 4 m radius. The floor lights first, flame runs outward, then stands and breaks up.
	k.pool("FloorLight", 5.2, Color(1.0, 0.3, 0.05), Color(1.0, 0.75, 0.35), 2.2, [[0, 0.0], [0.04, 1.6], [0.35, 1.0, 0.5], [0.8, 0.45], [1.5, 0.0]], 1.3)
	k.halo("Flash", 4.2, 0.9, Color(1.0, 0.45, 0.12), Color(1.0, 0.95, 0.75), 3.2, [[0, 1.0], [0.05, 1.0], [0.2, 0.0, 0.5]], 2.4, 0.5, 4.6)
	var wave: MeshInstance3D = k.band("FireFront", 1.0, 0.42, Color(1.0, 0.3, 0.04), Color(1.0, 0.8, 0.45), 1.5, {"breakup": 1.0, "along_scale": 5.0})
	wave.position.y = 0.07
	k.curve(wave, "scale", [[0, Vector3.ONE * 0.4, 0.35], [0.32, Vector3.ONE * 4.0, 0.6], [0.5, Vector3.ONE * 4.25]])
	k.param(wave, "amount", [[0, 1.0], [0.22, 1.0], [0.42, 0.0]])
	var scorch: MeshInstance3D = k.mark("Scorch", 4.4, Color(0.025, 0.016, 0.014), Color(1.0, 0.33, 0.05), 2.6, [[0, 0.0], [0.08, 0.0], [0.2, 1.0], [2.1, 0.9], [2.9, 0.0]], [[0, 0.0], [0.12, 1.0], [0.9, 0.8], [2.2, 0.0]], {"grain": 1.1, "cover": 0.72})
	k.param(scorch, "grow", [[0, 0.1, 0.45], [0.3, 1.0]])
	k.halo("Core", 1.9, 0.9, Color(1.0, 0.8, 0.4), WHITE, 6.5, [[0, 1.0], [0.06, 1.0], [0.14, 0.0]], 1.6, 0.0, 4.4)
	var shock: MeshInstance3D = k.band("Shock", 1.0, 0.1, Color(1.0, 0.7, 0.35), WHITE, 2.6, {"breakup": 1.0, "along_scale": 6.0})
	shock.position.y = 0.09
	k.curve(shock, "scale", [[0, Vector3.ONE * 0.5, 0.45], [0.26, Vector3.ONE * 5.4]])
	k.param(shock, "amount", [[0, 1.0], [0.14, 0.9], [0.26, 0.0]])
	k.emit("Fragments", 22, 0.0, 0.85, Vector2(0.55, 1.1), k.motes(3, Color(1.0, 0.32, 0.05), Color(1.0, 0.92, 0.6), 3.4), {"radius": 0.3, "offset": Vector3(0, 0.6, 0),
		"spread": 62.0, "speed": Vector2(7.0, 12.5), "damping": Vector2(1.0, 2.0), "gravity": Vector3(0, -15.0, 0), "stretch": 7.0, "spin": false, "scale": [[0, 1.0], [0.6, 0.8], [1, 0.0]]})
	var body: ShaderMaterial = k.shader("puff", {"ramp": fire_ramp(), "energy": 1.55, "burnout": 0.8, "additive": 0.12, "erode_start": 0.1, "noise_scale": 0.42, "roughness_amount": 1.7, "cooling": 0.75})
	k.emit("Roll", 46, 0.0, 0.62, Vector2(1.1, 2.1), body, {"from": "ring", "radius": 1.0, "inner": 0.1, "height": 0.5, "offset": Vector3(0, 0.55, 0),
		"radial": Vector2(3.5, 12.0), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "spread": 30.0, "speed": Vector2(0.4, 2.6), "gravity": Vector3(0, 0.8, 0), "turn": 80.0, "scale": [[0, 0.35], [0.25, 1.0], [1, 1.25]]})
	var tongue: ShaderMaterial = k.shader("puff", {"ramp": fire_ramp(), "energy": 1.6, "burnout": 0.7, "additive": 0.25, "erode_start": 0.05, "noise_scale": 0.42, "roughness_amount": 1.5, "scroll": 0.9, "tall": 1.75})
	k.emit("StandingFlame", 62, 0.1, 0.9, Vector2(0.5, 1.15), tongue, {"from": "ring", "radius": 3.9, "inner": 0.6, "height": 0.25, "offset": Vector3(0, 0.55, 0),
		"spread": 12.0, "speed": Vector2(0.4, 1.5), "burst": 0.55, "scale": [[0, 0.3], [0.2, 1.1], [1, 0.35]]})
	var smoke: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.05, 0.025, 0.02), Color(0.26, 0.13, 0.08)), "energy": 1.0, "additive": 0.0, "erode_start": 0.05, "noise_scale": 0.35, "roughness_amount": 1.5, "opacity": 0.6})
	k.emit("Smoke", 24, 0.2, 1.5, Vector2(1.0, 1.9), smoke, {"from": "ring", "radius": 3.0, "inner": 0.2, "offset": Vector3(0, 0.8, 0),
		"spread": 25.0, "speed": Vector2(0.7, 1.5), "scale": [[0, 0.5], [1, 1.3]]})
	k.emit("Embers", 64, 0.03, 1.25, Vector2(0.18, 0.42), k.motes(3, Color(1.0, 0.35, 0.05), Color(1.0, 0.85, 0.4), 3.2), {"from": "ring", "radius": 2.6, "inner": 0.0, "offset": Vector3(0, 0.2, 0),
		"spread": 55.0, "speed": Vector2(3.0, 8.0), "damping": Vector2(2.5, 5.0), "gravity": Vector3(0, -2.5, 0), "stretch": 5.0, "spin": false, "turbulence": 1.0})
	k.emit("Cinders", 26, 0.7, 1.5, Vector2(0.05, 0.12), k.motes(0, Color(1.0, 0.35, 0.05), Color(1.0, 0.85, 0.4), 2.6, 0.6), {"from": "ring", "radius": 3.4, "inner": 0.2, "offset": Vector3(0, 0.1, 0),
		"spread": 14.0, "speed": Vector2(0.5, 1.5), "burst": 0.3, "turbulence": 1.2})
	k.light("Blast", Color(1.0, 0.45, 0.14), 9.0, Vector3(0, 1.6, 0), [[0, 0.0], [0.03, 9.0], [0.3, 4.5, 0.5], [0.8, 1.6], [1.4, 0.0]])

static func frostbite(k: Kit) -> void:
	var p: Array = PALETTES["frost"]
	k.pool("FloorLight", 1.7, p[1], p[2], 1.6, [[0, 0.0], [0.1, 0.5], [0.17, 1.6], [0.5, 0.8, 0.5], [1.25, 0.0]])
	# Cold gathers from all sides before the ice stands up.
	k.mark("Rime", 1.35, Color(0.42, 0.68, 0.85), p[1], 1.4, [[0, 0.0], [0.12, 0.0], [0.24, 0.8], [1.5, 0.7], [2.2, 0.0]], [[0, 0.0], [0.14, 0.9], [0.7, 0.4], [0.76, 1.3], [1.4, 0.0]], {"cover": 0.4, "grain": 0.9})
	k.emit("Gather", 26, 0.0, 0.2, Vector2(0.18, 0.34), k.motes(3, p[1], p[2], 2.6), {"from": "shell", "radius": 1.25, "offset": Vector3(0, 0.7, 0),
		"radial": Vector2(-5.5, -4.5), "speed": Vector2(0.01, 0.02), "stretch": 7.0, "spin": false, "scale": [[0, 0.3], [0.4, 1.0], [1, 0.6]]})
	var frost: MeshInstance3D = k.band("FrostEdge", 0.5, 0.85, p[1], p[2], 1.5, {"breakup": 1.3, "along_scale": 3.0, "cover": 0.35})
	frost.position.y = 0.04
	k.curve(frost, "scale", [[0.08, Vector3.ONE * 0.25, 0.4], [0.3, Vector3.ONE * 1.15], [1.3, Vector3.ONE * 1.2]])
	k.param(frost, "amount", [[0.08, 0.0], [0.14, 1.0], [0.8, 0.8], [1.3, 0.0]])
	var ice: Dictionary = {"dark": Color(0.03, 0.14, 0.42), "mid": Color(0.10, 0.42, 0.85), "bright": Color(0.72, 0.95, 1.0), "energy": 1.2, "vein": 0.3, "rim": 0.45, "veil": 0.92}
	# Tall crystals stand behind and beside the target. The ones nearest the camera stay short.
	var spikes: Array = [[-2.5, 0.42, 1.55, 0.17], [-1.7, 0.5, 1.15, 0.15], [-3.35, 0.52, 1.2, 0.15], [-0.95, 0.52, 0.85, 0.13], [-4.1, 0.55, 0.8, 0.13],
		[0.1, 0.66, 0.62, 0.12], [0.75, 0.74, 0.46, 0.12], [1.5, 0.66, 0.62, 0.12], [-2.1, 0.75, 0.75, 0.11], [-3.0, 0.78, 0.65, 0.1], [-0.4, 0.78, 0.45, 0.09], [2.0, 0.76, 0.42, 0.09]]
	for index: int in spikes.size():
		var s: Array = spikes[index]
		var out: Vector3 = Vector3(cos(float(s[0]) ), 0, sin(float(s[0])))
		var node: MeshInstance3D = k.crystal("Ice" + str(index), float(s[2]) * 1.22, float(s[3]) * 1.12, 40 + index, ice)
		node.position = out * float(s[1])
		node.basis = Basis(Vector3.UP.cross(out).normalized(), 0.30 + 0.05 * (index % 3))
		var at: float = 0.11 + index * 0.012
		k.curve(node, "scale", [[0.0, Vector3.ONE * 0.001], [at, Vector3.ONE * 0.001, 0.4], [at + 0.08, Vector3(1.12, 1.16, 1.12)], [at + 0.14, Vector3.ONE], [0.68, Vector3.ONE], [0.74, Vector3(0.94, 1.05, 0.94)], [0.77, Vector3(1.3, 1.08, 1.3)]])
		k.param(node, "dissolve", [[0.0, 0.0], [0.74, 0.0], [0.84, 1.05]])
	k.halo("Snap", 1.25, 0.7, p[1], p[2], 1.3, [[0, 0.0], [0.1, 0.1], [0.14, 1.0], [0.3, 0.0, 0.5]], 2.6, 0.6, 0.5)
	var mist: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.12, 0.3, 0.55), Color(0.75, 0.92, 1.0)), "energy": 0.9, "additive": 0.35, "erode_start": 0.0, "noise_scale": 0.35, "roughness_amount": 1.5, "opacity": 0.28})
	k.emit("Mist", 18, 0.12, 0.95, Vector2(0.45, 0.85), mist, {"from": "ring", "radius": 0.55, "inner": 0.3, "offset": Vector3(0, 0.12, 0),
		"spread": 20.0, "speed": Vector2(0.05, 0.3), "radial": Vector2(0.8, 2.0), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "turn": 40.0, "scale": [[0, 0.4], [1, 1.35]]})
	k.emit("Chips", 34, 0.13, 0.7, Vector2(0.07, 0.17), k.motes(2, p[1], p[2], 2.2, 0.5), {"from": "ring", "radius": 0.5, "offset": Vector3(0, 0.25, 0),
		"spread": 42.0, "speed": Vector2(1.6, 4.2), "gravity": Vector3(0, -6.5, 0), "turn": 300.0, "scale": [[0, 1.0], [0.7, 0.9], [1, 0.0]]})
	k.emit("Glint", 9, 0.16, 0.45, Vector2(0.3, 0.75), k.motes(1, p[1], WHITE, 3.0), {"from": "ring", "radius": 0.75, "height": 1.0, "offset": Vector3(0, 0.75, 0), "burst": 0.3, "spin": false, "scale": [[0, 0.0], [0.3, 1.0], [1, 0.0]]})
	# The second beat: the ice breaks and the creature is let go.
	k.halo("Break", 1.7, 0.75, p[1], WHITE, 3.0, [[0, 0.0], [0.73, 0.0], [0.75, 1.0], [0.9, 0.0, 0.5]], 2.2, 0.7, 0.6)
	k.emit("Shards", 34, 0.74, 0.7, Vector2(0.3, 0.75), k.motes(2, p[1], p[2], 2.3, 0.2), {"from": "ring", "radius": 0.45, "height": 0.9, "offset": Vector3(0, 0.7, 0), "direction": Vector3.UP, "spread": 75.0,
		"speed": Vector2(2.0, 5.0), "radial": Vector2(1.5, 4.0), "gravity": Vector3(0, -11.0, 0), "stretch": 3.2, "spin": false, "scale": [[0, 1.0], [0.75, 0.9], [1, 0.0]]})
	k.emit("Slivers", 20, 0.74, 0.32, Vector2(0.4, 0.8), k.motes(3, p[1], WHITE, 2.8), {"radius": 0.25, "offset": Vector3(0, 0.75, 0), "speed": Vector2(4.5, 8.5), "damping": Vector2(9, 14), "stretch": 9.0, "spin": false})
	var crack: MeshInstance3D = k.band("BreakRing", 0.7, 0.12, p[1], p[2], 2.2, {"breakup": 0.6, "along_scale": 5.0})
	crack.position.y = 0.06
	k.curve(crack, "scale", [[0.74, Vector3.ONE * 0.5, 0.4], [1.05, Vector3.ONE * 2.3]])
	k.param(crack, "amount", [[0, 0.0], [0.735, 0.0], [0.75, 1.0], [1.05, 0.0]])
	k.emit("Drift", 20, 0.78, 0.8, Vector2(0.05, 0.12), k.motes(2, p[1], p[2], 2.0, 0.6), {"from": "ring", "radius": 0.8, "height": 0.8, "offset": Vector3(0, 0.6, 0), "spread": 40.0, "speed": Vector2(0.3, 0.9), "gravity": Vector3(0, -0.6, 0), "turn": 200.0})
	k.light("ColdLight", Color(0.35, 0.7, 1.0), 3.6, Vector3(0, 0.8, 0.2), [[0, 0.0], [0.1, 0.8], [0.15, 4.5], [0.5, 1.8, 0.5], [0.73, 1.6], [0.75, 5.5], [1.3, 0.0]])

static func upright_arcs(k: Kit, p: Array, start: float, radius: float, height: float) -> void:
	for index: int in 2:
		var arc: MeshInstance3D = k.band("Arc" + str(index), radius, 0.2, p[1], p[2], 2.2, {"taper": 1.0, "breakup": 0.25, "hard": 0.2}, PI * 1.25)
		arc.position.y = height
		var side: float = 1.0 if index == 0 else -1.0
		var base: Vector3 = Vector3(1.25, 0.75 + index * PI, 0.0)
		var at: float = start + index * 0.09
		k.curve(arc, "rotation", [[at, base, 0.5], [at + 0.8, base + Vector3(0.25 * side, 2.2, 0)]])
		k.curve(arc, "scale", [[at, Vector3.ONE * 0.75, 0.5], [at + 0.3, Vector3.ONE], [at + 0.8, Vector3.ONE * 1.12]])
		k.param(arc, "amount", [[0.0, 0.0], [at, 0.0], [at + 0.06, 1.0], [at + 0.5, 0.9], [at + 0.8, 0.0]])
		k.param(arc, "head", [[at, 0.05, 0.5], [at + 0.3, 1.0]])
		k.param(arc, "tail", [[at + 0.3, 0.0], [at + 0.8, 0.85]])

## A thin bright ring that leaves fast. Every boon has one, so its first frames read at a glance.
static func ripple(k: Kit, p: Array, at: float, reach: float) -> void:
	var ring: MeshInstance3D = k.band("Ripple", 0.8, 0.09, p[1], WHITE, 2.6, {"breakup": 0.25, "hard": 0.3})
	ring.position.y = 0.07
	k.curve(ring, "scale", [[at, Vector3.ONE * 0.3, 0.4], [at + 0.32, Vector3.ONE * reach]])
	k.param(ring, "amount", [[0, 0.0], [at, 0.0], [at + 0.02, 1.0], [at + 0.18, 0.7], [at + 0.32, 0.0]])

static func heal(k: Kit) -> void:
	var p: Array = PALETTES["vitality"]
	k.pool("FloorLight", 1.9, p[1], p[2], 1.5, [[0, 0.0], [0.12, 1.3], [0.6, 0.9], [1.35, 0.0]])
	for index: int in 2:
		var ring: MeshInstance3D = k.band("Ring" + str(index), 0.95 - index * 0.22, 0.15 - index * 0.07, p[1], p[2], 2.4, {"breakup": 0.75, "along_scale": 7.0})
		ring.position.y = 0.05
		k.curve(ring, "scale", [[index * 0.06, Vector3.ONE * 0.35, 0.4], [0.28, Vector3.ONE], [1.2, Vector3.ONE * 1.1]])
		k.curve(ring, "rotation", [[0, Vector3.ZERO, 0.6], [1.2, Vector3(0, 1.4 * (1 - index * 2), 0)]])
		k.param(ring, "amount", [[0, 0.0], [0.06 + index * 0.06, 1.0], [0.75, 0.85], [1.2, 0.0]])
	var shaft: MeshInstance3D = k.column("Shaft", 1.7, 3.0, glow_ramp(p), 1.1, {"top_fade": 1.3, "rise": 0.5})
	k.param(shaft, "age", [[0, 0.0], [1.2, 1.2]])
	k.param(shaft, "amount", [[0, 0.0], [0.1, 0.9], [0.5, 0.6], [1.0, 0.0]])
	upright_arcs(k, p, 0.05, 0.95, 0.85)
	k.emit("Motes", 40, 0.05, 1.05, Vector2(0.12, 0.27), k.motes(0, p[1], p[2], 2.3, 0.35), {"from": "ring", "radius": 0.95, "inner": 0.25, "offset": Vector3(0, 0.1, 0),
		"spread": 10.0, "speed": Vector2(0.9, 2.3), "damping": Vector2(0.3, 0.9), "burst": 0.35, "turbulence": 0.8})
	k.emit("Rise", 18, 0.08, 0.6, Vector2(0.25, 0.5), k.motes(3, p[1], p[2], 2.0), {"from": "ring", "radius": 0.8, "inner": 0.4, "offset": Vector3(0, 0.1, 0), "spread": 3.0, "speed": Vector2(2.2, 3.6), "burst": 0.3, "stretch": 9.0, "spin": false})
	k.emit("Glint", 7, 0.22, 0.5, Vector2(0.35, 0.8), k.motes(1, p[1], WHITE, 2.8), {"from": "shell", "radius": 0.8, "offset": Vector3(0, 0.95, 0), "burst": 0.2, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})
	k.halo("Bloom", 1.5, 0.85, p[1], WHITE, 2.0, [[0, 0.0], [0.04, 1.0], [0.3, 0.0, 0.5]], 2.2, 0.5, -0.3)
	ripple(k, p, 0.03, 2.5)
	k.emit("Leaves", 22, 0.02, 1.0, Vector2(0.12, 0.24), k.motes(2, p[1], p[2], 2.0, 0.4), {"from": "ring", "radius": 0.4, "offset": Vector3(0, 0.3, 0), "spread": 38.0, "speed": Vector2(2.2, 4.2), "damping": Vector2(2.0, 3.5), "gravity": Vector3(0, -1.4, 0), "turn": 260.0, "turbulence": 1.2})
	k.light("LifeLight", Color(0.6, 1.0, 0.55), 3.4, Vector3(0, 0.9, 0.3), [[0, 0.0], [0.1, 3.4], [0.6, 1.8], [1.2, 0.0]])

static func lay_on_hands(k: Kit) -> void:
	# A palm-sized flare on the body, light falling from above. No standing arcs, so it is not mistaken for Heal.
	var p: Array = PALETTES["holy"]
	k.pool("FloorLight", 1.6, p[1], p[2], 1.4, [[0, 0.0], [0.1, 1.4], [0.6, 0.8], [1.25, 0.0]])
	var shaft: MeshInstance3D = k.column("Descent", 1.0, 3.4, glow_ramp(p), 1.5, {"top_fade": 0.55, "rise": -0.6})
	k.param(shaft, "age", [[0, 0.0], [1.1, 1.1]])
	k.param(shaft, "amount", [[0, 0.0], [0.08, 1.0], [0.4, 0.75], [0.95, 0.0]])
	k.curve(shaft, "scale", [[0, Vector3(0.25, 1, 1), 0.4], [0.2, Vector3(1, 1, 1)], [0.95, Vector3(0.45, 1, 1)]])
	var rays: MeshInstance3D = k.halo("Rays", 2.0, 0.85, p[1], p[2], 2.0, [[0, 0.0], [0.08, 0.2], [0.16, 1.4], [0.6, 0.7], [1.05, 0.0]], 2.3, 1.0, -0.3)
	k.param(rays, "turn", [[0, 0.0], [1.05, 0.09]])
	k.halo("Palm", 0.6, 0.85, p[1], WHITE, 3.0, [[0, 0.0], [0.05, 1.0], [0.35, 0.6], [0.7, 0.0]], 2.0, 0.0, 0.6)
	k.emit("Star", 1, 0.06, 0.55, Vector2(1.9, 1.9), k.motes(1, p[1], WHITE, 3.2), {"radius": 0.01, "offset": Vector3(0, 0.85, 0), "spin": false, "scale": [[0, 0.0], [0.2, 1.0], [1, 0.0]]})
	var ring: MeshInstance3D = k.band("Ring", 0.8, 0.11, p[1], p[2], 2.4, {"breakup": 0.4, "along_scale": 6.0})
	ring.position.y = 0.05
	k.curve(ring, "scale", [[0.1, Vector3.ONE * 0.3, 0.4], [0.5, Vector3.ONE * 1.15]])
	k.param(ring, "amount", [[0, 0.0], [0.1, 0.0], [0.14, 1.0], [0.6, 0.0]])
	k.emit("Fall", 30, 0.04, 0.95, Vector2(0.08, 0.17), k.motes(2, p[1], p[2], 2.4, 0.5), {"from": "ring", "radius": 0.55, "height": 0.8, "offset": Vector3(0, 2.0, 0),
		"direction": Vector3.DOWN, "spread": 10.0, "speed": Vector2(0.9, 1.9), "burst": 0.4, "turn": 90.0, "turbulence": 0.6})
	ripple(k, p, 0.08, 2.2)
	k.emit("Burst", 22, 0.08, 0.42, Vector2(0.35, 0.75), k.motes(3, p[1], WHITE, 2.8), {"radius": 0.12, "offset": Vector3(0, 0.85, 0), "speed": Vector2(3.5, 7.0), "damping": Vector2(8, 12), "stretch": 9.0, "spin": false})
	k.light("Warmth", Color(1.0, 0.8, 0.4), 3.2, Vector3(0, 1.1, 0.4), [[0, 0.0], [0.1, 4.0], [0.5, 1.8], [1.1, 0.0]])

static func force_impact(k: Kit) -> void:
	var p: Array = PALETTES["force"]
	var h: float = 0.8
	k.pool("FloorLight", 1.4, p[1], p[2], 1.3, [[0, 1.4], [0.15, 0.9, 0.5], [0.55, 0.0]])
	k.halo("Flash", 0.75, h, p[1], WHITE, 0.9, [[0, 1.2], [0.05, 1.0], [0.16, 0.0, 0.5]], 2.6, 0.7, 0.7)
	k.emit("Star", 1, 0.0, 0.3, Vector2(2.6, 2.6), k.motes(1, p[1], WHITE, 2.2), {"radius": 0.01, "offset": Vector3(0, h, 0), "spin": false, "scale": [[0, 0.6], [0.2, 1.0], [1, 0.0]]})
	var hoop: MeshInstance3D = k.band("Hoop", 0.6, 0.12, p[1], p[2], 1.6, {"breakup": 0.5, "along_scale": 4.0})
	hoop.position.y = h
	hoop.rotation = Vector3(1.0, 0.8, 0)
	k.curve(hoop, "scale", [[0, Vector3.ONE * 0.2, 0.35], [0.3, Vector3.ONE * 1.9]])
	k.param(hoop, "amount", [[0, 1.0], [0.15, 0.8], [0.32, 0.0]])
	var cross: MeshInstance3D = k.band("CrossHoop", 0.6, 0.09, p[1], p[2], 1.6, {"breakup": 0.5, "along_scale": 4.0})
	cross.position.y = h
	cross.rotation = Vector3(-1.1, 0.4, 0.5)
	k.curve(cross, "scale", [[0.04, Vector3.ONE * 0.2, 0.35], [0.36, Vector3.ONE * 1.6]])
	k.param(cross, "amount", [[0, 0.0], [0.04, 1.0], [0.2, 0.7], [0.36, 0.0]])
	k.emit("Splinters", 40, 0.0, 0.5, Vector2(0.09, 0.24), k.motes(2, p[1], p[2], 2.6), {"radius": 0.1, "offset": Vector3(0, h, 0), "speed": Vector2(2.0, 5.5), "damping": Vector2(5, 9), "turn": 260.0, "gravity": Vector3(0, -2.0, 0), "scale": [[0, 1.0], [0.5, 0.8], [1, 0.0]]})
	k.emit("Sparks", 30, 0.0, 0.34, Vector2(0.5, 1.0), k.motes(3, p[1], p[2], 2.8), {"radius": 0.08, "offset": Vector3(0, h, 0), "speed": Vector2(4.0, 8.0), "damping": Vector2(9, 14), "stretch": 8.0, "spin": false})
	k.light("Pop", Color(0.6, 0.45, 1.0), 3.0, Vector3(0, h, 0.4), [[0, 2.6], [0.12, 1.2, 0.5], [0.45, 0.0]])

## A dart that lands before the last one.
static func force_ping(k: Kit) -> void:
	var p: Array = PALETTES["force"]
	k.halo("Flash", 0.6, 0.8, p[1], WHITE, 1.4, [[0, 1.0], [0.04, 1.0], [0.14, 0.0]], 2.4, 0.6, 0.7)
	k.emit("Star", 1, 0.0, 0.2, Vector2(1.3, 1.3), k.motes(1, p[1], WHITE, 2.0), {"radius": 0.12, "offset": Vector3(0, 0.8, 0), "spin": true, "scale": [[0, 0.8], [0.2, 1.0], [1, 0.0]]})
	k.emit("Sparks", 14, 0.0, 0.28, Vector2(0.3, 0.6), k.motes(3, p[1], p[2], 2.8), {"radius": 0.08, "offset": Vector3(0, 0.8, 0), "speed": Vector2(4.0, 7.5), "damping": Vector2(9, 14), "stretch": 8.0, "spin": false})

static func stone_impact(k: Kit) -> void:
	var h: float = 0.75
	k.pool("FloorLight", 1.3, Color(1.0, 0.6, 0.25), Color(1.0, 0.85, 0.55), 0.9, [[0, 1.4], [0.12, 0.6, 0.5], [0.4, 0.0]])
	k.halo("Flash", 0.85, h, Color(1.0, 0.6, 0.25), Color(1.0, 0.95, 0.8), 2.6, [[0, 1.2], [0.04, 1.0], [0.13, 0.0]], 2.4, 0.5, 0.7)
	k.mark("Cracks", 1.5, Color(0.03, 0.022, 0.018), Color(1.0, 0.6, 0.25), 1.6, [[0, 0.0], [0.02, 1.0], [1.7, 1.0], [2.3, 0.0]], [[0, 1.0], [0.3, 0.0]], {"radial": 1.0, "cover": 0.8})
	var ring: MeshInstance3D = k.band("DustRing", 0.7, 0.3, Color(0.75, 0.58, 0.4), Color(1.0, 0.88, 0.66), 0.8, {"breakup": 1.0, "along_scale": 5.0, "cover": 0.5})
	ring.position.y = 0.08
	k.curve(ring, "scale", [[0, Vector3.ONE * 0.3, 0.4], [0.35, Vector3.ONE * 2.1]])
	k.param(ring, "amount", [[0, 1.0], [0.18, 0.8], [0.36, 0.0]])
	var rock: Dictionary = {"dark": Color(0.10, 0.065, 0.05), "mid": Color(0.6, 0.47, 0.34), "bright": Color(0.9, 0.74, 0.54), "vein": 0.06, "rim": 0.3, "energy": 1.0}
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 9
	for index: int in 15:
		var size: float = random.randf_range(0.14, 0.42)
		var node: MeshInstance3D = k.crystal("Chunk" + str(index), size, size * 0.5, 70 + index, rock, 5, true)
		var angle: float = index * 2.4
		var reach: float = random.randf_range(0.55, 1.35)
		var top: float = random.randf_range(0.25, 0.75)
		var land: float = random.randf_range(0.42, 0.6)
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		k.curve(node, "position", [[0, out * 0.1 + Vector3.UP * h], [land * 0.3, out * reach * 0.42 + Vector3.UP * (h + top)], [land * 0.62, out * reach * 0.75 + Vector3.UP * (h + top) * 0.62],
			[land, out * reach + Vector3.UP * 0.07], [land + 0.1, out * reach * 1.09 + Vector3.UP * 0.15], [land + 0.2, out * reach * 1.15 + Vector3.UP * 0.07], [2.2, out * reach * 1.15 + Vector3.UP * 0.07]])
		k.curve(node, "rotation", [[0, Vector3.ZERO], [land + 0.2, Vector3(random.randf_range(4, 9), random.randf_range(-4, 4), 2)]])
		k.param(node, "dissolve", [[0.0, 0.0], [1.6, 0.0], [2.2, 1.05]])
	var dust: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.3, 0.21, 0.15), Color(0.9, 0.74, 0.55)), "energy": 1.0, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.8})
	k.emit("Dust", 16, 0.0, 0.6, Vector2(0.6, 1.2), dust, {"radius": 0.2, "offset": Vector3(0, h, 0), "speed": Vector2(1.2, 3.4), "damping": Vector2(4, 7), "turn": 60.0, "scale": [[0, 0.4], [0.3, 1.0], [1, 1.35]]})
	k.emit("LowDust", 12, 0.05, 0.8, Vector2(0.35, 0.7), dust.duplicate(), {"from": "ring", "radius": 0.35, "offset": Vector3(0, 0.12, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.0, 2.6), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "scale": [[0, 0.4], [1, 1.3]]})
	k.emit("Grit", 26, 0.0, 0.5, Vector2(0.2, 0.45), k.motes(3, Color(0.95, 0.6, 0.3), Color(1.0, 0.9, 0.7), 1.9), {"radius": 0.1, "offset": Vector3(0, h, 0), "speed": Vector2(3.0, 7.0), "damping": Vector2(5, 9), "gravity": Vector3(0, -7, 0), "stretch": 7.0, "spin": false})
	k.light("Hit", Color(1.0, 0.7, 0.4), 2.8, Vector3(0, h, 0.4), [[0, 3.6], [0.1, 1.4, 0.5], [0.35, 0.0]])

static func rage(k: Kit) -> void:
	# Red pours in for 0.18 s, then one aura bursts from the floor and wraps the body. A second heartbeat swells it before it tears off.
	var red: Array = [Color(0.16, 0.0, 0.012), Color(0.7, 0.0, 0.015), Color(1.0, 0.3, 0.1)]
	var hit: float = 0.18
	var beat: float = 0.8
	k.pool("FloorLight", 1.9, red[1], red[1], 1.0, [[0, 0.0], [hit, 0.4], [hit + 0.04, 1.4], [beat - 0.02, 0.5], [beat + 0.05, 1.0], [1.6, 0.0]])
	var gather: MeshInstance3D = k.band("Gather", 1.0, 0.34, red[0], red[1], 1.5, {"breakup": 1.5, "along_scale": 7.0})
	gather.position.y = 0.06
	k.curve(gather, "scale", [[0, Vector3.ONE * 1.7, 2.2], [hit, Vector3.ONE * 0.35]])
	k.param(gather, "amount", [[0, 0.0], [0.05, 0.9], [hit, 1.0], [hit + 0.01, 0.0]])
	k.emit("Pull", 26, 0.0, 0.2, Vector2(0.18, 0.4), k.motes(3, red[1], red[2], 2.4), {"from": "ring", "radius": 1.5, "inner": 0.9, "height": 1.2, "offset": Vector3(0, 0.8, 0), "spread": 0.0, "speed": Vector2(0.01, 0.02), "radial": Vector2(-6.5, -4.0), "stretch": 6.0, "spin": false})
	k.halo("Burst", 1.5, 0.9, red[1], red[2], 2.2, [[0, 0.0], [hit - 0.01, 0.0], [hit, 1.0], [hit + 0.03, 1.0], [hit + 0.14, 0.0, 0.5]], 2.2, 0.5, -0.9)
	k.mark("Cracks", 1.8, Color(0.03, 0.0, 0.01), Color(0.9, 0.03, 0.03), 1.7, [[0, 0.0], [hit, 0.0], [hit + 0.02, 1.0], [1.9, 0.9], [2.5, 0.0]], [[0, 0.0], [hit - 0.01, 0.0], [hit, 1.4], [beat - 0.02, 0.6], [beat + 0.05, 1.3], [1.8, 0.0]], {"radial": 1.0, "cover": 0.85})
	for part: Array in [["Aura", 0.1, 1.0, 0.95, 0.0], ["AuraFront", -0.25, 0.13, 0.5, 0.43]]:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(2.18, 2.4)
		quad.center_offset = Vector3(0, 1.2, 0)
		var sheet: MeshInstance3D = k.add(part[0], quad, k.shader("aura", {"deep": red[0], "tint": red[1], "core": red[2], "push": part[1], "reach": part[2], "cover": part[3], "shift": part[4], "cells": Vector2(45, 60), "energy": 1.35}))
		k.param(sheet, "age", [[0, 0.0], [2.2, 2.2]])
		k.param(sheet, "amount", [[0, 0.0], [hit, 0.0], [hit + 0.05, 1.0], [beat - 0.04, 0.96], [beat + 0.06, 1.0], [1.35, 0.92], [1.95 if part[1] > 0.0 else 1.4, 0.0]])
		k.curve(sheet, "scale", [[0, Vector3(0.6, 0.2, 1)], [hit, Vector3(0.6, 0.2, 1), 0.4], [hit + 0.12, Vector3(1.14, 1.22, 1)], [hit + 0.32, Vector3(0.98, 1.06, 1)], [beat - 0.03, Vector3(0.96, 0.98, 1), 0.4], [beat + 0.1, Vector3(1.12, 1.2, 1)], [1.3, Vector3(1.0, 1.05, 1)], [1.95, Vector3(1.0, 1.35, 1)]])
	k.emit("Rubble", 16, hit, 0.7, Vector2(0.1, 0.22), k.motes(2, Color(0.4, 0.24, 0.18), Color(0.8, 0.55, 0.4), 0.9), {"from": "ring", "radius": 0.7, "inner": 0.4, "offset": Vector3(0, 0.05, 0), "spread": 22.0, "speed": Vector2(2.5, 5.0), "gravity": Vector3(0, -11, 0), "turn": 400.0, "scale": [[0, 1.0], [0.8, 0.9], [1, 0.0]]})
	var dust: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.12, 0.05, 0.05), Color(0.5, 0.3, 0.26)), "energy": 1.0, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.7})
	k.emit("Dust", 22, hit, 0.8, Vector2(0.45, 0.9), dust, {"from": "ring", "radius": 0.5, "inner": 0.4, "offset": Vector3(0, 0.12, 0), "spread": 20.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(2.8, 5.6), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "scale": [[0, 0.4], [1, 1.35]]})
	k.emit("Embers", 40, hit, 1.1, Vector2(0.16, 0.4), k.motes(3, red[1], red[2], 3.0), {"from": "ring", "radius": 0.8, "inner": 0.3, "offset": Vector3(0, 0.1, 0), "spread": 10.0, "speed": Vector2(2.0, 5.0), "damping": Vector2(1, 3), "burst": 0.3, "stretch": 6.0, "spin": false})
	var steam: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.4, 0.2, 0.2), Color(0.9, 0.72, 0.7)), "energy": 0.9, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.7, "push": 0.7})
	k.emit("Steam", 18, beat, 0.75, Vector2(0.4, 0.75), steam, {"from": "ring", "radius": 0.4, "inner": 0.35, "offset": Vector3(0, 1.75, 0), "spread": 14.0, "speed": Vector2(0.4, 1.0), "radial": Vector2(2.6, 4.2), "radial_curve": [[0, 1.0], [0.5, 0.25], [1, 0.05]], "burst": 0.6, "scale": [[0, 0.35], [1, 1.5]]})
	k.light("Heat", Color(1.0, 0.1, 0.07), 3.8, Vector3(0, 0.9, 0.4), [[0, 0.0], [hit, 0.6], [hit + 0.04, 3.2], [beat - 0.02, 1.2], [beat + 0.05, 2.4], [1.7, 0.0]])

static func haste(k: Kit) -> void:
	# A dial on the floor runs fast while two hoops spin against each other round the body.
	var p: Array = PALETTES["time"]
	k.pool("FloorLight", 1.7, p[1], p[2], 1.4, [[0, 0.0], [0.1, 1.3], [0.6, 0.9], [1.25, 0.0]])
	var dial: MeshInstance3D = k.band("Dial", 0.82, 0.24, p[1], p[2], 2.2, {"ticks": 12.0, "breakup": 0.1, "hard": 0.8})
	dial.position.y = 0.05
	k.curve(dial, "rotation", [[0, Vector3.ZERO, 1.8], [0.5, Vector3(0, -3.2, 0), 0.6], [1.1, Vector3(0, -7.5, 0)]])
	k.curve(dial, "scale", [[0, Vector3.ONE * 0.4, 0.4], [0.18, Vector3.ONE * 1.05], [1.1, Vector3.ONE]])
	k.param(dial, "amount", [[0, 0.0], [0.08, 1.0], [0.7, 0.9], [1.1, 0.0]])
	var rim: MeshInstance3D = k.band("Rim", 1.02, 0.05, p[1], p[2], 2.4, {"breakup": 0.1, "hard": 0.5})
	rim.position.y = 0.05
	k.curve(rim, "scale", [[0, Vector3.ONE * 0.4, 0.4], [0.18, Vector3.ONE * 1.05], [1.1, Vector3.ONE]])
	k.param(rim, "amount", [[0, 0.0], [0.08, 1.0], [0.7, 0.9], [1.1, 0.0]])
	for index: int in 2:
		var hoop: MeshInstance3D = k.band("Hoop" + str(index), 0.86 - index * 0.14, 0.13, p[1], p[2], 2.8, {"taper": 0.8, "breakup": 0.1, "hard": 0.4}, TAU * 0.82)
		var side: float = 1.0 if index == 0 else -1.0
		hoop.position.y = 0.8
		var at: float = 0.08 + index * 0.07
		k.curve(hoop, "rotation", [[at, Vector3(0.42 * side, 0, 0.3 * side), 1.5], [1.0, Vector3(0.42 * side, 11.0 * side, 0.3 * side)]])
		k.curve(hoop, "position", [[at, Vector3(0, 0.25, 0), 0.5], [0.45, Vector3(0, 0.8 + index * 0.25, 0)], [1.0, Vector3(0, 1.0 + index * 0.35, 0)]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [0.7, 0.9], [1.0, 0.0]])
	k.emit("Rush", 30, 0.1, 0.42, Vector2(0.5, 1.0), k.motes(3, p[1], p[2], 2.3), {"from": "ring", "radius": 0.72, "inner": 0.4, "offset": Vector3(0, 0.1, 0), "spread": 1.5, "speed": Vector2(4.0, 6.5), "damping": Vector2(3, 5), "burst": 0.0, "stretch": 13.0, "spin": false})
	k.emit("Glint", 7, 0.2, 0.4, Vector2(0.35, 0.8), k.motes(1, p[1], WHITE, 3.0), {"from": "shell", "radius": 0.85, "offset": Vector3(0, 0.95, 0), "burst": 0.1, "spin": false, "scale": [[0, 0.0], [0.3, 1.0], [1, 0.0]]})
	k.halo("Quicken", 0.95, 0.85, p[1], p[2], 1.8, [[0, 0.0], [0.45, 0.0], [0.52, 1.0], [0.85, 0.0, 0.5]], 2.0, 0.5, -0.2)
	ripple(k, p, 0.5, 2.4)
	k.emit("Snap", 1, 0.48, 0.32, Vector2(2.3, 2.3), k.motes(1, p[1], WHITE, 2.6), {"radius": 0.01, "offset": Vector3(0, 0.85, 0), "spin": false, "scale": [[0, 0.2], [0.2, 1.0], [1, 0.0]]})
	k.emit("Streaks", 22, 0.5, 0.34, Vector2(0.5, 1.0), k.motes(3, p[1], WHITE, 2.6), {"from": "ring", "radius": 0.4, "offset": Vector3(0, 0.7, 0), "spread": 90.0, "flatness": 0.8, "speed": Vector2(4.0, 7.5), "damping": Vector2(8, 13), "stretch": 11.0, "spin": false})
	k.light("Glow", Color(1.0, 0.78, 0.35), 3.2, Vector3(0, 0.9, 0.4), [[0, 0.0], [0.1, 2.8], [0.52, 3.4], [1.1, 0.0]])

static func casting(k: Kit, element: String) -> void:
	# Light gathers at the feet, climbs, and leaves from the hand at 0.36 s.
	var p: Array = PALETTES[element]
	k.pool("FloorLight", 1.3, p[1], p[2], 1.2, [[0, 0.0], [0.18, 1.0], [0.36, 1.3], [0.7, 0.0]])
	var ring: MeshInstance3D = k.band("Ring", 0.72, 0.09, p[1], p[2], 2.3, {"breakup": 0.35, "along_scale": 6.0})
	ring.position.y = 0.05
	k.curve(ring, "scale", [[0, Vector3.ONE * 1.5, 0.5], [0.3, Vector3.ONE * 0.92], [0.38, Vector3.ONE, 0.5], [0.62, Vector3.ONE * 1.35]])
	k.param(ring, "amount", [[0, 0.0], [0.1, 0.8], [0.36, 1.1], [0.62, 0.0]])
	var marks: MeshInstance3D = k.band("Marks", 0.53, 0.13, p[1], p[2], 2.0, {"ticks": 9.0, "breakup": 0.5, "hard": 0.7})
	marks.position.y = 0.05
	k.curve(marks, "rotation", [[0, Vector3.ZERO], [0.62, Vector3(0, 1.6, 0)]])
	k.param(marks, "amount", [[0, 0.0], [0.14, 0.9], [0.36, 1.0], [0.55, 0.0]])
	k.emit("Climb", 26, 0.0, 0.42, Vector2(0.16, 0.36), k.motes(3, p[1], p[2], 2.6), {"from": "ring", "radius": 0.72, "inner": 0.5, "offset": Vector3(0, 0.05, 0), "spread": 4.0, "speed": Vector2(1.8, 3.6), "burst": 0.2, "stretch": 6.0, "spin": false})
	k.emit("Motes", 14, 0.03, 0.55, Vector2(0.07, 0.15), k.motes(0, p[1], p[2], 2.4, 0.4), {"from": "ring", "radius": 0.62, "inner": 0.2, "offset": Vector3(0, 0.2, 0), "spread": 20.0, "speed": Vector2(0.7, 1.7), "burst": 0.2, "turbulence": 0.8})
	k.light("CastLight", (p[1] as Color).lerp(p[2], 0.3), 2.8, Vector3(0, 0.6, 0.5), [[0, 0.0], [0.2, 1.6], [0.36, 3.0], [0.65, 0.0]])

## The gathering light at the hand. The node is placed at the release point.
static func hand(k: Kit, element: String) -> void:
	var p: Array = PALETTES[element]
	k.halo("Gather", 0.42, 0.0, p[1], WHITE, 2.8, [[0.05, 0.0], [0.34, 1.0], [0.4, 0.8], [0.5, 0.0]], 2.0, 0.0, 0.6)
	k.emit("Star", 1, 0.26, 0.26, Vector2(1.0, 1.0), k.motes(1, p[1], WHITE, 2.8), {"radius": 0.01, "spin": false, "scale": [[0, 0.0], [0.45, 1.0], [1, 0.0]]})
	k.emit("Pull", 14, 0.08, 0.24, Vector2(0.14, 0.24), k.motes(3, p[1], p[2], 2.6), {"from": "shell", "radius": 0.6, "radial": Vector2(-2.4, -2.0), "speed": Vector2(0.01, 0.02), "stretch": 6.0, "spin": false, "burst": 0.4, "scale": [[0, 0.2], [0.5, 1.0], [1, 0.4]]})
	# The let-go, on the frame the bolt or the effect leaves.
	k.emit("Release", 14, 0.35, 0.2, Vector2(0.25, 0.5), k.motes(3, p[1], WHITE, 2.8), {"radius": 0.04, "speed": Vector2(3.0, 6.0), "damping": Vector2(10, 14), "stretch": 8.0, "spin": false})

## A head that flies and the trail it sheds. The runtime moves the head; the trail stays in the world.
static func bolt_head(k: Kit, label: String, element: String, kind: String) -> Node3D:
	var p: Array = PALETTES.get(element, PALETTES["acid"])
	var head: Node3D = Node3D.new()
	head.name = label
	k.root.add_child(head)
	if kind == "stone":
		var rock: MeshInstance3D = k.crystal(label + "Rock", 0.8, 0.36, 5, {"dark": Color(0.10, 0.065, 0.05), "mid": Color(0.6, 0.47, 0.34), "bright": Color(0.95, 0.78, 0.56), "vein": 0.35, "rim": 0.4}, 6, true)
		k.root.remove_child(rock)
		head.add_child(rock)
		k.curve(rock, "rotation", [[0, Vector3.ZERO], [0.6, Vector3(9.0, 5.0, 2.0)]])
	elif kind in ["rock", "marble", "adamant", "boulder", "quill"]:
		load("res://tools/vfx/spells/hd/blows.gd").thrown(k, head, kind)
	elif kind == "bola":
		load("res://tools/vfx/spells/hd/carries.gd").bola_head(k, head)
	elif kind == "spat":
		load("res://tools/vfx/spells/hd/carries.gd").spat_head(k, head, element)
	elif kind in ["gust", "blob", "spike", "log"]:
		load("res://tools/vfx/spells/hd/elements.gd").head(k, head, kind)
	else:
		k.halo(label + "Core", 0.42 if kind == "fire" else (0.13 if kind == "drop" else 0.26), 0.0, p[1], p[1] if kind == "drop" else WHITE, 1.2 if kind == "drop" else 3.0, [[0, 1.0], [2.0, 1.0]], 1.9, 0.0, 0.3, head)
	return head

static func bolt_trail(k: Kit, head: Node3D, element: String, kind: String) -> void:
	var p: Array = PALETTES.get(element, PALETTES["acid"])
	var world: Dictionary = {"stream": true, "local": false}
	match kind:
		"fire":
			var flame: ShaderMaterial = k.shader("puff", {"ramp": fire_ramp(), "energy": 2.3, "additive": 0.8, "erode_start": 0.0, "noise_scale": 0.5, "roughness_amount": 1.6})
			k.emit(String(head.name) + "Flame", 60, 0.0, 0.32, Vector2(0.35, 0.62), flame, world.merged({"radius": 0.06, "speed": Vector2(0.1, 0.5), "scale": [[0, 1.0], [1, 0.3]]}), head)
			k.emit(String(head.name) + "Embers", 30, 0.0, 0.5, Vector2(0.06, 0.13), k.motes(0, p[1], p[2], 2.8), world.merged({"radius": 0.1, "speed": Vector2(0.4, 1.2), "gravity": Vector3(0, -1.5, 0)}), head)
		"stone", "rock", "marble", "adamant", "boulder":
			var dust: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp(Color(0.32, 0.23, 0.16), Color(0.9, 0.72, 0.52)), "energy": 1.0, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.4, "roughness_amount": 1.5, "opacity": 0.6})
			k.emit(String(head.name) + "Dust", 40, 0.0, 0.4, Vector2(0.25, 0.48), dust, world.merged({"radius": 0.08, "speed": Vector2(0.1, 0.4), "scale": [[0, 0.7], [1, 1.1]]}), head)
			k.emit(String(head.name) + "Grit", 24, 0.0, 0.5, Vector2(0.05, 0.11), k.motes(2, p[1], p[2], 1.6), world.merged({"radius": 0.14, "speed": Vector2(0.3, 1.0), "gravity": Vector3(0, -4, 0)}), head)
		"quill":
			k.tail(String(head.name) + "Tail", 1.3, 0.1, p[1], p[2], 0.8, head)
		"drop":
			var wet: ShaderMaterial = k.shader("puff", {"ramp": Kit.ramp([[0.0, p[0]], [0.5, p[1]], [1.0, p[2]]]), "energy": 1.1, "additive": 0.0, "erode_start": 0.0, "noise_scale": 0.8, "roughness_amount": 2.2})
			k.emit(String(head.name) + "Clot", 36, 0.0, 0.3, Vector2(0.07, 0.2), wet, world.merged({"radius": 0.07, "speed": Vector2(0.3, 1.1), "gravity": Vector3(0, -5.0, 0), "scale": [[0, 1.0], [1, 0.2]]}), head)
		"bola":
			load("res://tools/vfx/spells/hd/carries.gd").bola_trail(k, head)
		"spat":
			load("res://tools/vfx/spells/hd/carries.gd").spat_trail(k, head, element)
		"gust", "blob", "spike", "log":
			load("res://tools/vfx/spells/hd/elements.gd").trail(k, head, kind)
		_:
			k.tail(String(head.name) + "Tail", 1.9, 0.2, p[1], p[2], 2.4, head)
			k.emit(String(head.name) + "Shed", 22, 0.0, 0.4, Vector2(0.08, 0.16), k.motes(2, p[1], p[2], 2.4), world.merged({"radius": 0.05, "speed": Vector2(0.3, 1.0), "turn": 200.0}), head)

## The four looks a spell gets when it has no effect of its own. The tradition sets the colour and the sign on the floor.
const SIGNS: Dictionary = {"arcane": 0, "divine": 1, "occult": 2, "primal": 3}

static func sigil(k: Kit, tradition: String, radius: float, energy: float, amount: Array, drawn: Array, wear: Array) -> MeshInstance3D:
	var p: Array = PALETTES[tradition]
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	quad.orientation = PlaneMesh.FACE_Y
	var node: MeshInstance3D = k.add("Sigil", quad, k.shader("sigil", {"kind": SIGNS[tradition], "tint": p[1], "core": p[2], "energy": energy, "across": radius * 2.0, "border": radius > 1.5}))
	node.position.y = 0.045
	k.param(node, "amount", amount)
	k.param(node, "draw", drawn)
	k.param(node, "wear", wear)
	return node

## A helpful spell: the sign draws itself, light climbs the body, a ring leaves.
static func default_boon(k: Kit, tradition: String) -> void:
	var p: Array = PALETTES[tradition]
	k.pool("FloorLight", 1.7, p[1], p[1], 0.8, [[0, 0.0], [0.1, 1.2], [0.5, 0.8], [1.15, 0.0]])
	sigil(k, tradition, 1.05, 1.15, [[0, 1.0], [1.2, 1.0]], [[0, 0.1, 0.6], [0.2, 1.0]], [[0, 0.0], [0.55, 0.0], [1.15, 1.0]])
	for index: int in 2:
		var hoop: MeshInstance3D = k.band("Climb" + str(index), 0.62, 0.16, p[1], p[2], 1.5, {"breakup": 0.9, "along_scale": 5.0})
		var at: float = 0.1 + index * 0.16
		k.curve(hoop, "position", [[at, Vector3(0, 0.1, 0), 0.6], [at + 0.6, Vector3(0, 1.75, 0)]])
		k.curve(hoop, "scale", [[at, Vector3.ONE * 1.25], [at + 0.6, Vector3.ONE * 0.7]])
		k.param(hoop, "amount", [[0, 0.0], [at, 0.0], [at + 0.06, 1.0], [at + 0.35, 0.8], [at + 0.6, 0.0]])
	k.emit("Rise", 26, 0.05, 0.6, Vector2(0.25, 0.55), k.motes(3, p[1], p[2], 2.2), {"from": "ring", "radius": 0.95, "inner": 0.75, "offset": Vector3(0, 0.05, 0), "spread": 3.0, "speed": Vector2(1.8, 3.6), "burst": 0.25, "stretch": 8.0, "spin": false})
	k.emit("Glint", 6, 0.3, 0.45, Vector2(0.3, 0.6), k.motes(1, p[1], WHITE, 2.6), {"from": "shell", "radius": 0.7, "offset": Vector3(0, 1.0, 0), "burst": 0.2, "spin": false, "scale": [[0, 0.0], [0.35, 1.0], [1, 0.0]]})
	ripple(k, p, 0.03, 2.1)
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.3), 3.0, Vector3(0, 0.9, 0.4), [[0, 0.0], [0.1, 1.7], [0.5, 1.0], [1.05, 0.0]])

## A harmful spell without damage: hoops drop over the creature, close on it and leave the sign under it.
static func default_hex(k: Kit, tradition: String) -> void:
	var p: Array = PALETTES[tradition]
	var shut: float = 0.16
	k.pool("FloorLight", 1.5, p[0], p[0], 1.3, [[0, 0.0], [shut, 1.4], [0.6, 0.8], [1.25, 0.0]])
	for index: int in 2:
		var hoop: MeshInstance3D = k.band("Bind" + str(index), 0.6, 0.17, p[1], p[2], 1.5, {"breakup": 1.05, "along_scale": 5.0, "hard": 0.6, "cover": 0.95, "edge": 0.65})
		var height: float = 0.45 + index * 0.6
		var tilt: float = [0.2, -0.24][index]
		k.curve(hoop, "position", [[0, Vector3(0, height + 1.3, 0), 1.8], [shut + index * 0.03, Vector3(0, height, 0)], [1.1, Vector3(0, height - 0.12, 0)]])
		k.curve(hoop, "scale", [[0, Vector3.ONE * 2.1, 1.8], [shut + index * 0.03, Vector3.ONE * 0.95, 0.4], [0.32, Vector3.ONE * 1.12], [0.5, Vector3.ONE * 0.98], [1.1, Vector3.ONE * 0.8]])
		k.curve(hoop, "rotation", [[0, Vector3(tilt * 2.0, 0, tilt)], [1.1, Vector3(tilt, 3.4 * signf(tilt), tilt)]])
		k.param(hoop, "amount", [[0, 0.0], [0.05, 0.9], [shut, 1.2], [0.7, 0.8], [1.1, 0.0]])
	sigil(k, tradition, 1.0, 1.0, [[0, 0.0], [shut - 0.01, 0.0], [shut, 1.3], [0.4, 0.9], [1.3, 0.8]], [[0, 1.0], [1.3, 1.0]], [[0, 0.0], [0.6, 0.0], [1.25, 1.0]])
	k.halo("Snap", 0.85, 0.85, p[1], p[2], 1.1, [[0, 0.0], [shut - 0.01, 0.0], [shut, 1.0], [shut + 0.05, 0.9], [shut + 0.2, 0.0, 0.5]], 2.3, 0.4, -0.3)
	k.emit("Fall", 26, 0.0, 0.3, Vector2(0.3, 0.6), k.motes(3, p[1], p[2], 2.2), {"from": "ring", "radius": 0.9, "inner": 0.4, "offset": Vector3(0, 2.3, 0), "direction": Vector3.DOWN, "spread": 3.0, "speed": Vector2(5.0, 8.0), "burst": 0.5, "stretch": 8.0, "spin": false})
	var haze: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp((p[0] as Color) * 0.25, (p[0] as Color).lerp(p[1], 0.35)), "energy": 0.9, "additive": 0.1, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.65})
	k.emit("Haze", 16, shut, 0.75, Vector2(0.35, 0.7), haze, {"from": "ring", "radius": 0.4, "inner": 0.3, "offset": Vector3(0, 0.12, 0), "spread": 20.0, "speed": Vector2(0.1, 0.4), "radial": Vector2(1.4, 3.0), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "scale": [[0, 0.4], [1, 1.3]]})
	k.light("Glow", p[1], 3.0, Vector3(0, 0.9, 0.4), [[0, 0.0], [shut, 1.8], [0.5, 0.8], [1.1, 0.0]])

## A damaging spell: a burst on the body, thrown sparks and a short mark.
static func default_strike(k: Kit, element: String) -> void:
	var p: Array = PALETTES[element]
	var h: float = 0.8
	k.pool("FloorLight", 1.5, p[1], p[2], 1.3, [[0, 1.4], [0.15, 0.9, 0.5], [0.6, 0.0]])
	k.halo("Flash", 0.8, h, p[1], WHITE, 1.0, [[0, 1.2], [0.05, 1.0], [0.16, 0.0, 0.5]], 2.6, 0.7, 0.7)
	k.emit("Star", 1, 0.0, 0.28, Vector2(2.3, 2.3), k.motes(1, p[1], WHITE, 2.2), {"radius": 0.01, "offset": Vector3(0, h, 0), "spin": false, "scale": [[0, 0.6], [0.2, 1.0], [1, 0.0]]})
	var puff: ShaderMaterial = k.shader("puff", {"ramp": glow_ramp(p), "energy": 1.5, "burnout": 0.5, "additive": 0.35, "erode_start": 0.0, "noise_scale": 0.45, "roughness_amount": 1.6})
	k.emit("Burst", 18, 0.0, 0.42, Vector2(0.4, 0.8), puff, {"radius": 0.12, "offset": Vector3(0, h, 0), "speed": Vector2(1.0, 3.0), "damping": Vector2(4, 7), "scale": [[0, 0.5], [0.25, 1.0], [1, 0.8]]})
	var hoop: MeshInstance3D = k.band("Hoop", 0.6, 0.1, p[1], p[2], 1.8, {"breakup": 0.6, "along_scale": 4.0})
	hoop.position.y = 0.07
	k.curve(hoop, "scale", [[0, Vector3.ONE * 0.3, 0.35], [0.3, Vector3.ONE * 2.1]])
	k.param(hoop, "amount", [[0, 1.0], [0.15, 0.8], [0.32, 0.0]])
	k.emit("Sparks", 34, 0.0, 0.36, Vector2(0.45, 0.95), k.motes(3, p[1], p[2], 2.8), {"radius": 0.08, "offset": Vector3(0, h, 0), "speed": Vector2(4.0, 8.0), "damping": Vector2(9, 14), "stretch": 8.0, "spin": false})
	k.emit("Chips", 22, 0.0, 0.55, Vector2(0.08, 0.2), k.motes(2, p[1], p[2], 2.4), {"radius": 0.1, "offset": Vector3(0, h, 0), "speed": Vector2(2.0, 5.0), "damping": Vector2(4, 7), "turn": 260.0, "gravity": Vector3(0, -5.0, 0), "scale": [[0, 1.0], [0.6, 0.8], [1, 0.0]]})
	k.mark("Mark", 1.0, (p[0] as Color) * 0.12, p[1], 1.6, [[0, 0.0], [0.02, 0.8], [0.9, 0.7], [1.4, 0.0]], [[0, 1.2], [0.8, 0.0]], {"cover": 0.6})
	k.light("Pop", (p[1] as Color).lerp(p[2], 0.2), 3.0, Vector3(0, h, 0.4), [[0, 2.8], [0.12, 1.3, 0.5], [0.45, 0.0]])

## A spell that shapes a place or brings something: the sign fills a 2 m radius and a wall of light stands on its rim.
static func default_circle(k: Kit, tradition: String) -> void:
	var p: Array = PALETTES[tradition]
	k.pool("FloorLight", 2.7, p[1], p[1], 0.75, [[0, 0.0], [0.26, 0.8], [0.3, 1.5], [0.8, 0.7], [1.6, 0.0]])
	sigil(k, tradition, 2.0, 0.95, [[0, 1.0], [0.27, 1.0], [0.3, 1.8], [0.6, 1.0], [1.7, 0.9]], [[0, 0.05, 0.8], [0.28, 1.0]], [[0, 0.0], [0.95, 0.0], [1.65, 1.0]])
	for index: int in 3:
		var wall: MeshInstance3D = k.band("Wall" + str(index), 1.86, 0.12 - index * 0.03, p[1], p[2], 2.0 - index * 0.3, {"breakup": 0.6 + index * 0.2, "along_scale": 9.0})
		k.curve(wall, "position", [[0.28, Vector3(0, 0.08, 0), 0.45], [0.9, Vector3(0, 0.5 + index * 0.42, 0)]])
		k.param(wall, "amount", [[0, 0.0], [0.28, 0.0], [0.3, 1.1], [0.55, 0.7], [0.95, 0.0]])
	k.emit("Rim", 54, 0.28, 0.6, Vector2(0.35, 0.85), k.motes(3, p[1], p[2], 2.2), {"from": "ring", "radius": 1.95, "inner": 1.75, "offset": Vector3(0, 0.05, 0), "spread": 2.0, "speed": Vector2(1.6, 4.2), "burst": 0.45, "stretch": 8.0, "spin": false})
	k.emit("Motes", 26, 0.3, 0.95, Vector2(0.08, 0.18), k.motes(0, p[1], p[2], 2.3, 0.35), {"from": "ring", "radius": 1.7, "inner": 0.1, "offset": Vector3(0, 0.1, 0), "spread": 12.0, "speed": Vector2(0.6, 1.8), "burst": 0.3, "turbulence": 0.8})
	var haze: ShaderMaterial = k.shader("puff", {"ramp": smoke_ramp((p[0] as Color) * 0.3, (p[0] as Color).lerp(p[1], 0.5)), "energy": 0.9, "additive": 0.2, "erode_start": 0.0, "noise_scale": 0.38, "roughness_amount": 1.5, "opacity": 0.5})
	k.emit("Haze", 22, 0.28, 0.9, Vector2(0.5, 0.95), haze, {"from": "ring", "radius": 1.9, "inner": 1.7, "offset": Vector3(0, 0.12, 0), "spread": 20.0, "speed": Vector2(0.1, 0.5), "radial": Vector2(0.8, 2.0), "radial_curve": [[0, 1.0], [0.45, 0.35], [1, 0.05]], "scale": [[0, 0.4], [1, 1.3]]})
	k.light("Glow", (p[1] as Color).lerp(p[2], 0.3), 4.5, Vector3(0, 0.9, 0.4), [[0, 0.0], [0.26, 1.2], [0.3, 3.2], [0.8, 1.4], [1.5, 0.0]])
