// Basin sky. Thin dusty air before Blue sky (stage_sky 0), breathable air after (stage_sky 1).
// stage_sky also places the sweep front: at 0.5 the lower half of the sky has turned.
// Sun and moon directions, the star rotation and the light tints come from atmosphere.gd.
shader_type sky;
render_mode disable_fog;

global uniform float planet_pressure;
global uniform float planet_humidity;
global uniform float stage_sky;
global uniform float stage_clouds;
global uniform float stage_rain;

group_uniforms bodies;
uniform vec3 sun_dir = vec3(0.0, 0.7071, 0.7071);
uniform vec3 moon_a_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_b_dir = vec3(0.0, -1.0, 0.0);
uniform mat3 star_basis = mat3(1.0);
uniform vec3 sun_tint : source_color = vec3(1.0);
uniform vec3 moon_tint : source_color = vec3(0.62, 0.72, 0.9);
uniform float moon_light = 0.0;

group_uniforms thin_air;
uniform float thin_dust_zenith = 0.0005;
uniform float thin_dust_horizon = 0.40;
uniform float thin_dust_falloff = 0.14;
uniform vec3 thin_dust_albedo : source_color = vec3(0.99, 0.80, 0.58);
uniform vec3 thin_dust_g = vec3(0.40, 0.42, 0.46);
uniform vec3 thin_gas = vec3(0.0004, 0.0009, 0.0022);
uniform float thin_horizon_eps = 0.03;
uniform float thin_energy = 3.0;
uniform float thin_fill = 0.04;
uniform vec3 thin_aureole_color : source_color = vec3(0.42, 0.62, 1.0);
uniform float thin_aureole_energy = 0.45;
uniform float thin_aureole_width_high = 0.05;
uniform float thin_aureole_width_low = 0.13;

group_uniforms breathable;
uniform float air_dust_zenith = 0.008;
uniform float air_dust_horizon = 0.06;
uniform float air_dust_falloff = 0.12;
uniform vec3 air_sunset_color : source_color = vec3(1.0, 0.38, 0.08);
uniform float air_sunset_energy = 2.2;
uniform vec3 air_belt_color : source_color = vec3(0.85, 0.55, 0.62);
uniform float air_belt_energy = 0.18;
uniform vec3 air_dust_albedo : source_color = vec3(0.98, 0.96, 0.93);
uniform vec3 air_dust_g = vec3(0.64, 0.65, 0.67);
uniform vec3 air_gas = vec3(0.032, 0.075, 0.19);
uniform float air_horizon_eps = 0.045;
uniform float air_energy = 2.6;
uniform float air_fill = 0.32;
uniform vec3 air_fill_color : source_color = vec3(0.55, 0.72, 1.0);
uniform vec3 air_ozone = vec3(0.010, 0.030, 0.0015);
uniform float sun_path_lift = 0.35;
// Thicker air past haze_pressure_hi brightens the multiple-scattering fill, on a log scale up to
// air_fill_pressure_top, where the fill is (1 + air_fill_pressure_gain) times as bright.
uniform float air_fill_pressure_gain = 0.3;
uniform float air_fill_pressure_top = 60.0;

group_uniforms haze;
uniform float haze_pressure_lo = 0.6;
uniform float haze_pressure_hi = 6.3;
uniform float haze_pressure_gain = 0.8;
uniform float haze_humidity_gain = 0.4;

group_uniforms sweep;
uniform float sweep_soft = 0.03;
uniform float sweep_waves = 0.07;
uniform float sweep_streaks = 0.02;
uniform float sweep_rim_width = 0.012;
uniform float sweep_trail = 0.07;
uniform float sweep_rim_energy = 0.55;
uniform float sweep_trail_energy = 0.22;
uniform vec3 sweep_rim_color : source_color = vec3(0.72, 0.92, 1.0);

group_uniforms sun_disc;
uniform float sun_radius_thin = 0.0075;
uniform float sun_radius_air = 0.0105;
uniform float sun_energy = 60.0;
uniform float sun_aureole_thin = 0.9;
uniform float sun_aureole_air = 0.35;

group_uniforms night;
uniform vec3 night_color : source_color = vec3(0.020, 0.024, 0.040);
uniform vec3 airglow_color : source_color = vec3(0.18, 0.42, 0.24);
uniform float airglow_energy = 0.010;
uniform float star_energy = 1.0;
uniform float star_wash = 30.0;
uniform vec3 band_axis = vec3(0.30, 0.80, 0.52);
uniform float band_energy = 0.018;

