extends SceneTree
## Draws the dust arrow that lies on the road at an outside map's exit. The top of the picture points off the map.
## Godot --headless --path . -s tools/art/outer/draw_road_arrow.gd
## It writes a .res file, so there is no import step.

const OUT := "res://assets/models/scenery/outer_road_arrow.res"
const SIZE := 32
const DUST := Color("d8c49a")
const TIP := Vector2(16, 7)
const REACH := 13.0
const HALF_WIDTH := 2.6


func _init() -> void:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y in SIZE:
		for x in SIZE:
			var at := Vector2(absf(x + 0.5 - TIP.x), y + 0.5 - TIP.y)
			var on_arm := Geometry2D.get_closest_point_to_segment(at, Vector2.ZERO, Vector2(REACH, REACH))
			var cover := 1.0 - smoothstep(HALF_WIDTH - 1.0, HALF_WIDTH + 1.0, at.distance_to(on_arm))
			var worn := rng.randf_range(0.55, 1.0) * lerpf(1.0, 0.6, on_arm.x / REACH)
			image.set_pixel(x, y, Color(DUST, cover * worn))
	image.generate_mipmaps()
	print("road arrow: ", error_string(ResourceSaver.save(ImageTexture.create_from_image(image), OUT)))
	quit()
