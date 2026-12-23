// A tradition's sign on the floor, drawn round its circle on the floor's own pixel grid.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 2.0;
uniform float amount = 0.0;
// 0 arcane: an eight-point star, one point for each school of magic. 1 divine: a sun. 2 occult: an eye. 3 primal: a three-part knot.
// Floor patterns: 4 squares, 5 spiral arms, 6 linked circles, 7 zigzag rings, 8 broken rays, 9 petals, 10 hexagons, 11 ripples, 12 a clock, 13 a seven-point star.
uniform int kind = 0;
// The share of the lines already drawn.
uniform float draw = 1.0;
// The share burnt away again.
uniform float wear = 0.0;
// Metres across at scale 1. The grid and the line width stay the same size at any scale.
uniform float across = 2.0;
varying float metres;
// The second ring and its strokes, for a sign large enough to hold them.
uniform bool border = true;
// The outer ring.
uniform bool rim = true;
// It stands up and faces the camera, moved this far towards it.
uniform bool face_camera = false;
uniform float camera_pull = 0.0;
// The clock's hand, in turns, and how far a pattern has turned.
uniform float hand = 0.0;
uniform float spin = 0.0;
uniform float shift = 0.0;
uniform float fill_share = 0.045;
uniform float cover : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	metres = across * length(MODEL_MATRIX[0].xyz);
	if (face_camera) {
		vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		centre.xyz += normalize(-centre.xyz) * camera_pull;
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
		VERTEX = vec3((UV.x - 0.5) * metres, (0.5 - UV.y) * metres, 0.0);
	}
}

float stroke(float distance_to, float width) {
	return step(distance_to, width);
}

