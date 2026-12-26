// Smog, cloud and glow on flat sheets that face the camera. COLOR.rgb is the tint, COLOR.a the density. UV2.x: 0 a bank that
// thins toward its top and ends, 1 a round glow, 2 a heaped cloud. UV2.y is a seed.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float drift = 1.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) + 0.371); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 19.19 + p.y); }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float puff(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float m = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 r = o + vec2(hash(i + o), hash(i + o + 71.3)) * 0.9 - f;
		m = min(m, dot(r, r));
	}
	return 1.0 - sqrt(m);
}
float heap(vec2 p) { return puff(p) * 0.58 + puff(p * 2.3 + 5.0) * 0.28 + puff(p * 5.1 + 9.0) * 0.14; }

void fragment() {
	vec2 p = floor(at.xy / 1.6) * 1.6 + vec2(UV2.y * 3.1, 0.0);
	vec2 w = vec2(p.x - TIME * 5.0 * drift, p.y * 2.3 + sin(TIME * 0.12 + p.x * 0.004) * 8.0);
	float n = soft(w / 150.0) * 0.5 + soft(w / 61.0 + 7.0) * 0.32 + soft(w / 23.0 + 3.0) * 0.18;
	vec3 c = COLOR.rgb * (0.86 + 0.3 * n);
	float a;
	if (UV2.x > 1.5) {
		// A scrap of storm caught on the towers: heaped, dark below, its upper edge lit by the shaft.
		vec2 q = vec2(p.x - TIME * 3.0 * drift, p.y * 1.4) / 96.0;
		float b = heap(q);
		vec2 o = UV * 2.0 - 1.0;
		float body = 1.05 - length(o * vec2(1.0, 1.05)) - 0.12 + (b - 0.62) * 0.95;
		a = smoothstep(0.22, 0.4, body);
		float light = (b - heap(q + vec2(0.2, 0.24))) * 1.5 + 0.35 + o.y * 0.35;
		light = floor(clamp(light, 0.0, 1.0) * 4.0) / 4.0;
		c = mix(COLOR.rgb * 0.62, mix(COLOR.rgb * 1.6, vec3(0.62, 0.47, 0.34), 0.3), light);
	} else if (UV2.x > 0.5) {
		float f = 0.8 + 0.2 * soft(vec2(TIME * 2.6, UV2.y));
		a = pow(max(0.0, 1.0 - length(UV * 2.0 - 1.0)), 1.6) * (0.6 + 0.8 * n) * f;
	} else {
		float ends = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
		float body = (1.0 - UV.y) * 1.25 + (n - 0.5) * 1.7;
		a = smoothstep(0.12, 0.95, body) * ends * (1.0 - smoothstep(0.6, 1.0, UV.y)) * smoothstep(0.0, 0.3, UV.y);
	}
	a = floor(a * 9.0 + 0.5) / 9.0 * 0.5 + a * 0.5;
	ALBEDO = c;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
