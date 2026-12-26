// One speck of soot or a spark. VERTEX is where it starts, UV its corner, COLOR.a its luck, UV2 how fast it climbs and how big it is.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

varying float life;

void vertex() {
	float luck = COLOR.a;
	float t = fract(TIME * (0.05 + 0.05 * luck) + luck * 17.0);
	float far = UV2.y * 60.0;
	vec3 p = VERTEX + vec3(t * far * 1.5, t * far * UV2.x, -t * far * 0.3);
	p.xy += vec2(sin(TIME * 0.9 + luck * 40.0), cos(TIME * 0.7 + luck * 60.0)) * UV2.y * 3.0;
	life = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.55, 1.0, t));
	vec4 v = VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0);
	v.xy += UV;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = life * 0.9;
}
