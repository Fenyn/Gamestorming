// Dry ice slab. UV.x is the distance from the centre over the radius.
// sublimate 0..1 (per instance): pits open and widen, the slab thins and turns dusty, its rim eats
// inward, and at 1 it is gone and the ground shows.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_common.gdshaderinc"

instance uniform float sublimate : hint_range(0.0, 1.0) = 0.0;
uniform vec3 slab_color : source_color = vec3(0.93, 0.95, 0.97);
uniform vec3 crack_color : source_color = vec3(0.45, 0.58, 0.72);
// Lowest the slab top sinks to, just above the flat ground it lies on.
uniform float thin_height = 0.015;

varying vec3 v_wpos;
varying float v_r;

void vertex() {
	float s = clamp(sublimate, 0.0, 1.0);
	if (VERTEX.y > 0.0) {
		VERTEX.y = max(VERTEX.y * (1.0 - s * 0.8), thin_height);
	}
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_r = UV.x;
}

void fragment() {
	vec3 p = v_wpos;
	float s = clamp(sublimate, 0.0, 1.0);
	float crack = texture(noise_crack, p.xz / 3.2).r;
	float fine = texture(noise_fbm, p.xz / 1.1).r;
	float blob = texture(noise_fbm, p.xz / 6.0).r;

	// pits at two sizes, opening as holes once they are deep enough
	float pit_field = min(texture(noise_cell, p.xz / 0.9).r, texture(noise_cell, p.xz / 0.37 + 0.5).r * 1.1);
	float pit_r = s * 0.5;
	float hole = 1.0 - smoothstep(pit_r - 0.07, pit_r - 0.05, pit_field);
	float dimple = (1.0 - smoothstep(pit_r - 0.05, pit_r + 0.12, pit_field)) * step(0.001, s);
	// the rim eats a quarter of the radius by 0.5 and two thirds by 0.9; the last tenth clears it
	float eaten = 0.774 * pow(s, 1.63) + 0.6 * smoothstep(0.9, 1.0, s);
	float erode = eaten - (1.0 - v_r) - (blob - 0.5) * 0.5;
	ALPHA = (1.0 - smoothstep(-0.02, 0.02, erode)) * (1.0 - hole);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	float line = 1.0 - smoothstep(0.02, 0.08, crack);
	vec3 albedo = slab_color * (0.9 + 0.12 * fine);
	albedo = mix(albedo, crack_color, line * 0.8);
	float rim = smoothstep(0.85, 1.02, v_r);
	vec3 dirt = mix(col_rust, col_dust, 0.5);
	albedo = mix(albedo, dirt, rim * 0.4);
	// the dust in the ice stays behind on the surface as the ice goes
	albedo = mix(albedo, dirt * (0.85 + 0.3 * fine), s * 0.45);
	albedo = mix(albedo, crack_color * 0.55, dimple * 0.75);
	albedo = mix(albedo, dirt * 0.7, (1.0 - smoothstep(-0.25, 0.0, erode)) * smoothstep(-0.5, -0.25, erode) * s);

	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 glint = frost_glint(p, n, length(CAMERA_POSITION_WORLD - p));
	glint.w *= 1.0 - s;

	ALBEDO = albedo;
	ROUGHNESS = mix(0.75, 0.3, glint.w);
	SPECULAR = mix(FROST_SPECULAR, WET_SPECULAR, glint.w);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, glint.xyz, glint.w)), 0.0)).xyz);
	BACKLIGHT = crack_color * 0.25 * (1.0 - s);
}
