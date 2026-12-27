// A lit model of the room whose loose parts stir in the draught. It draws like the model's StandardMaterial3D.
shader_type spatial;
render_mode cull_disabled;
// HouseSkins.cs defines DISSOLVES in the copy that a cut wall's things wear while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif
#include "res://assets/shaders/living/air.gdshaderinc"
uniform sampler2D atlas : source_color, filter_nearest;
// Metres the loose parts move, along x and z.
uniform vec2 stir = vec2(0.0, 0.03);
// The atlas pixels that are loose: from x, y to x, y. All of the model when it is empty.
uniform vec4 loose_part = vec4(0.0);
// It hangs from the first height and is loosest at the second.
uniform vec2 hangs = vec2(1.0, 0.0);
// Waves to the metre.
uniform float folds = 5.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - room;
	vec2 px = UV * vec2(textureSize(atlas, 0));
	float part = loose_part.z > 0.0 ? step(loose_part.x, px.x) * step(loose_part.y, px.y) * step(px.x, loose_part.z) * step(px.y, loose_part.w) : 1.0;
	float loose = part * clamp((hangs.x - w.y) / (hangs.x - hangs.y), 0.0, 1.0);
	float wind = gust(w, clock) * draught;
	float ph = (w.x + w.z) * folds + w.y * folds * 0.6;
	float wave = sin(clock * 1.5 - ph) * 0.6 + sin(clock * 2.6 - ph * 1.7 + 1.0) * 0.4;
	float move = loose * (wind * (0.55 + 0.45 * wave) + 0.12 * wave * draught);
	w.xz += stir * move;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w + room, 1.0)).xyz;
}
void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
#endif
	ALBEDO = texture(atlas, UV).rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
