// The hologram's look, shared by ghost.gdshader (blueprints), ghost_hand.gdshader (the build ghost)
// and build_hologram.gdshader (the part of a building machine above its build line). A thin fill
// shaded by face so each plane of a model reads apart, faint edges seen side-on, and scan lines
// rising through world height. The blocked ghost sets `hatch`: diagonal stripes that crawl across
// it and a slow pulse. A blueprint with every part in that the sim still will not build sets the
// instance's `stuck`: the same stripes, still, and its scan lines stop.

uniform vec4 tint : source_color = vec4(0.35, 1.0, 0.55, 1.0);
uniform float energy = 1.6;
uniform float fill : hint_range(0.0, 1.0) = 0.24;
uniform float rim : hint_range(0.0, 4.0) = 0.45;
// Face shading: faces that look up show the full tint; upright faces show `side_share` of it on
// the side that faces left on screen, less round to the right, so two sides seen at once differ
// from any angle; faces that look down are darker still. Nothing falls below `face_low`.
uniform float side_share : hint_range(0.0, 1.0) = 0.8;
uniform float face_low : hint_range(0.0, 1.0) = 0.3;
uniform float line_spacing = 0.14;
uniform float line_speed = 0.35;
uniform float line_alpha : hint_range(0.0, 1.0) = 0.22;
// Scan lines show in full out to `scan_fade_near` metres from the camera and give way to their own
// average by `scan_fade_far`, where they are too close together on screen to read and would shimmer.
uniform float scan_fade_near = 30.0;
uniform float scan_fade_far = 60.0;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float hatch : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stripe_color : source_color = vec4(1.0, 0.82, 0.3, 1.0);
uniform float hatch_spacing = 0.36;
uniform float hatch_speed = 0.6;
uniform float hatch_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float gap_fill : hint_range(0.0, 1.0) = 0.3;
uniform float pulse_hz = 1.6;
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.35;
// Slot 1: slot 0 is build_cut on every mesh that has both.
instance uniform float stuck : instance_index(1) = 0.0;

// Colour and alpha of the hologram at `world_pos` on a face with view-space normal `n` seen along
// view-space `v`, at shader time `t`.
vec4 ghost_look(vec3 world_pos, vec3 n, vec3 v, mat4 inv_view, float t) {
	float up = normalize((inv_view * vec4(n, 0.0)).xyz).y;
	float side = (0.5 - 0.5 * n.x) * side_share;
	float lit = mix(face_low, 1.0, clamp(mix(side, 1.0, max(up, 0.0)) * (1.0 - 0.5 * max(-up, 0.0)), 0.0, 1.0));
	float edge = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0) * rim;
	float striped = max(hatch, stuck);
	float moving = 1.0 - stuck;
	float scan = smoothstep(0.7, 1.0, fract(world_pos.y / line_spacing - t * line_speed * moving));
	float far = smoothstep(scan_fade_near, scan_fade_far, distance(world_pos, inv_view[3].xyz));
	scan = mix(scan, (1.0 - 0.7) * 0.5, far);
	float band = fract((world_pos.x + world_pos.z + world_pos.y) / hatch_spacing - t * hatch_speed * moving);
	float stripe = smoothstep(0.46, 0.52, band) * (1.0 - smoothstep(0.94, 1.0, band)) * striped;
	float pulse = mix(1.0, 1.0 - pulse_depth * (0.5 + 0.5 * sin(t * TAU * pulse_hz)), hatch);
	float body = mix(fill, gap_fill, striped);
	float scan_part = scan * line_alpha * (1.0 - striped);
	vec3 albedo = mix(tint.rgb * lit, stripe_color.rgb, stripe) * energy * pulse;
	return vec4(albedo, clamp((body + edge + scan_part + stripe * hatch_alpha) * pulse, 0.0, max_alpha));
}
