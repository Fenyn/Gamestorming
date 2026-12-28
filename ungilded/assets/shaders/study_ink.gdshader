// A sprite as an ink drawing on paper: dark lines and three brown washes from its own tones.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D page : filter_nearest, repeat_disable;
uniform vec4 sheet = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 pixels = vec2(64.0, 64.0);
uniform bool flip = false;
uniform float tone_step = 0.102;
uniform vec3 line_ink = vec3(0.208, 0.145, 0.102);
uniform vec3 dark_ink = vec3(0.482, 0.365, 0.267);
uniform vec3 mid_ink = vec3(0.635, 0.514, 0.388);
uniform vec3 light_ink = vec3(0.784, 0.678, 0.541);

vec4 at(sampler2D drawn, vec2 p) {
	if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, pixels))) {
		return vec4(0.0);
	}
	if (flip) {
		p.x = pixels.x - 1.0 - p.x;
	}
	return textureLod(drawn, (sheet.zw + (p + 0.5) / pixels) / sheet.xy, 0.0);
}

float tone(vec4 c) {
	return dot(c.rgb, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 p = floor(UV * pixels);
	vec4 body = at(page, p);
	if (body.a < 0.5) {
		discard;
	}
	vec4 right = at(page, p + vec2(1.0, 0.0));
	vec4 below = at(page, p + vec2(0.0, 1.0));
	float least = min(min(right.a, below.a), min(at(page, p - vec2(1.0, 0.0)).a, at(page, p - vec2(0.0, 1.0)).a));
	bool line = least < 0.5 || tone(body) - tone(below) > tone_step * 1.6;
	float t = tone(body);
	vec3 wash = t < 0.22 ? dark_ink : t < 0.42 ? mid_ink : light_ink;
	COLOR = vec4(line ? line_ink : wash, 1.0);
}
