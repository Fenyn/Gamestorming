// The valley: meadow and fields by the ridge, stripped grey ground at the wall, a river, a road and cloud shadow over all.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec2 road[14];
uniform vec2 river[14];
uniform vec4 greens[8] : source_color;
uniform vec4 earth : source_color;
uniform vec4 rock : source_color;
uniform vec4 straw : source_color;
uniform vec4 dead : source_color;
uniform float farm_from = 180.0;
uniform float road_wide = 7.0;
uniform float river_wide = 34.0;
uniform float blight = 1150.0;
uniform float wild = 0.0;
// Three waters of eight points each, half their widths, and the pond: middle and reach.
uniform vec2 water[24];
uniform vec3 water_wide;
uniform vec4 pond;
uniform float ford = -232.0;
uniform vec3 shine : source_color = vec3(0.8, 0.86, 0.9);
//AIR
varying vec3 at;
varying vec3 way;

float line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 0.001), 0.0, 1.0));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = NORMAL;
}

void fragment() {
	vec2 p = at.xz;
	float d = distance(at, CAMERA_POSITION_WORLD);
	float dd = d + (soft(at.xz / 11.0) - 0.5) * 70.0 * wild;
	float px = max(0.06, d / 900.0);
	p = floor(p / px) * px;
	// Seen this low the ground is foreshortened, so its patches run long the other way.
	vec2 q = mix(p, vec2(p.x * 1.3, p.y * 0.17 + at.y * 0.5), wild * smoothstep(8.0, 60.0, d));
	float n = soft(q / 14.0) * 0.3 + soft(q / 60.0) * 0.35 + soft(q / 240.0) * 0.35;
	vec3 c = greens[clamp(int(floor(n * 6.0)) + 1, 1, 6)].rgb;
	if (d < 160.0) {
		float fine = soft(q / 0.7) * 0.4 + soft(q / 3.1) * 0.6;
		c = mix(greens[clamp(int(floor(fine * 5.0)) + 2, 2, 6)].rgb, c, smoothstep(40.0, 160.0, dd));
	}
	// Storm light takes the colour out of the pasture.
	c = mix(c, vec3(dot(c, vec3(0.3, 0.55, 0.15))) * vec3(1.12, 1.0, 0.66), wild * 0.42 * smoothstep(90.0, 520.0, d));
	float from_city = length((p - city.xz) * vec2(0.78, 1.0)) + (soft(p / 170.0) - 0.5) * 460.0 + (soft(p / 50.0) - 0.5) * 120.0;
	float sick = 1.0 - smoothstep(blight * 0.8, blight * 1.35, from_city);
	// Strips of farmland, each field its own way and its own crop.
	vec2 lot = vec2(p.x + soft(p / 300.0) * 90.0, p.y * 1.0 + soft(p / 260.0 + 9.0) * 90.0) / vec2(120.0, 88.0);
	vec2 id = floor(lot), in_lot = fract(lot);
	float farm = smoothstep(0.5, 0.52, soft(id / 3.3 + 1.7)) * step(farm_from, d) * step(from_city, blight * 2.6);
	float crop = hash(id + 3.0);
	float furrow = step(0.5, fract((crop > 0.5 ? p.x : p.y) / 14.0));
	vec3 field = crop < 0.3 ? mix(straw.rgb, straw.rgb * 0.86, furrow) : crop < 0.55 ? mix(greens[5].rgb, greens[4].rgb, furrow) : crop < 0.75 ? mix(earth.rgb, earth.rgb * 0.8, furrow) : greens[6].rgb;
	float hedge = step(min(min(in_lot.x, 1.0 - in_lot.x) * 120.0, min(in_lot.y, 1.0 - in_lot.y) * 88.0), 4.0 + px);
	c = mix(c, mix(field, greens[1].rgb, hedge), farm * (1.0 - sick));
	// Pasture gone back to rough grass, bramble and bare earth.
	float rough = floor(smoothstep(0.4, 0.68, soft(q / 58.0 + 5.0) * 0.6 + soft(q / 15.0) * 0.4) * 4.0) / 4.0;
	c = mix(c, mix(straw.rgb * 0.62, greens[1].rgb, step(0.55, soft(p / 31.0 + 8.0))), rough * wild * 0.75 * smoothstep(230.0, 520.0, dd));
	vec3 bare = mix(dead.rgb, dead.rgb * 0.62, step(0.52, n)) * (0.82 + 0.3 * step(0.6, soft(p / 26.0)));
	// Grass goes yellow before it goes altogether.
	float dry = 1.0 - smoothstep(blight * 1.25, blight * 1.75, from_city);
	c = mix(c, mix(straw.rgb * 0.72, earth.rgb * 0.8, step(0.5, n)), floor(dry * 4.0 + soft(p / 17.0) * 0.99) / 4.0 * 0.7);
	c = mix(c, bare, floor(sick * 4.0 + soft(p / 20.0) * 0.99) / 4.0);
	float steep = 1.0 - smoothstep(0.62, 0.8, normalize(way).y);
	c = mix(c, rock.rgb * (0.65 + 0.6 * step(0.5, soft(vec2((p.x + p.y) / 7.0, at.y / 26.0)))), steep);
	float r = 1e9, s = 1e9;
	for (int i = 0; i < 13; i++) { r = min(r, line(p, road[i], road[i + 1])); s = min(s, line(p, river[i], river[i + 1])); }
	float wob = (soft(p / 22.0) - 0.5) * 16.0;
	vec3 up = normalize(way);
	if (wild > 0.0) {
		r = 1e9;
		for (int i = 0; i < 13; i++) r = min(r, line(at.xz, road[i], road[i + 1]));
		float half_wide = 1.55 + min(d * 0.0052, road_wide + 2.0);
		float ragged = (soft(at.xz * 1.1) - 0.5) * 0.7 + (soft(at.xz / 9.0) - 0.5) * 0.9 * smoothstep(50.0, 300.0, d);
		float in_road = r + ragged;
		if (in_road < half_wide) {
			vec3 track = mix(earth.rgb, vec3(0.36, 0.28, 0.2), smoothstep(60.0, 400.0, d)) * (d < 120.0 && soft(at.xz * vec2(1.2, 0.35)) > 0.55 ? 1.06 : 0.94);
			float rut = abs(r - half_wide * 0.5);
			track *= rut < half_wide * 0.13 ? mix(mix(0.93, 0.68, smoothstep(14.0, 45.0, d)), 0.95, smoothstep(60.0, 220.0, d)) : 1.0;
			if (r < half_wide * 0.17 && soft(at.xz * vec2(0.9, 0.3)) > 0.42 + smoothstep(50.0, 160.0, d)) track = mix(track, c, 0.75);
			// The Old Road was paved once.
			float laid = smoothstep(-205.0, -250.0, at.z) * step(0.36, soft(at.xz / vec2(1.6, 2.6)));
			track = mix(track, vec3(0.44, 0.43, 0.41) * (0.8 + 0.4 * hash(floor(at.xz / vec2(1.3, 2.2)))), laid * 0.75);
			c = in_road > half_wide * 0.86 ? mix(track, c, 0.55) : track;
		}
	} else if (r + wob * 0.12 * smoothstep(60.0, 300.0, d) + (soft(p * 1.4) - 0.5) * 0.8 < 1.5 + min(d * 0.012, road_wide)) c = mix(earth.rgb, vec3(0.42, 0.38, 0.34), sick) * (soft(p / 3.0) > 0.5 ? 1.05 : 0.9);
	float wet = 1e9;
	if (wild > 0.0) {
		for (int k = 0; k < 3; k++) {
			float w = 1e9;
			for (int i = 0; i < 7; i++) w = min(w, line(at.xz, water[k * 8 + i], water[k * 8 + i + 1]));
			wet = min(wet, w - water_wide[k]);
		}
		wet = min(wet, (length((at.xz - pond.xy) / pond.zw) - 1.0) * pond.w);
		wet += (soft(at.xz / 5.0) - 0.5) * 2.2;
		if (wet < 2.2 && wet >= 0.0) c = mix(earth.rgb * 1.25, vec3(0.5, 0.45, 0.36), step(0.5, soft(at.xz / 1.7)));
	}
	c = lit(c, up, at, 1.0);
	if (wet < 0.0) {
		// Blue under the Hollow's sky, slate under the storm.
		vec3 deep = mix(vec3(0.035, 0.15, 0.27), vec3(0.09, 0.11, 0.14), smoothstep(140.0, 420.0, d));
		vec3 shallow = mix(vec3(0.16, 0.27, 0.32), vec3(0.2, 0.22, 0.24), smoothstep(140.0, 420.0, d));
		c = mix(shallow, deep, floor(smoothstep(0.0, -2.6, wet) * 3.0) / 3.0);
		c += vec3(0.16, 0.2, 0.22) * step(0.74, soft(vec2(at.x / 3.0 + TIME * 0.25, at.z * 1.6)));
		// The road goes through the ford on its stones.
		if (abs(at.z - ford) < 14.0 && r < 3.4) c = mix(c, vec3(0.25, 0.24, 0.22) * (0.8 + 0.5 * hash(floor(at.xz / 1.2))), step(0.45, soft(at.xz / 1.1)));
	}
	if (wild > 0.0) {}
	else if (s + wob < river_wide) c = mix(shine, smog_colour * 0.8, sick * 0.7) * (0.82 + 0.25 * step(0.55, soft(vec2(p.x / 60.0, p.y / 9.0))));
	else if (s + wob < river_wide + 9.0) c *= 0.66;
	ALBEDO = through_air(c, at, CAMERA_POSITION_WORLD);
}
