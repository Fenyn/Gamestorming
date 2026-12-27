// The light that falls on a speck of dust: the lamp's beam, and a little from each candle, window and glow near it.
uniform vec3 beam_from = vec3(0.0, 3.0, 0.0);
uniform vec3 beam_to = vec3(0.0);
// Half the beam's width at its two ends.
uniform vec2 beam_wide = vec2(0.3, 0.6);
uniform vec3 beam_colour : source_color = vec3(1.0, 0.76, 0.5);
uniform float beam_share = 1.0;
// 1 while the lamp above is free, less while somebody stands before it.
uniform float beam_open = 1.0;
// 1 while the boards the beam falls through are in sight, 0 while the camera looks past them. LampWalker sets it.
uniform float boards = 1.0;
// Up to eight lights: x, y, z and reach in metres.
uniform vec4 lamp_at[8];
uniform vec3 lamp_colour[8];
uniform float lamp_share = 1.0;

float in_beam(vec3 p) {
	vec3 way = beam_to - beam_from;
	float a = dot(p - beam_from, way) / dot(way, way);
	float r = distance(p, beam_from + way * a) / mix(beam_wide.x, beam_wide.y, a);
	return smoothstep(1.0, 0.62, r) * smoothstep(0.0, 0.08, a) * smoothstep(1.05, 0.55, a);
}

vec3 dust_light(vec3 p) {
	p -= room;
	vec3 sum = beam_colour * in_beam(p) * beam_share * beam_open * boards;
	for (int i = 0; i < 8; i++) {
		if (lamp_at[i].w <= 0.0) continue;
		float near = max(0.0, 1.0 - distance(p, lamp_at[i].xyz) / lamp_at[i].w);
		sum += lamp_colour[i] * near * near * lamp_share;
	}
	return sum;
}
