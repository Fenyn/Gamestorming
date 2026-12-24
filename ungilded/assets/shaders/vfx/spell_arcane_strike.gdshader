shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float age = 0.0;

void vertex() {
	VERTEX.x += sin(UV.y * 11.0 - age * 22.0) * sin(UV.y * 3.14159) * 0.06;
}

void fragment() {
	float flowing = sin(UV.y * 23.0 - age * 29.0 + sin(UV.x * 13.0)) * 0.5 + 0.5;
	float axial = pow(max(0.0,sin(UV.y * 3.14159)),0.7);
	float hot = axial * (0.65 + abs(sin(UV.x * 6.28318 + 0.45)) * 0.35);
	vec3 color = mix(vec3(0.16,0.012,0.003),vec3(1.0,0.2,0.005),axial);
	color = mix(color,vec3(1.0,0.86,0.3),smoothstep(0.32,0.7,hot));
	color = mix(color,vec3(1.0,0.97,0.68),smoothstep(0.76,0.94,hot));
	float erosion = smoothstep(0.10,0.90,age);
	ALBEDO = color;
	EMISSION = color * (0.35 + hot * 0.9);
	ALPHA = (1.0 - smoothstep(1.0 - erosion,1.18 - erosion,flowing)) * (1.0 - smoothstep(0.7,1.0,age));
}
