// A picture with its color gone, for a dead hero (scenes/ui/fate_mark.tscn).
shader_type canvas_item;

uniform vec3 tint = vec3(0.88, 0.96, 1.05);

void fragment() {
	COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722))) * tint;
}
