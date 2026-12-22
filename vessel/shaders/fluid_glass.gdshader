shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Glass that shows the fluid inside it: pipes, tanks and the glassware on machines.
// The liquid fills the glass up to `fill`. A band and bubbles scroll along it by `phase`
// (metres), which the view advances at the flow speed, so a stalled pipe holds still.
// Pipes: the mesh sets UV.x to metres along the pipe and COLOR.r to the height within its
// cross-section (0 bottom, 1 top). Vessels: level_from_y reads the height from local y.

instance uniform float fill = 0.0;
instance uniform vec4 fluid_color : source_color = vec4(0.3, 0.55, 0.92, 1.0);
instance uniform float phase = 0.0;

uniform bool level_from_y = false;
uniform float y_min = 0.0;
uniform float y_max = 1.0;
uniform float band_per_m = 1.5;
uniform float bubble_density = 0.25;
uniform vec3 glass_tint : source_color = vec3(0.8, 0.9, 0.92);

varying float v_level;
varying float v_along;
varying float v_around;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	if (level_from_y) {
		v_level = clamp((VERTEX.y - y_min) / max(0.001, y_max - y_min), 0.0, 1.0);
		v_along = VERTEX.y;
		v_around = UV.x;
	} else {
		v_level = COLOR.r;
		v_along = UV.x;
		v_around = UV.y;
	}
}

void fragment() {
	float liquid = fill > 0.002 ? step(v_level, fill) : 0.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	float s = v_along - phase;
	float band = 0.5 + 0.5 * sin(s * band_per_m * TAU);
	vec2 cell = vec2(s * 5.0, v_around * 7.0);
	vec2 id = floor(cell);
	vec2 f = fract(cell) - 0.5;
	float r = hash(id);
	float bubble = r < bubble_density ? smoothstep(0.2, 0.12, length(f + vec2(r - 0.12, 0.0) * 0.6)) : 0.0;

	vec3 fluid = fluid_color.rgb * (0.7 + 0.4 * band) + vec3(bubble * 0.5);
	ALBEDO = mix(glass_tint * 0.15, fluid, liquid);
	ALPHA = mix(0.12 + rim * 0.55, 0.85, liquid);
	EMISSION = fluid * liquid * 0.2;
	ROUGHNESS = mix(0.04, 0.2, liquid);
	SPECULAR = 0.7;
}
