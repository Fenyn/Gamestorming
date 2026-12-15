// Ore gravel painted over a deposit rectangle. The quad lies just above flat ground; its noisy
// edge is cut, not blended, so it stays in the opaque pass.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_common.gdshaderinc"

uniform vec2 half_size = vec2(6.0, 6.0);
uniform float edge_soft = 0.7;
uniform vec3 ore_a : source_color = vec3(0.25, 0.25, 0.3);
uniform vec3 ore_b : source_color = vec3(0.35, 0.22, 0.2);
uniform vec3 ore_fleck : source_color = vec3(0.6, 0.62, 0.66);
uniform float fleck_metal : hint_range(0.0, 1.0) = 0.0;
uniform float fleck_gloss : hint_range(0.0, 1.0) = 0.4;
uniform float border_dark : hint_range(0.0, 1.0) = 0.3;
uniform float frost_amount : hint_range(0.0, 1.0) = 0.6;
uniform float porosity : hint_range(0.0, 1.0) = 0.8;

varying vec3 v_wpos;
varying vec3 v_local;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
}

void fragment() {
	vec3 p = v_wpos;
	vec2 q = abs(v_local.xz) - half_size;
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float cell = texture(noise_cell, p.xz / 1.4).r;
	float blob = texture(noise_fbm, p.xz / 5.0).r;
	float edge_n = (cell - 0.5) * 0.9 + (blob - 0.5) * 1.1;
	float inside = 1.0 - smoothstep(-edge_soft, edge_soft, sd + edge_n);
	ALPHA = inside;
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	float fine = texture(noise_fbm, p.xz / 1.7).r;
	float stones = texture(noise_cell, p.xz / 0.9).r;
	vec3 albedo = mix(ore_a, ore_b, smoothstep(0.35, 0.7, blob));
	albedo *= 0.8 + 0.4 * fine;
	float stone = smoothstep(0.62, 0.75, stones);
	albedo = mix(albedo, ore_a * 0.7, stone * 0.5);
	float fleck = smoothstep(0.86, 0.93, texture(noise_cell, p.xz * 1.9 + 0.3).r);
	albedo = mix(albedo, ore_fleck, fleck);
	// a darker band just inside the rectangle edge marks where drills may stand
	float band = 1.0 - smoothstep(0.0, 0.5, abs(sd + 0.3));
	albedo *= 1.0 - band * border_dark;

	float rough = mix(0.88, 1.0 - fleck_gloss, fleck);
	float metal = fleck * fleck_metal;
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 nw = normalize(vec3((texture(noise_nrm, p.xz / 1.2).xy * 2.0 - 1.0) * 0.6, 1.0).xzy);

	vec3 th = thaw_state(p);
	float frost = frost_cover(n, 0.0, blob * 0.6 + fine * 0.4, planet_frost) * (1.0 - th.x) * frost_amount;
	albedo = mix(albedo, col_frost, frost * 0.8);
	rough = mix(rough, FROST_ROUGHNESS, frost);
	float wet = ground_soak(th);
	apply_wet(albedo, rough, wet, porosity);
	// ore flecks keep their glint; the soil round them is as matte as the ground
	float spec = mix(DRY_SPECULAR, WET_SPECULAR, max(wet, fleck * (1.0 - frost)));

	ALBEDO = albedo;
	METALLIC = metal * (1.0 - frost);
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
