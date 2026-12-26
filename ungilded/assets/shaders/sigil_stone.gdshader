// The hall's symbol: grooves cut in a round stone (tools/art/draw_sigil.py), lit by the room. SewerSigil.Fill
// raises `fill`, and white light runs along the grooves from the ring's foot. Nothing glows at 0.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D stone : source_color, filter_nearest, repeat_disable;
uniform sampler2D stone_normal : hint_normal, filter_nearest, repeat_disable;
// Red: when the light arrives. Green: 1 in a groove. Blue: distance to the nearest groove.
uniform sampler2D flow : filter_nearest, repeat_disable;

uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 light_color : source_color = vec4(0.86, 0.94, 1.0, 1.0);
// Light in a filled groove, the extra at the running front, and the light it throws on the stone beside it.
uniform float groove_light = 1.0;
uniform float front_light = 2.2;
uniform float spill_light = 0.42;
// Length of the running front and of the ripples behind it, as shares of the whole run.
uniform float front_length = 0.07;
uniform float ripple_length = 0.11;
uniform float ripple_speed = 0.35;
uniform float ripple_depth = 0.28;
uniform float normal_strength = 1.0;
// Share of its own colour the stone always shows, so its grooves read from across a dark hall.
uniform float floor_light = 0.12;
// How far the stone darkens as the grooves fill, so the light in front of it can't wash out the lines.
uniform float light_shade : hint_range(0.0, 1.0) = 0.88;

#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 texel = texture(stone, UV);
	vec3 data = texture(flow, UV).rgb;
	ALBEDO = look_halo_apply(texel.rgb * COLOR.rgb, world_pos) * (1.0 - light_shade * smoothstep(0.0, 0.5, fill));
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL_MAP = texture(stone_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;

	// Seconds of the run since the front passed this pixel, as a share of the run.
	float since = fill * (1.0 + front_length) - data.r;
	float lit = fill > 0.0 ? smoothstep(0.0, front_length * 0.35, since) : 0.0;
	float front = lit * (1.0 - smoothstep(front_length * 0.35, front_length, since)) * (1.0 - step(1.0, fill));
	float wave = 0.5 + 0.5 * sin(TAU * (data.r / ripple_length - TIME * ripple_speed / ripple_length));
	float body = lit * groove_light * (1.0 - ripple_depth * wave) + front * front_light;
	float spill = (1.0 - data.b) * (1.0 - data.b) * spill_light * (lit + front);
	EMISSION = light_color.rgb * mix(spill * (0.4 + texel.rgb), vec3(body), data.g) + ALBEDO * floor_light;
}
