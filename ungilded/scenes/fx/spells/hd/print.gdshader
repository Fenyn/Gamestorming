// One small drawing on its own pixel grid: 0 a paw print, 1 a clawed foot, 2 a boot sole, 3 a feather.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int kind = 0;
uniform vec4 dark : source_color = vec4(0.05, 0.04, 0.03, 1.0);
uniform vec4 rim : source_color = vec4(0.6, 0.5, 0.35, 1.0);
uniform float cells = 18.0;
uniform float amount = 1.0;
uniform float heat = 0.0;

float blob(vec2 p, vec2 at, vec2 size) {
	return length((p - at) / size);
}

float spike(vec2 p, vec2 from, vec2 to, float wide) {
	vec2 way = to - from;
	float t = clamp(dot(p - from, way) / dot(way, way), 0.0, 1.0);
	return length(p - from - way * t) / (wide * (1.0 - t * 0.8));
}

float shape(vec2 p) {
	float d = 9.0;
	if (kind == 0) {
		d = blob(p, vec2(0.0, -0.32), vec2(0.42, 0.34));
		for (int i = 0; i < 4; i++) {
			float x = float(i) - 1.5;
			d = min(d, blob(p, vec2(x * 0.36, 0.36 - abs(x) * 0.17), vec2(0.17, 0.25)));
		}
	} else if (kind == 1) {
		d = blob(p, vec2(0.0, -0.25), vec2(0.2, 0.22));
		d = min(d, spike(p, vec2(0.0, -0.25), vec2(0.0, 0.92), 0.17));
		d = min(d, spike(p, vec2(0.0, -0.25), vec2(-0.66, 0.6), 0.15));
		d = min(d, spike(p, vec2(0.0, -0.25), vec2(0.66, 0.6), 0.15));
		d = min(d, spike(p, vec2(0.0, -0.25), vec2(0.0, -0.9), 0.12));
	} else if (kind == 2) {
		d = min(blob(p, vec2(0.0, 0.3), vec2(0.34, 0.56)), blob(p, vec2(0.0, -0.62), vec2(0.27, 0.26)));
	} else {
		float bend = p.x + 0.16 * p.y * p.y;
		d = max(abs(bend) / (0.3 * sqrt(max(0.0, 1.0 - p.y * p.y)) + 0.02), step(0.94, abs(p.y)) * 2.0);
		d = max(d, step(0.62, fract(p.y * 3.1 + abs(bend) * 2.0)) * step(0.16, abs(bend)) * step(0.0, bend) * 2.0);
		d = min(d, abs(bend) / 0.05 + step(0.97, abs(p.y)) * 9.0);
	}
	return d;
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	float inside = step(shape(p), 1.0);
	float edge = kind == 3 ? step(abs(p.x + 0.16 * p.y * p.y), 0.07) * inside
		: (1.0 - inside) * step(shape(p + vec2(0.0, 2.4 / cells)), 1.0);
	float seen = max(inside, edge) * amount;
	ALBEDO = mix(dark.rgb, rim.rgb * (1.0 + heat), max(edge, heat * inside)) * seen;
	ALPHA = seen;
}
