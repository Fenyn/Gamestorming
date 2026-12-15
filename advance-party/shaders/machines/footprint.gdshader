// The cells a machine will take, flat on the ground under the build ghost and under each blueprint:
// round the footprint a dark rim and a bright line inside it (as the hologram's outline has), fainter
// lines between its cells and a faint wash. Drawn on a plane with UV 0..1 across the footprint,
// `cells` wide. Lines keep at least a pixel width and fade at their edges over one pixel, so they
// hold still at any distance; cell lines fade out once a cell is a few pixels across.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float energy = 1.6;
uniform float dark_energy = 0.07;
// Each band is `_m` metres wide or `_px` pixels on a 1080-line screen, whichever is wider.
uniform float rim_m = 0.025;
uniform float rim_px = 1.0;
uniform float edge_m = 0.05;
uniform float edge_px = 2.0;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.95;
uniform float cell_m = 0.02;
uniform float cell_px = 1.0;
uniform float cell_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float wash_alpha : hint_range(0.0, 1.0) = 0.08;
// Cells per pixel at which the cell lines start to fade, and at which they are gone.
uniform vec2 cell_fade = vec2(0.06, 0.15);
instance uniform vec2 cells = vec2(1.0, 1.0);

void fragment() {
	vec2 p = UV * cells;
	float scale = VIEWPORT_SIZE.y / 1080.0;
	vec2 to_edge = min(p, cells - p);
	float d = min(to_edge.x, to_edge.y);
	float aa = max(fwidth(d), 0.00001);
	float rim = max(rim_m, rim_px * scale * aa);
	float w = rim + max(edge_m, edge_px * scale * aa);
	float dark = 1.0 - smoothstep(rim, rim + aa, d);
	float edge = 1.0 - smoothstep(w, w + aa, d);
	vec2 to_line = 0.5 - abs(fract(p) - 0.5);
	vec2 aa2 = max(fwidth(p), vec2(0.00001));
	vec2 wl = max(vec2(cell_m), cell_px * scale * aa2);
	vec2 lines = vec2(1.0) - smoothstep(wl, wl + aa2, to_line);
	float cell = max(lines.x, lines.y) * (1.0 - smoothstep(cell_fade.x, cell_fade.y, max(aa2.x, aa2.y)));
	ALBEDO = tint.rgb * mix(energy, dark_energy, dark);
	ALPHA = max(edge * edge_alpha, max(cell * cell_alpha, wash_alpha));
}
