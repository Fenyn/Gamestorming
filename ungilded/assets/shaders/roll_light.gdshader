shader_type canvas_item;
render_mode blend_add, unshaded;

// The light of a critical roll on the combat log: rings of one colour on a pixel grid.

uniform vec3 light : source_color = vec3(0.471, 0.055, 0.078);
uniform float strength = 0.0;
uniform float side = 560.0;
uniform float grid = 3.0;
uniform float bands = 8.0;

void fragment() {
	vec2 at = (floor(UV * side / grid) + 0.5) * grid - side * 0.5;
	float fall = max(0.0, 1.0 - length(at) / (side * 0.5)) * strength;
	COLOR = vec4(light, floor(fall * bands + 0.5) / bands);
}
