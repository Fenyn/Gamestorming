shader_type spatial;
// Broken rings on still water, in square pixels as wide as a sprite's.
// age 0 to 1 spreads them once. A negative age is the slow ripple behind something that swims toward +X.
render_mode blend_mix, cull_back, depth_draw_never, diffuse_lambert, specular_disabled, shadows_disabled;

uniform vec3 foam : source_color = vec3(0.5, 0.7, 0.84);
uniform float strength = 0.45;
uniform vec2 size = vec2(0.9, 0.9);
uniform float pixel = 0.02;
uniform float ripple_seconds = 2.4;
instance uniform float age = -1.0;

// A line of the given width in metres at radius r (1 = the edge of the plane), seen along the shorter side.
float line(float far, float r, float width) {
	return step(abs(far - r) * min(size.x, size.y) * 0.5, width * 0.5);
}

// Uneven arcs: three waves that do not fit each other leave gaps of different lengths.
float arcs(float turn, float shift, float gaps) {
	return step(gaps, sin(turn + shift) * 0.5 + sin(turn * 2.0 - shift * 1.7) * 0.6 + sin(turn * 5.0 + shift * 3.1) * 0.3);
}

void fragment() {
	vec2 at = (floor(UV * size / pixel) + 0.5) * pixel / size * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float shift = fract(NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z * 2.3) * TAU;
	float seen;
	if (age >= 0.0) {
		float spread = 1.0 - (1.0 - age) * (1.0 - age);
		seen = line(far, mix(0.2, 0.92, spread), 0.025) * (1.0 - age) * arcs(turn, shift, mix(-0.5, 0.25, age));
		seen = max(seen, line(far, mix(0.05, 0.5, spread), 0.02) * max(0.0, 1.0 - age * 3.0) * arcs(turn, shift + 2.0, -0.2));
	} else {
		float t = fract(TIME / ripple_seconds + NODE_POSITION_WORLD.z * 0.37);
		// How far round from straight behind.
		float side = atan(at.y, -at.x);
		seen = line(far, mix(0.62, 0.95, t), 0.02) * step(-0.5, side) * step(side, 0.85) * sin(t * PI);
		float u = fract(t + 0.5);
		seen = max(seen, line(far, mix(0.62, 0.95, u), 0.02) * step(-0.8, side) * step(side, 0.1) * sin(u * PI) * 0.7);
	}
	ALBEDO = foam;
	ALPHA = seen * strength;
	ROUGHNESS = 0.8;
}