float chord(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

vec2 spot(float turn, float reach) {
	return vec2(sin(turn), cos(turn)) * reach;
}

float sign_of(vec2 p, float w) {
	float r = length(p);
	float angle = atan(p.x, p.y);
	float lines = 0.0;
	if (kind == 0) {
		for (int i = 0; i < 8; i++) {
			float t = float(i) * TAU / 8.0;
			lines = max(lines, stroke(chord(p, spot(t, 0.7), spot(t + TAU * 3.0 / 8.0, 0.7)), w * 0.75));
			lines = max(lines, stroke(abs(length(p - spot(t, 0.7)) - 0.075), w * 0.8));
		}
	} else if (kind == 1) {
		lines = stroke(abs(r - 0.32), w);
		float ray = abs(fract(angle / TAU * 12.0 + 0.5) - 0.5) / 12.0 * TAU * r;
		float reach = mod(floor(angle / TAU * 12.0 + 0.5), 2.0) == 0.0 ? 0.72 : 0.55;
		lines = max(lines, step(ray, w * 1.3 * (reach + 0.08 - r) / reach) * step(0.4, r) * step(r, reach));
	} else if (kind == 2) {
		float lid = max(length(p - vec2(0.0, 0.42)), length(p + vec2(0.0, 0.42)));
		lines = max(stroke(abs(lid - 0.8), w), stroke(abs(r - 0.2), w));
		lines = max(lines, step(r, 0.075));
		for (int i = 0; i < 3; i++) {
			float t = float(i) * TAU / 3.0;
			lines = max(lines, stroke(chord(p, spot(t, 0.74), spot(t + TAU / 3.0, 0.74)), w * 0.8) * step(0.8, lid));
		}
	} else if (kind == 4) {
		vec2 q = abs(p);
		vec2 d = abs(vec2(p.x + p.y, p.x - p.y)) * 0.7071;
		lines = max(stroke(abs(max(q.x, q.y) - 0.64), w), stroke(abs(max(d.x, d.y) - 0.62), w * 0.7));
		lines = max(lines, stroke(abs(max(q.x, q.y) - 0.3), w * 0.8));
		lines = max(lines, stroke(abs(max(abs(q.x - 0.64), abs(q.y - 0.64)) - 0.09), w * 0.8));
	} else if (kind == 5) {
		float arm = fract(angle / TAU * 3.0 + log(max(r, 0.02)) * 0.85);
		float body = abs(arm - 0.5) * 2.0;
		float dust = texture(noise, p * 0.9 + shift).r;
		lines = step(body, 0.2 + 0.18 * (1.0 - r)) * step(r, 0.95) * step(0.12, r) * step(0.34 + r * 0.14, dust);
		lines = max(lines, step(0.72, dust) * step(r, 0.9) * step(body, 0.75));
		lines = max(lines, step(r, 0.1));
	} else if (kind == 6) {
		for (int i = 0; i < 4; i++) {
			vec2 c = spot(float(i) * TAU / 4.0, 0.42);
			lines = max(lines, stroke(abs(length(p - c) - 0.48), w));
			lines = max(lines, stroke(abs(length(p - c * 1.0) - 0.14), w * 0.7));
		}
	} else if (kind == 7) {
		float saw = abs(fract(angle / TAU * 14.0) - 0.5) * 2.0;
		lines = stroke(abs(r - 0.7 - saw * 0.22), w * 1.9);
		saw = abs(fract(angle / TAU * 9.0 + 0.3) - 0.5) * 2.0;
		lines = max(lines, stroke(abs(r - 0.36 - saw * 0.14), w * 1.4));
	} else if (kind == 8) {
		float at = angle / TAU * 22.0;
		float roll = fract(sin((mod(floor(at), 22.0) + shift * 31.0) * 57.3) * 4375.5);
		float middle = abs(fract(at) - 0.5) / 22.0 * TAU * r;
		float far = 0.5 + roll * 0.48;
		lines = step(middle, w * 1.9 * clamp((far - r) * 4.0, 0.0, 1.0)) * step(0.26 + roll * 0.16, r) * step(r, far);
	} else if (kind == 9) {
		float leaf = abs(cos(angle * 3.0));
		float far = 0.34 + 0.56 * pow(leaf, 0.7);
		float thick = w * mix(3.4, 1.2, leaf);
		lines = stroke(abs(r - far), thick);
		leaf = abs(sin(angle * 3.0));
		lines = max(lines, stroke(abs(r - 0.2 - 0.34 * pow(leaf, 0.7)), w * mix(2.4, 1.0, leaf)));
		lines = max(lines, stroke(abs(r - 0.12), w * 0.8));
	} else if (kind == 10) {
		vec2 g = p * 3.4 + shift * 3.0;
		vec2 s = vec2(1.0, 1.7320508);
		vec4 c = floor(vec4(g, g - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
		vec4 h = vec4(g - c.xy * s, g - (c.zw + 0.5) * s);
		vec4 near = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, c.xy) : vec4(h.zw, c.zw + 0.5);
		vec2 a = abs(near.xy);
		float edge = 0.5 - max(a.x, dot(a, vec2(0.5, 0.8660254)));
		float roll = fract(sin(dot(near.zw, vec2(12.9898, 78.233))) * 43758.5);
		float there = step(length(g - near.xy - shift * 3.0) / 3.4, 0.5 + roll * 0.36);
		lines = max(step(edge, 0.09) * step(0.02, edge), step(0.62, roll) * step(edge, 0.3) * step(0.2, edge)) * there;
	} else if (kind == 11) {
		for (int i = 0; i < 5; i++) {
			float t = float(i) * 2.39996 + shift * TAU;
			vec2 c = spot(t, 0.26 + 0.1 * float(i));
			float far = 0.34 - 0.045 * float(i);
			float d = length(p - c);
			lines = max(lines, stroke(abs(d - far), w) + stroke(abs(d - far * 0.62), w * 0.8) + stroke(abs(d - far * 0.28), w * 0.7));
		}
	} else if (kind == 12) {
		float tick = abs(fract(angle / TAU * 12.0 + 0.5) - 0.5) / 12.0 * TAU * r;
		float big = step(mod(floor(angle / TAU * 12.0 + 0.5), 3.0), 0.5);
		lines = step(tick, w * mix(1.1, 2.0, big)) * step(mix(0.68, 0.58, big), r) * step(r, 0.78);
		lines = max(lines, stroke(chord(p, vec2(0.0), spot(hand * TAU, 0.64)), w * 1.2));
		lines = max(lines, stroke(chord(p, vec2(0.0), spot(hand * TAU / 12.0 + shift * TAU, 0.42)), w * 1.9));
		lines = max(lines, step(r, 0.07));
		// The time the long hand has just swept.
		float behind = fract(sign(spin + 0.001) * (hand - angle / TAU));
		lines = max(lines, 0.3 * step(behind, 0.2) * step(r, 0.56) * step(0.1, r));
	} else if (kind == 13) {
		for (int i = 0; i < 7; i++) {
			float t = float(i) * TAU / 7.0;
			lines = max(lines, stroke(chord(p, spot(t, 0.82), spot(t + TAU * 3.0 / 7.0, 0.82)), w * 0.8));
		}
		lines = max(lines, stroke(abs(r - 0.2), w));
	} else {
		for (int i = 0; i < 3; i++) {
			vec2 c = spot(float(i) * TAU / 3.0, 0.32);
			lines = max(lines, stroke(abs(length(p - c) - 0.36), w));
			lines = max(lines, stroke(chord(p, spot(float(i) * TAU / 3.0 + PI, 0.12), spot(float(i) * TAU / 3.0 + PI, 0.7)), w * 0.7));
		}
	}
	return lines;
}

void fragment() {
	float cells = metres * 32.0;
	vec2 p = (floor(UV * cells) + 0.5) / cells * 2.0 - 1.0;
	float r = length(p);
	float w = max(0.056 / metres, 1.0 / cells);
	float around = fract(atan(p.x, p.y) / TAU + 1.0);
	float turned = kind == 12 ? 0.0 : spin * TAU;
	p = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * p;
	float rings = max(stroke(abs(r - 0.93), w) * float(rim), border ? stroke(abs(r - 0.83), w * 0.7) : 0.0);
	// Short strokes between the two rings.
	float ticks = step(abs(r - 0.88), 0.045) * step(abs(fract(around * 24.0) - 0.5), 0.12) * float(border);
	float lines = max(rings, max(ticks, sign_of(p, w)));
	float drawn = step(around, draw);
	float rough = texture(noise, p * 0.7 + 0.21).r;
	float kept = step(wear, rough * 0.8 + 0.15);
	float lead = smoothstep(0.12, 0.0, draw - around) * step(draw, 0.999);
	float lit = lines * drawn * kept * amount;
	// A faint fill ties the lines together.
	float fill = step(r, 0.93) * drawn * kept * amount * fill_share;
	ALBEDO = mix(tint.rgb, core.rgb, clamp(0.08 + lead + rings * 0.12, 0.0, 1.0)) * energy * (lit + lead * lit) + tint.rgb * fill * energy;
	ALPHA = clamp(lit + fill, 0.0, 1.0) * cover;
}
