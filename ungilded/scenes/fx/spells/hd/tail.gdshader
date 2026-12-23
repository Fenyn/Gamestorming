// The streak behind a flying head. The node's -Z is the way it flies; the strip turns to the camera around that line.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 2.0;
uniform float width = 0.16;
uniform float amount = 1.0;

void vertex() {
	vec3 along = normalize(MODEL_MATRIX[2].xyz);
	vec3 spot = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).xyz;
	vec3 side = normalize(cross(along, CAMERA_POSITION_WORLD - spot));
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = spot + side * VERTEX.x * width;
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float back = UV.y;
	float wide = mix(1.0, 0.12, back) * smoothstep(0.0, 0.05, back);
	float body = smoothstep(wide, wide * 0.2, across) * pow(1.0 - back, 1.3);
	body *= 0.7 + 0.6 * texture(noise, vec2(UV.x * 0.3, back * 1.4 - TIME * 3.0)).b;
	ALBEDO = mix(tint.rgb, core.rgb, smoothstep(0.4 * wide, 0.0, across) * (1.0 - back)) * energy * amount;
	ALPHA = clamp(body, 0.0, 1.0);
}
