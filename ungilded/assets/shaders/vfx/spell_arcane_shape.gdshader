shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float age = 0.0;
uniform vec4 dark : source_color = vec4(0.025, 0.045, 0.09, 0.9);
uniform vec4 body : source_color = vec4(0.25, 0.65, 0.9, 1.0);
uniform vec4 core : source_color = vec4(0.85, 0.97, 1.0, 1.0);
uniform float strength = 1.3;
uniform bool tendril = false;
uniform float core_mix = 0.35;

void vertex() {
	if (tendril) {
		VERTEX.x += sin(UV.y * 8.0 - age * 7.0) * UV.y * age * 0.12;
		VERTEX.z += cos(UV.y * 6.0 + age * 5.0) * UV.y * age * 0.08;
	}
}

void fragment() {
	float along = tendril ? UV.y : UV.x;
	float across = tendril ? UV.x : UV.y;
	float taper = pow(max(0.0, sin(along * 3.14159)), 0.35);
	float wave = sin(along * 39.0 - age * 12.0) * 0.045;
	float edge = abs(across - 0.5) / max(taper, 0.01);
	float mask = tendril ? 1.0 : 1.0 - smoothstep(0.35 + wave, 0.5 + wave, edge);
	float hot = tendril ? pow(max(0.0, sin(across * 6.28318 + 0.3)), 8.0) : 1.0 - smoothstep(0.02, 0.12, edge + wave);
	float middle = tendril ? 0.18 + hot * 0.3 : 1.0 - smoothstep(0.13, 0.4, edge);
	float breakup = sin(along * 57.0 + across * 11.0 - age * 9.0) * 0.5 + 0.5;
	float erosion = smoothstep(0.45, 1.0, age);
	mask *= 1.0 - smoothstep(1.0 - erosion, 1.15 - erosion, breakup);
	vec3 color = mix(dark.rgb, body.rgb, middle);
	color = mix(color, core.rgb, hot * (tendril ? core_mix : 0.8));
	ALBEDO = color;
	EMISSION = color * strength * (middle * 0.5 + hot) * (1.0 - age * 0.65);
	ALPHA = mask * dark.a * (1.0 - smoothstep(0.65, 1.0, age));
}
