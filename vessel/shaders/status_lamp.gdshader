shader_type spatial;

// Machine state lamp. The colour is set per instance from the machine's state.

instance uniform vec3 lamp_color : source_color = vec3(0.3, 0.3, 0.3);

void fragment() {
	ALBEDO = lamp_color * 0.4;
	EMISSION = lamp_color * 1.5;
	ROUGHNESS = 0.3;
}
