// A rainbow edge that climbs a creature while its sprite vanishes, with a little shimmer behind the edge.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float amount = 0.0;
// The height the change has reached, 0 to 1.
uniform float climb = 0.0;
uniform float shift = 0.0;
uniform float reach = 0.05;
uniform float cells = 40.0;
uniform float camera_pull = 0.7;
uniform vec4 tint : source_color = vec4(0.6, 0.8, 1.0, 1.0);

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	vec2 cell = (floor(UV * cells) + 0.5) / cells;
	float up = 1.0 - cell.y;
	float side = abs(cell.x - 0.5) * 2.0;
	float body = smoothstep(1.0, 0.72, side) * smoothstep(1.0, 0.9, up);
	float rough = texture(noise, cell * vec2(0.5, 0.7) + vec2(0.0, shift)).r - 0.5;
	float behind = climb - up - rough * 0.22;
	float taken = step(0.0, behind) * step(behind, 0.14) * step(0.4, body + rough * 0.4);
	float edge = smoothstep(0.075, 0.0, abs(up + rough * 0.22 - climb)) * body * step(0.02, climb) * step(climb, 0.99);
	float wave = sin(up * 34.0 + shift * 30.0) * 0.5 + rough * 1.6;
	vec2 away = vec2(sign(cell.x - 0.5) * (1.1 - side) + wave * 0.35, 0.0) * reach;
	vec3 seen;
	seen.r = textureLod(screen, SCREEN_UV + away * 1.12, 0.0).r;
	seen.g = textureLod(screen, SCREEN_UV + away, 0.0).g;
	seen.b = textureLod(screen, SCREEN_UV + away * 0.88, 0.0).b;
	vec3 rainbow = 0.55 + 0.45 * cos(6.283 * (cell.x * 1.4 + up * 0.8 + shift * 2.0 + vec3(0.0, 0.33, 0.67)));
	vec3 colour = mix(seen * 1.03, rainbow * tint.rgb * 2.4, clamp(edge, 0.0, 1.0));
	ALBEDO = colour;
	ALPHA = clamp(max(taken, step(0.35, edge)) * amount, 0.0, 1.0);
}
