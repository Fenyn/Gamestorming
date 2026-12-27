// Dust that hangs in a box of air for ever. A mote's place comes from its number and the clock alone, so nothing starts, ends or
// loops: a mote that leaves by one side is dark there and comes in at the other.
shader_type particles;
render_mode disable_velocity;
#include "res://assets/shaders/living/air.gdshaderinc"
#include "res://assets/shaders/living/dust_light.gdshaderinc"
// The box, about the node, along its own axes.
uniform vec3 box = vec3(1.0);
// 1 is the amount it was made with, 2 the most there is.
uniform float amount = 1.0;
uniform vec2 size = vec2(0.006, 0.011);
// Metres a second it settles, and metres the air turns it about.
uniform float settle = 0.006;
uniform float turning = 0.15;
// How fast the air turns: 1 is a stirred room, 0.3 a still one.
uniform float hurry = 0.3;
// How far the thick and the thin places differ, 0 to 1, and how many metres across they are.
uniform float patchy = 0.8;
uniform float patch_size = 0.7;
// Share of the motes that glint as they turn.
uniform float glints = 0.06;
// Light it has of its own, for motes near the camera.
uniform vec3 own : source_color = vec3(0.0);
// What a few of the beam's motes keep while its boards are out of sight: as many as float in the rest of the room.
uniform vec3 left : source_color = vec3(0.0);
uniform float left_share = 0.07;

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
	uint i = uint(INDEX) + 7u;
	vec4 own_way = vec4(rnd(i, 1u), rnd(i, 2u), rnd(i, 3u), rnd(i, 4u));
	vec4 kind = vec4(rnd(i, 5u), rnd(i, 6u), rnd(i, 7u), rnd(i, 8u));
	// Three in a hundred go their own way across the rest.
	float stray = step(kind.z, 0.03);
	vec3 pace = (own_way.wxy - 0.5) * vec3(0.006) + vec3(0.0, -settle, 0.0) + (own_way.xyz - 0.5) * 0.025 * stray;
	vec3 unit = fract(own_way.xyz + pace * clock / (2.0 * box));
	vec3 home = (EMISSION_TRANSFORM * vec4((unit * 2.0 - 1.0) * box, 1.0)).xyz;
	vec3 p = home + curl(home, clock * hurry) * turning + carried(home, clock) * 0.004 * draught;
	vec3 edge = smoothstep(vec3(0.0), vec3(0.1), unit) * smoothstep(vec3(1.0), vec3(0.9), unit);

	float thick = noise(p.xy / patch_size + vec2(clock * 0.021, p.z / patch_size + clock * 0.013));
	float there = mix(1.0, smoothstep(0.32, 0.72, thick), patchy);
	// It turns as it goes and shows the light now its flat side, now its edge.
	float turn = sin(clock * mix(0.25, 0.8, kind.x) + kind.y * 40.0);
	float face = 0.62 + 0.38 * turn;
	float glint = kind.w < glints ? 1.5 * pow(max(turn, 0.0), 14.0) : 0.0;
	vec3 still = left * step(fract(kind.y * 13.7), left_share) * in_beam(p - room) * (1.0 - boards);
	vec3 c = (dust_light(p) + own + still) * (face + glint) * there * edge.x * edge.y * edge.z;
	// Most are dim; a few show well.
	c *= mix(0.3, 1.0, kind.y * kind.y);
	float bright = max(c.r, max(c.g, c.b));
	float shown = step(fract(kind.x * 7.31 + kind.z), amount * 0.5) * step(0.012, bright);

	float s = mix(size.x, size.y, kind.x * kind.x * kind.x) * shown;
	TRANSFORM = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(p, 1.0));
	COLOR = vec4(c, 1.0);
	ACTIVE = true;
}
