// What a big effect leaves on the floor, on the floor's own pixel grid and in the room's own light. GroundMark lays the squares.
// UV is the place on the board in metres.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

const float CELLS = 26.0;
const float BURN_WIDTH = 2.4;

uniform int kind = 0; // 1 scorch, 2 frost, 3 lightning burn, 4 cracks, 5 pool, 6 rays, 7 shade, 8 growth, 9 ripples, 10 swept dust, 11 flecks, 12 broken paving, 13 drops, 14 strands, 15 squares of light, 16 motes, 17 spiral, 18 torn ground, 19 broken planks
uniform int shape = 0; // 0 disc, 1 cone, 2 line
uniform vec2 origin;
uniform vec2 way = vec2(0.0, 1.0);
uniform float reach = 4.0;
uniform vec4 dark : source_color = vec4(0.03, 0.025, 0.02, 1.0);
uniform vec4 pale : source_color = vec4(0.4, 0.38, 0.36, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.8;
uniform float grown : hint_range(0.0, 1.0) = 1.0;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Where stone came down or up: x and z on the board and how far the floor around it broke.
uniform vec3 blows[24];
uniform int blow_count = 0;
// What each square is made of (MarkFloors): red is ground that creeps over paving, green 1 is soft, 0.8 is planks and 0.5 is paving, blue is sand.
uniform sampler2D floors : filter_linear, repeat_disable, hint_default_black;
uniform vec4 soil_dark : source_color = vec4(0.056, 0.052, 0.042, 1.0);
uniform vec4 soil_pale : source_color = vec4(0.215, 0.205, 0.165, 1.0);
uniform vec4 sand_dark : source_color = vec4(0.26, 0.17, 0.09, 1.0);
uniform vec4 sand_pale : source_color = vec4(0.62, 0.47, 0.28, 1.0);
uniform vec4 plank_dark : source_color = vec4(0.03, 0.022, 0.016, 1.0);
uniform vec4 plank_pale : source_color = vec4(0.52, 0.4, 0.27, 1.0);
uniform sampler2D strokes : filter_nearest, repeat_disable, hint_default_black;

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float cloud(vec2 p) {
	vec2 cell = floor(p), inside = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(cell), dice(cell + vec2(1, 0)), inside.x),
		mix(dice(cell + vec2(0, 1)), dice(cell + vec2(1, 1)), inside.x), inside.y);
}

float rough(vec2 p) {
	return cloud(p) * 0.55 + cloud(p * 2.3 + 11.0) * 0.3 + cloud(p * 5.1 + 3.0) * 0.15;
}

vec2 slab_middle(vec2 cell) {
	return cell + 0.5 + (vec2(dice(cell + 31.0), dice(cell + 57.0)) - 0.5) * 0.62;
}

float broken(vec2 at) {
	float most = 0.0;
	for (int i = 0; i < blow_count; i++) {
		most = max(most, 1.0 - distance(at, blows[i].xy) / blows[i].z);
	}
	return most;
}

// Soft ground lies over the paving beside it, out to where GroundTextureTransitions stops painting it.
bool is_soft(vec2 at, float noise) {
	float own = texelFetch(floors, ivec2(floor(at)), 0).g;
	float creep = texture(floors, at / vec2(textureSize(floors, 0))).r;
	return own > 0.75 || own > 0.25 && creep > 0.25 + (noise - 0.5) * 0.1;
}

