// A pool of something thick and wet on the floor's own pixel grid: one joined blob, a lit lip and slow bands of shine.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 body : source_color = vec4(0.08, 0.05, 0.02, 1.0);
uniform vec4 thin : source_color = vec4(0.25, 0.16, 0.06, 1.0);
uniform vec4 shine : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform float cells = 96.0;
uniform float grow = 1.0;
uniform float amount = 1.0;
uniform float wet = 1.0;
uniform float slide = 0.0;

// Where lobe i lies (xy) and how big it is (z).
vec3 lobe(int i) {
	float n = float(i);
	float out_by = (i == 0) ? 0.0 : 0.46 + 0.24 * fract(n * 0.618);
	vec2 at = vec2(cos(n * 0.86 + 0.5), sin(n * 0.86 + 0.5)) * out_by * grow;
	float size = (i == 0) ? 0.3 : 0.1 + 0.13 * fract(n * 0.377 + 0.2);
	return vec3(at, size * smoothstep(0.0, 0.3 + n * 0.08, grow));
}

float field(vec2 p) {
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 l = lobe(i);
		sum += l.z * l.z / max(dot(p - l.xy, p - l.xy), 0.0004);
	}
	return sum;
}

void fragment() {
	vec2 p = ((floor(UV * cells) + 0.5) / cells * 2.0 - 1.0) * 1.05;
	p += (texture(noise, p * 0.25 + slide * 0.02).rg - 0.5) * 0.09;
	float inside = step(1.25, field(p));
	// The board's far side is up on screen, so light catches the lip there and the lobes just inside it.
	vec2 up = normalize(vec2(-1.0, -1.0));
	float lip = inside * step(field(p + up * 3.0 / cells), 1.25);
	float shadow = inside * step(field(p - up * 7.0 / cells), 1.25);
	float gloss = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 l = lobe(i);
		vec2 d = p - l.xy;
		float turn = atan(d.y, d.x) - atan(up.y, up.x) + 0.25 * sin(slide * 2.0 + float(i));
		turn = abs(mod(turn + PI, TAU) - PI);
		float ring = abs(length(d) - l.z * 0.8);
		gloss = max(gloss, step(ring, (0.012 + l.z * 0.07) * wet * max(0.0, 1.0 - turn * 0.75)));
	}
	vec3 colour = mix(body.rgb, thin.rgb, max(shadow, lip));
	colour = mix(colour, mix(thin.rgb, shine.rgb, 0.35), lip);
	colour = mix(colour, shine.rgb, gloss * inside);
	ALPHA = inside * amount * 0.95;
	ALBEDO = colour * ALPHA;
}
