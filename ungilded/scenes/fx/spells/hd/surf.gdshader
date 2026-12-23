// A rolling wave drawn on a bent sheet. UV.y runs from its foot to the crest, UV.x along it.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
uniform float across = 3.0;
// Points round the edge of a closed ring. 0 is an open wave that sinks at both ends.
uniform float torn = 0.0;
// Lumps instead of points round that ring.
uniform float soft = 0.0;
uniform float flow = 0.0;
uniform float clear : hint_range(0.0, 1.0) = 0.2;
uniform float dissolve : hint_range(0.0, 1.1) = 0.0;

void fragment() {
	vec2 cells = vec2(across * 30.0, 44.0);
	vec2 p = (floor(UV * cells) + 0.5) / cells;
	float end = min(p.x, 1.0 - p.x) * across;
	float ragged = texture(noise, vec2(p.x * across * 0.35 + flow * 0.3, 0.3)).r;
	float crest = 0.72 + ragged * 0.34 - smoothstep(0.7, 0.0, end) * 0.75;
	if (torn > 0.0) {
		float at = p.x * torn;
		float roll = fract(sin(mod(floor(at), torn) * 91.7 + torn) * 4375.5);
		crest = 0.42 + (0.25 + 0.33 * roll) * pow(1.0 - abs(fract(at) - 0.5) * 2.0, 1.3) + (ragged - 0.5) * 0.1;
		if (soft > 0.0) crest = 0.74 + 0.2 * roll * sin(fract(at) * 3.14159) + (ragged - 0.5) * 0.3;
	}
	if (p.y > crest) discard;
	float wash = texture(noise, vec2(p.x * across * 0.22, p.y * 0.55 - flow)).r;
	if (wash * 0.9 + 0.1 < dissolve) discard;
	float foam = smoothstep(0.17, 0.05, crest - p.y);
	float line = step(abs(fract(p.y * 3.0 - flow * 1.6 + wash * 1.1) - 0.5), 0.07);
	float tone = floor((p.y * 0.55 + wash * 0.5) * 5.0) / 5.0;
	vec3 colour = mix(deep.rgb, tint.rgb, tone);
	colour = mix(colour, core.rgb, clamp(foam + line * 0.45, 0.0, 1.0));
	float body = (1.0 - clear * (1.0 - foam)) * amount;
	ALBEDO = colour * energy * body;
	ALPHA = body;
}
