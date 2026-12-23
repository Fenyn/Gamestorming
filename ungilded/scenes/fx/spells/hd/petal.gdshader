// A bent blade with a vein: petal, tongue of water or splinter. UV.y runs from its root to its tip.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 dark : source_color = vec4(0.3, 0.05, 0.2, 1.0);
uniform vec4 mid : source_color = vec4(0.9, 0.3, 0.6, 1.0);
uniform vec4 bright : source_color = vec4(1.0, 0.9, 0.95, 1.0);
uniform float energy = 1.0;
uniform float dissolve : hint_range(0.0, 1.1) = 0.0;
uniform float vein : hint_range(0.0, 1.0) = 1.0;
uniform float shift = 0.0;

void fragment() {
	vec2 p = (floor(UV * vec2(14.0, 26.0)) + 0.5) / vec2(14.0, 26.0);
	float side = abs(p.x - 0.5) * 2.0;
	float grain = texture(noise, vec2(p.x * 0.5 + shift, p.y * 0.7 + shift)).r;
	if (grain * 0.9 + 0.1 < dissolve) discard;
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	float light = dot(face, normalize(vec3(-0.4, 0.8, 0.45))) * 0.5 + 0.5;
	float tone = floor((p.y * 0.75 + light * 0.45 + (grain - 0.5) * 0.25 - 0.15) * 5.0) / 5.0;
	vec3 colour = mix(dark.rgb, mid.rgb, smoothstep(0.0, 0.5, tone));
	colour = mix(colour, bright.rgb, smoothstep(0.62, 1.0, tone) * 0.85);
	colour = mix(colour, bright.rgb, step(0.8, side) * 0.5 * vein + step(side, 0.1) * step(p.y, 0.75) * 0.35 * vein);
	colour += bright.rgb * 1.6 * smoothstep(0.12, 0.0, grain * 0.9 + 0.1 - dissolve) * step(0.02, dissolve);
	ALBEDO = colour * energy;
}