group_uniforms moons;
uniform float moon_a_radius = 0.052;
uniform float moon_b_radius = 0.021;
uniform vec3 moon_a_albedo : source_color = vec3(0.80, 0.77, 0.72);
uniform vec3 moon_b_albedo : source_color = vec3(0.55, 0.46, 0.40);
uniform float moon_energy = 1.4;

group_uniforms ground;
// What the ambient light sees below the horizon. The view keeps the horizon colour there,
// because distant fog samples it.
uniform vec3 ground_bounce_albedo : source_color = vec3(0.45, 0.32, 0.24);
uniform float ground_bounce_sun = 0.35;

group_uniforms clouds;
uniform float cloud_scale = 0.9;
uniform vec2 cloud_wind = vec2(0.010, 0.004);
uniform vec2 cirrus_wind = vec2(0.006, 0.0015);
uniform vec3 cloud_shadow_color : source_color = vec3(0.30, 0.33, 0.40);
uniform float rain_sky_dim = 0.65;
// How much light the storm deck sends down, against a fair-weather heap at 1.
uniform float rain_cloud_albedo = 0.5;
// Under the storm the deck is paler toward the horizon, so the rim stands out against it.
uniform float rain_horizon_lift = 0.9;
uniform float rain_horizon_height = 0.3;
// The storm deck at night, against the same deck by day, so it stays darker than the moonlit heaps.
uniform float rain_night_deck = 0.65;
group_uniforms;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash23(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec2 grad2(vec2 p) {
	float a = hash12(p) * 6.2831853;
	return vec2(cos(a), sin(a));
}

float gnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad2(i), f);
	float b = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.5 + 0.5;
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
			mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

float fbm2(vec2 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < octaves; i++) {
		sum += amp * gnoise2(p);
		norm += amp;
		p = rot * p * 2.03 + vec2(17.1, 9.3);
		amp *= 0.5;
	}
	return sum / norm;
}

float fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < octaves; i++) {
		sum += amp * vnoise3(p);
		norm += amp;
		p = p * 2.07 + vec3(11.3, 5.7, 3.1);
		amp *= 0.5;
	}
	return sum / norm;
}

// Henyey-Greenstein, normalised so an isotropic medium gives 1.
vec3 phase_hg(float mu, vec3 g) {
	vec3 g2 = g * g;
	vec3 denom = max(vec3(1.0) + g2 - 2.0 * g * mu, vec3(1e-4));
	return (vec3(1.0) - g2) / (denom * sqrt(denom));
}

float airmass(float h, float eps) {
	return 1.0 / (max(h, 0.0) + eps);
}

