// A huge pale shape behind a creature, half smoke. It faces the camera.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
uniform float cells = 72.0;
uniform float camera_pull = 0.0;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(VERTEX.xy * size, 0.0);
}
// 0 a skull, 1 a crying mask, 2 an eye, 3 a horned head.
uniform int kind = 0;
uniform float age = 0.0;
uniform float dissolve : hint_range(0.0, 1.1) = 0.0;
// How far the mouth or the lid has opened.
uniform float gape : hint_range(0.0, 1.0) = 0.0;

float oval(vec2 p, vec2 middle, vec2 reach) {
	return (length((p - middle) / reach) - 1.0) * min(reach.x, reach.y);
}

float crate(vec2 p, vec2 middle, vec2 reach) {
	vec2 q = abs(p - middle) - reach;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	float smoke = texture(noise, p * 0.33 + vec2(0.1, -age * 0.35)).r;
	float fine = texture(noise, p * 0.8 + vec2(0.4, -age * 0.6)).r;
	vec2 q = p + vec2(fine - 0.5, 0.0) * 0.1 * smoothstep(0.2, -0.9, p.y);
	vec2 m = vec2(abs(q.x), q.y);
	float body = 1.0;
	float hole = 1.0;
	float spark = 1.0;
	if (kind == 0) {
		body = min(oval(m, vec2(0.0, 0.25), vec2(0.62, 0.56)), crate(m, vec2(0.0, -0.22), vec2(0.36, 0.2)));
		body = min(body, crate(m, vec2(0.0, -0.52 - gape * 0.22), vec2(0.32, 0.12)));
		hole = min(oval(m, vec2(0.27, 0.14), vec2(0.18, 0.19)), oval(m, vec2(0.05, -0.13), vec2(0.055, 0.1)));
		hole = min(hole, max(crate(m, vec2(0.0, -0.36 - gape * 0.1), vec2(0.36, 0.022 + gape * 0.1)), -1.0));
		hole = min(hole, crate(vec2(mod(m.x + 0.07, 0.14) - 0.07, m.y), vec2(0.07, -0.33), vec2(0.008, 0.09)) + step(0.33, m.x));
		spark = oval(m, vec2(0.27, 0.12), vec2(0.05, 0.05));
	} else if (kind == 1) {
		body = max(oval(m, vec2(0.0, 0.02), vec2(0.6, 0.86)), q.y - 0.72);
		hole = oval(vec2(m.x, m.y - m.x * 0.35), vec2(0.27, 0.1), vec2(0.17, 0.09));
		hole = min(hole, oval(m, vec2(0.0, -0.4), vec2(0.2, 0.07 + gape * 0.24)));
		hole = min(hole, crate(m, vec2(0.27, -0.2), vec2(0.02, 0.22)));
		spark = oval(m, vec2(0.27, 0.19), vec2(0.045, 0.045));
	} else if (kind == 2) {
		float lid = max(length(q - vec2(0.0, -0.75)) - 1.12, length(q + vec2(0.0, -0.75)) - 1.12);
		body = lid - 0.02;
		hole = max(lid + 0.07, -(length(q) - 0.29));
		hole = max(hole, abs(q.y) - gape * 0.5);
		hole = min(hole, oval(m, vec2(0.0), vec2(0.07, 0.24)));
		hole = min(hole, max(lid + 0.03, gape * 0.42 - abs(q.y)));
		for (int i = 0; i < 4; i++) {
			float t = 0.24 + float(i) * 0.2;
			body = min(body, crate(m - vec2(t * 0.95, 0.56 - t * 0.35), vec2(0.0), vec2(0.018, 0.13 - float(i) * 0.02)));
		}
	} else {
		body = min(oval(m, vec2(0.0, -0.12), vec2(0.42, 0.62)), oval(m, vec2(0.0, 0.2), vec2(0.5, 0.36)));
		float horn = max(length(m - vec2(0.42, 0.62)) - 0.42, -(length(m - vec2(0.3, 0.76)) - 0.36));
		body = min(body, horn);
		hole = oval(vec2(m.x, m.y - m.x * 0.6), vec2(0.23, 0.0), vec2(0.16, 0.055));
		hole = min(hole, crate(vec2(m.x, m.y + m.x * m.x * 1.2), vec2(0.0, -0.34), vec2(0.25, 0.02 + gape * 0.08)));
		spark = oval(vec2(m.x, m.y - m.x * 0.6), vec2(0.22, 0.0), vec2(0.07, 0.03));
	}
	float shape = step(body, 0.0);
	float inner = step(hole, 0.0);
	float edge = step(abs(body), 0.03);
	float rough = smoke * 0.55 + (p.y * 0.5 + 0.5) * 0.45;
	float kept = step(dissolve, rough);
	float burn = smoothstep(0.1, 0.0, rough - dissolve) * step(0.02, dissolve);
	float light = floor((0.35 + smoke * 0.45 + p.y * 0.25 - q.x * 0.12) * 5.0) / 5.0;
	float low = smoothstep(-1.0, -0.35, p.y);
	vec3 colour = mix(deep.rgb * 0.7, tint.rgb, clamp(light * light * 1.25, 0.0, 1.0)) * (0.5 + light * 0.6);
	colour = mix(colour, deep.rgb * 0.12, inner);
	colour += core.rgb * step(spark, 0.0) * 1.3 * step(0.05, gape);
	colour = mix(colour, mix(tint.rgb, core.rgb, 0.35), edge * (1.0 - inner) * 0.8 + burn * 0.9);
	float veil = 0.0;
	float cover = shape * kept * mix(0.25, 1.0, low) * (0.8 + 0.12 * inner) + veil;
	ALBEDO = colour * energy * cover * amount;
	ALPHA = clamp(cover, 0.0, 0.9) * amount;
}
