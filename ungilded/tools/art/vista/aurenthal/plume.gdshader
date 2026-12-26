// One chimney's smoke on a bent sheet: heaped puffs that climb it. UV.x runs across, UV.y in widths along. COLOR is seed, age,
// great or small, and the fire below. UV2 is the kind (0 steam, 1 grey, 2 brown, 3 black) and the speed.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

varying flat vec2 kind;

void vertex() { kind = UV2; }

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030) + 0.371); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 19.19 + p.y); }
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
float heap(vec2 p) { return puff(p) * 0.6 + puff(p * 2.4 + 5.0) * 0.4; }

float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	vec3 dark = kind.x > 2.5 ? vec3(0.008, 0.0065, 0.0065) : kind.x > 1.5 ? vec3(0.021, 0.0135, 0.0095) : kind.x > 0.5 ? vec3(0.062, 0.058, 0.06) : vec3(0.15, 0.15, 0.16);
	vec3 mid = kind.x > 2.5 ? vec3(0.024, 0.019, 0.018) : kind.x > 1.5 ? vec3(0.066, 0.043, 0.03) : kind.x > 0.5 ? vec3(0.12, 0.112, 0.112) : vec3(0.26, 0.26, 0.27);
	vec3 pale = kind.x > 2.5 ? vec3(0.066, 0.052, 0.047) : kind.x > 1.5 ? vec3(0.16, 0.112, 0.08) : kind.x > 0.5 ? vec3(0.22, 0.2, 0.19) : vec3(0.44, 0.42, 0.4);
	float age = COLOR.g;
	vec2 p = vec2(x * 0.8, UV.y * 0.95 - TIME * 0.06 * kind.y) + COLOR.r * 37.0;
	p += (vec2(soft(p * 2.1), soft(p * 2.1 + 9.0)) - 0.5) * 0.5;
	float n = heap(p);
	float rag = soft(p * 1.3 + 4.0) * 0.7 + soft(p * 4.7) * 0.3;
	float body = 1.0 - abs(x) + (n - 0.62) * 1.1 + (rag - 0.55) * mix(0.5, 1.5, age);
	body -= smoothstep(0.7, 1.0, abs(x)) * 0.9;
	// It leaves the mouth as one solid column.
	body += (1.0 - smoothstep(0.0, 0.07, age)) * 0.7;
	// It tears apart as it drifts.
	body -= smoothstep(0.42, 0.8, soft(p * vec2(1.5, 0.7) + 20.0)) * smoothstep(0.12, 0.8, age) * mix(0.7, 1.7, COLOR.b);
	// Lit from above and to the right: the whole roll of smoke first, then its heaps.
	float s = 0.4 + x * 0.24 + (n - heap(p + vec2(0.24, 0.2))) * 0.8 + (rag - 0.5) * 0.35;
	vec3 k = s > 0.74 ? pale : s > 0.52 ? mix(mid, pale, 0.45) : s > 0.28 ? mid : dark;
	k = mix(k, mix(dark, mix(mid, pale, 0.6), smoothstep(0.0, 1.0, s)), smoothstep(0.1, 0.6, age) * 0.75);
	// Lit from below where it leaves the chimney: the undersides of its rolls catch the fire, and the light dies as it climbs.
	float flick = 0.7 + 0.6 * soft(vec2(TIME * 5.0, COLOR.r * 90.0 + x));
	float lick = (exp(-age * 420.0) * 1.1 + exp(-age * 90.0) * 0.55 * (1.0 - smoothstep(0.2, 0.55, s))) * (1.0 - 0.4 * x * x);
	ALBEDO = k + vec3(1.0, 0.27, 0.055) * COLOR.a * flick * lick;
	float a = smoothstep(0.2, mix(0.5, 1.15, sqrt(age)), body) * mix(0.96, 0.75, age) * (1.0 - smoothstep(0.45, 1.0, age + (0.5 - rag) * 0.25)) * mix(0.8, 1.0, COLOR.b);
	// Steam comes in short breaths.
	if (kind.x < 0.5) a *= smoothstep(0.35, 0.6, soft(vec2(UV.y * 0.8 - TIME * 0.35, COLOR.r * 50.0))) * 0.8;
	ALPHA = a;
}
