// A tube that grows along its length: vine, root, chain or a cord of light. UV.y runs from its root to its tip.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 dark : source_color = vec4(0.05, 0.12, 0.03, 1.0);
uniform vec4 mid : source_color = vec4(0.2, 0.4, 0.1, 1.0);
uniform vec4 bright : source_color = vec4(0.6, 0.8, 0.3, 1.0);
uniform float energy = 1.0;
uniform float head = 0.0;
uniform float thick = 0.05;
uniform float dissolve : hint_range(0.0, 1.1) = 0.0;
// Links along the length. 0 is a plain tube.
uniform float links = 0.0;
// A bright pulse that runs along it.
uniform float pulse = -1.0;
varying float along;

void vertex() {
	along = UV.y;
	float slim = clamp((head - UV.y) / 0.16, 0.0, 1.0) * mix(1.0, 0.45, UV.y);
	if (links > 0.0) slim *= 0.55 + 0.75 * abs(sin(UV.y * links * 3.14159));
	VERTEX -= NORMAL * thick * (1.0 - slim);
}

void fragment() {
	if (along > head) discard;
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	float light = dot(face, normalize(vec3(-0.4, 0.8, 0.45))) * 0.5 + 0.5;
	float grain = texture(noise, vec2(UV.x * 0.4, along * 3.0)).r;
	if (grain < dissolve) discard;
	light = floor((light + (grain - 0.5) * 0.3) * 5.0) / 5.0;
	vec3 colour = mix(dark.rgb, mid.rgb, smoothstep(0.2, 0.6, light));
	colour = mix(colour, bright.rgb, smoothstep(0.6, 0.95, light));
	colour += bright.rgb * 1.6 * smoothstep(0.12, 0.0, abs(along - pulse));
	colour += bright.rgb * 2.0 * smoothstep(0.12, 0.0, grain - dissolve) * step(0.02, dissolve);
	ALBEDO = colour * energy;
}
