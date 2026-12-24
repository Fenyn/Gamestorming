// The floor under a save point: one faint ring and a low glow round the foot, on a pixel grid. `burst` runs 0 to 1 once when the party saves: a second ring that opens outward and goes out.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/shaders/look_halo.gdshaderinc"

const float PIXELS = 24.0;

uniform vec4 tint : source_color = vec4(0.38, 0.54, 0.60, 1.0);
uniform vec4 bright : source_color = vec4(0.78, 0.90, 0.90, 1.0);
uniform float metres = 3.0;
uniform float pulse_seconds = 3.0;
instance uniform float burst : hint_range(0.0, 1.0) = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ring(float r, float at, float width) {
	return step(abs(r - at), width * 0.5);
}

void fragment() {
	vec2 p = (floor(UV * metres * PIXELS) + 0.5) / PIXELS - metres * 0.5;
	float r = length(p);
	float outer = ring(r, 0.72, 1.0 / PIXELS);

	float pulse = floor((0.5 + 0.5 * sin(TIME * TAU / pulse_seconds)) * 4.0 + 0.5) / 4.0;
	float glow = floor((1.0 - smoothstep(0.25, 0.75, r)) * 6.0) / 6.0;
	float wave = ring(r, mix(0.72, 1.35, burst), 0.09 * (1.0 - burst)) * step(0.001, burst) * 0.6 * (1.0 - burst * 0.6);
	float line = outer;
	ALBEDO = mix(tint.rgb, bright.rgb, max(wave, line * mix(0.6, 1.0, pulse)));
	ALPHA = look_halo_opacity(max(wave, max(line * mix(0.28, 0.42, pulse), glow * mix(0.14, 0.24, pulse))), world);
}
