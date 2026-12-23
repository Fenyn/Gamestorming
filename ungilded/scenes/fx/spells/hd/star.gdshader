// A flat hard-edged star of uneven points that faces the camera: the instant of a blow.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float amount = 0.0;
uniform float cells = 72.0;
uniform float camera_pull = 0.0;
// Metres to the side and up as the camera sees it.
uniform vec2 slide = vec2(0.0);

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(VERTEX.xy * size + slide, 0.0);
}
uniform float points = 11.0;
uniform float shift = 0.0;
// It hollows out from the middle.
uniform float hollow = 0.0;

float reach_of(float angle, float add) {
	float at = angle / TAU * points;
	float which = floor(at);
	float roll = fract(sin((mod(which, points) + shift * 13.0) * 91.7) * 4375.5);
	float side = abs(fract(at) - 0.5) * 2.0;
	return mix(0.34, 0.55 + roll * 0.43, pow(1.0 - side, 1.7)) + add;
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x) + PI;
	float edge = reach_of(angle, 0.0);
	float outer = step(r, edge);
	float mid_band = step(r, edge * 0.8);
	float inner = step(r, edge * 0.55);
	float gone = step(r, edge * hollow);
	vec3 colour = mix(deep.rgb, tint.rgb, mid_band);
	colour = mix(colour, core.rgb, inner);
	float body = outer * (1.0 - gone) * amount;
	ALBEDO = colour * energy * body;
	ALPHA = body * 0.92;
}
