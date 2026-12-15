// Process shader for the mist on the melt line. Each particle picks a bearing from the thaw
// origin and finds where the terrain's melt line crosses it now, by bisecting thaw_state() from
// terrain_common, so the mist follows the line however the terrain shapes it. The Thaw moment
// copies the terrain material's thaw_* uniforms and noise_fbm into this material.
// CUSTOM: x spin angle, y age / lifetime, w 1. COLOR.a rises, holds, then falls to 0 for erosion.
shader_type particles;
render_mode disable_force;

#include "res://shaders/terrain_common.gdshaderinc"

// Metres from the origin to the line now, before warp; the bisection searches around it.
uniform float front_metres = 0.0;
uniform float search_half_width = 40.0;
uniform float ground_height = 0.0;
// The mist rises from a band this many metres behind the line, where the frost has just melted.
uniform float band_behind = 4.0;
uniform float band_ahead = 0.5;
uniform float size_min = 1.6;
uniform float size_max = 3.4;
uniform float grow = 1.9;
uniform float rise_min = 0.25;
uniform float rise_max = 0.9;
uniform vec3 wind = vec3(0.35, 0.0, 0.26);
uniform vec3 tint : source_color = vec3(1.0, 0.98, 0.95);
// Fractions of the life over which COLOR.a rises from 0 and later falls back to 0.
uniform float fade_in = 0.18;
uniform float fade_out_from = 0.45;

float rnd(inout uint s) {
	s = s * 747796405u + 2891336453u;
	uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
	w = (w >> 22u) ^ w;
	return float(w) / 4294967295.0;
}

float behind_at(vec2 o, vec2 dir, float r) {
	vec2 q = o + dir * r;
	return thaw_state(vec3(q.x, ground_height, q.y)).x;
}

void start() {
	uint s = RANDOM_SEED ^ (INDEX * 2654435761u) ^ 0x9E3779B9u;
	float bearing = rnd(s) * 6.2831853;
	vec2 dir = vec2(cos(bearing), sin(bearing));
	float lo = max(front_metres - search_half_width, 0.0);
	float hi = front_metres + search_half_width;
	for (int i = 0; i < 14; i++) {
		float mid = 0.5 * (lo + hi);
		if (behind_at(thaw_origin, dir, mid) > 0.5) {
			lo = mid;
		} else {
			hi = mid;
		}
	}
	float r = max(0.5 * (lo + hi) - mix(-band_ahead, band_behind, rnd(s)), 0.0);
	vec2 q = thaw_origin + dir * r;
	float size = mix(size_min, size_max, rnd(s));
	TRANSFORM = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0),
		vec4(q.x, ground_height + size * 0.15, q.y, 1.0));
	VELOCITY = wind * (0.5 + rnd(s)) + vec3(0.0, mix(rise_min, rise_max, rnd(s)), 0.0);
	CUSTOM = vec4(rnd(s) * 6.2831853 - 3.14159265, 0.0, size, 1.0);
	COLOR = vec4(tint, 0.0);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	float life = clamp(CUSTOM.y, 0.0, 1.0);
	float s = CUSTOM.z * mix(1.0, grow, sqrt(life));
	TRANSFORM[0].xyz = vec3(s, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, s, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
	VELOCITY *= 1.0 - 0.35 * DELTA;
	COLOR.a = smoothstep(0.0, fade_in, life) * (1.0 - smoothstep(fade_out_from, 1.0, life));
}
