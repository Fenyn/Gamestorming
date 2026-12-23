// A particle of fire, smoke, mist or dust that erodes with age. Heat reads its colour from a ramp.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D ramp : source_color, repeat_disable, filter_linear;
uniform float energy = 2.0;
// 0 covers what is behind it, 1 only adds light.
uniform float additive : hint_range(0.0, 1.0) = 0.6;
uniform float erode_start : hint_range(0.0, 1.0) = 0.2;
uniform float softness : hint_range(0.01, 1.0) = 0.12;
uniform float noise_scale = 0.4;
uniform float roughness_amount = 1.2;
// How far the colour darkens by the end of life.
uniform float burnout : hint_range(0.0, 1.0) = 0.0;
uniform float scroll = 0.25;
uniform float cooling = 0.7;
// Above 1 the puff stands up as a tongue and stops turning.
uniform float tall = 1.0;
// Metres moved away from the camera, so a flame stays behind the body from any side.
uniform float push = 0.0;
// 1 slides the part under the floor (y 0) toward the camera, so the floor does not cut the puff off.
uniform float lift : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
varying float phase;
varying vec2 seed;

void vertex() {
	phase = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	seed = vec2(fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453), fract(sin(float(INSTANCE_ID) * 78.233) * 12543.123));
	float turn = tall > 1.0 ? 0.0 : INSTANCE_CUSTOM.x;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * vec2(1.0, tall) * size;
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.z -= push;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(corner, 0.0);
	if (lift > 0.5) {
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec3 here = (INV_VIEW_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0))).xyz;
		if (here.y < 0.03) here = mix(here, eye, (0.03 - here.y) / max(0.1, eye.y - here.y));
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = here;
	}
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	if (tall > 1.0) {
		// Narrow the top so the tongue comes to a point.
		float up = 1.0 - UV.y;
		point.x *= mix(1.0, 2.6, up * up);
		point.x += (texture(noise, vec2(seed.x, UV.y * 0.35 + phase * 0.8 + seed.y)).r - 0.5) * up * 1.3;
	}
	float coarse = texture(noise, UV * vec2(1.0, tall) * noise_scale + seed + vec2(0.0, phase * scroll)).r;
	float fine = texture(noise, UV * vec2(1.0, tall) * noise_scale * 2.7 + seed.yx + vec2(0.0, phase * scroll * 2.0)).r;
	float grain = coarse * 0.65 + fine * 0.35 - 0.5;
	float density = (1.0 - length(point)) * 1.25 + grain * roughness_amount;
	density *= smoothstep(1.0, 0.75, length(point));
	float edge = mix(0.12, 1.15, smoothstep(erode_start, 1.0, phase));
	float body = smoothstep(edge, edge + softness, density);
	float heat = clamp((density - edge) * 1.35 * (1.0 - phase * cooling), 0.0, 1.0);
	float cover = body * opacity * COLOR.a;
	ALBEDO = texture(ramp, vec2(heat, 0.5)).rgb * COLOR.rgb * energy * cover * mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 0.3, heat), burnout) * (1.0 - burnout * phase * phase);
	ALPHA = cover * (1.0 - additive);
}
