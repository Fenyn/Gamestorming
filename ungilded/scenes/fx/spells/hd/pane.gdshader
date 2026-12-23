// A standing sheet of glass: a hard frame, slanted glints and cracks.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
// Metres of the sheet.
uniform vec2 size = vec2(0.6, 1.3);
uniform float glint = -1.0;
uniform float shift = 0.0;
uniform float broken : hint_range(0.0, 1.1) = 0.0;

void fragment() {
	vec2 cells = floor(size * 34.0);
	vec2 at = floor(UV * cells);
	vec2 p = (at + 0.5) / cells;
	vec2 side = min(at, cells - 1.0 - at);
	// The corners are cut off.
	if (side.x + side.y < 3.0) discard;
	float frame = 1.0 - step(1.5, min(side.x, side.y - 0.0)) * step(4.5, side.x + side.y);
	float slant = p.x * size.x + p.y * size.y;
	float stripe = step(fract(slant * 1.6 + shift), 0.16) + 0.6 * step(abs(fract(slant * 1.6 + shift) - 0.26), 0.03);
	float run = smoothstep(0.2, 0.0, abs(p.x * 0.4 + 1.0 - p.y - glint));
	float crack = texture(noise, p * size * 0.6 + shift).g;
	float rough = texture(noise, p * size * 0.8 + shift * 1.7).r;
	if (rough * 0.9 + 0.1 < broken) discard;
	float burn = smoothstep(0.14, 0.0, rough * 0.9 + 0.1 - broken) * step(0.02, broken);
	float body = 0.2 + 0.16 * (1.0 - p.y);
	float lit = max(max(frame, burn), body + stripe * 0.35 + run * 0.7 + smoothstep(0.62, 0.8, crack) * 0.2);
	vec3 colour = mix(mix(deep.rgb, tint.rgb, 0.35 + 0.65 * lit), core.rgb, clamp(frame * 0.35 + run * 0.8 + stripe * 0.25 + burn, 0.0, 1.0));
	ALBEDO = colour * energy * lit * amount;
	ALPHA = clamp(lit * 0.8 * amount, 0.0, 0.92);
}
