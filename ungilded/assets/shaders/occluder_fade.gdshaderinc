// How far a fragment covers the fight or the party: 0 clear, 1 in the way. It casts the eye ray through the fragment and
// tests it against the box to keep in view. Mirrors TreeFader's test; keep the two in step.
float occluder_share(vec3 world, vec3 eye, vec3 keep_min, vec3 keep_size, float clear_depth, float feather, float edge_feather) {
	if (keep_size.x <= 0.0) {
		return 0.0;
	}
	vec3 delta = world - eye;
	float dist = max(length(delta), 1e-4);
	vec3 dir = delta / dist;
	vec3 sgn = vec3(
		dir.x >= 0.0 ? 1.0 : -1.0,
		dir.y >= 0.0 ? 1.0 : -1.0,
		dir.z >= 0.0 ? 1.0 : -1.0);
	vec3 safe = sgn * max(abs(dir), vec3(1e-5));
	vec3 t0 = (keep_min - eye) / safe;
	vec3 t1 = (keep_min + keep_size - eye) / safe;
	vec3 lo = min(t0, t1);
	vec3 hi = max(t0, t1);
	float enter = max(max(lo.x, lo.y), lo.z);
	float exit = min(min(hi.x, hi.y), hi.z);
	if (exit <= max(enter, 0.0)) {
		return 0.0;
	}
	// The second factor softens the line where the fade meets the box's near edge.
	return smoothstep(clear_depth, clear_depth + feather, exit - dist)
		* smoothstep(0.0, edge_feather, exit - max(enter, dist));
}
