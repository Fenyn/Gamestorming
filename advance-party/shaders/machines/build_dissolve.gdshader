// A machine's own surface while it builds: drawn as its StandardMaterial3D would be (colour or
// texture, roughness, metallic, emission) below `build_cut` (world height), cut away above it, with
// a bright band along the cut. Looks.dissolve makes one per source material.
shader_type spatial;
render_mode cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.8;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform vec4 edge_color : source_color = vec4(0.55, 0.9, 1.0, 1.0);
uniform float edge_energy = 6.0;
uniform float edge_width = 0.07;
instance uniform float build_cut = 100000.0;

varying float v_y;

void vertex() {
	v_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (v_y > build_cut) {
		discard;
	}
	vec3 base = albedo_color.rgb;
	if (use_tex) {
		base *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = base;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	float edge = 1.0 - smoothstep(0.0, edge_width, build_cut - v_y);
	EMISSION = emission_color.rgb * emission_energy + edge_color.rgb * edge_energy * edge;
}
