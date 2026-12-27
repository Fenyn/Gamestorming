// Thin haze over a floor, on a few upright sheets one behind the other. It fades where it meets a wall or a bench, so no sheet
// shows an edge.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/living/air.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 colour : source_color = vec3(0.2, 0.21, 0.24);
uniform vec3 warm : source_color = vec3(0.34, 0.22, 0.13);
// Where the haze is warm: x, y, z and reach.
uniform vec4 warm_at = vec4(2.0, 0.8, 0.9, 1.8);
uniform float amount = 1.0;
uniform float thick = 0.1;
// For a room seen from all sides: the sheets stand about its middle, face the camera and end at its walls (x, z to x, z).
uniform bool turns = false;
uniform vec4 inside = vec4(0.0, 0.0, 4.0, 7.0);
varying vec3 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - room;
	if (turns) {
		vec2 middle = (inside.xy + inside.zw) * 0.5;
		vec2 side = normalize(INV_VIEW_MATRIX[0].xz);
		float back = MODEL_MATRIX[3].z - room.z - middle.y;
		at.xz = middle + side * VERTEX.x + vec2(-side.y, side.x) * back;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at + room, 1.0)).xyz;
	}
}
void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float clear = smoothstep(0.02, 0.4, VERTEX.z - v.z / v.w);
	float a = noise(vec2(at.x * 1.1 - clock * 0.03 * draught + at.z * 3.7, at.y * 2.6 + clock * 0.011));
	float b = noise(vec2(at.x * 2.7 - clock * 0.05 * draught - at.z * 5.1, at.y * 5.2 - clock * 0.017));
	float body = smoothstep(0.25, 0.9, a * 0.7 + b * 0.3);
	float low = smoothstep(0.0, 0.3, UV.y) * smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	if (turns) {
		vec2 in_by = min(at.xz - inside.xy, inside.zw - at.xz);
		low *= sqrt(smoothstep(0.0, 0.35, min(in_by.x, in_by.y)));
	}
	float near = clamp(1.0 - distance(at, warm_at.xyz) / warm_at.w, 0.0, 1.0);
	ALBEDO = mix(colour, warm, near);
	ALPHA = body * low * low * clear * thick * amount;
}