// Single scattering with a fixed sun transmittance along the view ray, plus a flat
// multiple-scattering fill. The dust profile is shaped by hand: thin at the zenith,
// thick in a layer that hugs the horizon.
vec3 air_light(vec3 d, vec3 s, float k, float haze_mult, float fill_mult, out vec3 view_trans) {
	float h = max(d.y, 0.0);
	float mu = dot(d, s);

	float dust_z = mix(thin_dust_zenith, air_dust_zenith, k);
	float dust_hz = mix(thin_dust_horizon, air_dust_horizon, k);
	float dust_fall = mix(thin_dust_falloff, air_dust_falloff, k);
	vec3 albedo = mix(thin_dust_albedo, air_dust_albedo, k);
	vec3 g = mix(thin_dust_g, air_dust_g, k);
	vec3 gas = mix(thin_gas, air_gas, k);
	float eps = mix(thin_horizon_eps, air_horizon_eps, k);
	float energy = mix(thin_energy, air_energy, k);
	float fill = mix(thin_fill, air_fill * fill_mult, k);
	vec3 fill_col = mix(albedo, air_fill_color, k);
	vec3 ozone = air_ozone * k;

	float m_view = airmass(h, eps);
	vec3 tau_gas = gas * m_view;
	float tau_dust = (dust_z + dust_hz * exp(-h / dust_fall)) * haze_mult;
	vec3 tau = tau_gas + vec3(tau_dust) + ozone * m_view;
	view_trans = exp(-tau);

	// Sun below the horizon keeps reddening and fades out over the twilight. Light scattered
	// high in the sky crossed less air on its way in, hence the view height in the sun path.
	float sy = s.y;
	float sy_path = max(sy, 0.0) + sun_path_lift * h;
	float m_sun = airmass(sy_path, eps) + max(-sy, 0.0) * 260.0;
	float dust_sun = (dust_z + dust_hz * exp(-sy_path / dust_fall)) * haze_mult;
	vec3 sun_trans = exp(-(gas * m_sun + vec3(dust_sun) * mix(0.35, 1.0, k) + ozone * m_sun));
	float twilight = smoothstep(-0.15, 0.02, sy);
	// the dust sits low, so a low sun lights less of it
	float sun_height = mix(0.35, 1.0, smoothstep(-0.05, 0.45, sy));

	vec3 rayleigh = gas * 0.75 * (1.0 + mu * mu);
	vec3 mie = vec3(tau_dust) * albedo * phase_hg(mu, g);
	vec3 scatter = (rayleigh * m_view + mie) / max(tau, vec3(1e-5));
	vec3 single = scatter * (vec3(1.0) - view_trans);

	float sun_up = smoothstep(-0.25, 0.35, sy) * mix(0.35, 1.0, smoothstep(0.0, 0.4, sy));
	vec3 multi = fill * fill_col * (vec3(1.0) - view_trans) * sun_up;

	// Once the sun is down, what light is left gathers on the sun's side of the sky.
	vec2 dh = d.xz;
	vec2 sh = s.xz;
	float toward = dot(dh, sh) * inversesqrt(max(dot(dh, dh) * dot(sh, sh), 1e-8));
	float side = 0.12 + 0.88 * pow(0.5 + 0.5 * toward, 3.0);
	float side_w = mix(1.0, side, smoothstep(0.0, -0.08, sy));

	vec3 col = energy * twilight * sun_trans * single * mix(sun_height, 1.0, k) * side_w;
	col += energy * multi * mix(vec3(1.0), sun_trans, 0.5) * side_w;

	float ang = length(d - s);
	float low_sun = 1.0 - smoothstep(-0.05, 0.5, sy);

	// Thin dusty air throws a blue glow round the sun, widest when the sun is low.
	float aur_w = mix(thin_aureole_width_high, thin_aureole_width_low, low_sun);
	float aur = exp(-ang / aur_w) + 0.2 * exp(-ang / (aur_w * 2.5));
	col += thin_aureole_color * thin_aureole_energy * aur * (1.0 - k) * twilight * mix(1.0, 2.4, low_sun);

	// Breathable air: a warm glow along the horizon on the sun's side, and a pink band
	// opposite, while the sun is low.
	float dusk = (1.0 - smoothstep(0.0, 0.35, sy)) * smoothstep(-0.10, 0.0, sy) * k;
	float warm = (exp(-ang / 0.30) + 0.45 * exp(-ang / 0.9)) * exp(-h / 0.2);
	col += air_sunset_color * air_sunset_energy * warm * dusk;
	float belt = exp(-pow((h - 0.07) / 0.07, 2.0)) * max(-mu, 0.0);
	col += air_belt_color * air_belt_energy * belt * dusk;
	return col;
}

vec3 star_tint(float t) {
	vec3 blue = vec3(0.70, 0.80, 1.0);
	vec3 white = vec3(1.0);
	vec3 yellow = vec3(1.0, 0.88, 0.66);
	vec3 orange = vec3(1.0, 0.70, 0.48);
	if (t < 0.25) return mix(blue, white, t / 0.25);
	if (t < 0.70) return mix(white, yellow, (t - 0.25) / 0.45);
	return mix(yellow, orange, (t - 0.70) / 0.30);
}

// One star per cell on a cube-face grid. The star sits inside the middle 60% of its cell,
// so a star never crosses a cell edge and needs no neighbour lookups.
vec3 star_layer(vec3 d, float cells, float keep, float size, float gain, float px, float seed) {
	vec3 a = abs(d);
	vec2 uv;
	float face;
	if (a.x >= a.y && a.x >= a.z) {
		uv = d.yz / a.x;
		face = d.x > 0.0 ? 0.0 : 1.0;
	} else if (a.y >= a.z) {
		uv = d.xz / a.y;
		face = d.y > 0.0 ? 2.0 : 3.0;
	} else {
		uv = d.xy / a.z;
		face = d.z > 0.0 ? 4.0 : 5.0;
	}
	vec2 cell = floor((uv * 0.5 + 0.5) * cells);
	vec3 key = vec3(cell, face * 131.0 + seed);
	if (hash13(key) > keep) {
		return vec3(0.0);
	}
	vec2 suv = (cell + 0.2 + 0.6 * hash23(key + 7.7)) / cells * 2.0 - 1.0;
	vec3 sd;
	if (face < 1.5) {
		sd = vec3(face < 0.5 ? 1.0 : -1.0, suv.x, suv.y);
	} else if (face < 3.5) {
		sd = vec3(suv.x, face < 2.5 ? 1.0 : -1.0, suv.y);
	} else {
		sd = vec3(suv.x, suv.y, face < 4.5 ? 1.0 : -1.0);
	}
	sd = normalize(sd);
	vec3 diff = d - sd;
	float dist2 = dot(diff, diff);
	float mag = pow(hash13(key + 3.1), 9.0);
	float r = px * size * (0.7 + 0.6 * mag);
	float core = exp(-dist2 / (r * r));
	return star_tint(hash13(key + 5.3)) * core * (0.025 + 2.5 * mag) * gain;
}

