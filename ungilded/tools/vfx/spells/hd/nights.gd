extends RefCounted
## The caligni skulker's death: the dark it carried under its hood gets out. World orientation, like gusts.gd.
const Kit = preload("res://tools/vfx/spells/hd/kit.gd")
const Shapes = preload("res://tools/vfx/spells/hd/shapes.gd")
const Forms = preload("res://tools/vfx/spells/hd/forms.gd")
const Styles = preload("res://tools/vfx/spells/hd/styles.gd")
const Marks = preload("res://tools/vfx/spells/hd/marks.gd")
const Packs = preload("res://tools/vfx/spells/hd/packs.gd")
const Bodies = preload("res://tools/vfx/spells/hd/bodies.gd")
const HOOD: Array = [Color(0.13, 0.09, 0.15), Color(0.29, 0.24, 0.33), Color(0.52, 0.45, 0.56)]
const NIGHT: Array = [Color(0.01, 0.01, 0.025), Color(0.035, 0.03, 0.07), Color(0.1, 0.09, 0.18)]
const EYE: Array = [Color(0.8, 0.78, 0.86), Color(1, 1, 1), Color(1, 1, 1)]

## Final Night: the empty cloak falls in on itself, night pours out over the floor to the edge, and its two white eyes look round once.
static func final_night(k: Kit, _m: Dictionary, look: Dictionary) -> void:
	var area: float = look["area"]
	var night: Dictionary = {"light": NIGHT, "solid": NIGHT, "matter": "smoke"}
	var cloak: Node3D = Bodies.plane(k, "Cloak", Packs.chest(0, -0.75, 0.2))
	var cloth: Array = [Bodies.lump(k, "Hood", 0.24, Vector3(0.95, 1.1, 0.8), Vector3(0, 1.18, 0), HOOD, cloak), Bodies.lump(k, "Hollow", 0.17, Vector3(0.85, 1.05, 0.5), Vector3(0.02, 1.14, 0.14), NIGHT, cloak)]
	for fold: int in 6:
		var x: float = (fold - 2.5) * 0.12
		cloth.append(Marks.limb(k, "Fold%d" % fold, [Vector3(x * 0.3, 1.08, 0.03), Vector3(x * 0.9, 0.7, 0.06), Vector3(x * 1.5, 0.05, 0.05 + fold % 2 * 0.05)] as Array[Vector3], 0.08, 0.12, HOOD, cloak))
	Bodies.fades(k, cloth, 0.02, 0.62)
	k.curve(cloak, "scale", [[0, Vector3.ONE], [0.12, Vector3(1.12, 1.08, 1.12)], [0.2, Vector3(0.8, 1.02, 0.8)], [0.42, Vector3(1.25, 0.16, 1.25), 1.8], [0.62, Vector3(1.35, 0.1, 1.35)]])
	# The front of it rolls out, and what is behind the front stays down on the floor.
	for wave: int in 2:
		Forms.puffs(k, night, "Front%d" % wave, 40, 0.16 + wave * 0.12, 0.95, Vector2(0.7, 1.35), {"from": "ring", "radius": 0.35, "offset": Vector3.UP * (0.3 + wave * 0.1), "spread": 6.0, "speed": Vector2(0.05, 0.3), "radial": Vector2(area * 1.15, area * 1.4), "damping": Vector2(area * 0.95, area * 1.2), "burst": 0.9}, 0.75)
	for ring: int in 4:
		var far: float = area * (0.2 + ring * 0.23)
		Forms.puffs(k, night, "Pall%d" % ring, 14 + ring * 14, 0.22 + ring * 0.09, 1.7 - ring * 0.12, Vector2(1.1, 1.9), {"from": "ring", "radius": far, "inner": maxf(0.05, far - area * 0.23), "offset": Vector3.UP * 0.2, "direction": Vector3.UP, "spread": 40.0, "speed": Vector2(0.02, 0.12), "burst": 0.8}, 0.52)
	for finger: int in 16:
		var angle: float = finger * TAU / 16.0 + sin(finger * 2.1) * 0.12
		var out: Vector3 = Vector3(cos(angle), 0, sin(angle))
		var side: Vector3 = Vector3(-out.z, 0, out.x)
		var points: Array[Vector3] = []
		for step: int in 22:
			var t: float = step / 21.0
			points.append(out * lerpf(0.25, area * (0.86 + finger % 3 * 0.07), t) + side * sin(t * 8.0 + finger) * 0.13 * (1.0 + t) + Vector3.UP * (0.07 + 0.22 * sin(t * PI)))
		var reach: MeshInstance3D = k.add("Finger%d" % finger, Shapes.tube(points, 0.085, 5, true), k.shader("strand", {"dark": NIGHT[0], "mid": NIGHT[1], "bright": Color(0.3, 0.24, 0.42), "thick": 0.085, "energy": 0.8}))
		k.param(reach, "head", [[0, 0.0], [0.2, 0.0, 0.7], [0.62, 1.2]])
		k.param(reach, "dissolve", [[0, 0.0], [1.0, 0.0], [1.5, 1.05]])
	# The eyes stand over the cloak, look one way and the other, and shut.
	var face: Node3D = Bodies.plane(k, "Face", Packs.chest(0, 0.55, 0.35))
	var gaze: Vector3 = face.position
	k.curve(face, "position", [[0, gaze - Marks.HIGH * 0.5], [0.5, gaze - Marks.HIGH * 0.5], [0.78, gaze, 0.5], [0.95, gaze - Marks.RIGHT * 0.12], [1.2, gaze + Marks.RIGHT * 0.12], [1.5, gaze + Marks.HIGH * 0.08]])
	Forms.puffs(k, night, "Shroud", 22, 0.5, 1.15, Vector2(0.55, 1.0), {"radius": 0.28, "offset": gaze - Marks.FRONT * 0.25, "direction": Marks.HIGH, "spread": 60.0, "speed": Vector2(0.05, 0.3), "burst": 0.7}, 0.9)
	for half: int in 2:
		var eye: MeshInstance3D = Bodies.lump(k, "Eye%d" % half, 0.075, Vector3(1.25, 1, 0.5), Vector3((half * 2.0 - 1.0) * 0.15, 0, 0.1), EYE, face, 1.6)
		k.curve(eye, "scale", [[0, Styles.HIDDEN], [0.66, Styles.HIDDEN], [0.67, Vector3(1.25, 0.05, 0.5)], [0.76, Vector3(1.25, 1.1, 0.5)], [1.03, Vector3(1.25, 1.0, 0.5)], [1.07, Vector3(1.25, 0.05, 0.5)], [1.12, Vector3(1.25, 1.0, 0.5)], [1.36, Vector3(1.25, 0.9, 0.5)], [1.46, Vector3(1.25, 0.03, 0.5)], [1.48, Styles.HIDDEN]])
