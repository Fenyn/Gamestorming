// Belt surface. The texture's v axis runs along the belt in the direction of travel, one tile per
// metre, so subtracting the metres travelled from v moves the chevrons with the items. Views set
// `scroll` every frame from the sim clock, so it stops when the game pauses.
shader_type spatial;

uniform sampler2D chevrons : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scroll = 0.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	ALBEDO = texture(chevrons, vec2(UV.x, UV.y - scroll)).rgb;
	ROUGHNESS = roughness_value;
}
