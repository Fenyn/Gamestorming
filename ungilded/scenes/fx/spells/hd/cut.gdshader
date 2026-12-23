// The path of a weapon: a crescent, or a straight line, drawn on a pixel grid and facing the camera.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 deep : source_color = vec4(0.1, 0.1, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(0.3, 0.5, 1.0, 1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.4;
uniform float cells = 72.0;
uniform float camera_pull = 0.0;
// Which way the middle of the crescent points, or which way the line runs.
uniform float tilt = 0.0;
// -1 swings it the other way.
uniform float flip = 1.0;
uniform float straight = 0.0;
// Thickness as a share of the drawing.
uniform float width = 0.34;
uniform float reach = 1.35;
// The drawn part runs from tail to head.
uniform float head = 0.0;
uniform float tail = 0.0;
// Metres the crescent is moved back along its middle, so it crosses its origin.
uniform float through = 0.0;
// 1 turns the drawing with the blow (the node's +z), 2 only mirrors it when the blow comes from the right.
uniform int follow = 0;
// Metres to the side and up as the camera sees it, whichever way the node is turned.
uniform vec2 slide = vec2(0.0);
varying flat float turned;
varying flat float swung;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	turned = tilt;
	swung = flip;
	if (follow > 0) {
		vec2 way = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[2].xyz), 0.0)).xy;
		if (follow == 1) {
			turned = tilt + atan(way.y, way.x);
		} else if (way.x < -0.01) {
			turned = 3.14159 - tilt;
			swung = -flip;
		}
	}
	VERTEX = vec3((VERTEX.xy - vec2(cos(turned), sin(turned)) * through) * size + slide, 0.0);
}

void fragment() {
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	p.y = -p.y;
	vec2 ahead = vec2(cos(turned), sin(turned));
	vec2 q = vec2(dot(p, ahead), dot(p, vec2(-ahead.y, ahead.x)) * swung);
	float along;
	float depth;
	if (straight > 0.5) {
		along = q.x * 0.5 + 0.5;
		depth = abs(q.y);
	} else {
		along = atan(q.y, q.x) / (2.0 * reach) + 0.5;
		depth = 0.94 - length(q);
	}
	float place = (along - tail) / max(0.001, head - tail);
	float drawn = step(0.0, place) * step(place, 1.0) * step(tail + 0.001, head);
	place = clamp(place, 0.0, 1.0);
	// Thick just behind the leading point, thin at the end that follows.
	float body = straight > 0.5 ? pow(sin(place * 3.14159), 0.55) : pow(place, 0.85) * (1.0 - smoothstep(0.82, 1.0, place));
	float thick = width * body * min(1.0, (head - tail) * 1.8);
	// The inner side is torn into streaks that run along the path.
	float streak = texture(noise, vec2(along * 0.35 + tilt, depth * 2.6)).r;
	float torn = thick * mix(1.0, smoothstep(0.25, 0.6, streak), straight > 0.5 ? 0.0 : 0.6);
	float inside = step(0.0, depth) * step(depth, torn) * drawn;
	float mid = step(depth, torn * 0.68);
	float hot = step(depth, thick * 0.34);
	vec3 colour = mix(deep.rgb, tint.rgb, mid);
	colour = mix(colour, core.rgb, hot);
	ALBEDO = colour * energy * inside;
	ALPHA = inside * 0.95;
}
