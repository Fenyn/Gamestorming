// Marks the pixels where a field hero shows on screen, and draws nothing. field_hidden_outline.gdshader
// skips them. The quad sits toward_camera ahead of the body, so the lantern in the hand does not count
// as cover; keep it equal to the outline's depth_bias. The material's render priority must be under the
// outline's, so every hero is marked before any outline is drawn.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform float toward_camera = 0.06;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(
		vec4(scale.x, 0.0, 0.0, 0.0),
		vec4(0.0, scale.y, 0.0, 0.0),
		vec4(0.0, 0.0, scale.z, 0.0),
		vec4(at + vec3(0.0, 0.0, toward_camera), 1.0));
}

void fragment() {
	if (texture(sprite_tex, UV).a < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
