// A painted sky on a dome: heaped cumulus in four tones, and the city's stain spread over it with a hard, torn edge.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 top : source_color = vec3(0.17, 0.4, 0.72);
uniform vec3 low : source_color = vec3(0.77, 0.83, 0.86);
uniform vec3 bright : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 mid : source_color = vec3(0.79, 0.83, 0.88);
uniform vec3 shade : source_color = vec3(0.5, 0.57, 0.68);
uniform vec3 stain_a : source_color = vec3(0.17, 0.15, 0.155);
uniform vec3 stain_b : source_color = vec3(0.36, 0.32, 0.31);
uniform float cover = 0.6;
/// Where the stain rises, in degrees: compass turn, height, spread; w is how far it reaches down the wind.
uniform vec4 stain = vec4(6.0, 17.0, 11.0, 60.0);
/// Where every plume ends: a second bank, low on the south side, in the same terms.
uniform vec4 bank = vec4(0.0, 0.0, 0.0, 0.0);
uniform float stain_dark = 0.9;
uniform vec2 glow_at = vec2(-3.0, 9.0);
uniform float block = 0.07;
uniform float storm = 0.0;
/// Where the storm is thickest (degrees), and the bright gap under it.
uniform vec2 storm_at = vec2(-11.0, 13.0);
uniform vec2 gap_at = vec2(19.0, 1.0);
varying vec3 dir;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 19.19 + p.y); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 71.3)); }
float puff(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float m = 1.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 r = o + hash2(i + o) * 0.9 - f;
		m = min(m, dot(r, r));
	}
	return 1.0 - sqrt(m);
}
float heap(vec2 p) { return puff(p) * 0.54 + puff(p * 2.3 + 5.0) * 0.28 + puff(p * 5.1 + 9.0) * 0.18; }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

/// Stain over c, up the wind from its chimneys and frayed at the edge.
vec3 soil(vec3 c, vec2 a, vec4 at, float rise, float strength) {
	float along = (a.x - at.x) / at.w;
	float bed = at.y + max(along, 0.0) * rise;
	float thick = at.z * (along < 0.0 ? max(0.0, 1.0 + along * 3.2) : 1.0 + along * 1.6);
	vec2 w = vec2(a.x * 0.11 - TIME * 0.012, a.y * 0.2);
	float d = 1.0 - abs(a.y - bed) / max(thick, 0.01) + (heap(w) - 0.5) * 1.5 + (heap(w * 2.7) - 0.5) * 0.5;
	d *= step(-0.31, along);
	if (d <= 0.18) return c;
	float s = (heap(w * 0.8) - heap(w * 0.8 + vec2(0.2, -0.22))) * 1.1 + 0.42 - (a.y - bed) / max(thick, 0.01) * 0.25;
	vec3 k = s > 0.55 ? stain_b * 1.12 : s > 0.36 ? mix(stain_a, stain_b, 0.6) : stain_a;
	return mix(c, k, strength * smoothstep(0.18, 0.5, d));
}

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 v = normalize(dir);
	vec2 a = degrees(vec2(atan(v.x, -v.z), asin(v.y)));
	a = floor(a / block) * block;
	float h = max(a.y, 0.0);
	vec3 c = mix(low, top, smoothstep(0.0, 34.0, h));
	// Banks of cumulus, one behind the other: a flat foot, a heaped top, light from the right.
	for (int k = 0; k < 7; k++) {
		float row = float(k);
		float foot = 0.6 + row * 2.6 + row * row * 0.75;
		float tall = 3.6 + row * 1.9;
		float size = 1.0 / (2.6 + row * 1.0);
		vec2 q = vec2(a.x * size + row * 17.3 + (k == 3 ? -4.0 : 0.0) + TIME * 0.0016 * (row + 1.0), (a.y - foot) * size * 1.25);
		q.x += (soft(vec2(a.y * 1.7 + row * 3.0, a.x * 0.3)) - 0.5) * 0.12;
		float t = (a.y - foot) / tall;
		if (t < -0.12 || t > 1.4) continue;
		float want = soft(vec2(q.x * 0.42 + row * 5.0, row)) * 1.25 + (cover - 0.5) * 1.5;
		float bumps = heap(q * 1.25);
		float body = want - t * 0.95 + (bumps - 0.6) * 0.95;
		float under = t + 0.1 * soft(vec2(q.x * 3.0, 4.0));
		under += (heap(q * 2.1 + 11.0) - 0.62) * 0.55 * smoothstep(0.35, 0.0, t);
		// No scraps cut loose from the bank.
		body -= (1.0 - smoothstep(0.7, 0.92, want)) * 0.95 + (1.0 - smoothstep(0.18, 0.36, want - t * 0.95)) * 0.5;
		if (body < 0.42 || under < 0.0) continue;
		float lift = heap(q * 1.25) - heap(q * 1.25 + vec2(0.22, 0.2)) + (puff(q * 5.2 + 3.0) - puff(q * 5.2 + vec2(3.25, 3.3))) * 0.3;
		float l = 0.42 + lift * 0.85 + clamp(t, 0.0, 1.0) * 0.72 - smoothstep(0.42, 1.2, body) * 0.3;
		vec3 tone = l > 0.78 ? bright : l > 0.56 ? mix(mid, bright, 0.5) : l > 0.34 ? mid : l > 0.16 ? mix(mid, shade, 0.6) : shade;
		c = mix(c, tone, mix(0.55, 0.97, clamp(row / 3.0, 0.0, 1.0)));
	}
	if (storm > 0.0) {
		float dark = 1.0 - 0.55 * smoothstep(14.0, 46.0, length((a - storm_at) * vec2(0.62, 1.0)));
		float roll = heap(vec2(a.x * 0.09 - TIME * 0.004, a.y * 0.2 + 3.0));
		dark *= 0.8 + 0.35 * roll;
		float level = dot(c, vec3(0.3, 0.5, 0.2));
		vec3 slate = mix(vec3(0.028, 0.045, 0.075), vec3(0.21, 0.27, 0.35), smoothstep(0.35, 1.0, level));
		float gap = exp(-dot((a - gap_at) * vec2(0.055, 0.17), (a - gap_at) * vec2(0.055, 0.17)));
		c = mix(c, slate, storm * clamp(dark, 0.0, 1.0) * (1.0 - gap * 0.85));
		c = mix(c, vec3(1.0, 0.62, 0.3), gap * 0.42 * storm);
	}
	c = mix(c, bright, (1.0 - storm) * 0.5 * exp(-dot((a - glow_at) * vec2(0.075, 0.2), (a - glow_at) * vec2(0.075, 0.2))));
	if (bank.w > 0.0) {
		// Under the bank the sky is dirty all the way down.
		float side = smoothstep(bank.x - 4.0, bank.x + bank.w * 0.5, a.x);
		c = mix(c, c * vec3(0.7, 0.6, 0.52), side * 0.55 * smoothstep(-1.0, 7.0, a.y));
		c = soil(c, a, bank, 5.0, stain_dark * 0.82);
	}
	c = soil(c, a, stain, 9.0, stain_dark);
	ALBEDO = c;
}
