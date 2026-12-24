// A flat sign of light that faces the camera: 0 a heater shield, 1 a crescent moon.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform int kind = 0;
uniform float energy = 1.4;
uniform float amount = 0.0;
uniform float cells = 44.0;
uniform float camera_pull = 0.0;
// 0 to 1 draws it from the middle out.
uniform float built = 1.0;
uniform float glint = -1.0;
uniform float broken : hint_range(0.0, 1.1) = 0.0;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(VERTEX.xy * size, 0.0);
}

float shield(vec2 p) {
	float drop = clamp((0.15 - p.y) / 1.08, 0.0, 1.0);
	float side = 0.74 * sqrt(max(0.0, 1.0 - pow(drop, 1.7))) - abs(p.x);
	float top = 0.8 + 0.1 * abs(p.x) - 0.06 * cos(p.x * 6.0) - p.y;
	return min(side, min(top, p.y + 0.93));
}

float moon(vec2 p) {
	return min(0.82 - length(p), length(p - vec2(0.36, 0.2)) - 0.62);
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	float d = kind == 0 ? shield(p) : moon(p);
	if (d < 0.0 || length(p) > built * 1.3) discard;
	float rough = texture(noise, p * 0.31 + 0.4).r;
	if (rough * 0.9 + 0.1 < broken) discard;
	float burn = smoothstep(0.14, 0.0, rough * 0.9 + 0.1 - broken) * step(0.02, broken);
	float edge = step(d, 0.075);
	float fresh = smoothstep(0.25, 0.0, built * 1.3 - length(p)) * step(built, 0.99);
	float run = smoothstep(0.16, 0.0, abs(p.x * 0.45 + p.y - glint));
	float body;
	float bright;
	if (kind == 0) {
		float inner = step(abs(d - 0.17), 0.022);
		float bars = max(step(abs(p.x), 0.035), step(abs(p.y - 0.2), 0.035)) * step(0.17, d);
		// Light falls from the left, so the halves differ.
		body = p.x < 0.0 ? 0.34 : 0.22;
		body += 0.1 * step(0.2, p.y);
		bright = max(edge, max(inner * 0.55, bars * 0.6));
	} else {
		body = 0.75 - 0.35 * step(0.55, texture(noise, p * 0.2).g);
		bright = edge * 0.7;
	}
	float lit = max(max(body, bright), max(fresh, burn)) + run * 0.8;
	vec3 colour = mix(mix(deep.rgb, tint.rgb, clamp(0.3 + lit, 0.0, 1.0)), core.rgb, clamp(edge * 0.75 + bright * 0.25 + run * 0.8 + fresh + burn, 0.0, 1.0));
	ALBEDO = colour * energy * lit * amount;
	ALPHA = clamp(lit * 0.95 * amount, 0.0, 0.95);
}
