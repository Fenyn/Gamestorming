// Birds far off: two bent panes a wing. UV.x runs out along the wing, UV2 is the size and the bird's own number.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	float own = UV2.y * 6.283;
	float beat = TIME * (4.2 + UV2.y * 1.6) + own;
	// They beat for a while, then glide.
	float work = smoothstep(-0.2, 0.5, sin(TIME * 0.45 + own * 3.0));
	float lift = sin(beat - UV.x * 0.9) * mix(0.12, 0.6, work) + 0.18;
	VERTEX.y += lift * UV.x * UV2.x;
	float round = TIME * 0.13 + own * 0.35;
	VERTEX += vec3(cos(round) * 70.0, sin(round * 1.7 + own) * 9.0, sin(round) * 40.0);
}

void fragment() {
	ALBEDO = vec3(0.01, 0.012, 0.018);
}
