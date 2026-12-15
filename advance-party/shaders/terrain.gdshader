// Basin ground. Vertex colour carries masks baked by tools/world/build_world.gd:
// r = small hollow (lower than the ground within ~6 m), g = large hollow (within ~20 m),
// b = ice ground, a = build area.
// The pond, rain puddles and meltwater are drawn on the ground itself, with no water mesh.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_common.gdshaderinc"

uniform float build_grid_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 grid_color : source_color = vec3(0.75, 0.95, 1.0);
// x, z, radius, height of each buildable disc
uniform vec4 build_disc_a = vec4(0.0, 0.0, 90.0, 0.0);
uniform vec4 build_disc_b = vec4(200.0, 0.0, 20.0, 6.0);
uniform vec4 build_disc_c = vec4(420.0, -160.0, 45.0, 10.0);

// x, z, radius, depth of the pond bowl. The bowl is -depth * (1 - (r / radius)^2)^2,
// as tools/world/world_field.gd builds it.
uniform vec4 pond = vec4(-5.0, 62.0, 18.0, 0.3);
// Water height at pond_level 1; pond_level 0 puts it on the bowl's floor. At 0 the full pond
// brims to the bowl's rim, which is the edge of the sim's pond disc.
uniform float pond_full_height = 0.0;
// The pan is shallow so the painted water lies near the waterline; its colours are drawn as if
// the middle were this many metres deep, so the full pond still darkens toward the middle.
uniform float pond_colour_depth = 2.0;
uniform bool draw_pond_water = true;
// Deep water, and the tint cold water puts on the bed where it is shallow.
uniform vec3 col_water : source_color = vec3(0.08, 0.13, 0.14);
uniform vec3 col_water_shallow : source_color = vec3(0.6, 0.72, 0.76);
// Metres of water that hide two thirds of the bed.
uniform float water_clarity = 0.7;
uniform float water_ripple = 0.07;
// Metres of wet ground above the waterline, on average; the noise makes it half to one and a half.
uniform float shore_width = 1.6;
// Metres the waterline wanders from the bowl's contour while the pond fills, at two scales.
uniform float shore_wobble = 0.9;
uniform float shore_ripple = 0.3;
// Share of that wander left once the water reaches the edge of the pond disc.
uniform float shore_pinned : hint_range(0.0, 1.0) = 0.4;
// Full, the waterline keeps at least pond_wet_margin metres past every pond cell's centre, and at
// every level at least pond_dry_margin short of every other cell's centre, so the water drawn
// matches the sim's pond cell for cell and leaves at most a sliver of a build cell wet.
uniform float pond_wet_margin = 0.06;
uniform float pond_dry_margin = 0.4;
// Half width in metres of the waterline's soft edge; below both margins.
uniform float pond_aa = 0.04;
// Metres either side of the pond disc's edge where the cell rule bends the waterline.
const float POND_CELL_BAND = 3.0;
// The widest mud flat and wet ground past the waterline, in shore_widths: shore_w is at most 1.5
// of them and flat_w at most 0.15 + 1.8 * (1.175 - 0.25), since the noise reads 0 to 1.
const float SHORE_REACH = 3.315;
// How much the wind ruffles the puddles, beside water_ripple on the pond.
uniform float puddle_ripple = 0.035;
// Distance in metres past which rain rings give way to a rougher surface.
uniform float ring_far = 20.0;
// Most metres a rill's damp trace reaches from its middle where the noise runs flat, and the step
// in metres over which that flatness is read.
uniform float rill_max_half_width = 0.1;
uniform float rill_probe = 0.5;
// The wetness over which pale dust fades out. Thawed soil never drops below 0.3, so no dust lies
// behind the melt line; ahead of it the dust stays until rain or planet_wetness soak the ground.
uniform float dust_wet_from = 0.1;
uniform float dust_wet_to = 0.3;
// How far the hoar frost veneer lightens open ground toward the frost colour.
uniform float rime_strength : hint_range(0.0, 1.0) = 0.35;

