// One band of a hologram's outline: the model drawn again, every vertex pushed out a fixed number of
// pixels on screen, and kept only where the hologram's own stencil value is not, so only a band
// round its shape shows. A vertex moves along its normal as seen on screen; on a face turned to the
// camera that normal has almost no sideways part, so there it moves out from the centre of its
// mesh's box instead. Without that, the edge where such a face meets a side seen edge-on would get
// no band, since the side covers no pixels. Looks draws a wide dark band, then a narrower bright
// one over it: a bright line with a dark edge outside it, which reads on frost and on night ground
// alike. The width holds at any distance. The pass is pulled a few pixels' depth toward the camera
// so the ground just in front of a model's foot does not hide the line there; anything nearer than
// that still does. Below the instance's `build_cut` (world height, set while the build line rises)
// it draws nothing.

uniform vec4 tint : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float energy = 1.6;
uniform float alpha : hint_range(0.0, 1.0) = 0.95;
// Band width in pixels on a 1080-line screen; other heights scale it.
uniform float width_px = 2.0;
uniform float pull_px = 3.0;
// Slot 0, as build_dissolve.gdshader has it on the same mesh.
instance uniform float build_cut : instance_index(0) = -100000.0;
// Slot 2, after ghost_fill's `stuck`: the centre of the mesh's box in its own space (Looks sets it).
instance uniform vec3 outline_centre : instance_index(2) = vec3(0.0);

varying float v_y;

void vertex() {
	v_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	float scale = VIEWPORT_SIZE.y / 1080.0;
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 centre = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(outline_centre, 1.0));
	vec4 here = PROJECTION_MATRIX * view_pos;
	vec2 away = centre.w > 0.0001 ? (here.xy / here.w - centre.xy / centre.w) * VIEWPORT_SIZE : vec2(0.0);
	float away_len = length(away);
	away = away_len > 0.0001 ? away / away_len : vec2(0.0);
	// One pixel spans this share of a point's distance from the camera. The renderer flips the
	// projection's y, so [1][1] is negative.
	float px_share = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	view_pos.xyz *= 1.0 - pull_px * scale * px_share;
	vec4 clip = PROJECTION_MATRIX * view_pos;
	vec2 side = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL).xy;
	vec2 dir = side + away * (1.0 - length(side));
	float len = length(dir);
	dir = len > 0.0001 ? dir / len : vec2(0.0);
	clip.xy += dir * width_px * scale * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	if (v_y < build_cut) {
		discard;
	}
	ALBEDO = tint.rgb * energy;
	ALPHA = alpha;
}
