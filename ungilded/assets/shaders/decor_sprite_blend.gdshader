// See-through decor sprite for a DecorSprite whose Tint alpha is below 1 (the slime): the texel's
// hard pixel edge is kept, and inside it the sprite blends over the floor at the tint's alpha.
// See decor_sprite.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;

#include "res://assets/shaders/decor_sprite.gdshaderinc"

void fragment() {
	vec4 texel = decor_texel(UV, COLOR);
	ALBEDO = texel.rgb;
	ALPHA = step(0.5, texel.a) * COLOR.a;
	ROUGHNESS = 1.0;
}
