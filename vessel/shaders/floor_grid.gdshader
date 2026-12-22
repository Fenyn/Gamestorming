shader_type spatial;

// Plank-coloured floor with a line on every 1 m build cell edge.

uniform vec3 base_color : source_color = vec3(0.37, 0.33, 0.29);
uniform vec3 line_color : source_color = vec3(0.24, 0.21, 0.19);
uniform float line_width = 0.015;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 d = abs(fract(world_pos.xz + 0.5) - 0.5);
	float line = step(min(d.x, d.y), line_width);
	ALBEDO = mix(base_color, line_color, line);
	ROUGHNESS = 0.9;
}
