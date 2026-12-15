// Process shader for the near rain layer. Drops start in a box above the emitter and fall along
// fall_dir. A drop that meets a collider throws splash_count droplets from its sub-emitter where it
// landed and goes out. ParticleProcessMaterial's hide-on-contact stops a drop before its
// sub-emitter sees the hit, so this layer does both itself.
// CUSTOM: y age / lifetime. COLOR.a rises from 0 over the first fade_in of the life.
shader_type particles;
render_mode disable_force;

uniform vec3 box_extents = vec3(9.0, 0.4, 9.0);
uniform vec3 box_offset = vec3(0.0, 6.0, 0.0);
uniform vec3 fall_dir = vec3(0.0, -1.0, 0.0);
uniform float speed_min = 10.5;
uniform float speed_max = 12.5;
uniform float scale_min = 0.8;
uniform float scale_max = 1.25;
uniform float fade_in = 0.04;
uniform int splash_count = 3;

float rnd(inout uint s) {
	s = s * 747796405u + 2891336453u;
	uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
	w = (w >> 22u) ^ w;
	return float(w) / 4294967295.0;
}

void start() {
	uint s = RANDOM_SEED ^ (INDEX * 2654435761u) ^ 0x51ED270Bu;
	vec3 box = (vec3(rnd(s), rnd(s), rnd(s)) * 2.0 - 1.0) * box_extents;
	float size = mix(scale_min, scale_max, rnd(s));
	if (RESTART_ROT_SCALE) {
		TRANSFORM[0].xyz = vec3(size, 0.0, 0.0);
		TRANSFORM[1].xyz = vec3(0.0, size, 0.0);
		TRANSFORM[2].xyz = vec3(0.0, 0.0, size);
	}
	if (RESTART_POSITION) {
		TRANSFORM[3].xyz = EMISSION_TRANSFORM[3].xyz + box_offset + box;
	}
	if (RESTART_VELOCITY) {
		VELOCITY = normalize(fall_dir) * mix(speed_min, speed_max, rnd(s));
	}
	if (RESTART_COLOR) {
		COLOR = vec4(1.0, 1.0, 1.0, 0.0);
	}
	if (RESTART_CUSTOM) {
		CUSTOM = vec4(0.0);
	}
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	COLOR.a = smoothstep(0.0, fade_in, CUSTOM.y);
	if (COLLIDED) {
		mat4 at = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0),
			vec4(TRANSFORM[3].xyz + COLLISION_NORMAL * COLLISION_DEPTH, 1.0));
		for (int i = 0; i < splash_count; i++) {
			emit_subparticle(at, vec3(0.0), vec4(1.0), vec4(0.0), FLAG_EMIT_POSITION);
		}
		ACTIVE = false;
	}
}
