// The dark inside of a stair mouth, flush with the wall face in its opening: a quad cut to the
// arch's outline (straight jambs, a round head), drawn unlit, so the solid wall behind the facing
// reads as a passage going down into the dark.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 opening_color : source_color = vec4(0.06, 0.05, 0.04, 1.0);
// Opening width and the height of its springing line, metres, as the quad's size is.
uniform vec2 opening_size = vec2(0.8, 1.7);
uniform float spring_height = 1.3;

void fragment() {
	// UV (0, 0) is the quad's top left; y up from the floor in metres.
	vec2 p = vec2((UV.x - 0.5) * opening_size.x, (1.0 - UV.y) * opening_size.y);
	float radius = opening_size.x * 0.5;
	if (p.y > spring_height && length(vec2(p.x, p.y - spring_height)) > radius) {
		discard;
	}
	ALBEDO = opening_color.rgb;
}
