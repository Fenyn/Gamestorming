// An unshaded surface of a faded overhead piece: lantern glass and windows. See overhead_fade.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, unshaded;

#include "res://assets/shaders/overhead_fade.gdshaderinc"

void fragment() {
	vec4 colour = overhead_colour(UV, COLOR, FRAGCOORD.xy, SCREEN_UV, IN_SHADOW_PASS);
	if (colour.a < 0.0) {
		discard;
	}
	ALBEDO = colour.rgb;
}
