// The sign over a machine that draws power and gets none: a lightning bolt struck through inside a
// ring, amber on a dark disc, its glyph blinking `blink_hz` times a second. Drawn on a 1 x 1 quad
// that faces the camera, centred across on the instance's origin (Looks puts that just over the
// machine's top). Its bottom edge stands `gap_px` over the highest point on screen of the origin
// and of a box top INSTANCE_CUSTOM.w metres under it reaching .y and .z metres either side across
// x and z (the machine's top), so from below, level or above the disc never covers it. Its side is
// `size_m` metres or `size_px` pixels, whichever is larger, so it keeps a readable size from close
// up to far off. It is drawn INSTANCE_CUSTOM.x metres nearer the camera along the view, which keeps
// its place on screen: that is the reach of its own machine from the origin, so no part of the
// machine hides it, while things nearer still do. It writes depth where the disc is, so of two
// signs that overlap on screen the nearer covers the other whichever draws first. It fades out
// between `fade_near` and `fade_far` metres. Pixel sizes are for a 1080-line screen; other heights
// scale them.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec4 tint : source_color = vec4(1.0, 0.66, 0.1, 1.0);
uniform vec4 plate : source_color = vec4(0.07, 0.05, 0.03, 1.0);
uniform float energy = 1.4;
uniform float plate_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float size_m = 0.55;
uniform float size_px = 30.0;
uniform float gap_px = 4.0;
uniform float fade_near = 75.0;
uniform float fade_far = 90.0;
uniform float blink_hz = 1.0;
// The share of each blink the glyph is lit, and its brightness between.
uniform float lit_share : hint_range(0.0, 1.0) = 0.6;
uniform float dim : hint_range(0.0, 1.0) = 0.2;
// 1 holds the glyph lit, for still pictures.
uniform float hold_lit : hint_range(0.0, 1.0) = 0.0;
// Never drawn nearer the camera than this, in metres.
uniform float near_limit = 0.3;

varying float v_fade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 anchor = (VIEW_MATRIX * vec4(origin, 1.0)).xyz;
	float dist = length(anchor);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float depth = ortho ? 1.0 : max(-anchor.z, 0.001);
	// Metres a pixel spans at the sign. The renderer flips the projection's y, so [1][1] is negative.
	float m_per_px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * 1080.0);
	float side = max(size_m, size_px * m_per_px);
	// Height on screen as view y over depth; a corner behind the near limit is off screen.
	float rise = ortho ? anchor.y : anchor.y / depth;
	for (int i = 0; i < 4; i++) {
		vec2 across = vec2(i % 2 == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0) * INSTANCE_CUSTOM.yz;
		vec3 c = (VIEW_MATRIX * vec4(origin + vec3(across.x, -INSTANCE_CUSTOM.w, across.y), 1.0)).xyz;
		if (ortho) {
			rise = max(rise, c.y);
		} else if (-c.z > near_limit) {
			rise = max(rise, c.y / -c.z);
		}
	}
	float bottom = rise * depth + gap_px * m_per_px;
	vec3 p = vec3(anchor.x + VERTEX.x * side, bottom + (VERTEX.y + 0.5) * side, anchor.z);
	if (!ortho) {
		float nearer = max(dist - INSTANCE_CUSTOM.x, min(dist, near_limit));
		p *= nearer / max(dist, 0.001);
	}
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_fade = 1.0 - smoothstep(fade_near, fade_far, dist);
}

// Signed distance to the bolt, a seven-point polygon in -1..1, negative inside: a broad flat-topped
// upper part, a step out to the right and a point at the bottom left.
float bolt_distance(vec2 p) {
	vec2 v[7] = vec2[](vec2(-0.05, 1.0), vec2(0.55, 1.0), vec2(0.2, 0.2), vec2(0.55, 0.2), vec2(-0.25, -1.0), vec2(-0.05, -0.15), vec2(-0.45, -0.15));
	float d = dot(p - v[0], p - v[0]);
	float s = 1.0;
	int j = 6;
	for (int i = 0; i < 7; i++) {
		vec2 e = v[j] - v[i];
		vec2 w = p - v[i];
		vec2 b = w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0);
		d = min(d, dot(b, b));
		bool up = p.y >= v[i].y;
		bool down = p.y < v[j].y;
		bool left = e.x * w.y > e.y * w.x;
		if ((up && down && left) || (!up && !down && !left)) {
			s = -s;
		}
		j = i;
	}
	return s * sqrt(d);
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// 1 inside, 0 outside, over one pixel `aa` either side of the edge at d = 0.
float cover(float d, float aa) {
	return clamp(0.5 - d / aa, 0.0, 1.0);
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float aa = max(fwidth(q.x), fwidth(q.y));
	float r = length(q);
	float disc = cover(r - 1.0, aa);
	if (disc <= 0.0) {
		discard;
	}
	float ring = cover(abs(r - 0.86) - 0.08, aa);
	float slash_d = segment_distance(q, vec2(-0.6, 0.6), vec2(0.6, -0.6));
	float slash = cover(slash_d - 0.08, aa);
	float bolt = cover(bolt_distance(q / 0.66) * 0.66, aa) * (1.0 - cover(slash_d - 0.15, aa));
	float glyph = max(ring, max(slash, bolt));
	float t = fract(TIME * blink_hz);
	float lit = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(lit_share, lit_share + 0.05, t));
	float level = mix(dim, 1.0, max(lit, hold_lit));
	ALBEDO = mix(plate.rgb, tint.rgb * energy * level, glyph);
	ALPHA = max(disc * plate_alpha, glyph) * v_fade;
}
