// A cobweb, lit by the room. Its corner and edges hold; the middle swells with the draught.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
// HouseSkins.cs defines DISSOLVES in the copy that a cut wall's things wear while it changes.
#ifdef DISSOLVES
#include "res://assets/shaders/house_dissolve.gdshaderinc"
#endif
#include "res://assets/shaders/living/air.gdshaderinc"
uniform sampler2D art : source_color, filter_nearest;
uniform float opacity = 0.5;
// Metres the middle moves.
uniform float stir = 0.05;
// A strand holds at its top only.
uniform bool strand = false;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = strand ? UV.y * UV.y : 4.0 * UV.x * UV.y * (1.0 - 0.5 * UV.x) * (1.0 - 0.5 * UV.y);
	float wind = gust(w, clock) * draught;
	float sway = wind * (0.75 + 0.25 * sin(clock * 2.1 + w.x * 3.0)) + 0.18 * sin(clock * 0.9 + w.x * 5.0);
	VERTEX += vec3(strand ? 1.0 : 0.35, 0.0, strand ? 0.2 : 1.0) * stir * loose * sway;
}
void fragment() {
#ifdef DISSOLVES
	if (house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
#endif
	vec4 t = texture(art, UV);
	ALBEDO = t.rgb;
	ALPHA = t.a * opacity;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
