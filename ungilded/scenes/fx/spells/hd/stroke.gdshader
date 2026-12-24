// A stroke of lightning drawn on a tube: white down the middle, colour beside it, dark at the edge.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 deep : source_color = vec4(0.05, 0.08, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.6;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	vec3 colour = mix(deep.rgb, tint.rgb, step(0.42, facing));
	ALBEDO = mix(colour, core.rgb * 1.3, step(0.76, facing)) * energy;
}