void fragment() {
	vec2 at = (floor(UV * CELLS) + 0.5) / CELLS;
	vec2 from = at - origin;
	float along = dot(from, way);
	float across = from.x * way.y - from.y * way.x;
	float far = length(from) / reach;
	float angle = atan(from.y, from.x);
	float grain = dice(floor(UV * CELLS));
	float noise = rough(at * 1.7);
	vec3 colour = dark.rgb;
	float cover = 0.0, lit = 0.0;
	float shine = 1.0;

	float side = shape == 1 ? abs(across) / max(along, 0.05) : shape == 2 ? abs(across) / 0.75 : 0.0;
	if (shape == 2) {
		far = along / reach;
	}
	// 0 in the middle of the mark and 1 at its edge, whatever its shape.
	float rim = shape == 0 ? far : shape == 1 ? max(far, side) : max(side, 1.0 - min(along, reach - along) / 1.1);
	float inside = step(rim, 1.0);

	// Paving cracks. Grass, earth, mud, sand, snow and planks tear open and show what is under them.
	int drawn = kind;
	vec3 under = dark.rgb, loose_ground = pale.rgb;
	if ((kind == 4 || kind == 12) && is_soft(at, noise)) {
		vec3 ground = texture(floors, at / vec2(textureSize(floors, 0))).rgb;
		bool sandy = ground.b > ground.r * 0.5;
		under = sandy ? sand_dark.rgb : soil_dark.rgb;
		loose_ground = sandy ? sand_pale.rgb : soil_pale.rgb;
		drawn = texelFetch(floors, ivec2(floor(at)), 0).g < 0.9 && ground.r < 0.5 ? 19 : 18;
	}

	if (drawn == 1) {
		// Burnt hardest near the middle, thrown outward in streaks, pale ash where the fire stood longest.
		float streak = cloud(vec2(angle * 9.0, far * 1.6)) * 0.6 + cloud(vec2(angle * 23.0, far * 2.6 + 5.0)) * 0.4;
		// A cone burns as black at its far end as at its start.
		far = shape == 1 ? max(far * 0.68, side * 0.8) : rim;
		float edge = 0.8 + streak * 0.36;
		float burnt = 1.0 - smoothstep(edge - 0.32, edge, far + (noise - 0.5) * 0.22);
		float deep = step(far + (noise - 0.5) * 0.5, 0.46);
		cover = floor(burnt * mix(0.55, 1.0, deep) * mix(0.75, 1.0, noise) * 5.0 + grain * 0.8) / 5.0;
		float ash = step(0.66, noise) * step(0.35, grain) * step(far, 0.7);
		colour = mix(dark.rgb, pale.rgb, ash * 0.55);
		// Coals lie in patches that shrink toward the middle as they cool, and only their seams glow.
		float vein = step(abs(rough(at * 1.9 + 4.0) - 0.5), 0.006 + 0.016 * heat);
		float patches = step(0.92 - heat * 0.5 + far * 0.12, cloud(at * 1.1 + 20.0) + 0.15);
		lit = vein * patches * step(far, edge * 0.85) * heat * (0.55 + 0.45 * sin(TIME * 5.0 + noise * 20.0));
	} else if (drawn == 2) {
		// Ice needles point away from the breath, thick near the middle and in loose tufts at the edge.
		// Needles in tufts: each patch of floor has its own lean, and the patches have ragged sides.
		vec2 tuft = floor(at * 2.2 + (vec2(cloud(at * 5.0), cloud(at * 5.0 + 30.0)) - 0.5) * 0.9);
		vec2 middle = (tuft + 0.5) / 2.2 - origin;
		float lean = atan(middle.y, middle.x) + (dice(tuft) - 0.5) * 1.5;
		vec2 out_way = vec2(cos(lean), sin(lean));
		vec2 comb = vec2(dot(at, vec2(-out_way.y, out_way.x)) * 7.0, dot(at, out_way) * 1.3);
		float needle = cloud(comb) * 0.6 + cloud(comb * 2.3 + 9.0) * 0.4;
		// Broad bays and tongues, so its sides are never straight.
		float bays = cloud(at * 0.95 + 7.0) - 0.5;
		float hold = 1.0 - max(smoothstep(0.5, 0.95, side + bays * 0.7 + (noise - 0.5) * 0.5), smoothstep(0.7, 1.04, far + bays * 0.3 + (needle - 0.5) * 0.35));
		hold *= shape == 0 ? 1.0 : smoothstep(0.2, 0.9, far * reach);
		// A sheet of ice with a torn edge and holes, and the needles stand on it.
		float sheet = step(0.5, hold - (noise - 0.5) * 1.3);
		cover = max(sheet * 0.52, floor(hold * needle * 5.0 + grain * 0.5) / 5.0);
		float ridge = step(0.6, needle);
		colour = mix(dark.rgb, pale.rgb, clamp(floor((needle * 0.9 + noise * 0.35) * 4.0) / 4.0 - 0.12, 0.0, 1.0));
		shine = 0.4;
		lit = step(0.992, grain) * step(0.2, cover) * (0.35 + 0.65 * step(0.6, sin(TIME * 3.0 + grain * 900.0))) + ridge * heat * 0.1 * hold;
	} else if (drawn == 3) {
		vec4 stroke = texture(strokes, shape == 2 ? vec2(across / BURN_WIDTH + 0.5, along / reach) : from / (reach * 2.0 + 4.0 / CELLS) + 0.5);
		if (shape == 2) {
			inside = step(abs(across), BURN_WIDTH * 0.5) * step(0.0, along) * step(along, reach);
		}
		float line = stroke.r * inside;
		float singed = (1.0 - (shape == 2 ? smoothstep(0.1, 0.55, abs(across) + (noise - 0.5) * 0.7) : smoothstep(0.15, 0.7, rim + (noise - 0.5) * 0.7))) * inside;
		cover = max(step(0.1, line), floor(singed * 0.55 * 4.0 + grain * 0.7) / 4.0);
		colour = mix(dark.rgb, pale.rgb, step(line, 0.1) * step(0.8, grain) * 0.5);
		// White, then the glow's own colour, then only the thick middle still shows.
		lit = step(1.05 - heat, line) * heat * mix(0.5, 1.0, step(0.8, line));
	} else if (drawn == 4) {
		vec2 place = shape == 2 ? vec2(across / BURN_WIDTH + 0.5, along / reach) : from / (reach * 2.0 + 4.0 / CELLS) + 0.5;
		vec4 stroke = texture(strokes, place) * step(shape == 2 ? abs(across) / BURN_WIDTH * 2.0 : side, 1.0);
		float line = step(0.1, stroke.r);
		float lip = step(0.5, stroke.b);
		float dust = (1.0 - smoothstep(0.55, 1.0, rim + (noise - 0.5) * 0.6)) * smoothstep(0.15, 0.4, far);
		cover = max(max(line, lip * 0.75), floor(dust * noise * 0.75 * 4.0 + grain * 0.6) / 4.0);
		colour = line > 0.5 ? dark.rgb : pale.rgb * (lip > 0.5 ? 1.15 : 0.8);
	} else if (drawn == 5) {
		// Puddles with a bright rim. They draw in as they dry. Bays eat into the sides, so a cone or a line never ends in a ruled edge.
		rim += (rough(at * 1.1 + 17.0) - 0.45) * (shape == 0 ? 0.35 : 0.65);
		rim = shape == 1 ? max(rim, 1.0 - smoothstep(0.1, 0.8, far * reach + (noise - 0.5) * 0.5)) : rim;
		// One square is too small for the clumps to even out, so it starts fuller.
		float level = 1.12 + 0.5 * (1.0 - smoothstep(1.0, 2.8, reach)) - rim * 0.75 + (rough(at * 1.35 + 5.0) - 0.5) * 1.9 - (1.0 - strength) * 0.7 - 0.5 - smoothstep(0.62, 1.0, rim) * 1.3;
		float wet = step(0.0, level) * inside;
		// Acid eats a bright edge. Water only darkens the stone and catches a little light.
		float bright_rim = step(0.5, glow.a);
		float shore = wet * step(level, 0.07) * mix(step(0.7, noise), 1.0, bright_rim);
		cover = wet * (shore > 0.5 ? 1.0 : 0.82);
		if (bright_rim < 0.5) {
			// The stone darkens, more toward the middle, and the edge soaks out in single pixels.
			float soak = smoothstep(-0.12, 0.5, level) * inside;
			wet = step(grain * 0.8 + 0.06, soak);
			cover = wet * mix(0.5, 0.95, soak);
			shore = 0.0;
		}
		float glint = step(0.86, cloud(at * vec2(8.0, 14.0) + TIME * 0.3)) * step(0.45, cloud(at * 1.6 - TIME * 0.15)) * wet;
		colour = mix(dark.rgb, pale.rgb, shore * mix(0.5, 0.9, bright_rim) + glint * (1.0 - shore) * 0.9);
		shine = 0.08;
		float bubble = step(0.985, dice(floor(at * CELLS * 0.5) + floor(TIME * 3.0 + noise * 9.0)));
		lit = (shore * (0.25 + 0.6 * heat) + bubble * wet * 0.8) * glow.a * bright_rim;
	} else if (drawn == 6) {
		// Shafts of light lie on the floor and sink into it, and sparks stay a little longer.
		float ray = shape == 2 ? cloud(vec2(across * 9.0, 3.0)) : cloud(vec2(angle * 7.0 + 40.0, 2.0)) * 0.7 + cloud(vec2(angle * 17.0 + 90.0, 7.0)) * 0.3;
		float beam = step(0.56, ray) * (1.0 - smoothstep(0.25, 1.0, rim + (grain - 0.5) * 0.25)) * smoothstep(0.02, 0.18, rim + float(shape == 2));
		float spark = step(0.988, grain) * inside * step(0.25, sin(TIME * 4.0 + grain * 4000.0));
		lit = floor(beam * heat * 5.0 + grain * 0.6) / 5.0 * 0.42 + spark * 0.8;
	} else if (drawn == 7) {
		// Shadow that crawls outward in fingers and never lies still.
		vec2 crawl = at * 2.1 - normalize(from + 0.001) * TIME * 0.22;
		float finger = cloud(crawl) * 0.6 + cloud(crawl * 2.4 + 6.0) * 0.4;
		float hold = 1.0 - smoothstep(0.35, 1.0, rim + (finger - 0.5) * 0.9);
		cover = floor(hold * 5.0 + grain * 0.7) / 5.0 * inside;
		colour = dark.rgb;
		lit = step(abs(finger - 0.5), 0.012) * step(0.2, hold) * step(hold, 0.85) * (0.15 + 0.55 * heat);
	} else if (drawn == 8) {
		// Moss in ragged clumps, leaves of two sizes lying every way, and a flower or two where it grows thickest.
		float clump = 1.0 - rim * 0.8 + (rough(at * 1.5 + 9.0) - 0.5) * 3.0 - 0.5;
		float moss = step(grain * 0.35 + (cloud(at * 9.0) - 0.4) * 0.5, clump) * inside;
		colour = mix(dark.rgb, pale.rgb, floor(cloud(at * 6.0 + 3.0) * 4.0) / 4.0 * 0.55);
		cover = moss * 0.72;
		vec2 size_step = vec2(5.3);
		for (int layer = 0; layer < 2; layer++) {
			vec2 place = at * size_step + vec2(cloud(at * 2.0), cloud(at * 2.0 + 40.0)) * 1.6;
			vec2 cell = floor(place);
			vec2 leaf = fract(place) - 0.5 - (vec2(dice(cell + 2.0), dice(cell + 6.0)) - 0.5) * 0.6;
			float lean = dice(cell + float(layer) * 7.0) * 6.283;
			vec2 turned = vec2(leaf.x * cos(lean) + leaf.y * sin(lean), leaf.y * cos(lean) - leaf.x * sin(lean));
			float blade = step(length(turned * vec2(1.0, 2.3)), 0.2 + 0.24 * dice(cell + 12.0)) * step(0.45, dice(cell + 4.0) + clump * 0.4) * step(-0.12, clump) * inside;
			colour = mix(colour, mix(dark.rgb, pale.rgb, 0.45 + 0.55 * step(0.0, turned.y)), blade);
			cover = max(cover, blade);
			float flower = step(0.95, dice(cell + 8.0)) * step(length(leaf), 0.17) * step(0.62, cloud(at * 0.9 + 60.0)) * step(0.35, clump) * inside;
			colour = mix(colour, glow.rgb, flower);
			cover = max(cover, flower);
			size_step = vec2(8.9);
		}
		lit = cover * heat * 0.02;
	} else if (drawn == 9) {
		// Dust shaken into rings, as on a struck drum. A brighter ring runs out over them.
		float spread = shape == 2 ? far * reach : far * reach;
		float wave = fract(spread * 1.55 + (noise - 0.5) * 0.55);
		float ring = step(wave, 0.3) * step(0.3, rough(at * 2.6 + 2.0) + 0.1) * step(0.35, grain + 0.25);
		cover = ring * (1.0 - smoothstep(0.55, 1.0, rim)) * smoothstep(0.1, 0.5, far * reach + float(shape == 2)) * inside * 0.75;
		colour = pale.rgb;
		lit = ring * inside * (1.0 - smoothstep(0.0, 0.14, abs(far - (1.0 - heat)))) * heat * 0.8;
	} else if (drawn == 10) {
		// Dust and litter combed the way the wind went.
		vec2 comb = shape == 2 ? vec2(across * 11.0, along * 0.9) : shape == 1 ? vec2(across * 9.0, along * 0.8) : vec2(angle * 13.0 + far * 3.0, far * reach * 0.7);
		float combed = cloud(comb) * 0.65 + cloud(comb * vec2(2.3, 1.7) + 5.0) * 0.35;
		cover = step(0.55, combed) * (1.0 - smoothstep(0.6, 1.0, rim + (noise - 0.5) * 0.4)) * smoothstep(0.1, 0.7, far * reach + float(shape == 2)) * step(0.22, grain) * 0.7;
		colour = mix(dark.rgb, pale.rgb, step(0.66, combed));
	} else if (drawn == 11) {
		// Drops and chips thrown on from the blow, larger near it.
		vec2 thrown = vec2(dot(from, vec2(-way.y, way.x)), dot(from, way) - reach * 0.35);
		float spread = length(thrown * vec2(1.25, 0.8)) / reach;
		vec2 cells = vec2(3.6);
		for (int layer = 0; layer < 2; layer++) {
			vec2 cell = floor(at * cells);
			vec2 spot = fract(at * cells) - 0.5 - (vec2(dice(cell + 2.0), dice(cell + 6.0)) - 0.5) * 0.5;
			// Drawn out along the blow, so the floor shows where it came from.
			spot = vec2(dot(spot, vec2(-way.y, way.x)), dot(spot, way));
			float size = (1.0 - spread) * 0.44 * dice(cell + 12.0) + 0.02;
			cover = max(cover, step(length(spot * vec2(1.35, 0.7)), size) * step(spread, 1.0));
			cells = vec2(7.0);
		}
		colour = mix(dark.rgb, pale.rgb, step(0.8, grain));
		lit = cover * heat * glow.a * 0.5;
	} else if (drawn == 12) {
		// Paving broken where each stone struck: slabs with uneven gaps, some lifted with a lit edge, some sunk.
		vec2 p = at * 2.3;
		vec2 home = floor(p), own = home, next_to = home;
		float near = 9.0, second = 9.0;
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 cell = home + vec2(float(x), float(y));
				float gap = distance(p, slab_middle(cell));
				if (gap < near) { second = near; next_to = own; near = gap; own = cell; }
				else if (gap < second) { second = gap; next_to = cell; }
			}
		}
		vec2 middle = slab_middle(own), other = slab_middle(next_to);
		float joint = dot(0.5 * (middle + other) - p, normalize(other - middle)) / 2.3;
		float here = broken(at), slab = broken(middle / 2.3) + (dice(own + 3.0) - 0.5) * 0.35;
		float moved = step(0.18, slab);
		float open = max(moved, step(0.18, broken(other / 2.3) + (dice(next_to + 3.0) - 0.5) * 0.35));
		float gap_wide = (0.012 + 0.075 * cloud(at * 5.0) * clamp(here + 0.3, 0.0, 1.0)) * open * step(0.3, cloud(at * 3.1 + 14.0) + here * 0.6);
		float gap = step(joint, gap_wide);
		// A short crack across some of the slabs, bent and of uneven width.
		vec2 off = at - middle / 2.3;
		float turn = dice(own + 9.0) * 6.283;
		float split = abs(dot(off, vec2(cos(turn), sin(turn))) + (cloud(at * 7.0) - 0.5) * 0.12);
		gap = max(gap, step(split, 0.008 + 0.02 * cloud(at * 9.0)) * moved * step(0.45, dice(own + 21.0)));
		float tilt = dice(own + 40.0);
		float facing = dot(normalize(off + 0.0001), normalize(vec2(-0.75, -0.65)));
		float edge = step(joint, gap_wide + 0.05) * moved * (1.0 - gap);
		float lip = edge * step(0.45, tilt) * step(0.25, facing);
		float shade = moved * (1.0 - gap) * (tilt < 0.45 ? 0.62 : step(0.0, -facing) * edge * 0.7);
		float dust = floor(smoothstep(-0.35, 0.5, here + (noise - 0.5) * 0.7) * 0.55 * 4.0 + grain * 0.7) / 4.0;
		cover = max(max(gap, lip * 0.9), max(shade, dust * 0.7));
		colour = gap > 0.5 ? dark.rgb : lip > 0.5 ? pale.rgb * 1.25 : shade > dust * 0.7 ? dark.rgb * 1.6 : pale.rgb * 0.7;
	} else if (drawn == 13) {
		// Drops that fell off it, round and dark with a sick shine, thinning outward.
		vec2 size_step = vec2(2.5);
		for (int layer = 0; layer < 2; layer++) {
			vec2 cell = floor(at * size_step);
			vec2 spot = fract(at * size_step) - 0.5 - (vec2(dice(cell + 2.0), dice(cell + 6.0)) - 0.5) * 0.4;
			float size = 0.62 * dice(cell + 12.0) * (1.0 - rim * 0.55) - 0.05;
			float gap = length(spot * vec2(1.0, 1.15));
			float drop = step(gap, size) * inside;
			cover = max(cover, drop);
			lit = max(lit, drop * step(size - 0.1, gap) * step(0.0, spot.y) * (0.12 + 0.4 * heat));
			colour = mix(colour, pale.rgb, drop * step(gap, size * 0.45) * 0.45);
			size_step = vec2(5.7);
		}
	} else if (drawn == 14) {
		// Pale strands that drift and never cross.
		float drift = (shape == 2 ? across * 5.0 : far * 5.0) + sin(angle * 3.0 + TIME * 0.5) * 0.4 + (noise - 0.5) * 1.6;
		float strand = step(abs(fract(drift) - 0.5), 0.05 + 0.03 * heat) * step(0.34, cloud(vec2(angle * 2.2 + 9.0 - TIME * 0.3, far * 2.0)));
		float fade = (1.0 - smoothstep(0.5, 1.0, rim)) * inside;
		lit = strand * fade * (0.2 + 0.35 * heat);
		cover = floor((1.0 - smoothstep(0.2, 0.9, rim)) * 0.5 * 4.0 + grain * 0.7) / 4.0 * inside;
	} else if (drawn == 15) {
		// Squares of a broken shape of light. They go out one at a time.
		vec2 cell = floor(at * 2.6), spot = abs(fract(at * 2.6) - 0.5);
		float side_line = step(0.42, max(spot.x, spot.y));
		float stays = step(dice(cell + 5.0), heat * 1.1) * step(rim + dice(cell) * 0.4, 1.0) * inside;
		lit = stays * (side_line * 0.75 + 0.07);
	} else if (drawn == 16) {
		// Motes that hang over the floor.
		vec2 cell = floor(at * 6.0);
		vec2 spot = fract(at * 6.0 - vec2(0.0, TIME * 0.35 * (dice(cell) - 0.5))) - 0.5;
		float mote = step(max(abs(spot.x), abs(spot.y)), 0.13) + step(min(abs(spot.x), abs(spot.y)), 0.05) * step(max(abs(spot.x), abs(spot.y)), 0.3);
		lit = min(mote, 1.0) * step(0.8, dice(cell + 17.0)) * step(rim + dice(cell + 8.0) * 0.3, 1.0) * (0.25 + 0.75 * heat) * inside;
	} else if (drawn == 17) {
		// One slow spiral that turns inward.
		float turn = fract(angle / 6.2832 * 2.0 + max(far * reach * 0.75, far * 1.5) + TIME * 0.12 + (noise - 0.5) * 0.25);
		float arm = step(turn, 0.16) * (1.0 - smoothstep(0.55, 1.0, rim)) * smoothstep(0.05, 0.2, far) * inside;
		cover = arm * step(0.3, grain) * 0.75;
		colour = pale.rgb;
		lit = arm * (0.12 + 0.5 * heat);
	} else if (drawn == 18) {
		// Soft ground torn open where each stone struck, with a lit far lip and clods thrown round it.
		float here = broken(at) + (rough(at * 2.3) - 0.5) * 1.1;
		float pit = step(0.3, here);
		float lip = step(0.16, here) * (1.0 - pit);
		float deep = step(0.62, here);
		float lit_side = step(here, 0.3 + 0.16 * step(0.0, broken(at + vec2(0.08, 0.08)) - broken(at))) * pit;
		vec2 cell = floor(at * 6.5);
		vec2 clod = fract(at * 6.5) - 0.5 - (vec2(dice(cell + 2.0), dice(cell + 6.0)) - 0.5) * 0.5;
		float loose = step(length(clod), 0.42 * dice(cell + 12.0) * smoothstep(-0.45, 0.2, broken(at))) * (1.0 - pit) * step(-0.4, broken(at));
		cover = max(max(pit * 0.95, lip * step(0.35, grain) * 0.8), loose);
		colour = mix(under, loose_ground, pit * (0.35 * noise * (1.0 - deep) + 0.55 * lit_side) + (1.0 - pit) * (0.55 + 0.45 * step(0.0, -clod.y)));
	} else if (drawn == 19) {
		// Boards snapped off at uneven lengths along their grain, with pale splinters at the ends and black below.
		float board = floor(at.x * 6.0);
		float ends = (dice(vec2(board, 7.0)) - 0.5) * 0.55 + (cloud(vec2(at.x * 24.0, at.y * 2.2)) - 0.5) * 0.7;
		float here = broken(at) + ends;
		float hole = step(0.42, here);
		float raw = step(0.27, here) * (1.0 - hole);
		vec2 cell = floor(at * vec2(9.0, 3.0));
		vec2 chip = fract(at * vec2(9.0, 3.0)) - 0.5 - (vec2(dice(cell + 2.0), dice(cell + 6.0)) - 0.5) * 0.4;
		chip.x += chip.y * (dice(cell + 4.0) - 0.5) * 1.6;
		float splinter = step(abs(chip.x), 0.16) * step(abs(chip.y), 0.34 * dice(cell + 9.0)) * step(0.72, dice(cell + 12.0)) * step(-0.35, broken(at)) * (1.0 - hole);
		cover = max(hole, max(raw * step(0.3, grain), splinter));
		colour = hole > 0.5 ? plank_dark.rgb : plank_pale.rgb * mix(0.6, 1.0, step(0.4, noise));
	}

	float shown = step(kind == 11 ? 0.0 : far, grown * 1.08);
	// It thins in grains and not as one smooth sheet.
	float left = step(dice(floor(UV * CELLS) + 71.0) * 0.55, strength) * mix(0.55, 1.0, strength) * step(0.001, strength);
	ALBEDO = colour;
	EMISSION = glow.rgb * lit * glow.a * 3.0 + (kind == 2 ? colour * vec3(0.03, 0.06, 0.1) : vec3(0.0));
	ALPHA = clamp(cover * opacity, 0.0, 1.0) * shown * left;
	ALPHA = max(ALPHA, clamp(lit, 0.0, 1.0) * shown * left);
	ROUGHNESS = shine;
	SPECULAR = kind == 2 ? 0.6 : 0.1;
}

void light() {
	float lambert = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION / PI;
	// Ice answers a warm lamp with its own cold colour, or torchlight turns it to sand.
	float bright = dot(LIGHT_COLOR, vec3(0.3, 0.55, 0.15));
	DIFFUSE_LIGHT += (kind == 2 ? mix(LIGHT_COLOR, bright * vec3(0.82, 0.98, 1.16), 0.8) : LIGHT_COLOR) * lambert;
}
