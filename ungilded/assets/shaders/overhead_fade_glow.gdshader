// An unshaded surface of a faded overhead piece: lantern glass and windows. See overhead_fade.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, unshaded;

#include "res://assets/shaders/overhead_fade.gdshaderinc"
#include "res://assets/shaders/house_dissolve.gdshaderinc"

void fragment() {
	vec4 colour = overhead_colour(UV, COLOR, FRAGCOORD.xy, SCREEN_UV, IN_SHADOW_PASS);
	if (colour.a < 0.0 || house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
	ALBEDO = colour.rgb;
}
