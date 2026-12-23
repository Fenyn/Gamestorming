// Half a hexagon barrier drawn as a round picture that faces the camera.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
// How far up the plates have closed, 0 to 1.
uniform float built = 1.0;
// A band of light that crosses the plates.
uniform float sweep = -1.0;
uniform float broken : hint_range(0.0, 1.1) = 0.0;
uniform float cells = 64.0;
uniform float camera_pull = 0.6;
uniform float plates = 3.2;
uniform float fill = 0.14;
// 0 is a smooth bubble without plates.
uniform float lines : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(VERTEX.xy * size, 0.0);
}

vec4 hexagon(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	return dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, c.xy) : vec4(h.zw, c.zw + 0.5);
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	if (r > 1.0) discard;
	float depth = sqrt(1.0 - r * r);
	vec2 skin = p * (1.0 + (1.0 - depth) * 0.7) * plates;
	vec4 h = hexagon(skin);
	vec2 a = abs(h.xy);
	float to_edge = 0.5 - max(a.x, dot(a, vec2(0.5, 0.8660254)));
	vec2 middle = (skin - h.xy) / plates;
	float roll = texture(noise, h.zw * 0.173 + 0.11).r;
	float up = middle.y * 0.5 + 0.5;
	float there = step(up + (roll - 0.5) * 0.25, built * 1.35 - 0.1) * step(broken, roll * 0.9 + 0.1);
	float line = step(to_edge, 0.055) * lines;
	// The bubble carries two window glints.
	line += (1.0 - lines) * step(abs(length(p - vec2(-0.12, 0.1)) - 0.68), 0.035) * step(0.35, dot(normalize(p + 0.001), normalize(vec2(-1.0, 1.0))) - 0.45);
	float rim = smoothstep(0.72, 1.0, r);
	float cross_light = smoothstep(0.3, 0.0, abs(up - sweep));
	float fresh = smoothstep(0.22, 0.0, abs(up - built * 1.35 + 0.1)) * step(built, 0.99);
	float lit = (line * (0.5 + rim * 0.5) + step(0.955, r) + fill * (0.35 + rim * 1.4) + (cross_light + fresh) * (0.35 + line * 0.6)) * there;
	float glow = clamp(cross_light * 0.7 + fresh + step(0.955, r) * 0.45 + line * rim * 0.3, 0.0, 1.0);
	lit *= amount;
	ALBEDO = mix(mix(deep.rgb, tint.rgb, clamp(0.4 + lit, 0.0, 1.0)), core.rgb, glow) * energy * lit;
	ALPHA = clamp(lit * 0.75, 0.0, 0.9);
}
