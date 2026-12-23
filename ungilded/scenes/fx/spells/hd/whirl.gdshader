// A turning hole or pool on the floor: dark in the middle, arms of light round it, on the floor's pixel grid.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.02, 0.0, 0.05, 1.0);
uniform vec4 tint : source_color = vec4(0.5, 0.2, 0.8, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.6;
uniform float amount = 0.0;
uniform float open = 0.0;
uniform float turn = 0.0;
uniform float arms = 3.0;
uniform float twist = 5.0;
uniform float cells = 64.0;
uniform float cover : hint_range(0.0, 1.0) = 0.95;

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float r = length(p) / max(open, 0.001);
	float ragged = texture(noise, vec2(angle / 6.2832 * 2.0 + turn * 0.2, 0.3)).r - 0.5;
	r += ragged * 0.12;
	if (r > 1.0) discard;
	float speck = texture(noise, vec2(angle / 6.2832 * 3.0 + turn * 0.6 + r * 0.8, r * 0.7 - turn * 0.3)).r;
	float arm = sin(angle * arms + r * twist - turn * 6.2832) * 0.5 + 0.5;
	float band = floor(smoothstep(0.45, 0.95, arm * 0.7 + speck * 0.5) * 3.0 + 0.5) / 3.0 * smoothstep(0.12, 0.55, r);
	float rim = smoothstep(0.9, 1.0, r);
	float lit = clamp(band * (0.75 - r * 0.3) + rim * 0.8, 0.0, 1.0);
	ALBEDO = (deep.rgb * 0.8 + mix(tint.rgb, core.rgb, clamp(rim * speck * 1.3 + band * 0.25 - 0.1, 0.0, 1.0)) * energy * lit) * amount;
	ALPHA = amount * mix(cover, 1.0, lit);
}
