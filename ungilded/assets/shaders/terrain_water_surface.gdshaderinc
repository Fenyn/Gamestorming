// The parts every water surface shares: the bob and the scrolling ripple mask.

// Peak-to-trough dip in metres. 0.12 = a quarter of the wall depth that hides it.
uniform float wave_amplitude : hint_range(0.0, 0.4) = 0.12;

// Radians per second.
uniform float wave_speed : hint_range(0.0, 4.0) = 0.8;

// Radians per metre along the (x + z) diagonal — one crest roughly every 18 m at 0.35.
uniform float wave_frequency : hint_range(0.0, 2.0) = 0.35;

uniform sampler2D flow_texture : hint_default_black, filter_nearest, repeat_enable;

// 0 keeps the flat colour.
uniform float flow_strength : hint_range(0.0, 1.0) = 0.0;

// World metres per second along XZ, and metres per texture repeat. MapMaterials sets the velocity
// from the board's authored flow; a board with none keeps this default.
uniform vec2 flow_velocity = vec2(0.18, 0.05);
uniform float flow_scale = 2.0;

float water_wave(vec3 vertex, float gate, float time) {
	float phase = (vertex.x + vertex.z) * wave_frequency + time * wave_speed;
	return (sin(phase) - 1.0) * 0.5 * wave_amplitude * gate;
}

// Two ripple masks scrolling at different rates, multiplied.
float water_ripple(vec2 xz, float time) {
	vec2 uv = xz / flow_scale;
	float a = texture(flow_texture, uv - flow_velocity * time / flow_scale).r;
	float b = texture(flow_texture, uv * 1.37 + vec2(0.31, 0.77) - flow_velocity * 0.6 * time / flow_scale).r;
	return a * b;
}
