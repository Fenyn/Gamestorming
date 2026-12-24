shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// A flowing flame silhouette. Age is local to this cast, including pause and capture.
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float opacity = 1.0;
uniform float heat = 1.0;
uniform float lean = 0.0;
uniform bool backing = false;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

void vertex() {
	// Camera-facing sheets occupy separate world positions and keep their authored scale.
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s.x,
		INV_VIEW_MATRIX[1] * s.y, INV_VIEW_MATRIX[2] * s.z, MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;
	float flow = age * 2.8;
	float coarse = noise(vec2(UV.x * 5.0 + seed, h * 4.0 - flow));
	float fine = noise(vec2(UV.x * 12.0 - seed, h * 10.0 - flow * 2.0));
	float bend = sin(h * 7.0 - age * 10.0 + seed) * pow(h, 1.3) * 0.18 + lean * h * h;
	float width = 0.32 * pow(max(0.0, sin(h * 3.14159)), 0.7) * (1.0 - h * 0.65);
	float field = width - abs(UV.x - 0.5 + bend) + (coarse - 0.48) * 0.15 + (fine - 0.5) * 0.035;
	float erosion = smoothstep(0.16, 0.85, age) * 0.18;
	float edge = field - erosion;
	float holes = noise(vec2(UV.x * 7.0 + seed, h * 7.0 - flow * 1.8));
	edge -= smoothstep(0.56, 0.74, holes) * smoothstep(0.15, 0.6, age) * 0.17;
	float lower_edge = 0.045 + noise(vec2(UV.x * 8.0 + seed, age * 3.0)) * 0.10;
	float base_mask = smoothstep(lower_edge, lower_edge + 0.09, h);
	float alpha = smoothstep(0.0, 0.025, edge) * base_mask * opacity;
	float hot = smoothstep(0.02, 0.16, edge) * (1.0 - h * 0.7) * (0.8 + coarse * 0.3);
	vec3 color = mix(vec3(0.38, 0.008, 0.004), vec3(1.0, 0.13, 0.004), smoothstep(0.015, 0.075, edge));
	color = mix(color, vec3(1.0, 0.75, 0.15), hot);
	color = mix(color, vec3(1.0, 0.96, 0.63), smoothstep(0.7, 0.95, hot));
	ALBEDO = backing ? vec3(0.045, 0.009, 0.004) : color;
	EMISSION = backing ? vec3(0.0) : color * heat * (0.6 + hot) * (1.0 - age * 0.45);
	float soft_backing = smoothstep(-0.025, 0.09, edge) * base_mask * opacity;
	ALPHA = backing ? soft_backing * 0.55 : alpha;
}
