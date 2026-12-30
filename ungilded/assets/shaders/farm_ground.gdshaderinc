// The farm's own grounds: hard pixels in the world's metres, a few flat tones each.
const float PIXELS = 32.0;

float farm_hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float farm_noise(vec2 at) {
	vec2 cell = floor(at), part = fract(at);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(farm_hash(cell), farm_hash(cell + vec2(1.0, 0.0)), part.x), mix(farm_hash(cell + vec2(0.0, 1.0)), farm_hash(cell + vec2(1.0, 1.0)), part.x), part.y);
}

vec2 farm_pixel(vec2 at) {
	return (floor(at * PIXELS) + 0.5) / PIXELS;
}
