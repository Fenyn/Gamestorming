// Field water tinted by its depth. Over a floor just under the surface it is thin and clear; the
// floor is gone by deep_metres down. Every channel, pool and flood of a field shares it, so water
// that joins reads as one body. Battle boards keep terrain_water.gdshader.
//
// Depth is measured straight down, from the surface to whatever solid thing the pixel would show,
// so the tint stays put when the camera turns. A channel has no bed and reads as deep.
//
// A lamp leaves a column of short level dashes on the surface (glint), broken by the ripples; the
// rest is matte.
//
// It writes depth (depth_draw_always): nothing solid lies under a channel, so without it the depth of
// field reads the void there and blurs the board markers and HP bars drawn over the water.

shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

uniform vec4 water_color : source_color = vec4(0.2, 0.33, 0.27, 0.86);
uniform vec4 deep_color : source_color = vec4(0.075, 0.165, 0.14, 1.0);

// Metres of water that hide the floor.
uniform float deep_metres : hint_range(0.05, 3.0) = 0.65;

// Opacity where the water has no depth, as at the foot of a ramp.
uniform float shallow_alpha : hint_range(0.0, 1.0) = 0.3;

// Share of the whole surface's opacity, for a sheet that fades in or out.
uniform float fade : hint_range(0.0, 1.0) = 1.0;

uniform float glint : hint_range(0.0, 8.0) = 0.38;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

#include "res://assets/shaders/terrain_water_surface.gdshaderinc"
#include "res://assets/shaders/look_halo.gdshaderinc"

varying vec3 world_pos;
varying float dash;

void vertex() {
	VERTEX.y += water_wave(VERTEX, COLOR.a, TIME);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float depth_below(vec2 uv, mat4 inv_projection, mat4 inv_view) {
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return max(world_pos.y - (inv_view * vec4(view.xyz / view.w, 1.0)).y, 0.0);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 1 on a scatter of dashes that run level across the view, changing a few times a second.
float glint_dash(vec2 xz, vec2 right, float time) {
	float row = floor(dot(xz, vec2(-right.y, right.x)) / 0.055);
	float beat = floor(time * 2.5 + hash21(vec2(row, 3.0)));
	float cell = floor(dot(xz, right) / 0.28 + hash21(vec2(row, beat)));
	return step(0.62, hash21(vec2(cell + beat * 7.0, row)));
}

void fragment() {
	float deep = smoothstep(0.0, deep_metres, depth_below(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX));
	float ripple = flow_strength > 0.0 ? water_ripple(world_pos.xz, TIME) : 0.0;
	dash = glint_dash(world_pos.xz, normalize(INV_VIEW_MATRIX[0].xz), TIME);
	vec3 color = mix(water_color.rgb, deep_color.rgb, deep) * (1.0 + flow_strength * (ripple * 2.0 - 0.35));
	// Vertex colour darkens the deep squares of a made room (GroundPass) and is white elsewhere.
	ALBEDO = look_halo_apply(color * COLOR.rgb, world_pos);
	ALPHA = mix(shallow_alpha, deep_color.a, deep) * fade;
	ROUGHNESS = 0.35;
	METALLIC = 0.0;
}

void light() {
	float lambert = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += lambert * LIGHT_COLOR / PI;
	float facing = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * glint * dash * smoothstep(0.985, 0.999, facing);
}
