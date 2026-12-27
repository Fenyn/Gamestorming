// The light round a figure or a flat item the interact key works on: one texel of line outside the drawn
// body, and on pale ground a texel of dark edge outside that. TargetGlow sets it as the sprite's material overlay and keeps the frame, its rect in the page and
// the fade. The quad grows by the line, so a frame cut close to the body still shows all of it. Someone who
// stands in front covers it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
// Left, top, width and height of the frame in the page, in texels.
uniform vec4 frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 line_color : source_color = vec4(0.980392, 0.768627, 0.341176, 0.6);
// Drawn where its alpha is above 0.
uniform vec4 edge_color : source_color = vec4(0.06, 0.045, 0.03, 0.0);
uniform float pixel_size = 0.03;
uniform bool flipped = false;
// Turn to the camera as lit_sprite.gdshader does. Off for a picture that lies or leans.
uniform bool billboard = true;
uniform float toward_camera = 0.0;
uniform float shown : hint_range(0.0, 1.0) = 0.0;

#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec2 texel;
varying vec3 stand;

void vertex() {
	stand = vec3(-10.0);
	vec2 at = UV * vec2(textureSize(sprite_tex, 0));
	vec2 side = sign(at - frame.xy - frame.zw * 0.5);
	texel = at + side * 2.0;
	VERTEX.xy += 2.0 * side * vec2(flipped ? -pixel_size : pixel_size, -pixel_size);
	if (billboard) {
		mat4 camera = MAIN_CAM_INV_VIEW_MATRIX;
		vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(camera[0] * scale.x, camera[1] * scale.y, camera[2] * scale.z,
			vec4(MODEL_MATRIX[3].xyz + camera[2].xyz * toward_camera, 1.0));
		stand = stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz, MODEL_MATRIX[3].xyz,
			(VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, toward_camera, PROJECTION_MATRIX);
	}
}

float body(vec2 at) {
	vec2 inside = at - frame.xy;
	if (inside.x < 0.0 || inside.y < 0.0 || inside.x >= frame.z || inside.y >= frame.w) {
		return 0.0;
	}
	return step(0.5, texelFetch(sprite_tex, ivec2(floor(at)), 0).a);
}

float beside(vec2 at, float far) {
	return max(max(body(at + vec2(far, 0.0)), body(at - vec2(far, 0.0))), max(body(at + vec2(0.0, far)), body(at - vec2(0.0, far))));
}

void fragment() {
	DEPTH = stand.x < -5.0 ? FRAGCOORD.z : stand_depth(stand);
	float line = beside(texel, 1.0);
	float corner = max(max(body(texel + vec2(1.0)), body(texel - vec2(1.0))), max(body(texel + vec2(1.0, -1.0)), body(texel + vec2(-1.0, 1.0))));
	float edge = max(beside(texel, 2.0), corner);
	ALBEDO = mix(edge_color.rgb, line_color.rgb, line);
	ALPHA = mix(edge_color.a * edge, line_color.a, line) * (1.0 - body(texel)) * shown;
}