uniform vec2 wind_dir = vec2(0.8, 0.6);

varying vec3 v_wpos;
varying vec3 v_wnrm;
varying vec4 v_mask;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_mask = COLOR;
}

float disc_inside(vec4 d, vec3 p) {
	float r = length(p.xz - d.xy);
	return (1.0 - smoothstep(d.z - 0.05, d.z + 0.05, r)) * step(abs(p.y - d.w), 0.08);
}

// Radius at which the bowl meets water standing at height water_line.
float pond_shore_radius(float water_line) {
	return pond.z * sqrt(max(1.0 - sqrt(clamp(-water_line / pond.w, 0.0, 1.0)), 0.0));
}

// Signed metres to the waterline before the cell rule, below zero in the water. The noise is read
// at the top mip so scenes/dev/world/check_world.gd can work the line out on the CPU.
float pond_raw_edge(vec2 xz, float shore_r, float amp) {
	float n = (textureLod(noise_fbm, xz / 37.0 + vec2(0.13, 0.71), 0.0).r - 0.5) * 2.0 * shore_wobble
		+ (textureLod(noise_fbm, xz / 6.0 + vec2(0.4, 0.4), 0.0).r - 0.5) * 2.0 * shore_ripple;
	return length(xz - pond.xy) - shore_r + n * amp;
}

// How far the cell rule moves the waterline at cell centre c. A pond cell (centre in the disc, as
// Grid.cell_in_disc) comes into the water as the pond fills its last share; any other cell stays dry.
float pond_cell_pull(vec2 c, float shore_r, float amp, float full) {
	float g = pond_raw_edge(c, shore_r, amp);
	if (length(c - pond.xy) <= pond.z) {
		return max(g + pond_wet_margin, 0.0) * full;
	}
	return min(g - pond_dry_margin, 0.0);
}

// Signed metres to the waterline at level lvl, below zero in the water. The pull is blended
// between the four nearest cell centres, so the line bends smoothly round each one.
float pond_edge(vec2 xz, float lvl) {
	float water_line = -pond.w + lvl * (pond_full_height + pond.w);
	float shore_r = pond_shore_radius(water_line);
	float amp = mix(1.0, shore_pinned, smoothstep(pond.z - POND_CELL_BAND, pond.z, shore_r));
	float d = pond_raw_edge(xz, shore_r, amp);
	if (abs(length(xz - pond.xy) - pond.z) > POND_CELL_BAND) {
		return d;
	}
	float full = smoothstep(0.98, 1.0, lvl);
	vec2 q = xz - 0.5;
	vec2 i = floor(q);
	vec2 f = q - i;
	float e00 = pond_cell_pull(i + vec2(0.5, 0.5), shore_r, amp, full);
	float e10 = pond_cell_pull(i + vec2(1.5, 0.5), shore_r, amp, full);
	float e01 = pond_cell_pull(i + vec2(0.5, 1.5), shore_r, amp, full);
	float e11 = pond_cell_pull(i + vec2(1.5, 1.5), shore_r, amp, full);
	return d - mix(mix(e00, e10, f.x), mix(e01, e11, f.x), f.y);
}

