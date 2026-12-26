extends "kit.gd"
## The loaf and the burner of the ward's opening, in the colours of the sprites that hold them.
## Godot --headless --path . -s tools/art/lower_ward/household/opening_things.gd

const PAINT := {
	"crust": ["b07a3c", "7d4e26"], "crust_lit": ["d9ae6a", "b07a3c"], "flour": ["efe0b8", "d9ae6a"],
	"glass": ["9cadaf", "c3d0ce"], "glass_low": ["9cadaf", "61777f"], "crack": ["2f3133", "2f3133"], "shade": ["2a1c14", "2a1c14"], "spirit": ["c98f4a", "a0662e"],
	"brass": ["e8c98a", "c98f4a"], "cream": ["efe6d0", "efe6d0"]}
const PATCH := 32


func _initialize() -> void:
	start()
	for name in ["loaf", "burner_cracked", "burner_mended"]: save(name, Callable(self, name))
	quit()


func start() -> void:
	var image := Image.create(int(ATLAS), int(ATLAS), false, Image.FORMAT_RGBA8)
	rnd.seed = 5
	for i in PAINT.size():
		var name: String = PAINT.keys()[i]
		var at := Vector2i(i * PATCH, 0)
		regions[name] = [at.x, 0, PATCH, PATCH]
		image.fill_rect(Rect2i(at, Vector2i(PATCH, PATCH)), Color(PAINT[name][0]))
		for k in 70: image.fill_rect(Rect2i(at + Vector2i(rnd.randi_range(0, PATCH - 3), rnd.randi_range(0, PATCH - 1)), Vector2i(rnd.randi_range(1, 3), 1)), Color(PAINT[name][1]))
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + "atlas_opening.res", ResourceSaver.FLAG_COMPRESS)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ResourceLoader.load(OUT + "atlas_opening.res", "", ResourceLoader.CACHE_MODE_REPLACE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(m, OUT + "opening_solid.tres")
	lit = ResourceLoader.load(OUT + "opening_solid.tres", "", ResourceLoader.CACHE_MODE_REPLACE)


## A round loaf, floured on top, with one split.
func loaf() -> void:
	turned([[0.0, 0.0, "crust", 0.7], [0.0, 0.085, "", 0.85], [0.028, 0.118, "crust_lit", 0.85], [0.062, 0.112, "crust_lit"], [0.092, 0.08, "flour"], [0.108, 0.04, "flour"], [0.112, 0.0]], "crust", 12, 0.94, 0.03)
	for side in [-1, 1]:
		poly([Vector3(-0.07, 0.094, 0.004 * side), Vector3(0.07, 0.094, 0.004 * side), Vector3(0.05, 0.116, 0.02 * side), Vector3(-0.05, 0.116, 0.02 * side)], Vector3.UP, "crust")


## An alchemist's burner: a squat glass body on a brass foot, spirit in it, a short neck, a brass cap and a wick.
func burner(mended: bool) -> void:
	turned([[0.002, 0.11, "shade"], [0.003, 0.0]], "shade", 12)
	turned([[0.0, 0.066, "brass", 0.8], [0.018, 0.06, "glass_low"], [0.034, 0.09, "spirit"], [0.066, 0.098, "glass"], [0.092, 0.082, "glass"], [0.108, 0.044, "glass"], [0.114, 0.034, "glass"], [0.136, 0.034, "brass"], [0.14, 0.044, "brass"], [0.158, 0.042, "brass"], [0.166, 0.018, "brass"], [0.167, 0.0]], "glass", 14)
	turned([[0.164, 0.013, "cream"], [0.19, 0.01, "cream"], [0.192, 0.0]], "cream", 5)
	if mended:
		turned([[0.05, 0.096, "brass", 0.9], [0.05, 0.103, "brass"], [0.07, 0.102, "brass", 0.9], [0.07, 0.096]], "brass", 14)
		return
	# The front looks at the room's camera, which stands over the south-east corner.
	xf = Transform3D(Basis(Vector3.UP, PI / 4), Vector3.ZERO)
	var line := [Vector2(0.03, 0.106), Vector2(-0.006, 0.09), Vector2(0.024, 0.07), Vector2(-0.018, 0.048), Vector2(0.01, 0.022)]
	for k in 4:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		for q in [[-0.011, 0.011, "crack"], [0.011, 0.018, "cream"]]:
			poly([Vector3(a.x + q[0], a.y, deep(a.y)), Vector3(a.x + q[1], a.y, deep(a.y)), Vector3(b.x + q[1], b.y, deep(b.y)), Vector3(b.x + q[0], b.y, deep(b.y))], Vector3.BACK, q[2])
	xf = Transform3D.IDENTITY


## How far out the glass's front is at a height.
func deep(y: float) -> float:
	if y < 0.034: return lerpf(0.064, 0.094, (y - 0.018) / 0.016)
	if y < 0.066: return lerpf(0.094, 0.102, (y - 0.034) / 0.032)
	if y < 0.092: return lerpf(0.102, 0.092, (y - 0.066) / 0.026)
	return lerpf(0.092, 0.058, (y - 0.092) / 0.016)


func burner_cracked() -> void:
	burner(false)


func burner_mended() -> void:
	burner(true)
