// A lit surface of a faded overhead piece. See overhead_fade.gdshaderinc.
shader_type spatial;
render_mode cull_disabled;

#include "res://assets/shaders/overhead_fade.gdshaderinc"

uniform float roughness = 1.0;
uniform float specular = 0.5;
uniform float metallic = 0.0;

void fragment() {
	vec4 colour = overhead_colour(UV, COLOR, FRAGCOORD.xy, SCREEN_UV, IN_SHADOW_PASS);
	if (colour.a < 0.0) {
		discard;
	}
	ALBEDO = colour.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = metallic;
}
