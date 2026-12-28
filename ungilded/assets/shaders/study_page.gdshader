// The page of a study, from its own viewports, as light and below paper_row as paper: uncovered from below, broken into blocks, torn in two, or turned red.
shader_type canvas_item;
render_mode unshaded;

uniform vec2 page_size = vec2(640.0, 440.0);
uniform float margin = 48.0;
uniform sampler2D paper : filter_linear, repeat_disable;
uniform float paper_row = 1000000.0;
// The page shows from this row down.
uniform float sweep = -1000000.0;
uniform float broken : hint_range(0.0, 1.0) = 0.0;
uniform float block = 10.0;
uniform float torn = 0.0;
uniform float red : hint_range(0.0, 1.0) = 0.0;
uniform vec3 red_colour = vec3(0.925, 0.329, 0.275);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float shimmer : hint_range(0.0, 1.0) = 0.12;

vec3 to_srgb(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float tear(float y) {
	float row = floor(y / 12.0);
	return page_size.x * 0.5 + (noise(vec2(row, 3.0)) - 0.5) * 36.0;
}

void fragment() {
	vec2 at = UV * (page_size + 2.0 * margin) - margin;
	vec2 p = at;
	bool gone = false;
	if (torn > 0.0) {
		vec2 left = at - vec2(-1.0, 0.45) * torn;
		vec2 right = at - vec2(1.0, -0.45) * torn;
		bool in_left = left.x < tear(left.y);
		bool in_right = right.x >= tear(right.y);
		p = in_left ? left : right;
		gone = !in_left && !in_right;
	}
	gone = gone || any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, page_size)) || p.y < sweep;
	gone = gone || noise(floor(p / block) + 7.0) < broken;
	// The viewport holds colour already multiplied by its cover.
	vec4 ink = texture(TEXTURE, p / page_size);
	vec3 colour = to_srgb(ink.rgb) / max(ink.a, 0.001);
	float light = dot(colour, vec3(0.299, 0.587, 0.114));
	colour = mix(colour, red_colour * (0.25 + light), red);
	float wave = 1.0 - shimmer * step(0.5, fract(p.y * 0.02 - TIME * 0.35));
	float cover = ink.a * wave;
	if (p.y >= paper_row) {
		vec4 sheet = texture(paper, p / page_size);
		colour = sheet.rgb / max(sheet.a, 0.001);
		cover = sheet.a;
	}
	COLOR = vec4(to_linear(clamp(colour, 0.0, 1.0)), gone ? 0.0 : cover * strength);
}
