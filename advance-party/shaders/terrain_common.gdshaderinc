// Shared by the terrain, rock, crystal, deposit patch and dry ice shaders.
// Planet values come from the shader globals in project.godot, already scaled 0..1 by the
// planet view, so no planet number (a temperature, a humidity) appears here.

global uniform float planet_frost;
global uniform float planet_wetness;
global uniform float planet_growth;
global uniform float stage_thaw;
global uniform float stage_rain;
global uniform float sun_factor;
global uniform float pond_level;

uniform sampler2D noise_fbm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_cell : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_crack : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 col_rust : source_color = vec3(0.50, 0.29, 0.18);
uniform vec3 col_ochre : source_color = vec3(0.63, 0.45, 0.30);
uniform vec3 col_rust_dark : source_color = vec3(0.31, 0.19, 0.13);
uniform vec3 col_dust : source_color = vec3(0.77, 0.63, 0.49);
uniform vec3 col_basalt : source_color = vec3(0.16, 0.12, 0.12);
uniform vec3 col_strata_a : source_color = vec3(0.52, 0.33, 0.22);
uniform vec3 col_strata_b : source_color = vec3(0.66, 0.50, 0.37);
uniform vec3 col_strata_c : source_color = vec3(0.33, 0.21, 0.16);
uniform vec3 col_frost : source_color = vec3(0.90, 0.93, 0.97);
uniform vec3 col_frost_blue : source_color = vec3(0.70, 0.79, 0.90);
uniform vec3 col_ice : source_color = vec3(0.80, 0.89, 0.95);
uniform vec3 col_ice_deep : source_color = vec3(0.30, 0.52, 0.68);
uniform vec3 col_mud : source_color = vec3(0.20, 0.11, 0.07);
uniform vec3 col_moss : source_color = vec3(0.20, 0.30, 0.11);
uniform vec3 frost_cold_dir = vec3(0.0, 0.0, -1.0);

// The melt line runs out from thaw_origin at an even pace and reaches thaw_reach metres at
// stage_thaw 1. Land past the reach thaws in place from stage_thaw thaw_fade_start.
uniform vec2 thaw_origin = vec2(0.0, 0.0);
uniform float thaw_reach = 740.0;
uniform float thaw_band = 60.0;
uniform float thaw_warp = 60.0;
uniform float thaw_curve = 1.0;
uniform float thaw_fade_start : hint_range(0.0, 1.0) = 0.85;
// How far, in metres, the frost edge wanders either side of the line, so it breaks into islands.
uniform float thaw_breakup = 5.0;
// Width in metres of the bright wet slush just behind the frost edge.
uniform float thaw_edge = 1.2;
// How wet planet_wetness 1 makes the ground, against a soaking from rain or meltwater.
uniform float damp_share : hint_range(0.0, 1.0) = 0.55;

vec3 tri_weights(vec3 n, float sharp) {
	vec3 w = pow(abs(n), vec3(sharp));
	return w / (w.x + w.y + w.z);
}

float tri1(sampler2D t, vec3 p, vec3 w, float s) {
	return texture(t, p.zy * s).r * w.x + texture(t, p.xz * s).r * w.y + texture(t, p.xy * s).r * w.z;
}

// Whiteout-blended triplanar detail normal, in world space.
vec3 tri_normal(sampler2D t, vec3 p, vec3 n, vec3 w, float s, float strength) {
	vec3 tx = texture(t, p.zy * s).xyz * 2.0 - 1.0;
	vec3 ty = texture(t, p.xz * s).xyz * 2.0 - 1.0;
	vec3 tz = texture(t, p.xy * s).xyz * 2.0 - 1.0;
	tx.xy *= strength;
	ty.xy *= strength;
	tz.xy *= strength;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
}

// Layered rock: horizontal bands that wander with height, plus pale ice bands on icy ground.
vec3 strata_color(vec3 p, float icy) {
	float warp = (texture(noise_fbm, p.xz / 131.0).r - 0.5) * 3.0;
	float y = p.y + warp;
	float b1 = texture(noise_fbm, vec2(y * 0.037, 0.31)).r;
	float b2 = texture(noise_fbm, vec2(y * 0.23, 0.77)).r;
	vec3 c = mix(col_strata_c, col_strata_a, smoothstep(0.25, 0.5, b1));
	c = mix(c, col_strata_b, smoothstep(0.62, 0.8, b1) * 0.6);
	c *= 0.9 + 0.2 * b2;
	vec3 ic = mix(col_ice, mix(col_ice, col_strata_a, 0.6), smoothstep(0.55, 0.63, b2) * 0.85);
	return mix(c, ic, icy);
}

// Frost cover 0..1 for a frost amount 0..1. Hollows and slopes facing the cold side gather it,
// steep faces shed it, night thickens it. patch is a 0..1 noise that shapes the patches.
float frost_cover(vec3 n, float hollow, float patch, float amount) {
	amount = clamp(amount, 0.0, 1.0);
	float night = 1.0 - clamp(sun_factor, 0.0, 1.0);
	float ledge = smoothstep(0.62, 0.9, n.y);
	float shade = clamp(dot(n, normalize(frost_cold_dir)) * 1.6, 0.0, 1.0);
	float field = 0.25 * ledge + 0.45 * hollow + 0.3 * shade + 0.75 * (patch - 0.5) + 0.12 * night;
	float th = 0.88 - amount * (0.55 + 0.12 * night);
	return smoothstep(th, th + 0.14, field) * mix(0.2, 1.0, ledge) * smoothstep(0.0, 0.12, amount);
}

