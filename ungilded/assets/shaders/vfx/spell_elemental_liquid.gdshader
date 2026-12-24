shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
uniform vec4 tint : source_color = vec4(0.3, 0.7, 0.05, 1.0);
void fragment() {
	float facing = max(dot(normalize(NORMAL), normalize(vec3(-0.35, 0.75, 0.65))), 0.0);
	float glint = pow(facing, 18.0);
	vec3 body = tint.rgb * (0.24 + facing * 0.76);
	ALBEDO = body + mix(tint.rgb, vec3(0.95), 0.55) * glint * 0.7;
	EMISSION = tint.rgb * glint * 0.18;
	ALPHA = tint.a;
}
