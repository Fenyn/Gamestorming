shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
uniform float age = 0.0;
uniform float seed = 0.0;
varying vec3 local_position;

float hash(vec3 p) {
	return fract(sin(dot(p,vec3(127.1,311.7,74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 cell = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(cell),hash(cell + vec3(1,0,0)),f.x),
		mix(hash(cell + vec3(0,1,0)),hash(cell + vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(cell + vec3(0,0,1)),hash(cell + vec3(1,0,1)),f.x),
		mix(hash(cell + vec3(0,1,1)),hash(cell + vec3(1,1,1)),f.x),f.y),f.z);
}

void vertex() {
	local_position = VERTEX;
	float swell = noise(VERTEX * 20.0 + vec3(seed,age * 3.0,0));
	VERTEX += NORMAL * (swell - 0.4) * 0.065;
}

void fragment() {
	vec3 p = local_position * 20.0 + vec3(seed,-age * 4.0,0);
	float cells = noise(p);
	float detail = noise(p * 2.3 + vec3(0,0,age * 3.0));
	float front = pow(clamp(abs(NORMAL.z),0.0,1.0),0.7);
	float heat = (0.35 + cells * 0.65) * (0.4 + front * 0.6) * (1.0 - age * 0.65);
	vec3 color = mix(vec3(0.12,0.012,0.004),vec3(1.0,0.18,0.008),smoothstep(0.08,0.35,heat));
	color = mix(color,vec3(1.0,0.82,0.18),smoothstep(0.35,0.68,heat));
	float erosion = mix(-0.1,0.90,smoothstep(0.06,0.92,age));
	erosion += front * smoothstep(0.1,0.45,age) * 0.18;
	float mask = smoothstep(erosion,erosion + 0.09,cells * 0.7 + detail * 0.3);
	ALBEDO = color;
	EMISSION = color * (0.3 + heat * 0.95);
	ALPHA = mask * (1.0 - smoothstep(0.45,1.0,age));
}
