// The see-through outline of a field hero: the inner edge of the body, on the pixels that stone or a
// prop hides. HiddenOutline.cs keeps the frame, the feet and the body height, and puts
// field_hidden_mask.gdshader after it, which marks what the heroes show on screen, so no line is drawn
// over a hero who stands in front of the hidden one.
//
// The outline comes in with the share of the body that is hidden (share_from to share_full), so a bar,
// a ladder or a low kerb in front of a hero draws nothing.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 line_color : source_color = vec4(0.45, 0.52, 0.46, 0.5);
// Opacity inside the line, against 1 for the solid body.
uniform float fill_opacity : hint_range(0.0, 1.0) = 0.04;
uniform float share_from : hint_range(0.0, 1.0) = 0.45;
uniform float share_full : hint_range(0.0, 1.0) = 0.65;
// Metres in front of the body that still count as the body: the hand lantern is drawn 0.04 m ahead.
uniform float depth_bias = 0.06;
// Half the width of the body column the hidden share is measured over, metres.
uniform float body_half_width = 0.25;
uniform float body_height = 1.5;
// Height of the feet in the sprite's own space, metres.
uniform float feet_y = -0.75;
uniform float body_alpha = 1.0;

#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec3 body_view;
varying vec3 world;
varying vec3 stand;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	body_view = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(
		vec4(scale.x, 0.0, 0.0, 0.0),
		vec4(0.0, scale.y, 0.0, 0.0),
		vec4(0.0, 0.0, scale.z, 0.0),
		vec4(body_view, 1.0));
	world = MODEL_MATRIX[3].xyz;
	stand = stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, body_view, world, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.0, PROJECTION_MATRIX);
}

float surface_depth(vec2 screen, mat4 inv_projection) {
	vec4 view = inv_projection * vec4(screen * 2.0 - 1.0, texture(scene_depth, screen).r, 1.0);
	return -view.z / view.w;
}

void fragment() {
	if (body_alpha <= 0.0 || texture(sprite_tex, UV).a < 0.5) {
		discard;
	}
	if (surface_depth(SCREEN_UV, INV_PROJECTION_MATRIX) >= stand_metres(stand_depth(stand), PROJECTION_MATRIX) - depth_bias) {
		discard;
	}
	float hidden = 0.0;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	for (int row = 0; row < 7; row++) {
		for (int column = -1; column <= 1; column++) {
			vec3 point = body_view + vec3(float(column) * body_half_width,
				feet_y + body_height * (float(row) + 0.5) / 7.0, 0.0);
			vec4 clip = PROJECTION_MATRIX * vec4(point, 1.0);
			vec2 screen = clip.xy / clip.w * 0.5 + 0.5;
			float limit = stand_metres(stand_depth(stand_at(point, body_view, world, up, 0.0, PROJECTION_MATRIX)), PROJECTION_MATRIX) - depth_bias;
			hidden += 1.0 - step(limit, surface_depth(screen, INV_PROJECTION_MATRIX));
		}
	}
	float shown = smoothstep(share_from, share_full, hidden / 21.0);
	vec2 px = 1.0 / vec2(textureSize(sprite_tex, 0));
	float inside = min(
		min(texture(sprite_tex, UV - vec2(px.x, 0.0)).a, texture(sprite_tex, UV + vec2(px.x, 0.0)).a),
		min(texture(sprite_tex, UV - vec2(0.0, px.y)).a, texture(sprite_tex, UV + vec2(0.0, px.y)).a));
	ALBEDO = line_color.rgb;
	ALPHA = mix(line_color.a, fill_opacity, step(0.5, inside)) * shown * body_alpha;
}
