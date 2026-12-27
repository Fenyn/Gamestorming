// The thread of smoke over a candle. It starts at the tip of its flame, wherever the flame has moved it: thin and straight first, then
// it bends with the draught and curls. More comes off when the flame gutters. Hard cells at the art's pixel size, stepped thickness.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform vec3 colour : source_color = vec3(0.62, 0.56, 0.52);
uniform float amount = 1.0;
// The same flames as in flame.gdshader.
uniform vec4 wick[8];
// The sheet in metres. Its foot is at the foot of the flame, and it turns about the wick to face the camera.
uniform vec2 sheet = vec2(0.6, 0.9);
uniform float cell_size = 0.0115;
// Metres a second the smoke climbs.
uniform float climb = 0.17;
instance uniform float flame = 0.0;
instance uniform float share = 1.0;
varying flat vec3 side;
varying flat vec4 own;
void vertex() {
	own = wick[int(flame + 0.5)];
	side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 to_eye = vec3(-side.z, 0.0, side.x);
	// How far the tip has gone toward the camera or away: the foot of the thread goes with it.
	float near = dot(flame_move(own, flame, clock, 1.0), to_eye) * UV.y;
	vec3 p = room + vec3(own.x, own.z, own.y) + side * (UV.x - 0.5) * sheet.x + to_eye * near + vec3(0.0, (1.0 - UV.y) * sheet.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	vec2 at = vec2((UV.x - 0.5) * sheet.x, (1.0 - UV.y) * sheet.y);
	at = (floor(at / cell_size) + 0.5) * cell_size;
	vec3 tip = flame_move(own, flame, clock, 1.0);
	float h = at.y - own.w - tip.y;
	// The lowest cell lies in the flame's tip, so no gap can show.
	if (h < -cell_size) discard;
	h = max(h, 0.0);
	// When the smoke at this height left the tip, and where the tip was then.
	float left = clock - h / climb;
	float root = mix(dot(tip, side), dot(flame_move(own, flame, left, 1.0), side), smoothstep(0.0, 0.06, h) * 0.4);
	float free = h * h / (h + 0.16);
	float lean = free * (0.4 * gust(vec3(own.x, 0.0, 0.0), clock - h * 1.5) * draught - 0.05) * dot(vec3(0.96, 0.0, -0.28), side);
	float curls = free * (0.16 * sin(left * 1.1 + flame * 2.0) + 0.1 * sin(left * 2.3 + h * 5.0 + flame));
	float wide = 0.0065 + 0.05 * free;
	float off = abs(at.x - root - lean - curls) / wide;
	float off2 = abs(at.x - root - lean - curls * 0.35 - 0.03 * free * sin(left * 1.7)) / wide;
	float thread = max(smoothstep(1.0, 0.2, off), 0.6 * smoothstep(1.0, 0.2, off2));
	float puff = 0.4 + 0.6 * noise(vec2(left * 0.9, flame * 7.0)) + 1.6 * flame_gutter(flame, left);
	puff = mix(max(puff, 0.85), puff, smoothstep(0.02, 0.14, h));
	// Thicker where it leaves the flame.
	float fade = (1.0 + 0.8 * smoothstep(0.07, 0.0, h)) * smoothstep(sheet.y - own.w, (sheet.y - own.w) * 0.25, h);
	float a = thread * puff * fade * amount * share * 0.3;
	ALBEDO = colour;
	ALPHA = clamp(floor(a * 24.0 + 0.35) / 24.0, 0.0, 0.5);
}