// Hoar frost over open ground. It holds at full cover down to a light frost, so the ground stays
// pale until the melt line clears it. Near the eye it sits between the grains (grain is a
// cellular distance noise); far_k 0..1 blends to the even veneer it averages to once the
// grains are smaller than a pixel, so it does not fade out with distance.
float rime_cover(vec3 n, float grain, float amount, float far_k) {
	float night = 1.0 - clamp(sun_factor, 0.0, 1.0);
	float a = smoothstep(0.0, 0.4, clamp(amount, 0.0, 1.0)) * (0.85 + 0.15 * night);
	float even = a * 0.6;
	float near = mix(even, smoothstep(0.9 - a * 0.55, 1.0 - a * 0.55, grain), 0.55);
	return mix(near, even, clamp(far_k, 0.0, 1.0)) * smoothstep(0.4, 0.8, n.y);
}

// x: 1 where the ground has thawed, y: the wet band behind the line, z: the bright slush just
// behind the frost edge. The edge wanders with a fine noise, so frost breaks into islands there.
vec3 thaw_state(vec3 p) {
	float s = clamp(stage_thaw, 0.0, 1.0);
	if (s <= 0.0) {
		return vec3(0.0);
	}
	float warp = (texture(noise_fbm, p.xz / 157.0).r - 0.5) * thaw_warp;
	float ragged = (texture(noise_fbm, p.xz / 3.7 + vec2(0.31, 0.83)).r - 0.5) * thaw_breakup;
	float front = pow(s, thaw_curve) * thaw_reach;
	// metres ahead of the frost edge; negative behind it
	float e = length(p.xz - thaw_origin) + warp + ragged - front;
	float far = smoothstep(thaw_fade_start, 1.0, s);
	float passed = 1.0 - smoothstep(-0.25, 0.25, e);
	float band = passed * exp(min(e, 0.0) / thaw_band) * (1.0 - far);
	float edge = (1.0 - smoothstep(0.0, thaw_edge * 0.5, abs(e + thaw_edge * 0.5))) * (1.0 - far);
	return vec3(max(passed, far), band, edge);
}

// 0..1 soak of open ground: damp from planet_wetness, soaked by the melt band and by rain.
// Rain builds over the first part of stage_rain so the change has no step.
float ground_soak(vec3 th) {
	float damp = clamp(planet_wetness, 0.0, 1.0) * damp_share;
	float rain = smoothstep(0.0, 0.6, clamp(stage_rain, 0.0, 1.0));
	return max(max(damp, th.y), rain);
}

// Darkens porous ground and raises gloss. Soaked soil stops at a blurred sheen; only standing
// water goes mirror-smooth, so wet ground never reads as a lake.
void apply_wet(inout vec3 albedo, inout float rough, float wet, float porosity) {
	float k = clamp(wet, 0.0, 1.0);
	albedo *= mix(1.0, 0.45, k * porosity);
	albedo = mix(albedo, albedo * albedo * 2.2, k * porosity * 0.25);
	rough = mix(rough, 0.32, k);
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Dry frozen ground stays matte at a grazing sun. In Godot f0 is 0.16 * SPECULAR^2 and the
// grazing peak f90 is min(49.5 * f0, 1), so a low SPECULAR and a high roughness keep it off the
// ground. Water reflects 2% head-on (f0 0.02) and fully at a graze, which SPECULAR 0.36 gives; a
// higher value makes a puddle under a bright sky go white.
const float DRY_SPECULAR = 0.2;
const float FROST_SPECULAR = 0.25;
const float FROST_ROUGHNESS = 0.88;
const float WET_SPECULAR = 0.4;
const float WATER_SPECULAR = 0.36;

// Sparse ice glints: a small facet in a few cells, each tilted a random way, so the glints
// scatter over the ground instead of lining up into a path toward the sun.
// xyz = facet normal, w = glint mask, faded out with distance.
vec4 frost_glint(vec3 p, vec3 n, float dist) {
	vec2 q = p.xz * 3.0;
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	float on = step(0.93, hash12(cell));
	float mask = on * (1.0 - smoothstep(0.1, 0.18, length(f)));
	float a = hash12(cell + 7.1) * 6.2831853;
	float tilt = 0.35 + 0.5 * hash12(cell + 3.3);
	vec3 facet = normalize(n + vec3(cos(a), 0.0, sin(a)) * tilt);
	return vec4(facet, mask * (1.0 - smoothstep(12.0, 25.0, dist)));
}

// Rings spreading from rain drops, as an xz normal offset. density 0..1 sets the share of
// cells with a drop, so light rain has few rings and they never all start at once.
vec2 rain_ripples(vec2 uv, float t, float density) {
	vec2 sum = vec2(0.0);
	for (int layer = 0; layer < 3; layer++) {
		vec2 q = uv * (1.0 + float(layer) * 0.63) + float(layer) * 17.3;
		vec2 cell = floor(q);
		vec2 f = fract(q) - 0.5;
		float h = hash12(cell);
		float start = fract(h * 31.7) * 0.92;
		float on = smoothstep(start, start + 0.08, density);
		vec2 d = f - (vec2(h, fract(h * 17.13)) - 0.5) * 0.5;
		float r = length(d);
		float ph = fract(t * 1.1 + h);
		float ring = r - ph * 0.45;
		float wave = sin(ring * 30.0) * exp(-ring * ring * 150.0) * (1.0 - ph);
		sum += d / max(r, 0.001) * wave * on;
	}
	return sum * 0.5;
}

// Share of light that reflects off a water surface (Schlick, n = 1.33), for dimming the body
// colour seen through it. nv is dot(normal, view).
float water_fresnel(float nv) {
	return 0.02 + 0.98 * pow(1.0 - clamp(nv, 0.0, 1.0), 5.0);
}
