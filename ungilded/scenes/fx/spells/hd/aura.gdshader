// One sheet of flame that wraps a whole body: open in the middle, hot along its outline, torn at the top.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 deep : source_color = vec4(0.35, 0.0, 0.02, 1.0);
uniform vec4 tint : source_color = vec4(0.9, 0.04, 0.05, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.75, 0.6, 1.0);
uniform float energy = 1.6;
uniform float amount = 0.0;
uniform float age = 0.0;
uniform float rise = 1.1;
// Metres moved away from the camera. Negative puts the sheet in front of the body.
uniform float push = 0.6;
// The part of the height that is drawn. The front sheet stops at the knees.
uniform float reach = 1.0;
uniform float cover : hint_range(0.0, 1.0) = 0.55;
uniform vec2 cells = vec2(60.0, 80.0);
uniform float shift = 0.0;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	vec4 seen = VIEW_MATRIX * vec4(world, 1.0);
	// The top leans back further, so it clears the head while the foot stays on the floor.
	seen.z -= push * (1.0 + 2.5 * VERTEX.y);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = seen.xyz;
}

void fragment() {
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	float up = 1.0 - uv.y;
	float x = uv.x * 2.0 - 1.0;
	float flow = age * rise;
	float big = texture(noise, vec2(uv.x * 0.55 + shift, uv.y * 0.5 + flow)).r - 0.5;
	float small = texture(noise, vec2(uv.x * 1.6 - shift, uv.y * 0.9 + flow * 1.7)).r - 0.5;
	// The sheet leans and frays more the higher it gets.
	x += big * up * 0.9;
	float outline = mix(0.5, 0.86, smoothstep(0.0, 0.3, up)) * pow(max(0.0, 1.0 - up), 0.42);
	outline += (small * 0.75 + big * 0.5) * (0.25 + up);
	float inside = outline - abs(x);
	// Tongues tear loose near the top.
	inside -= smoothstep(0.45, 1.0, up) * (0.5 - small * 1.5) * 0.45;
	inside -= (1.0 - amount) * 0.9;
	float body = step(0.0, inside) * step(up, reach);
	float rim = 1.0 - smoothstep(0.0, 0.2, inside);
	float streak = smoothstep(0.52, 0.72, texture(noise, vec2(uv.x * 2.2 + shift, uv.y * 0.16 + flow * 0.6)).r) * (1.0 - up);
	// Hottest just inside the outline and near the floor, dark on the very edge and at the tips.
	float band = smoothstep(0.0, 0.05, inside) * (1.0 - smoothstep(0.06, 0.24, inside));
	float heat = band * (1.15 - up * 0.75) + streak * 0.55 + small * 0.35;
	heat = floor(clamp(heat, 0.0, 1.0) * 6.0 + 0.5) / 6.0;
	vec3 color = mix(deep.rgb, tint.rgb, smoothstep(0.05, 0.55, heat));
	color = mix(color, core.rgb, smoothstep(0.72, 1.0, heat) * 0.85);
	float solid = body * mix(0.5, 1.0, max(rim, streak * 0.8)) * smoothstep(0.0, 0.04, up) * step(0.001, amount);
	ALBEDO = color * energy * solid;
	ALPHA = solid * cover;
}
