// The fine powder in a fall of dust: a faint breath under the boards that spreads, stops and thins away.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform float began = -1000.0;
uniform float amount = 1.0;
uniform float beam_open = 1.0;
uniform vec3 colour : source_color = vec3(0.5, 0.4, 0.3);
// The sheet in metres. Its top is at the boards.
uniform vec2 sheet = vec2(0.7, 1.5);
uniform float cell_size = 0.0115;
void fragment() {
	float age = clock - began;
	if (age < 0.0 || age > 13.0) discard;
	vec2 at = vec2((UV.x - 0.5) * sheet.x, UV.y * sheet.y);
	at = (floor(at / cell_size) + 0.5) * cell_size;
	float front = 0.6 * (1.0 - exp(-age / 3.0));
	float tail = max(0.0, 0.03 * (age - 3.0));
	float wide = 0.09 + 0.2 * at.y + 0.018 * age;
	float bend = 0.05 * sin(at.y * 4.0 - clock * 0.7) * at.y + 0.012 * at.y * age * draught;
	float body = smoothstep(1.0, 0.0, abs(at.x - bend) / wide);
	float clots = noise(vec2((at.x - bend) * 9.0, (at.y - front) * 7.0)) * 0.7 + noise(vec2(at.x * 19.0, (at.y - front) * 17.0)) * 0.5;
	float here = smoothstep(front, front - 0.25, at.y) * smoothstep(tail - 0.35, tail + 0.05, at.y) * smoothstep(sheet.y, sheet.y * 0.4, at.y);
	float a = body * here * smoothstep(0.25, 0.95, clots) * smoothstep(13.0, 5.0, age) * smoothstep(0.0, 2.0, age);
	ALBEDO = colour * amount * mix(0.6, 1.0, beam_open) * floor(a * 9.0 + 0.4) / 9.0;
}
