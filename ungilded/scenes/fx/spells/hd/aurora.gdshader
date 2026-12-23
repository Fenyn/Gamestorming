// A hanging curtain of light that sways. UV.x runs along it, UV.y from the top to the floor.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
uniform float age = 0.0;
uniform float across = 2.4;
uniform float shift = 0.0;
uniform vec4 second : source_color = vec4(0.5, 1.0, 0.8, 1.0);

void vertex() {
	float x = VERTEX.x;
	VERTEX.z += (sin(x * 2.6 + age * 3.0 + shift * 9.0) * 0.2 + sin(x * 5.3 - age * 2.1 + shift * 5.0) * 0.08) * (1.2 - UV.y * 0.5);
}

void fragment() {
	vec2 cells = vec2(across * 34.0, 70.0);
	vec2 p = (floor(UV * cells) + 0.5) / cells;
	float ray = texture(noise, vec2(p.x * across * 0.55 + shift + age * 0.03, 0.2)).r;
	float fine = texture(noise, vec2(p.x * across * 2.2 + shift - age * 0.05, 0.7)).r;
	float foot = 0.9 - ray * 0.3;
	float up = clamp((foot - p.y) / foot, 0.0, 1.0);
	float body = step(p.y, foot) * pow(1.0 - up, 1.5) * (0.35 + 0.95 * ray) * (0.7 + 0.6 * step(0.52, fine));
	float hem = step(abs(p.y - foot), 0.022) * 0.9;
	float ends = smoothstep(0.0, 0.18, min(p.x, 1.0 - p.x));
	float lit = (body + hem) * ends * amount;
	vec3 colour = mix(tint.rgb, second.rgb, smoothstep(0.15, 0.75, up + ray * 0.25 - 0.1));
	ALBEDO = mix(colour, core.rgb, clamp(hem + body * 0.25, 0.0, 1.0)) * energy * lit;
	ALPHA = clamp(lit * 0.3, 0.0, 0.8);
}
