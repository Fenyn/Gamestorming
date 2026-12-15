// Boulders, rocks, spires, the arch and deposit gravel. World-space triplanar, so any mesh works.
// MultiMesh custom data: rgb = tint, a = random.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform bool use_instance_tint = true;
uniform float strata_amount : hint_range(0.0, 1.0) = 0.6;
uniform float dust_amount : hint_range(0.0, 1.0) = 1.0;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rough_base : hint_range(0.0, 1.0) = 0.86;
uniform float detail_scale = 1.0;
uniform float frost_amount : hint_range(0.0, 1.0) = 1.0;
uniform float porosity : hint_range(0.0, 1.0) = 0.55;
uniform bool scale_detail_by_instance = true;

varying vec3 v_wpos;
varying vec3 v_wnrm;
varying vec4 v_custom;
varying float v_scale;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_custom = INSTANCE_CUSTOM;
	v_scale = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec3 p = v_wpos;
	vec3 n = normalize(v_wnrm);
	vec3 w = tri_weights(n, 4.0);
	float s = detail_scale / (scale_detail_by_instance ? clamp(v_scale, 0.08, 6.0) : 4.0);
	float fine = tri1(noise_fbm, p, w, s * 0.6);
	float meso = tri1(noise_fbm, p, w, s * 0.15);
	float macro = texture(noise_fbm, p.xz / 233.0).r;

	vec3 base = mix(col_rust_dark * 1.15, col_strata_a, 0.3 + 0.7 * meso);
	base = mix(base, strata_color(p, 0.0), strata_amount);
	base *= 0.78 + 0.44 * fine;
	vec3 t = tint * (use_instance_tint ? v_custom.rgb : vec3(1.0));
	vec3 albedo = base * t;

	// regolith dust settles on the tops
	float top = smoothstep(0.45, 0.85, n.y + (meso - 0.5) * 0.5);
	vec3 dust = mix(col_rust, col_ochre, smoothstep(0.3, 0.75, macro)) * (0.9 + 0.2 * fine);
	albedo = mix(albedo, mix(dust, col_dust, 0.35), top * dust_amount * 0.85);

	float rough = rough_base;
	float spec = 0.3;
	vec3 nw = tri_normal(noise_nrm, p, n, w, s * 0.9, 0.75);

	vec3 th = thaw_state(p);
	float frost = frost_cover(nw, 0.0, meso * 0.6 + fine * 0.4, planet_frost) * (1.0 - th.x) * frost_amount;
	albedo = mix(albedo, mix(col_frost_blue, col_frost, smoothstep(0.3, 0.9, nw.y)), frost * 0.85);
	rough = mix(rough, FROST_ROUGHNESS, frost);
	spec = mix(spec, FROST_SPECULAR, frost);

	float wet = ground_soak(th);
	apply_wet(albedo, rough, wet, porosity * (1.0 - metal * 0.6));
	float rain_gloss = smoothstep(0.0, 0.6, clamp(stage_rain, 0.0, 1.0)) * (1.0 - frost);
	rough = mix(rough, 0.12, rain_gloss * 0.7);
	spec = mix(spec, WET_SPECULAR, max(wet, rain_gloss));

	ALBEDO = albedo;
	METALLIC = metal * (1.0 - top * dust_amount) * (1.0 - frost);
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
