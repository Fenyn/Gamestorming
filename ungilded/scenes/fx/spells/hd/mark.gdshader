// What a hit leaves on the floor: soot, frost or cracks, on the floor's own pixel grid, with veins that glow and cool.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 stain : source_color = vec4(0.03, 0.02, 0.02, 1.0);
uniform vec4 vein : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float energy = 2.0;
uniform float amount = 0.0;
uniform float glow = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.7;
// 0 gives wandering veins, 1 gives cracks that run out from the middle.
uniform float radial : hint_range(0.0, 1.0) = 0.0;
uniform float cells = 96.0;
uniform float grain = 0.6;
// The part of the radius reached so far.
uniform float grow = 1.0;

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float rough = texture(noise, p * grain + 0.37).r;
	float body = step(r, grow) * step(r + (rough - 0.5) * 0.85, 0.72);
	float thin = step(r + (rough - 0.5) * 0.85, 0.5);
	float wander = abs(texture(noise, p * grain * 0.8 + 0.11).r - 0.5);
	float angle = atan(p.y, p.x) / 6.28318;
	float spoke = abs(fract(angle * 7.0 + (texture(noise, p * 0.4).r - 0.5) * 1.3) - 0.5) * r * 0.9;
	float crack = mix(step(wander, 0.017) * step(rough, 0.56), step(spoke, min(0.012 + 0.05 * max(0.0, 0.85 - r), r * 0.13)), radial);
	float reached = step(r + (rough - 0.5) * 0.3, grow);
	crack *= reached * step(r + (rough - 0.5) * 0.5, 0.86);
	float shade = body * mix(0.55, 1.0, thin) * amount;
	float lit = crack * glow * (1.0 - 0.6 * r);
	float dark = max(shade * mix(1.0, 0.35, radial), crack * amount);
	ALBEDO = stain.rgb * dark * cover + vein.rgb * energy * lit;
	ALPHA = dark * cover;
}