void fragment() {
	vec3 p = v_wpos;
	vec3 n = normalize(v_wnrm);
	float hollow_s = v_mask.r;
	float hollow_l = v_mask.g;
	// Frost and moss follow the small hollows only; valleys and the gap are hollow at the large scale.
	float hollow = hollow_s;
	float icy = v_mask.b;
	float build_area = v_mask.a;
	vec3 w = tri_weights(n, 6.0);
	float slope = 1.0 - n.y;
	vec2 wd = normalize(wind_dir);
	float cam_d = length(CAMERA_POSITION_WORLD - p);
	// Taken here, where every pixel of the quad still runs: the water branch below uses them.
	vec2 p_dx = dFdx(p.xz);
	vec2 p_dy = dFdy(p.xz);

	float macro = texture(noise_fbm, p.xz / 233.0).r;
	float macro2 = texture(noise_fbm, p.xz / 61.0 + vec2(0.37, 0.11)).r;
	float meso = tri1(noise_fbm, p, w, 1.0 / 9.0);
	float fine = tri1(noise_fbm, p, w, 1.0 / 1.7);
	float cell = texture(noise_cell, p.xz / 2.3).r;
	// Detail height of the ground surface, low where water gathers.
	float relief = meso * 0.6 + fine * 0.25 + macro2 * 0.15 - hollow_s * 0.5 - hollow_l * 0.15;

	// regolith
	vec3 reg = mix(col_rust, col_ochre, smoothstep(0.3, 0.75, macro));
	reg = mix(reg, col_rust_dark, smoothstep(0.55, 0.85, macro2) * 0.5);
	reg *= 0.86 + 0.28 * fine;
	float pebble = smoothstep(0.78, 0.86, cell) * (1.0 - build_area * 0.5);
	reg = mix(reg, col_rust_dark * 0.75, pebble * 0.6);

	// pale dust in hollows and drifts, rippled by the wind
	float dust_f = hollow_l * 0.9 + hollow_s * 0.5 + (macro2 - 0.5) * 0.7 + (meso - 0.5) * 0.45 + 0.12;
	float dust = smoothstep(0.42, 0.68, dust_f) * (1.0 - smoothstep(0.08, 0.3, slope));
	float ripple_phase = dot(p.xz, wd) * 2.6 + meso * 9.0;
	float ripple = sin(ripple_phase);

	// rock faces: layered strata with dark streaks running down
	float rockness = smoothstep(0.26, 0.5, slope + (meso - 0.5) * 0.3 - dust * 0.15);
	vec3 th = thaw_state(p);
	float icy_ground = icy * (1.0 - rockness);

	// How wet the ground is, worked out here because the dust needs it. The melt band (th.y) joins
	// after the dust: at the melt line the dust goes with the thawed soil's damp, in step with the
	// band's mud, so no bare soil shows as a rim between them.
	float soil_wet = ground_soak(vec3(th.x, 0.0, th.z));
	float rain = clamp(stage_rain, 0.0, 1.0);
	float running = 0.0;
	// before the Thaw th is 0 everywhere, so no rill runs and no soil is damp from the melt
	if (stage_thaw > 0.0) {
		vec2 rill_uv = p.xz / 23.0 + vec2(0.21, 0.63);
		float rill_n = texture(noise_fbm, rill_uv).r;
		float rill_d = abs(rill_n - 0.5);
		// The noise's slope per metre over rill_probe metres. Where the noise runs flat its 0.5
		// contour would widen into a blotch, so the width stops at rill_max_half_width there.
		float rill_s = length(vec2(texture(noise_fbm, rill_uv + vec2(rill_probe / 23.0, 0.0)).r, texture(noise_fbm, rill_uv + vec2(0.0, rill_probe / 23.0)).r) - rill_n) / rill_probe;
		float rill_core = min(0.035, rill_s * rill_max_half_width);
		float rill_aa = fwidth(rill_n) * 1.5;
		float rill_on = smoothstep(0.35, 0.5, texture(noise_fbm, p.xz / 41.0 + vec2(0.5, 0.17)).r) * (1.0 - smoothstep(0.44, 0.58, relief));
		float rill_w = rill_core + rill_aa;
		float rill = (1.0 - smoothstep(rill_w * 0.5, rill_w, rill_d)) * rill_on;
		// strongest just behind the front, then a trace that stays; thawed soil stays damp
		float lay = th.x * mix(0.65, 1.0, th.y) * (1.0 - rockness) * (1.0 - icy_ground);
		soil_wet = max(soil_wet, max(rill * lay, (0.3 + 0.3 * smoothstep(0.3, 0.6, hollow_s)) * th.x));
		// Water runs in the rills while the melt band passes or rain falls. A light flow fills only
		// the middle of each rill, so it never spreads thin over the whole width as a pale sheen.
		// Where a rill is no wider than a pixel or two it thins instead, as narrower water would.
		float flow = max(th.y, smoothstep(0.0, 0.3, rain));
		float flow_w = rill_core * flow + rill_aa;
		float sub_px = rill_aa / max(rill_w, 1e-5);
		running = (1.0 - smoothstep(flow_w * 0.5, flow_w, rill_d)) * rill_on * lay * mix(smoothstep(0.0, 0.1, flow), flow, sub_px);
	}

	// puddles gather in the low spots as the rain goes on
	// and shrink back to the lowest spots when it stops, which keep water while the ground is wet.
	// A drying puddle gets smaller, never thinner: half water is a half-rough sheen that turns
	// white toward the sun.
	float pool_on = smoothstep(0.0, 0.25, max(rain, clamp(planet_wetness, 0.0, 1.0) * 0.25));
	float puddle = 0.0;
	if (pool_on > 0.0) {
		float pool_line = mix(0.16, 0.4, rain) * pool_on;
		float slope_ok = (1.0 - smoothstep(0.06, 0.16, slope)) * (1.0 - icy_ground * 0.5);
		// The edge is a pixel or two wide: a wider one left small puddles all half water, a pale
		// sheen rather than water.
		float pool_aa = fwidth(relief) * 1.5 + 1e-4;
		puddle = (1.0 - smoothstep(pool_line - pool_aa, pool_line, relief)) * step(0.001, pool_on) * slope_ok;
		// the soil round each puddle is soaked darker, so its edge reads as a waterline
		float puddle_rim = (1.0 - smoothstep(pool_line, pool_line + 0.07, relief)) * pool_on * slope_ok;
		soil_wet = max(soil_wet, puddle_rim);
	}

	// pond: the waterline follows the bowl's contour for the level and wanders with the noise.
	// Full, it reaches the sim's pond disc and bends between the cells (pond_edge).
	float pond_r = length(p.xz - pond.xy);
	float in_pond = 1.0 - smoothstep(pond.z - 0.5, pond.z + 0.5, pond_r);
	float lvl = clamp(pond_level, 0.0, 1.0);
	float has_water = step(0.0005, lvl) * (draw_pond_water ? 1.0 : 0.0);
	float pond_water = 0.0;
	float silt = 0.0;
	float depth = 0.0;
	// Past this the line, which wanders at most shore_wobble + shore_ripple from the bowl and is
	// bent by the cells only within POND_CELL_BAND of the disc, is further off than any shore.
	float pond_reach = pond.z + POND_CELL_BAND + shore_wobble + shore_ripple + SHORE_REACH * shore_width;
	if (has_water > 0.0 && pond_r < pond_reach) {
		float water_line = -pond.w + lvl * (pond_full_height + pond.w);
		float u2 = min(pond_r * pond_r / (pond.z * pond.z), 1.0);
		float bowl = -pond.w * (1.0 - u2) * (1.0 - u2);
		float edge_d = pond_edge(p.xz, lvl);
		pond_water = (1.0 - smoothstep(-pond_aa, pond_aa, edge_d)) * has_water;
		// a mud flat round the water, its outer edge ragged at two scales, then soaked ground; full,
		// the waterline keeps to the sim's disc, so the flat is what makes the shore read as uneven
		float shore_w = shore_width * (0.5 + texture(noise_fbm, p.xz / 13.0 + vec2(0.57, 0.29)).r);
		float flat_n = texture(noise_fbm, p.xz / 7.0 + vec2(0.21, 0.83)).r + 0.35 * (texture(noise_fbm, p.xz / 1.7 + vec2(0.66, 0.12)).r - 0.5);
		float flat_w = shore_width * max(0.15 + 1.8 * (flat_n - 0.25), 0.15);
		float shore = (1.0 - smoothstep(0.0, shore_w + flat_w, edge_d)) * has_water;
		silt = (1.0 - smoothstep(flat_w * 0.6, flat_w, edge_d)) * has_water * (1.0 - pond_water);
		// the bed has its own bars and holes, so the shallows show it through in patches
		depth = max(water_line - bowl, 0.0) * (pond_colour_depth / pond.w) * (0.5 + texture(noise_fbm, p.xz / 9.0 + vec2(0.71, 0.05)).r);
		soil_wet = max(soil_wet, shore);
	}

	// Dry dust only: it fades as the ground under it gets wet and comes back as that dries.
	float dust_dry = 1.0 - smoothstep(dust_wet_from, dust_wet_to, soil_wet);
	reg = mix(reg, col_dust * (0.9 + 0.08 * ripple + 0.1 * fine), dust * 0.85 * dust_dry);
	float wet = max(soil_wet, th.y);

	vec3 rock = strata_color(p, icy) * (0.85 + 0.3 * fine);
	float streak = texture(noise_fbm, vec2((p.x + p.z) * 0.07, p.y * 0.012)).r;
	rock *= mix(1.0, 0.62 + 0.5 * streak, 1.0 - icy * 0.7);
	rock = mix(rock, col_basalt, smoothstep(0.7, 0.9, meso) * 0.5 * (1.0 - icy));
	rock *= 1.0 - hollow_s * 0.4;
	vec3 albedo = mix(reg, rock, rockness);

	// ice ground on the shelf: two scales of cracks, blue where the crust is thin, dust in drifts.
	// Once the melt line passes, the cracks open and fill, the ice darkens and pools form.
	float melt = th.x;
	vec2 cuv = p.xz + (vec2(texture(noise_fbm, p.xz / 23.0).r, texture(noise_fbm, p.zx / 23.0 + 0.5).r) - 0.5) * 6.0;
	float crack_a = texture(noise_crack, cuv / 11.0).r;
	float crack_b = texture(noise_crack, cuv / 3.3 + 0.37).r;
	float crack_w = 0.035 + 0.11 * melt;
	float crack_line = (1.0 - smoothstep(crack_w * 0.4, crack_w, crack_a)) * 0.85;
	crack_line = max(crack_line, (1.0 - smoothstep(0.01, 0.03 + 0.05 * melt, crack_b)) * 0.45 * smoothstep(0.35, 0.65, meso));
	vec3 icec = mix(col_ice, col_ice_deep, smoothstep(0.45, 0.8, meso) * 0.35 + smoothstep(0.6, 0.9, macro2) * 0.25);
	icec *= 0.93 + 0.1 * fine;
	icec = mix(icec, col_dust * 1.05, smoothstep(0.55, 0.8, dust_f) * 0.35 * (1.0 - melt));
	icec = mix(icec, mix(col_ice_deep, col_ice, 0.3) * 0.62, melt * 0.7);
	icec = mix(icec, col_ice_deep * 0.45, th.z * 0.8);
	icec = mix(icec, col_ice_deep * mix(0.55, 0.22, melt), crack_line * 0.8);
	albedo = mix(albedo, icec, icy_ground);
	// a sheet of meltwater just behind the line, draining to pools in the low ice that stay
	float ice_line = mix(0.28, 0.42, melt);
	float ice_pool = 1.0 - smoothstep(ice_line - 0.03, ice_line, relief);
	float ice_sheet = smoothstep(0.3, 0.6, th.y + (fine - 0.5) * 0.4 + (meso - 0.5) * 0.6);
	float ice_water = max(max(crack_line * 0.9, ice_pool), ice_sheet) * melt * icy_ground;

	// cold shelf ice is a frosted crust; melting ice between the pools is wet slush, not a mirror
	float rough = mix(0.93, 0.8, rockness);
	rough = mix(rough, mix(0.6, 0.42, melt), icy_ground);
	float spec = mix(DRY_SPECULAR, mix(0.3, WET_SPECULAR, melt), icy_ground);

	// detail normal; on open ground it stays weak, because a grazing sun turns broad bumps into bands
	float nstr = mix(0.18, 0.85, rockness) * (1.0 - icy_ground * 0.65);
	vec3 nw = tri_normal(noise_nrm, p, n, w, 1.0 / 3.1, nstr);
	nw = normalize(nw + vec3(wd.x, 0.0, wd.y) * cos(ripple_phase) * 0.1 * dust * dust_dry);

	// frost: hoar frost over the open ground, thick frost in patches, hollows and on the cold side.
	// Everything frozen is cut by the melt line (th.x).
	float frost_amt = clamp(planet_frost, 0.0, 1.0);
	float frost_patch = meso * 0.7 + fine * 0.3;
	float frost = frost_cover(nw, hollow, frost_patch, frost_amt) * (1.0 - th.x);
	vec3 frost_col = mix(col_frost_blue, col_frost, smoothstep(0.2, 0.9, nw.y) * (0.6 + 0.4 * fine));
	float grain = texture(noise_cell, p.xz / 0.55).r + (fine - 0.5) * 0.25;
	float grain_px = max(length(fwidth(p.xz)) / 0.55, 1e-4);
	float rime_patch = mix(0.55, 1.0, smoothstep(0.3, 0.7, texture(noise_fbm, p.xz / 17.0 + vec2(0.6, 0.2)).r + (meso - 0.5) * 0.5));
	float rime = rime_cover(nw, grain, frost_amt, smoothstep(0.15, 0.5, grain_px)) * rime_patch * (1.0 - th.x) * (1.0 - icy_ground) * (1.0 - rockness);
	albedo = mix(albedo, frost_col, rime * rime_strength);
	float thick = clamp(hollow * 1.2 + (1.0 - clamp(sun_factor, 0.0, 1.0)) * 0.3 + (frost_patch - 0.5), 0.0, 1.0);
	float frost_thick = frost * mix(0.6, 0.95, thick) * mix(1.0, 0.7, pebble);
	albedo = mix(albedo, frost_col, frost_thick);
	float frost_mix = max(frost_thick, rime * rime_strength);
	// frost fills the small relief and scatters light broadly
	nw = normalize(mix(nw, n, frost_mix * 0.7));
	rough = mix(rough, FROST_ROUGHNESS, frost_mix);
	spec = mix(spec, FROST_SPECULAR, frost_mix);
	vec4 glint = frost_glint(p, n, cam_d);
	float sparkle = glint.w * frost_thick;
	nw = normalize(mix(nw, glint.xyz, sparkle));
	rough = mix(rough, 0.3, sparkle);
	spec = mix(spec, WET_SPECULAR, sparkle);

	// the soaked band behind the melt line, and meltwater left running in the low lines
	float porosity = mix(1.0, 0.45, rockness);
	albedo = mix(albedo, col_mud * (0.8 + 0.4 * fine), th.y * 0.75 * porosity * (1.0 - icy_ground));
	float melt_pool = (1.0 - smoothstep(0.33, 0.4, relief)) * th.y * (1.0 - rockness) * (1.0 - icy_ground);

	apply_wet(albedo, rough, wet, porosity);
	spec = mix(spec, WET_SPECULAR, clamp(wet, 0.0, 1.0));
	albedo = mix(albedo, col_mud * (0.8 + 0.4 * fine), silt * 0.7);

	// the frost edge: a narrow strip of bright wet slush where the frost breaks up
	float edge = th.z * smoothstep(0.0, 0.25, frost_amt) * (1.0 - icy_ground) * (1.0 - rockness);
	albedo = mix(albedo, mix(col_frost, col_frost_blue, 0.45) * 0.85, edge * 0.85);
	rough = mix(rough, 0.16, edge);
	spec = mix(spec, WET_SPECULAR, edge);

	// moss creeps over wet low ground
	float moss_f = hollow * 0.8 + wet * 0.4 + (meso - 0.5) * 0.6 - slope * 2.0;
	float moss = smoothstep(1.05 - planet_growth * 0.9, 1.2 - planet_growth * 0.9, moss_f) * step(0.001, planet_growth);
	albedo = mix(albedo, col_moss * (0.75 + 0.5 * fine), moss);
	rough = mix(rough, 0.8, moss);

	// standing water: wind ripples on the pond, rain rings on the pond and the puddles
	// Distinct rings near the eye. Past ring_far, or once a ring's wavelength (0.21 in ring_uv)
	// spans fewer than three pixels, they would alias into flickering points, so rain only
	// roughens the water there.
	vec2 ring_uv = p.xz * 1.2;
	vec2 ring_fw = fwidth(ring_uv);
	float ring_near = (1.0 - smoothstep(ring_far * 0.6, ring_far, cam_d)) * (1.0 - smoothstep(0.035, 0.07, max(ring_fw.x, ring_fw.y)));
	// the rill trace left after the water stops is damp soil, since a half-water film on the soil's
	// bumps turns white toward the sun
	float film = max(max(running * 0.8, melt_pool * 0.9), ice_water);
	float water = max(max(puddle, pond_water), film);
	if (water > 0.0) {
		vec2 rings = rain_ripples(ring_uv, TIME, rain) * smoothstep(0.0, 0.3, rain) * ring_near;
		vec2 wave = textureGrad(noise_nrm, p.xz / 3.4 + wd * TIME * 0.045, p_dx / 3.4, p_dy / 3.4).xy * 2.0 - 1.0;
		wave += (textureGrad(noise_nrm, p.xz / 1.3 + vec2(-wd.y, wd.x) * TIME * 0.07, p_dx / 1.3, p_dy / 1.3).xy * 2.0 - 1.0) * 0.6;
		// a breath of wind on the puddles too, so a flat mirror never holds the bright sky by the sun
		vec2 tilt = rings * 0.55 + wave * max(water_ripple * max(pond_water, ice_water * 0.5), puddle_ripple * puddle);
		vec3 water_n = normalize(vec3(tilt.x, 1.0, tilt.y));
		float fres = water_fresnel(dot(normalize((VIEW_MATRIX * vec4(water_n, 0.0)).xyz), VIEW));
		// the pond bed is silt, lighter than the soaked mud round it, so the shallows show through
		vec3 bed = mix(col_rust_dark, col_dust, 0.45 + 0.2 * fine) * 0.8 * col_water_shallow;
		vec3 body = mix(albedo * 0.6, mix(col_water, bed, exp(-depth / water_clarity)), pond_water);
		albedo = mix(albedo, body * (1.0 - fres), water);
		// broken water at each ring's crest, so rings read under a flat overcast sky
		albedo = mix(albedo, col_frost_blue * 0.45, min(length(rings) * 0.4, 0.3) * water);
		// Part-covered ground is a mix of mirror and soil, which reflects the sun far less than one
		// surface of middling roughness, so gloss comes on late; linear, a thin film went white.
		float gloss = water * water;
		rough = mix(rough, mix(0.07, 0.03, pond_water) + rain * 0.12 * (1.0 - ring_near), gloss);
		spec = mix(spec, WATER_SPECULAR, gloss);
		nw = normalize(mix(nw, water_n, water));
	}

	// build grid on the buildable discs
	if (build_grid_strength > 0.0) {
		float inside = max(max(disc_inside(build_disc_a, p), disc_inside(build_disc_b, p)), disc_inside(build_disc_c, p));
		inside *= 1.0 - in_pond;
		vec2 gd = min(fract(p.xz), 1.0 - fract(p.xz)) / max(fwidth(p.xz), vec2(1e-4));
		float line = 1.0 - clamp(min(gd.x, gd.y) - 0.4, 0.0, 1.0);
		float fade = 1.0 - smoothstep(22.0, 55.0, cam_d);
		float g = line * inside * fade * build_grid_strength;
		albedo = mix(albedo, grid_color, g * 0.45);
		EMISSION = grid_color * g * 0.06;
	}

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	AO = 1.0 - (hollow_s * 0.45 + hollow_l * 0.1) * (1.0 - water);
	AO_LIGHT_AFFECT = 0.15;
}
