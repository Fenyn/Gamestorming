// Diagonal stripes in screen pixels for the HP bar's forecast ghost: the HP only some outcomes take (or give).
// The stripes keep one screen size at any zoom; the space between them is clear, so the fill shows through.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 line_color : source_color = vec4(0.08, 0.08, 0.1, 1.0);
uniform float stride = 4.0;
uniform float width = 2.0;

void fragment() {
	float t = mod(FRAGCOORD.x + FRAGCOORD.y, stride);
	ALBEDO = line_color.rgb;
	ALPHA = t < width ? line_color.a : 0.0;
}
