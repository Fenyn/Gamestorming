// A standing sheet of light or flame that turns to the camera around its upright axis.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D ramp : source_color, repeat_disable, filter_linear;
uniform float energy = 1.5;
uniform float amount = 0.0;
uniform float age = 0.0;
uniform float rise = 1.2;
uniform float flame : hint_range(0.0, 1.0) = 0.0;
uniform float top_fade = 1.0;
uniform float shift = 0.0;
// Draws the foot in to a round end, for a flame that stands alone.
uniform float foot : hint_range(0.0, 1.0) = 0.0;
// Lays the flame over toward the way its node faces, for fire that is blown along.
uniform float lean : hint_range(0.0, 1.0) = 0.0;
uniform float additive : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 axis = vec3(0.0, 1.0, 0.0);
	if (lean > 0.0) {
		axis = normalize(mix(axis, normalize(MODEL_MATRIX[2].xyz), lean));
		side = normalize(cross(axis, INV_VIEW_MATRIX[2].xyz));
	}
	vec3 world = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + axis * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = abs(UV.x * 2.0 - 1.0);
	float slow = texture(noise, vec2(UV.x * 0.5 + shift, UV.y * 0.6 + age * rise)).r;
	float streak = texture(noise, vec2(UV.x * 1.1 + shift, UV.y * 0.12 + age * rise * 0.4)).b;
	float width = mix(1.0, pow(max(0.0, 1.0 - up), 0.6), flame) * mix(1.0, smoothstep(-0.08, 0.24, up), foot);
	float beam = pow(max(0.0, 1.0 - x / max(0.02, width)), 1.4);
	float fire = smoothstep(0.35, 0.75, beam * 0.8 + slow * 0.75 - up * 0.45);
	float light = beam * (0.45 + 0.8 * streak);
	float body = mix(light, fire, flame) * pow(max(0.0, 1.0 - up), top_fade) * smoothstep(0.0, 0.06, up);
	body = clamp(body * amount, 0.0, 1.0);
	ALBEDO = texture(ramp, vec2(clamp(body, 0.0, 1.0), 0.5)).rgb * energy * body;
	ALPHA = body * (1.0 - additive);
}