// rgb lit colour and coverage of a moon disc, lit by the sun direction s.
vec4 moon_disc(vec3 d, vec3 md, float radius, vec3 s, vec3 albedo, float px, float seed, bool detail) {
	float c = dot(d, md);
	if (c < cos(radius * 1.15)) {
		return vec4(0.0);
	}
	vec3 up_ref = abs(md.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 t = normalize(cross(up_ref, md));
	vec3 b = cross(md, t);
	vec2 q = vec2(dot(d, t), dot(d, b)) / sin(radius);
	float r2 = dot(q, q);
	float aa = 1.5 * px / radius;
	float cover = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, sqrt(r2));
	if (cover <= 0.0) {
		return vec4(0.0);
	}
	float z = sqrt(max(1.0 - r2, 0.0));
	vec3 n = normalize(q.x * t + q.y * b - z * md);
	float lit = max(dot(n, s), 0.0);
	// soft terminator
	lit = smoothstep(0.0, 0.18, lit) * (0.35 + 0.65 * lit);
	vec3 local = vec3(q, z);
	float surf = 1.0;
	if (detail) {
		float maria = fbm3(local * 2.2 + seed, 4);
		surf = mix(0.62, 1.08, smoothstep(0.35, 0.65, maria));
		float pits = fbm3(local * 9.0 + seed * 3.0, 3);
		surf *= mix(0.78, 1.06, smoothstep(0.30, 0.55, pits));
	}
	// darker limb
	surf *= 0.8 + 0.2 * z;
	vec3 col = albedo * surf * lit * moon_energy;
	// a trace of light on the night side so the disc reads against the stars
	col += albedo * 0.012;
	return vec4(col, cover);
}

