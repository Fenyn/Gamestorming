// The helmet visor, drawn over the whole screen under the HUD. Every layer is one amount from 0
// to 1 set by scripts/ui/visor.gd. glass_map (tools/assets/build_visor_textures.gd): R frost
// density, G frost growth time, B a random value per block for glints, A dust film variation.
shader_type canvas_item;
render_mode unshaded;

global uniform float sun_factor;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D glass_map : filter_linear_mipmap, repeat_disable;

uniform float glass : hint_range(0.0, 1.0) = 1.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float dust : hint_range(0.0, 1.0) = 0.0;
// 0 when no wipe runs, else how far the refill wipe has spread from the centre.
uniform float dust_wipe : hint_range(0.0, 1.0) = 0.0;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
// The failing view (strain and blackout, shaped in visor.gd). Distances are in half screen heights
// from the centre across an oval vision_squash times as tall as it is wide: the dark starts at
// vision_edge and reaches vision_dark vision_soft further out.
uniform float vision_squash = 0.6;
uniform float vision_edge = 2.0;
uniform float vision_soft = 0.75;
uniform float vision_dark : hint_range(0.0, 1.0) = 0.0;
// Colour drained and blur in mip levels at the edge of view, reached vision_focus of the way across
// the soft width; the haze pair covers the whole view.
uniform float vision_focus : hint_range(0.05, 1.0) = 0.6;
uniform float vision_grey : hint_range(0.0, 1.0) = 0.0;
uniform float vision_blur = 0.0;
uniform float haze_grey : hint_range(0.0, 1.0) = 0.0;
uniform float haze_blur = 0.0;
uniform float suit_front : hint_range(0.0, 1.0) = 0.0;
uniform float suit_melt : hint_range(0.0, 1.0) = 0.0;
uniform float suit_flash : hint_range(0.0, 1.0) = 0.0;
// Where the shine has got to as it crosses the glass, top left to bottom right.
uniform float suit_sweep : hint_range(0.0, 1.0) = 0.0;
uniform float visor_time = 0.0;
// The sun's place on screen in UV, and how squarely the camera faces it, times its light.
uniform vec2 sun_screen = vec2(0.5, -2.0);
uniform float sun_glint : hint_range(0.0, 1.0) = 0.0;
// 1 bends the scene through drops; 0 keeps the drops' shading but samples the scene straight.
uniform float refraction : hint_range(0.0, 1.0) = 1.0;

// Columns of running drops; cell height in column widths.
const float RUN_CELL = 3.0;
const float LENS = 2.6;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// Rounded-rectangle distance: 1 on the screen edges, about 1.19 in the corners.
float rect_dist(vec2 v) {
	vec2 a = v * v;
	return sqrt(sqrt(a.x * a.x + a.y * a.y));
}

float path_x(float x0, float y, vec3 h) {
	return x0 + (h.x - 0.5) * 0.3 * y + 0.07 * sin(y * 9.0 + h.z * 40.0) + 0.012 * sin(y * 23.0 + h.x * 17.0);
}

// A drop on glass: the scene inside it turns over, light from above gathers in a bright crescent
// along its lower edge, and its upper edge goes dark. d is from the drop's centre, r its radius.
void shade_drop(vec2 d, float dist, float r, float m, inout float rim, inout float spec) {
	float edge = smoothstep(0.5 * r, r, dist);
	rim = max(rim, edge * clamp(0.35 - d.y / r, 0.0, 1.0) * m);
	float low = edge * clamp(d.y / r * 1.4, 0.0, 1.0) * 0.7;
	float dot_hi = smoothstep(0.2 * r, 0.05 * r, length(d - r * vec2(-0.28, -0.5)));
	spec = max(spec, max(low, dot_hi) * m);
}

