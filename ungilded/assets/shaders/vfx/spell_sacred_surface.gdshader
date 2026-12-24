shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.3, 0.9, 0.65, 0.9);
uniform vec4 edge : source_color = vec4(0.02, 0.12, 0.08, 0.8);
uniform float energy = 1.2;
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform bool panel = false;

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float border = panel ? min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)) : (1.0 - across);
	float ripple = sin(UV.x * 27.0 - age * 11.0) * sin(UV.y * 13.0 + UV.x * 8.0);
	float erosion = smoothstep(age * 1.24 - 0.18, age * 1.24 + 0.12, 1.0 - UV.x * 0.45 + ripple * 0.12);
	float rim = panel ? 1.0 - smoothstep(0.028, 0.095, border) : smoothstep(0.05, 0.23, border);
	float core = panel ? rim * 0.65 : pow(max(0.0, 1.0 - across), 7.0);
	float gleam = panel ? (1.0 - smoothstep(0.05, 0.22, abs(UV.y - (age * 2.4 - 0.25)))) * 0.42 : 0.0;
	vec3 body = mix(edge.rgb, tint.rgb, max(rim, gleam));
	ALBEDO = mix(body, vec3(0.92, 1.0, 0.94), core * 0.38);
	EMISSION = tint.rgb * (panel ? (rim + gleam) : (rim * 0.45 + core)) * energy;
	float opacity = panel ? mix(0.30 + gleam * 0.5, 0.95, rim) : smoothstep(0.0, 0.10, border) * tint.a;
	ALPHA = opacity * erosion * (1.0 - smoothstep(0.70, 1.0, age));
}
