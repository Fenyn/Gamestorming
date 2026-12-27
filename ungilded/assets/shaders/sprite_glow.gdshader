// An additive glow on a sprite that lies at the body's own depth (sprite_stand.gdshaderinc), so the body does not hide half of it.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D sprite_tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
// Hard texels.
uniform bool pixels = false;

#include "res://assets/shaders/sprite_stand.gdshaderinc"

varying vec3 stand;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 anchor = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(vec4(scale.x, 0.0, 0.0, 0.0), vec4(0.0, scale.y, 0.0, 0.0), vec4(0.0, 0.0, scale.z, 0.0), vec4(anchor, 1.0));
	stand = stand_at((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, anchor, MODEL_MATRIX[3].xyz, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.0, PROJECTION_MATRIX);
}

void fragment() {
	vec2 size = vec2(textureSize(sprite_tex, 0));
	vec4 tex = texture(sprite_tex, pixels ? (floor(UV * size) + 0.5) / size : UV) * COLOR * tint;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	DEPTH = stand_depth(stand);
}
