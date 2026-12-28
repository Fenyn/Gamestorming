shader_type spatial;
// Tileable material on UV, baked mask on UV2 (R occlusion, G edge wear, B crevice).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform vec3 wear_color : source_color = vec3(0.9, 0.75, 0.55);
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float wear_roughness : hint_range(0.0, 1.0) = 0.45;
uniform vec3 dirt_color : source_color = vec3(0.12, 0.07, 0.04);
uniform float dirt : hint_range(0.0, 1.0) = 0.4;
// A metal with nothing to reflect is black. Lower this in a scene with no sky or ReflectionProbe.
uniform float metal : hint_range(0.0, 1.0) = 1.0;
uniform float occlusion : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 mask = texture(mask_tex, UV2).rgb;
	// The tile's own light and dark breaks up the wear, so edges do not get an even outline.
	float grain = clamp(dot(base, vec3(0.33)) * 1.6 + 0.25, 0.0, 1.0);
	float edge = smoothstep(0.15, 0.85, mask.g * mix(0.6, 1.3, grain)) * wear;
	float grime = mask.b * dirt;
	ALBEDO = mix(mix(base, wear_color, edge), dirt_color, grime);
	ROUGHNESS = clamp(mix(orm.g, wear_roughness, edge) + grime * 0.3, 0.04, 1.0);
	METALLIC = orm.b * metal * (1.0 - grime * 0.5);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	AO = mix(1.0, mask.r * orm.r, occlusion);
	AO_LIGHT_AFFECT = 0.25;
}
