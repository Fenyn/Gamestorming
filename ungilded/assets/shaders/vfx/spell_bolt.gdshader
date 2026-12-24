shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float energy = 1.4;
uniform float dissolve = 0.0;
varying float along;
void vertex() {
	// Centerline scales with endpoint distance; the radial cross-section keeps its width.
	vec3 center = vec3(UV, UV2.x);
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX = center + (VERTEX - center) * scale.x / max(scale, vec3(0.0001));
	along = UV2.x;
}
void fragment() {
	ALBEDO = tint.rgb;
	EMISSION = tint.rgb * energy;
	ALPHA = tint.a * smoothstep(dissolve - 0.06, dissolve, along + 0.001);
}
