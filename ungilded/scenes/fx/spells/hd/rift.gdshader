// A torn slit in the air that faces the camera. It is dark inside, with far lights.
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
// 0 shut, 1 open.
uniform float open = 0.0;
uniform float age = 0.0;
uniform float shift = 0.0;
uniform float lean = 0.0;

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	p.x += p.y * lean;
	float jag = (texture(noise, vec2(p.y * 0.55 + shift, 0.17)).r - 0.5) * 0.34 + (texture(noise, vec2(p.y * 1.9 + shift, 0.6)).r - 0.5) * 0.12;
	float side = p.x - jag * 0.8;
	float gape = (0.36 * (1.0 - p.y * p.y) + (texture(noise, vec2(p.y * 1.3 + shift, 0.4 + step(0.0, side) * 0.3)).r - 0.5) * 0.18 * (1.0 - abs(p.y))) * open;
	float past = abs(side) - gape;
	float tall = step(abs(p.y), 0.4 + 0.58 * smoothstep(0.0, 0.25, open));
	float inside = step(past, 0.0) * tall;
	float rim = step(abs(past), 0.045 * (1.0 - abs(p.y) * 0.8)) * tall * step(0.01, open);
	float glow = pow(clamp(1.0 - past / 0.42, 0.0, 1.0), 3.0) * step(0.0, past) * (1.0 - smoothstep(0.55, 1.0, length(p * vec2(1.0, 0.95)))) * smoothstep(0.0, 0.2, open);
	float drift = texture(noise, p * 0.4 + vec2(age * 0.1, age * 0.22) + shift).r;
	float star = step(0.985, fract(sin(dot(floor(UV * cells * 0.5 + vec2(0.0, age * 6.0)), vec2(12.98, 78.23))) * 43758.5));
	vec3 within = deep.rgb * 0.35 + tint.rgb * 0.5 * smoothstep(0.5, 0.75, drift) + core.rgb * star;
	vec3 light = core.rgb * rim * energy * 1.4 + tint.rgb * glow * energy * 0.75;
	ALBEDO = (within * inside * (1.0 - rim) + light) * amount;
	ALPHA = clamp(max(inside, rim) * 0.95 + glow * 0.12, 0.0, 0.97) * amount;
}
