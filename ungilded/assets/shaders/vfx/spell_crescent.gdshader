shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float age = 0.0;
uniform vec4 body : source_color = vec4(0.028, 0.004, 0.065, 1.0);
uniform vec4 rim : source_color = vec4(0.55, 0.16, 0.95, 1.0);
uniform float strength = 1.8;

void fragment() {
	float taper = pow(sin(UV.x * 3.14159), 0.5);
	float ripple = sin(UV.x * 43.0 + age * 9.0) * 0.06 + sin(UV.x * 87.0 - age * 5.0) * 0.025;
	float edge = abs(UV.y - 0.5) / max(taper, 0.01);
	float alpha = 1.0 - smoothstep(0.36 + ripple, 0.5 + ripple, edge);
	float line = smoothstep(0.28 + ripple, 0.40 + ripple, edge) * (1.0 - smoothstep(0.40 + ripple, 0.5 + ripple, edge));
	float ribs = pow(max(0.0, sin(UV.x * 30.0 + UV.y * 13.0 - age * 12.0)), 12.0) * 0.16;
	vec3 color = mix(body.rgb, rim.rgb, line + ribs);
	ALBEDO = color;
	EMISSION = rim.rgb * line * strength;
	ALPHA = alpha * body.a;
}
