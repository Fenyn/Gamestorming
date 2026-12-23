// A ribbon of written signs that runs round a body. UV.x runs along it, UV.y across.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
// Signs along the whole ribbon.
uniform float signs = 26.0;
uniform float run = 0.0;
uniform float shown = 1.0;
uniform float paper : hint_range(0.0, 1.0) = 0.0;

float roll(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	if (UV.x > shown) discard;
	float along = UV.x * signs + run;
	float which = floor(along);
	// Every sign is seven cells wide with one empty, and mirrored so it reads as a letter.
	vec2 cell = vec2(floor(fract(along) * 8.0), floor(UV.y * 11.0));
	float half_cell = roll(vec2(which, 9.0)) < 0.6 ? abs(cell.x - 3.0) : cell.x;
	float ink = step(roll(vec2(which * 3.1 + half_cell, cell.y)), 0.52) * step(cell.x, 5.5) * step(0.5, cell.x) * step(2.5, cell.y) * step(cell.y, 7.5);
	ink = max(ink, step(abs(cell.x - 3.0), 0.5) * step(2.5, cell.y) * step(cell.y, 7.5) * step(roll(vec2(which, 4.0)), 0.55));
	float rail = step(cell.y, 0.5) + step(9.5, cell.y);
	float lead = smoothstep(0.08, 0.0, shown - UV.x) * step(shown, 0.999);
	float lit = max(max(ink, rail * 0.8), lead);
	vec3 light = mix(tint.rgb, core.rgb, ink * 0.55 + lead) * energy * lit;
	float behind = FRONT_FACING ? 0.0 : 0.0;
	vec3 sheet = mix(core.rgb * 0.75, deep.rgb * 0.6, ink) * (1.0 - rail * 0.35);
	float field = 0.22 + behind;
	ALBEDO = mix(light + tint.rgb * field * 0.4, sheet, paper) * amount;
	ALPHA = mix(clamp(lit + field, 0.0, 1.0) * 0.75, 0.95, paper) * amount;
}
