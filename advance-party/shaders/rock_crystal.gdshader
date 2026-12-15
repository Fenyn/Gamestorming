// Ore crystals and ice blocks: glossy, coloured from base to tip, with a faint inner glow
// that shows more at night. MultiMesh custom data: rgb = tint, a = random.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.3, 0.1, 0.5);
uniform vec3 tip_color : source_color = vec3(0.7, 0.5, 1.0);
uniform vec3 glow_color : source_color = vec3(0.6, 0.3, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.3;
uniform float gloss : hint_range(0.0, 1.0) = 0.85;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float backlight : hint_range(0.0, 1.0) = 0.5;
uniform float tip_height = 1.0;
uniform bool use_instance_tint = true;

varying vec3 v_local;
varying vec3 v_wpos;
varying vec3 v_wnrm;
varying vec4 v_custom;

void vertex() {
	v_local = VERTEX;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n = normalize(v_wnrm);
	float t = clamp(v_local.y / tip_height, 0.0, 1.0);
	float fine = texture(noise_fbm, v_wpos.xz * 0.9 + v_wpos.y * 0.37).r;
	vec3 tintc = use_instance_tint ? v_custom.rgb : vec3(1.0);
	vec3 albedo = mix(base_color, tip_color, smoothstep(0.0, 1.0, t)) * tintc * (0.85 + 0.3 * fine);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float rough = 1.0 - gloss;

	vec3 th = thaw_state(v_wpos);
	float frost = frost_cover(n, 0.0, fine, planet_frost) * (1.0 - th.x) * 0.6;
	albedo = mix(albedo, col_frost, frost);
	rough = mix(rough, 0.5, frost);
	rough = mix(rough, 0.05, ground_soak(th) * 0.6);

	float night = 1.0 - clamp(sun_factor, 0.0, 1.0);
	ALBEDO = albedo;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.7;
	RIM = 0.25;
	RIM_TINT = 0.6;
	BACKLIGHT = base_color * backlight;
	EMISSION = glow_color * glow * (0.25 + 0.75 * night) * (0.35 + 0.65 * fres + 0.4 * t) * (1.0 - frost);
}