// Drops that run down in jerks, leaving a wet trail and small droplets. p is in screen-height
// units with y down; cols is columns per screen height. A melt_front of 0 or more keeps drops to
// cells near the screen edge that the Soft suit front has passed, where the frost was.
void run_drops(vec2 p, float cols, float speed, float density, float seed, float t, float aspect, float melt_front,
		inout vec2 lens, inout float cover, inout float rim, inout float spec, inout float trail) {
	vec2 q = p * cols;
	float col_id = floor(q.x);
	float col_h = hash12(vec2(col_id, seed));
	q.y = q.y / RUN_CELL + col_h * 7.0;
	vec2 id = vec2(col_id, floor(q.y));
	vec2 f = vec2(fract(q.x), fract(q.y));
	vec3 h = hash33(vec3(id, seed));
	float present = clamp((density - h.x) * 4.0, 0.0, 1.0);
	if (melt_front >= 0.0) {
		vec2 c = vec2((col_id + 0.5) / cols, (id.y + 0.3 - col_h * 7.0) * RUN_CELL / cols);
		vec2 cv = vec2(c.x * 2.0 / aspect, c.y * 2.0 - 1.0);
		present *= smoothstep(0.55, 0.8, rect_dist(cv)) * step(length(cv) * 0.70710678, melt_front);
	}
	if (present <= 0.0) {
		return;
	}
	float cyc = fract(t * speed * mix(0.07, 0.2, h.y) + h.z);
	float y = mix(0.1, 0.9, cyc) + 0.035 * sin(TAU * 3.0 * cyc + h.x * TAU);
	float fade = smoothstep(0.0, 0.07, cyc) * smoothstep(1.0, 0.88, cyc) * present;
	float x0 = 0.5 + (h.y - 0.5) * 0.4;
	float x = path_x(x0, y, h);
	// A running drop grows in as it breaks loose and shrinks as it leaves water behind.
	float size = smoothstep(0.0, 0.07, cyc) * mix(1.0, 0.45, cyc) * smoothstep(1.0, 0.9, cyc);
	// Thinning rain makes drops smaller rather than fainter.
	float r = max(mix(0.16, 0.26, h.y) * size * sqrt(present), 0.001);
	vec2 d = vec2(f.x - x, (f.y - y) * RUN_CELL);
	// heavy at the bottom, drawn out above
	float dist = length(vec2(d.x * (1.0 + 0.25 * clamp(-d.y / r, 0.0, 1.0)), d.y * (d.y > 0.0 ? 1.15 : 0.7)));
	float m = smoothstep(r, r * 0.8, dist) * step(0.05, size * present);
	lens += d / cols * m;
	cover = max(cover, m);
	shade_drop(d, dist, r, m, rim, spec);

	float above = (y - f.y) * RUN_CELL;
	float rb = mix(0.16, 0.26, h.y);
	float tw = rb * 0.32;
	float off = f.x - path_x(x0, f.y, h);
	float tr = smoothstep(tw, tw * 0.5, abs(off)) * smoothstep(0.0, 0.3 * r, above) * exp(-above * 0.6) * fade;
	trail = max(trail, tr);
	// The wet streak bends the scene sideways like a thin rod of water, lit on one side.
	lens.x += off / cols * tr * 1.2;
	cover = max(cover, tr * 0.4);
	rim = max(rim, tr * 0.5 * smoothstep(0.0, tw, off));
	spec = max(spec, tr * 0.35 * smoothstep(0.0, -tw, off));

	float rows = RUN_CELL * 3.0;
	float ry = f.y * rows;
	float row = floor(ry);
	float yc = (row + 0.5) / rows;
	vec3 hd = hash33(vec3(id * 3.1 + row, seed + 5.0));
	float rd = rb * mix(0.2, 0.4, hd.y);
	vec2 dd = vec2(f.x - path_x(x0, yc, h) - (hd.x - 0.5) * 0.1, (ry - row - 0.5) / 3.0);
	float left = step(yc, y - r / RUN_CELL) * step(0.3, hd.z) * exp(-(y - yc) * RUN_CELL * 0.5) * fade;
	float dl = length(dd);
	float md = smoothstep(rd, rd * 0.75, dl) * left;
	lens += dd / cols * md;
	cover = max(cover, md);
	shade_drop(dd, dl, rd, md, rim, spec);
}

