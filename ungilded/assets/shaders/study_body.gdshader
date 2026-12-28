// A sprite redrawn over the darkened board from the lit picture, with its own lines in chalk. With no shade and no
// lines it only gives the sprite its light back.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform sampler2D page : filter_nearest, repeat_disable;
// Columns and rows of the page, and the cell now drawn.
uniform vec4 sheet = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec2 pixels = vec2(64.0, 64.0);
uniform float margin = 3.0;
uniform bool flip = false;

uniform vec3 shade_colour = vec3(0.063, 0.094, 0.149);
uniform float shade : hint_range(0.0, 1.0) = 0.0;
uniform vec3 line_colour = vec3(0.839, 0.925, 0.965);
uniform float lines : hint_range(0.0, 1.0) = 0.0;
// Lines show from this row of the page down.
uniform float line_row = 0.0;
uniform float tone_step = 0.102;
uniform float halo : hint_range(0.0, 1.0) = 0.0;
uniform vec3 band_colour = vec3(0.925, 0.98, 1.0);
uniform float band : hint_range(0.0, 1.0) = 0.0;
// Share of the outline's blocks that are gone.
uniform float broken : hint_range(0.0, 1.0) = 0.0;
uniform float block = 4.0;
uniform vec3 flash_colour = vec3(0.925, 0.329, 0.275);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float shimmer : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
// The body is gone from this row of the page down.
uniform float cut_row = 1000000.0;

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
	vec2 p = floor(UV * (pixels + 2.0 * margin)) - margin;
	vec4 body = at(page, p);
	vec4 right = at(page, p + vec2(1.0, 0.0));
	vec4 below = at(page, p + vec2(0.0, 1.0));
	float least = min(min(right.a, below.a), min(at(page, p - vec2(1.0, 0.0)).a, at(page, p - vec2(0.0, 1.0)).a));
	float most = max(max(right.a, below.a), max(at(page, p - vec2(1.0, 0.0)).a, at(page, p - vec2(0.0, 1.0)).a));
	bool shown = p.y >= line_row && noise(floor(p / block) + 7.0) >= broken;
	float strength = lines * (1.0 - shimmer * 0.35 * step(0.5, fract(p.y * 0.07 - clock * 0.9 + noise(floor(p / 3.0)) * 0.35)));
	if (p.y >= cut_row) {
		COLOR = vec4(0.0);
	} else if (body.a < 0.5) {
		// Two rings of light outside the outline.
		float outer = max(max(at(page, p + vec2(2.0, 0.0)).a, at(page, p - vec2(2.0, 0.0)).a),
			max(at(page, p + vec2(0.0, 2.0)).a, at(page, p - vec2(0.0, 2.0)).a));
		float ring = most > 0.5 ? 0.6 : outer > 0.5 ? 0.25 : 0.0;
		COLOR = vec4(to_linear(line_colour), shown ? ring * halo : 0.0);
	} else {
		vec3 c = mix(to_srgb(textureLod(screen, SCREEN_UV, 0.0).rgb), shade_colour, shade);
		c = mix(c, flash_colour, flash);
		bool edge = least < 0.5;
		bool inner = tone(body) - tone(right) > tone_step || tone(body) - tone(below) > tone_step;
		if (shown && (edge || inner)) {
			c = mix(c, line_colour, strength * (edge ? 1.0 : 0.8));
		}
		float off = abs(p.y - line_row);
		c = mix(c, band_colour, band * (off < 1.0 ? 0.9 : off < 2.5 ? 0.5 : off < 4.5 ? 0.22 : 0.0));
		COLOR = vec4(to_linear(clamp(c, 0.0, 1.0)), 1.0);
	}
}
