// Shared by the machine effect shaders: particle billboards and soft value noise.

// A camera-facing particle quad. `angle` turns it in screen space, `grow` scales it on top of the
// particle's own scale and `offset` moves it in world space. Write the result to MODELVIEW_MATRIX.
mat4 fx_billboard(mat4 view_m, mat4 inv_view, mat4 model, float angle, float grow, vec3 offset) {
	mat4 w = mat4(normalize(inv_view[0]), normalize(inv_view[1]), normalize(inv_view[2]), model[3] + vec4(offset, 0.0));
	w = w * mat4(vec4(cos(angle), -sin(angle), 0.0, 0.0), vec4(sin(angle), cos(angle), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	mat4 s = mat4(vec4(length(model[0].xyz) * grow, 0.0, 0.0, 0.0), vec4(0.0, length(model[1].xyz) * grow, 0.0, 0.0), vec4(0.0, 0.0, length(model[2].xyz) * grow, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	return view_m * w * s;
}

// A particle's life phase 0..1 from INSTANCE_CUSTOM (y is time over the emitter lifetime, w the
// particle's own lifetime factor).
float fx_age(vec4 custom) {
	return clamp(custom.y / max(custom.w, 1e-3), 0.0, 1.0);
}

// A per-particle number 0..1 that stays with the particle whatever order the particles draw in:
// emitters give lifetime_randomness so `w` differs per particle.
float fx_seed(vec4 custom) {
	return fract(custom.w * 97.31);
}

float fx_hash(vec2 p) {
	p = mod(p, 512.0);
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float fx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(fx_hash(i), fx_hash(i + vec2(1.0, 0.0)), u.x), mix(fx_hash(i + vec2(0.0, 1.0)), fx_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fx_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * fx_noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v / 0.875;
}

// 0 within `from` metres of the camera, rising to 1 at `to` metres: how much a column that must
// read across the basin widens and thickens at this distance.
float fx_far(vec3 at, vec3 camera, float from, float to) {
	return smoothstep(from, to, distance(at, camera));
}

// 0 in the thinnest air the demo starts with, 1 once the air is as thick as `hi` kPa.
float fx_thick(float pressure, float lo, float hi) {
	return clamp((pressure - lo) / max(hi - lo, 1e-3), 0.0, 1.0);
}
