shader_type spatial;
render_mode cull_disabled;

// Wooden belt: slats across the bed scroll along UV.x (metres) by `phase`, which the view
// advances at the belt speed and holds while the belt is stalled.

instance uniform float phase = 0.0;
uniform vec3 wood : source_color = vec3(0.52, 0.37, 0.22);
uniform vec3 gap : source_color = vec3(0.3, 0.2, 0.12);
uniform float slats_per_m = 8.0;

void fragment() {
	float slat = smoothstep(0.08, 0.14, fract((UV.x - phase) * slats_per_m));
	ALBEDO = mix(gap, wood, slat);
	ROUGHNESS = 0.85;
}