// Cloud layers on a curved plane overhead. rgb is the lit colour, a the coverage.
vec4 cloud_layers(vec3 d, vec3 s, vec3 sun_col, vec3 amb, float clouds, float rain, float time, int octaves) {
	if (d.y <= 0.0) {
		return vec4(0.0);
	}
	float horizon_fade = smoothstep(0.0, 0.22, d.y);
	vec2 p = d.xz / (d.y + 0.11) * cloud_scale;
	vec2 sun_step = normalize(s.xz + vec2(1e-4)) * 0.10;
	float mu = dot(d, s);

	amb = mix(amb, vec3(dot(amb, vec3(0.2126, 0.7152, 0.0722))), rain * 0.7);

	// high streaks arrive first
	float cirrus_cover = smoothstep(0.05, 0.5, clouds) * 0.5 * (1.0 - rain);
	vec4 result = vec4(0.0);
	if (cirrus_cover > 0.001) {
		vec2 pc = p * vec2(0.3, 1.5) + cirrus_wind * time * 20.0;
		float n = clamp((fbm2(pc, octaves) - 0.5) * 2.2 + 0.5, 0.0, 1.0);
		float a = smoothstep(1.0 - cirrus_cover, 1.0 - cirrus_cover + 0.35, n) * 0.6;
		vec3 col = sun_col * 1.15 + amb * 0.9 + sun_col * pow(max(mu, 0.0), 6.0) * 1.5;
		result = vec4(col, a * horizon_fade);
	}

	// low heaps, then a closed grey deck with rain
	float cover = smoothstep(0.3, 1.0, clouds) * 0.55 + rain * 0.5;
	if (cover > 0.001) {
		vec2 pl = p * 1.3 + cloud_wind * time * 20.0;
		vec2 warp = vec2(fbm2(pl * 0.5 + 3.1, 3), fbm2(pl * 0.5 + 7.7, 3)) - 0.5;
		pl += warp * 0.9;
		float n = clamp((fbm2(pl, octaves) - 0.5) * 2.0 + 0.5, 0.0, 1.0);
		float n_sun = clamp((fbm2(pl + sun_step, octaves) - 0.5) * 2.0 + 0.5, 0.0, 1.0);
		float soft = mix(0.20, 0.5, rain);
		float dens = max(smoothstep(1.0 - cover, 1.0 - cover + soft, n), rain * 0.88);
		float lit = clamp(0.6 + (n - n_sun) * 3.0, 0.15, 1.0);
		float thick = smoothstep(1.0 - cover, 1.0, n);
		float albedo = mix(1.0, rain_cloud_albedo, rain);
		vec3 shade = mix(vec3(1.0), cloud_shadow_color, thick * mix(0.6, 0.9, rain));
		vec3 col = (sun_col * lit * 1.05 + amb * 1.1) * shade * albedo;
		col *= 1.0 + rain * rain_horizon_lift * (1.0 - smoothstep(0.0, rain_horizon_height, d.y));
		col *= mix(1.0, mix(rain_night_deck, 1.0, smoothstep(-0.12, 0.10, s.y)), rain);
		col += sun_col * pow(max(mu, 0.0), 10.0) * (1.0 - dens) * 2.0 * (1.0 - rain);
		float a = dens * mix(0.92, 1.0, rain) * horizon_fade;
		result.rgb = mix(result.rgb, col, a);
		result.a = result.a + a * (1.0 - result.a);
	}
	return result;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = normalize(sun_dir);
	float stage = clamp(stage_sky, 0.0, 1.0);

	// Sweep front. Elevation 0 at the horizon and 1 overhead. Long waves and fine upright
	// streaks bend the edge, and both drift as the front climbs.
	float elev = asin(clamp(d.y, -1.0, 1.0)) / (0.5 * PI);
	float e0 = max(elev, 0.0);
	float reach = sweep_soft + sweep_waves + sweep_streaks + sweep_rim_width * 2.0;
	float front = mix(-reach, 1.0 + reach, stage);
	float ragged = 0.0;
	if (stage > 0.0 && stage < 1.0) {
		float waves = fbm3(d * 1.4 + vec3(0.0, -front * 1.2, 0.0), 2) - 0.5;
		float streaks = vnoise3(d * vec3(11.0, 1.8, 11.0) + vec3(0.0, -front * 3.0, 0.0)) - 0.5;
		ragged = waves * 2.0 * sweep_waves + streaks * 2.0 * sweep_streaks;
	}
	float e = e0 + ragged;
	float k = 1.0 - smoothstep(front - sweep_soft, front + sweep_soft, e);
	if (stage <= 0.0) {
		k = 0.0;
	}
	if (stage >= 1.0) {
		k = 1.0;
	}

	float p_k = clamp((planet_pressure - haze_pressure_lo) / max(haze_pressure_hi - haze_pressure_lo, 1e-3), 0.0, 1.0);
	float haze_mult = 1.0 + haze_pressure_gain * p_k + haze_humidity_gain * clamp(planet_humidity / 100.0, 0.0, 1.0);
	float p_hi = log(max(planet_pressure, haze_pressure_hi) / haze_pressure_hi) / log(max(air_fill_pressure_top / haze_pressure_hi, 1.001));
	float fill_mult = 1.0 + air_fill_pressure_gain * clamp(p_hi, 0.0, 1.0);

	vec3 view_trans;
	vec3 col = air_light(d, s, k, haze_mult, fill_mult, view_trans);

	float day = smoothstep(-0.12, 0.10, s.y);
	float h = max(d.y, 0.0);

	// night floor and the green airglow
	vec3 night = night_color * (0.35 + 0.65 * exp(-h / 0.35));
	night += airglow_color * airglow_energy * exp(-h / 0.09) * (1.0 - 0.5 * k);
	col += night * (1.0 - day);

	// The edge of the sweep: a thin bright seam, and a glow that trails into the new blue.
	float rim_on = smoothstep(0.0, 0.04, stage) * (1.0 - smoothstep(0.93, 1.0, stage));
	float x = e - front;
	float seam = exp(-x * x / (sweep_rim_width * sweep_rim_width));
	float trail = x < 0.0 ? exp(x / sweep_trail) : exp(-x * x / (sweep_rim_width * sweep_rim_width));
	float rim = (seam * sweep_rim_energy + trail * sweep_trail_energy) * rim_on;
	col += sweep_rim_color * rim * (0.15 + 0.85 * day) * smoothstep(-0.02, 0.02, d.y);

	float rain = clamp(stage_rain, 0.0, 1.0);
	float clouds = clamp(stage_clouds, 0.0, 1.0);
	col *= mix(1.0, rain_sky_dim, rain);

	if (!AT_CUBEMAP_PASS) {
		float px = max(length(dFdx(d)), length(dFdy(d)));
		px = max(px, 1e-4);
		float above = smoothstep(-0.01, 0.03, d.y);
		vec3 bodies = vec3(0.0);

		// stars, rotating with the sky
		float sky_lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float star_vis = exp(-sky_lum * star_wash) * above * (1.0 - rain);
		vec4 moon_a = vec4(0.0);
		vec4 moon_b = vec4(0.0);
		if (star_vis > 0.002) {
			vec3 ds = star_basis * d;
			float twinkle = 1.0 + k * 0.35 * (1.0 - h) * sin(TIME * 7.0 + hash13(floor(ds * 300.0)) * 40.0);
			float band_d = dot(ds, normalize(band_axis));
			float band = exp(-band_d * band_d / 0.03);
			float clump = fbm3(ds * 7.0, 4);
			float rift = 1.0 - 0.75 * exp(-pow(band_d - 0.025, 2.0) / 0.0012) * smoothstep(0.35, 0.7, fbm3(ds * 4.0 + 9.0, 3));
			vec3 stars = star_layer(ds, 120.0, 0.30 + 0.45 * band * smoothstep(0.3, 0.7, clump), 0.6, 0.5, px, 1.0);
			stars += star_layer(ds, 50.0, 0.45, 0.75, 1.0, px, 2.0);
			stars += star_layer(ds, 16.0, 0.50, 0.95, 2.8, px, 3.0);
			vec3 glow = vec3(0.85, 0.82, 1.0) * band * smoothstep(0.3, 0.8, clump) * rift * band_energy;
			bodies += (stars * twinkle * star_energy + glow) * star_vis;
		}
		moon_a = moon_disc(d, normalize(moon_a_dir), moon_a_radius, s, moon_a_albedo, px, 3.0, true);
		moon_b = moon_disc(d, normalize(moon_b_dir), moon_b_radius, s, moon_b_albedo, px, 8.0, true);
		// the near moon passes in front of the far one
		bodies = mix(bodies, moon_a.rgb, moon_a.a);
		bodies = mix(bodies, moon_b.rgb, moon_b.a * (1.0 - moon_a.a));

		// sun disc with limb darkening, harder and smaller in thin air
		float sun_r = mix(sun_radius_thin, sun_radius_air, k);
		vec3 sd = d - s;
		float dist = length(sd);
		float edge = mix(1.2 * px, 0.25 * sun_r, k);
		float disc = 1.0 - smoothstep(sun_r - edge, sun_r + edge, dist);
		float limb = sqrt(max(1.0 - pow(min(dist / sun_r, 1.0), 2.0), 0.0));
		vec3 sun_col = sun_tint * sun_energy * disc * (0.55 + 0.45 * limb);
		float aureole = mix(sun_aureole_thin, sun_aureole_air, k);
		float aw = mix(0.010, 0.05, k);
		vec3 aur_col = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.95, 0.85), k);
		sun_col += aur_col * sun_tint * aureole * exp(-dist / aw) * 3.0;
		bodies += sun_col * (1.0 - moon_a.a) * (1.0 - moon_b.a) * above;

		col += bodies * view_trans * (1.0 - 0.85 * rain);
	}

	vec3 dummy;
	vec3 zenith_light = air_light(vec3(0.0, 1.0, 0.0), s, k, haze_mult, fill_mult, dummy);

	if (AT_CUBEMAP_PASS && d.y < 0.0) {
		vec3 sky_in = zenith_light * 1.5 + col * 0.5;
		vec3 bounce = ground_bounce_albedo * (sky_in + sun_tint * ground_bounce_sun * max(s.y, 0.0) * day * (1.0 - 0.7 * rain));
		col = mix(col, bounce, smoothstep(0.0, -0.12, d.y));
	}

	if (clouds > 0.0 || rain > 0.0) {
		vec3 amb = zenith_light * 1.4 + night_color * (1.0 - day) * 2.0;
		vec3 sun_light = sun_tint * smoothstep(-0.06, 0.12, s.y) * 0.9 + moon_tint * moon_light;
		int oct = AT_CUBEMAP_PASS ? 3 : 5;
		vec4 cl = cloud_layers(d, s, sun_light, amb, clouds, rain, TIME, oct);
		col = mix(col, cl.rgb, cl.a);
	}

	COLOR = max(col, vec3(0.0));
}
