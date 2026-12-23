// A small puff that rises out of a lasting aura.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

const float PIXELS = 8.0;

uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.55;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0));
	VERTEX = vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	vec2 p = (floor(UV * PIXELS) + 0.5) / PIXELS * 2.0 - 1.0;
	float r = length(p);
	ALBEDO = tint.rgb * mix(0.8, 1.15, step(p.x - p.y * -1.0, 0.0));
	ALPHA = step(r, 0.95) * COLOR.a * opacity;
}
