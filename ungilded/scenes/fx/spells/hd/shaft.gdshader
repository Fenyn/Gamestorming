// A slanted shaft of light. UV.y runs from its top to the floor.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 deep : source_color = vec4(0.5, 0.3, 0.1, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.2;
uniform float amount = 0.0;
// How far down it has come.
uniform float fall = 1.0;
uniform float age = 0.0;
uniform float shift = 0.0;

void fragment() {
	vec2 p = (floor(UV * vec2(22.0, 130.0)) + 0.5) / vec2(22.0, 130.0);
	float side = abs(p.x * 2.0 - 1.0);
	float streak = texture(noise, vec2(p.x * 0.45 + shift, p.y * 0.05 + age * 0.05)).r;
	float dust = texture(noise, vec2(p.x * 0.3 + shift, p.y * 0.9 - age * 0.35)).g;
	float body = (1.0 - smoothstep(0.72, 1.0, side)) * (0.35 + 0.75 * streak) + step(0.62, dust) * 0.12 * step(side, 0.85);
	float lit = body * smoothstep(0.0, 0.35, p.y) * step(p.y, fall) * amount * 0.75;
	ALBEDO = mix(tint.rgb, core.rgb, clamp(lit * 0.7, 0.0, 1.0)) * energy * lit;
	ALPHA = clamp(lit * 0.18, 0.0, 0.5);
}
