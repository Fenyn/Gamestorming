// A few motes of light that rise out of a glow, slow and one by one, and go out.
shader_type particles;
render_mode disable_velocity;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform float amount = 1.0;
uniform vec3 colour : source_color = vec3(0.5, 0.68, 0.9);
uniform float rise = 0.5;
uniform float seconds = 9.0;
uniform float size = 0.009;

void start() {
	CUSTOM = vec4(0.0);
}

void process() {
	float i = float(INDEX);
	float turns = clock / (seconds * (0.85 + 0.4 * fract(i * 0.618))) + i * 0.381966;
	float k = fract(turns);
	float n = floor(turns) + i * 17.0;
	vec2 side = vec2(cell(vec2(n, 3.0)), cell(vec2(n, 11.0))) - 0.5;
	vec3 p = EMISSION_TRANSFORM[3].xyz + vec3(side.x * 0.16, k * rise * (0.6 + 0.4 * cell(vec2(n, 5.0))), side.y * 0.06);
	p += curl(p * 1.6 + side.xyx * 3.0, clock * 0.3) * 0.05 * k + carried(p, clock) * 0.006 * draught * k;
	float c = smoothstep(0.0, 0.2, k) * smoothstep(1.0, 0.45, k) * (0.7 + 0.3 * sin(clock * 0.7 + n));
	// Some turns stay empty, so they never come on a beat.
	float s = size * step(cell(vec2(n, 23.0)), 0.7 * amount);
	TRANSFORM = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(p, 1.0));
	COLOR = vec4(colour * c, 1.0);
	ACTIVE = true;
}
