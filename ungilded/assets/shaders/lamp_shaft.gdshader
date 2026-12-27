// A shaft of light on one sheet: soft at its sides and both ends, and it breathes slowly.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 colour : source_color = vec3(0.62, 0.42, 0.24);
uniform float strength = 1.0;
// For a sheet whose length lies along its own y: it turns round that line to face any camera, and widens downward.
uniform bool turns = false;
void vertex() {
	if (turns) {
		vec3 across = normalize(cross(MODEL_MATRIX[1].xyz, INV_VIEW_MATRIX[2].xyz));
		vec3 world = MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * VERTEX.y + across * VERTEX.x * mix(0.62, 1.25, UV.y);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
}
void fragment() {
	float side = smoothstep(0.0, 0.42, UV.x) * smoothstep(1.0, 0.58, UV.x);
	float along = smoothstep(0.0, 0.16, UV.y) * max(0.0, 1.0 - UV.y);
	float streak = 0.85 + 0.15 * sin(UV.x * 23.0 + sin(TIME * 0.11) * 1.5);
	ALBEDO = colour * strength * side * along * streak * (0.9 + 0.1 * sin(TIME * 0.45));
}
