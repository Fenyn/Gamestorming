// A small light: spark streak, round mote, four-point star or chip.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int shape = 0; // 0 round, 1 star, 2 chip, 3 streak
uniform bool face_camera = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 3.0;
uniform float twinkle = 0.0;
varying float phase;
varying float seed;

void vertex() {
	phase = INSTANCE_CUSTOM.y;
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	if (face_camera) {
		float turn = shape == 1 ? 0.0 : INSTANCE_CUSTOM.x;
		float size = length(MODEL_MATRIX[0].xyz);
		vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
		vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
		VERTEX = vec3(corner, 0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float centre_light;
	float body;
	if (shape == 1) {
		vec2 a = abs(p);
		float vertical = max(0.0, 1.0 - a.y) * smoothstep(0.075 * (1.0 - a.y) + 0.004, 0.0, a.x);
		float across = max(0.0, 1.0 - a.x * 1.5) * smoothstep(0.075 * (1.0 - a.x) + 0.004, 0.0, a.y);
		body = max(vertical, across) + 0.5 * pow(max(0.0, 1.0 - r * 2.6), 2.0);
		centre_light = max(0.0, 1.0 - r * 3.0) + 0.5 * max(vertical, across);
	} else if (shape == 2) {
		float d = abs(p.x) * 0.95 + abs(p.y) * 0.62;
		body = smoothstep(0.62, 0.54, d) * (0.55 + 0.45 * step(p.x * 0.4, p.y));
		centre_light = smoothstep(0.4, 0.1, d);
	} else if (shape == 3) {
		float across = abs(p.x);
		float along = UV.y;
		body = smoothstep(0.5 * (1.0 - along) + 0.02, 0.0, across) * (1.0 - along) * smoothstep(0.0, 0.08, along);
		centre_light = smoothstep(0.35, 0.0, across) * (1.0 - along);
	} else {
		body = smoothstep(0.42, 0.34, r) + 0.35 * pow(max(0.0, 1.0 - r), 2.0);
		centre_light = smoothstep(0.38, 0.1, r);
	}
	float flicker = mix(1.0, 0.35 + 0.65 * abs(sin((phase * 5.0 + seed) * 6.283)), twinkle);
	ALBEDO = mix(tint.rgb, core.rgb, clamp(centre_light, 0.0, 1.0)) * COLOR.rgb * energy * flicker;
	ALPHA = clamp(body, 0.0, 1.0) * COLOR.a;
}
