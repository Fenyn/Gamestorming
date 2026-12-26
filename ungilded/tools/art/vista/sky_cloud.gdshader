// Cumulus from solid balls with a flat foot, in four painted tones.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 sun = vec3(-0.45, 0.75, 0.45);
uniform float foot = 0.0;
varying vec3 at;
varying vec3 out_way;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 cell = floor(at.xy / 9.0) * 9.0;
	float n = soft(cell / 70.0) * 0.6 + soft(cell / 26.0) * 0.4;
	float face = dot(normalize(NORMAL), normalize(VIEW));
	if (at.y < COLOR.r * 4000.0 + n * 26.0 || face < 0.12 + n * 0.3) discard;
	float lit = dot(out_way, normalize(sun)) * 0.5 + 0.5 + (n - 0.5) * 0.45 + clamp((at.y - COLOR.r * 4000.0) / 900.0, 0.0, 0.25);
	ALBEDO = lit > 0.82 ? vec3(1.6, 1.58, 1.5) : lit > 0.6 ? vec3(1.02, 1.1, 1.22) : lit > 0.4 ? vec3(0.66, 0.79, 0.98) : vec3(0.47, 0.62, 0.86);
}
