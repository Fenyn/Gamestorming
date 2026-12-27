// A little dust shaken out of the boards by a step on them. LampWalker sets began to the clock when it starts. It soon stops, hangs
// among the other motes and fades: it never pours.
shader_type particles;
render_mode disable_velocity;
#include "res://assets/shaders/living/air.gdshaderinc"
#include "res://assets/shaders/living/dust_light.gdshaderinc"
uniform float began = -100.0;
uniform float amount = 1.0;
// Half the length of the gap it comes from, along x.
uniform float gap = 0.06;
uniform vec2 size = vec2(0.005, 0.01);

float rnd(uint a, uint b) {
	uint h = a * 1597334677u ^ b * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xFFFFFFu) / 16777216.0;
}

void start() {
	CUSTOM = vec4(0.0);
}

void process() {
	uint i = uint(INDEX) + 31u;
	vec4 a = vec4(rnd(i, 1u), rnd(i, 2u), rnd(i, 3u), rnd(i, 4u));
	vec3 b = vec3(rnd(i, 5u), rnd(i, 6u), rnd(i, 7u));
	float age = clock - began - a.x * 2.5;
	// The step gives it a small push. The air stops it within a few hands' breadths and it hangs there with the rest.
	float slowed = 1.0 - exp(-max(age, 0.0) / mix(2.6, 4.5, b.x));
	vec3 push = vec3((b.y - 0.5) * 0.5, -mix(0.05, 0.32, a.w), (b.z - 0.5) * 0.4);
	vec3 from = EMISSION_TRANSFORM[3].xyz + vec3((a.y - 0.5) * 2.0 * gap, (a.z - 0.5) * 0.07, (a.x - 0.5) * 0.03);
	vec3 p = from + push * slowed;
	p += (curl(p * 1.3 + b, clock * 0.3) * 0.16 + carried(p, clock) * 0.004 * draught) * slowed;
	float here = smoothstep(0.0, 1.8, age) * smoothstep(16.0, 7.0, age);
	float face = 0.65 + 0.35 * sin(clock * mix(0.5, 1.4, b.y) + b.z * 30.0);
	vec3 c = dust_light(p) * boards * here * face * mix(0.4, 1.0, b.x);
	float s = mix(size.x, size.y, b.x * b.x) * step(b.z, amount * 0.5) * step(0.012, max(c.r, max(c.g, c.b)));
	TRANSFORM = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(p, 1.0));
	COLOR = vec4(c, 1.0);
	ACTIVE = true;
}