// Drops that land, sit and slowly shrink; each cell gets a new drop every few seconds.
void sit_drops(vec2 p, float scale, float density, float seed, float t,
		inout vec2 lens, inout float cover, inout float rim, inout float spec) {
	vec2 q = p * scale;
	vec2 id = floor(q);
	vec2 f = fract(q) - 0.5;
	vec3 h = hash33(vec3(id, seed));
	float age = t / mix(4.0, 10.0, h.z) + h.x;
	float life = fract(age);
	vec3 g = hash33(vec3(id + floor(age) * 0.37, seed + 11.0));
	float present = clamp((density - g.z) * 4.0, 0.0, 1.0);
	if (present <= 0.0) {
		return;
	}
	vec2 c = (g.xy - 0.5) * 0.42;
	float r = mix(0.1, 0.26, g.x) * sqrt(present);
	r *= smoothstep(0.0, 0.02, life) * (1.0 - 0.45 * smoothstep(0.3, 0.92, life)) * (1.0 - smoothstep(0.92, 1.0, life));
	r = max(r, 0.001);
	vec2 d = f - c;
	// No two drops share a shape: stretch each along its own direction.
	vec2 lean = normalize(g.yx - 0.5 + 0.001);
	float dist = length(vec2(d.x, d.y * 1.08)) + dot(d, lean) * 0.3 * g.z;
	float m = smoothstep(r, r * 0.8, dist) * step(0.003, r);
	lens += d / scale * m;
	cover = max(cover, m);
	shade_drop(d, dist, r, m, rim, spec);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 v = uv * 2.0 - 1.0;
	float d_rect = rect_dist(v);
	// 1 in the corners, about 0.71 at the middle of each edge
	float d_front = length(v) * 0.70710678;
	vec2 pa = vec2((uv.x - 0.5) * aspect, uv.y);
	float vh = length(vec2(pa.x * vision_squash, uv.y - 0.5)) * 2.0;
	float tunnel = smoothstep(vision_edge, vision_edge + vision_soft, vh);
	// Colour and focus go across the first part of the soft width, so the edge of the clear oval is
	// grey and blurred while it is still lit, and the middle stays sharp.
	float failing = smoothstep(vision_edge, vision_edge + vision_soft * vision_focus, vh);
	float unfocus = vision_blur * failing + haze_blur;
	// What sits on the glass goes out of focus with the rest of the view.
	vec4 gm = textureLod(glass_map, UV, unfocus * 0.5);
	float light = mix(0.22, 1.0, sun_factor);
	vec2 sd = (uv - sun_screen) * vec2(aspect, 1.0);
	float sun_near = sun_glint * exp(-dot(sd, sd) * 5.0);

	float fd = 0.0;
	float body = 0.0;
	float melted = 0.0;
	if (frost > 0.001) {
		fd = gm.r * smoothstep(gm.g, gm.g + 0.04, frost);
		vec4 soft = textureLod(glass_map, UV, 4.0);
		// Ice packs thickest into the corners.
		float corner = smoothstep(0.92, 1.15, d_rect);
		body = clamp(soft.r * (2.2 + 2.5 * corner), 0.0, 1.0) * smoothstep(soft.g - 0.05, soft.g + 0.12, frost);
		if (suit_front > 0.0) {
			float fr = suit_front * 1.12;
			float ahead = (d_front - fr) / 0.12;
			float keep = clamp(ahead * 1.4 + (gm.r - 0.5) * 0.9, 0.0, 1.0);
			melted = max(fd, body * 0.5) * (1.0 - keep);
			fd *= keep;
			body *= clamp(ahead * 1.2 + 0.2, 0.0, 1.0);
		}
	}

	vec2 lens = vec2(0.0);
	float cover = 0.0;
	float rim = 0.0;
	float spec = 0.0;
	float trail = 0.0;
	if (rain > 0.001) {
		// The visor curves, so lower drops drift outward as they run.
		vec2 pr = vec2(pa.x * (1.0 - 0.18 * pa.y), pa.y);
		run_drops(pr, 4.5, 1.0, rain * 0.9, 1.0, visor_time, aspect, -1.0, lens, cover, rim, spec, trail);
		run_drops(pr + vec2(0.37, 0.0), 7.0, 1.35, rain * 0.6, 2.0, visor_time, aspect, -1.0, lens, cover, rim, spec, trail);
		vec2 sl = vec2(0.0);
		float sc = 0.0;
		float sr = 0.0;
		float ss = 0.0;
		sit_drops(pa, 6.0, rain * 0.8, 3.0, visor_time, sl, sc, sr, ss);
		sit_drops(pa + vec2(0.13, 0.29), 11.0, rain * 0.35, 4.0, visor_time, sl, sc, sr, ss);
		float keep = 1.0 - trail;
		lens += sl * keep;
		cover = max(cover, sc * keep);
		rim = max(rim, sr * keep);
		spec = max(spec, ss * keep);
	}
	if (suit_melt > 0.001) {
		float amount = suit_melt * clamp(frost * 1.6, 0.0, 1.0);
		float unused = 0.0;
		run_drops(pa, 7.0, 1.6, amount, 7.0, visor_time, aspect, suit_front * 1.12, lens, cover, rim, spec, unused);
		if (melted > 0.01) {
			vec2 px = 1.0 / vec2(textureSize(glass_map, 0));
			float rx = textureLod(glass_map, UV + vec2(px.x, 0.0), 0.0).r - textureLod(glass_map, UV - vec2(px.x, 0.0), 0.0).r;
			float ry = textureLod(glass_map, UV + vec2(0.0, px.y), 0.0).r - textureLod(glass_map, UV - vec2(0.0, px.y), 0.0).r;
			lens += vec2(rx, ry) * melted * suit_melt * 0.004;
		}
	}

	if (suit_front > 0.0) {
		// heat shimmer along the warm front
		float fr = suit_front * 1.12;
		float shimmer = exp(-pow((d_front - fr) / 0.06, 2.0)) * (1.0 - smoothstep(0.85, 1.0, suit_front));
		lens += normalize(v + 0.0001) * sin(d_front * 90.0 - visor_time * 7.0) * shimmer * 0.0012;
	}

	float film = 0.0;
	float dust_keep = 1.0;
	float low = smoothstep(0.25, 1.0, uv.y);
	if (dust > 0.001) {
		if (dust_wipe > 0.0) {
			float wr = dust_wipe * 1.2;
			dust_keep = smoothstep(wr - 0.08, wr, d_front);
		}
		film = dust * (0.3 + 0.7 * low) * (0.3 + 0.7 * gm.a) * dust_keep;
	}

	vec2 bend = vec2(lens.x / aspect, lens.y) * -LENS * refraction;
	vec2 base = uv + bend;
	// Drops sit close to the eye, so what they show is out of focus; a dust film softens the view.
	float lod = cover * 1.4 + film * 1.2 + unfocus;
	float fringe = glass * 0.004 * smoothstep(0.55, 1.2, d_rect);
	vec3 col;
	if (fringe > 0.0002) {
		vec2 split = (uv - 0.5) * fringe;
		col.r = textureLod(screen_tex, base + split, lod).r;
		col.g = textureLod(screen_tex, base, lod).g;
		col.b = textureLod(screen_tex, base - split, lod).b;
	} else {
		col = textureLod(screen_tex, base, lod).rgb;
	}

	if (cover > 0.0) {
		col *= 1.0 - 0.4 * rim;
		col += vec3(0.88, 0.93, 1.0) * spec * 0.32 * light;
	}

	if (fd > 0.001 || body > 0.001) {
		vec3 behind = textureLod(screen_tex, uv, 4.5).rgb;
		float lum = dot(behind, vec3(0.3, 0.59, 0.11));
		vec3 tint = mix(vec3(0.5, 0.58, 0.72), vec3(0.9, 0.93, 0.97), sun_factor);
		// The night floor stands for starlight on the ice: a little above the dark ground, never a lamp.
		vec3 ice = tint * (mix(0.18, 0.38, sun_factor) + mix(1.3, 0.75, sun_factor) * lum) + vec3(1.0, 0.93, 0.8) * sun_near * 0.9;
		// Frosted glass: the scene behind blurs and lifts toward the ice colour.
		col = mix(col, mix(behind, ice, 0.55), body * 0.75);
		col = mix(col, ice * 1.15, fd * 0.85);
		float twinkle = 0.6 + 0.4 * sin(visor_time * 3.0 + gm.b * 60.0);
		float glint = smoothstep(0.975, 0.995, gm.b) * smoothstep(0.35, 0.8, fd) * (sun_near * 3.0 + sun_glint * 0.25) * twinkle;
		col += vec3(1.0, 0.97, 0.9) * glint * 2.0;
	}

	if (dust > 0.001) {
		float keep = dust_keep;
		vec3 tan = vec3(0.62, 0.48, 0.34);
		// Dust on glass scatters the light around it, so the film lifts the view toward a tan as
		// bright as that light: pale by day, close to the ground's own dark at night.
		float around = dot(textureLod(screen_tex, uv, 5.0).rgb, vec3(0.3, 0.59, 0.11));
		col = mix(col, tan * (0.35 * sun_factor + 1.6 * around), film * 0.3);
		col += tan * film * sun_near * 0.6;
		vec2 sp = pa * 64.0;
		vec2 sid = floor(sp);
		vec3 sh = hash33(vec3(sid, 21.0));
		vec2 sf = fract(sp) - 0.5 - (sh.xy - 0.5) * 0.6;
		float sr = mix(0.07, 0.24, sh.z * sh.z * sh.z);
		float arrive = hash12(sid + 3.7);
		float on = smoothstep(arrive, arrive + 0.08, dust * (0.1 + 0.5 * low)) * keep;
		// Big grains are out of focus, so they are softer and fainter than small ones.
		float big = smoothstep(0.1, 0.24, sr);
		float speck = smoothstep(sr, sr * mix(0.35, 0.0, big), length(sf)) * on;
		vec3 speck_col = mix(tan * 0.4 * light, vec3(1.0, 0.9, 0.75), clamp(sun_near * 2.0, 0.0, 1.0));
		col = mix(col, speck_col, speck * mix(0.45, 0.25, big));
	}

	if (glass > 0.001) {
		col *= 1.0 - smoothstep(0.82, 1.22, d_rect) * 0.6 * glass;
		vec2 pc = vec2(pa.x, pa.y - 0.5);
		float arc = abs(length(pc - vec2(0.25, 1.35)) - 1.55);
		float band = smoothstep(0.06, 0.0, arc) * smoothstep(-0.9, 0.0, pc.x) * smoothstep(0.95, 0.3, pc.x);
		col += vec3(0.75, 0.82, 0.9) * band * 0.025 * glass * light;
	}

	if (suit_front > 0.0) {
		float fr = suit_front * 1.12;
		float on = smoothstep(0.0, 0.04, suit_front) * (1.0 - smoothstep(0.85, 1.0, suit_front));
		float band = exp(-pow((d_front - fr) / 0.08, 2.0));
		float inside = 1.0 - smoothstep(fr - 0.3, fr, d_front);
		col *= mix(vec3(1.0), vec3(1.025, 1.0, 0.97), inside * on);
		// The warmth shows where it meets ice: the melting edge glows.
		float ice_here = clamp(melted * 2.5 + body, 0.0, 1.0);
		col += vec3(1.0, 0.72, 0.45) * band * ice_here * on * 0.14 * max(light, 0.5);
	}
	if (suit_flash > 0.0) {
		// A shine crosses the clean glass, stronger toward the rim.
		float k = (uv.x * aspect + uv.y) / (aspect + 1.0);
		float c = mix(-0.15, 1.15, suit_sweep);
		float shine = exp(-pow((k - c) / 0.045, 2.0)) + 0.4 * exp(-pow((k - c + 0.09) / 0.02, 2.0));
		float rim_w = mix(0.3, 1.0, smoothstep(0.5, 1.1, d_rect));
		col += vec3(1.0, 0.94, 0.84) * shine * rim_w * suit_flash * 0.16 * max(light, 0.5);
	}

	if (vision_dark > 0.0 || haze_grey > 0.0) {
		float grey = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, vec3(grey), clamp(vision_grey * mix(0.35, 1.0, failing) + haze_grey, 0.0, 1.0));
		col *= 1.0 - vision_dark * tunnel;
	}
	COLOR = vec4(col, 1.0);
}
