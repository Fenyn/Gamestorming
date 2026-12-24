shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 body_color : source_color = vec4(0.05, 0.12, 0.08, 0.85);
uniform vec4 rim_color : source_color = vec4(0.4, 0.7, 0.2, 1.0);
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform bool oil = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float radius = length(p);
	float boundary = 0.79 + sin(angle * 5.0 + 0.5) * 0.065 + sin(angle * 9.0) * 0.035;
	if (oil) {
		float first = length((p - vec2(-0.17, 0.06)) / vec2(0.77, 0.56));
		float second = length((p - vec2(0.39, 0.20)) / vec2(0.48, 0.40));
		float third = length((p - vec2(-0.12, -0.44)) / vec2(0.38, 0.43));
		radius = min(first, min(second, third)) * 0.79;
		boundary = 0.79 + sin(p.x * 13.0 + p.y * 7.0) * 0.015;
	}
	float edge = 1.0 - smoothstep(boundary - 0.035, boundary, radius);
	float rim = smoothstep(boundary - 0.10, boundary - 0.04, radius) * edge;
	float ripple = pow(0.5 + 0.5 * sin(radius * 33.0 - age * 13.0 + sin(angle * 3.0)), 12.0);
	float patches = smoothstep(0.35, 0.65, sin(p.x * 9.0 + p.y * 6.0 + age * 2.0));
	float glint = ripple * patches * (oil ? 0.58 : 0.48);
	if (oil) {
		glint = 0.0;
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			float x = p.x + 0.37 - k * 0.30;
			float y = p.y + 0.31 - k * 0.27 - sin(p.x * 4.0 + age * 2.0 + k) * 0.11;
			float streak = exp(-x*x*(12.0 + k*7.0) - y*y*420.0);
			glint += streak * (0.52 + k * 0.08) + pow(streak, 4.0) * 0.18;
		}
	}
	float edge_catch = oil ? smoothstep(-0.15, 0.7, sin(angle * 3.0 + 0.8)) * 0.46 : 0.65;
	float reflection = oil ? clamp(rim * edge_catch + glint, 0.0, 0.86) : rim * 0.65 + glint;
	vec3 color = mix(body_color.rgb, rim_color.rgb, reflection);
	ALBEDO = color;
	EMISSION = oil ? vec3(0.0) : rim_color.rgb * (rim * 0.1 + glint * 0.25);
	ALPHA = edge * body_color.a * (1.0 - smoothstep(0.62, 1.0, age));
}
