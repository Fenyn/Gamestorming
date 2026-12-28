// The board while a hero studies a creature: dark and almost grey, with a stepped pool of light on the creature.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 0.28;
uniform float saturation = 0.15;
uniform vec3 tint = vec3(0.9, 0.95, 1.15);
uniform vec2 pool_at = vec2(960.0, 540.0);
uniform vec2 pool_radius = vec2(300.0, 280.0);
uniform vec3 pool_colour = vec3(0.588, 0.804, 0.922);
uniform float pool = 0.0;
// Shares of the light that lie over the board and that lift its own colours.
uniform float pool_cover = 0.5;
uniform float pool_lift = 0.6;
uniform float steps = 6.0;
uniform float cell = 4.0;

const mat4 BAYER = mat4(
	vec4(0.0, 12.0, 3.0, 15.0), vec4(8.0, 4.0, 11.0, 7.0), vec4(2.0, 14.0, 1.0, 13.0), vec4(10.0, 6.0, 9.0, 5.0));

vec3 to_srgb(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 lit = to_srgb(textureLod(screen, SCREEN_UV, 0.0).rgb);
	vec3 low = mix(vec3(dot(lit, vec3(0.299, 0.587, 0.114))), lit, saturation) * brightness * tint;
	vec3 c = mix(lit, low, dark);
	ivec2 at = ivec2(floor(place / cell));
	vec2 middle = (vec2(at) + 0.5) * cell;
	float near = clamp(1.0 - length((middle - pool_at) / pool_radius), 0.0, 1.0);
	float threshold = (BAYER[at.x & 3][at.y & 3] + 0.5) / 16.0;
	float light = floor(near * pool * steps + threshold) / steps;
	c = mix(c, pool_colour, clamp(light * pool_cover, 0.0, 1.0)) + lit * pool_colour * light * pool_lift;
	COLOR = vec4(to_linear(clamp(c, 0.0, 1.0)), 1.0);
}
