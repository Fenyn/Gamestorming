// A full-screen dim with cutouts over up to MAX_QUADS convex quads, and a pulsing outline just
// outside the cutout edge. Corners are in the rect's local pixels, four per quad, with a positive
// shoelace area on screen (clockwise as drawn), so each edge's outward normal is (e.y, -e.x).
shader_type canvas_item;

const int MAX_QUADS = 16;

uniform vec2 corners[64];
uniform int quad_count = 0;
uniform float dim_alpha : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dim_color : source_color = vec3(0.0);
// Pixels over which the dim fades in from the cutout edge.
uniform float feather = 6.0;
uniform vec4 outline_color : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float outline_width = 3.0;
// Outline pulses per second, and the alpha share it falls to between pulses.
uniform float pulse_rate = 1.0;
uniform float pulse_low : hint_range(0.0, 1.0) = 0.35;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// Signed distance to a convex quad: negative inside, the largest edge distance outside.
float quad_distance(vec2 p, int q) {
	float d = -1e9;
	for (int i = 0; i < 4; i++) {
		vec2 a = corners[q * 4 + i];
		vec2 b = corners[q * 4 + (i + 1) % 4];
		vec2 e = b - a;
		float len = max(length(e), 0.0001);
		d = max(d, dot(p - a, vec2(e.y, -e.x) / len));
	}
	return d;
}

void fragment() {
	float d = 1e9;
	for (int q = 0; q < MAX_QUADS; q++) {
		if (q >= quad_count) break;
		d = min(d, quad_distance(local_pos, q));
	}
	float dim = quad_count == 0 ? 1.0 : smoothstep(0.0, max(feather, 0.001), d);
	vec4 base = vec4(dim_color, dim_alpha * dim);
	float ring = quad_count == 0 ? 0.0
		: smoothstep(-0.5, 0.5, d) * (1.0 - smoothstep(outline_width - 0.5, outline_width + 0.5, d));
	float pulse = mix(pulse_low, 1.0, 0.5 + 0.5 * sin(TIME * pulse_rate * 6.2831853));
	float k = ring * pulse * outline_color.a;
	COLOR = vec4(mix(base.rgb, outline_color.rgb, k), mix(base.a, 1.0, k));
}
