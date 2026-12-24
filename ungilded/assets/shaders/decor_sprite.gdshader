// Opaque decor sprite with a hard pixel edge: the material override DecorPainter sets on sewer
// dressing sprites (puddles, grates, bones, rubble, wall stains). See decor_sprite.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://assets/shaders/decor_sprite.gdshaderinc"

// On for a body leaned on a wall: seen from behind, it is not drawn.
uniform bool front_only = false;

void fragment() {
	if (front_only && !FRONT_FACING) discard;
	vec4 texel = decor_texel(UV, COLOR);
	ALBEDO = texel.rgb;
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
}
