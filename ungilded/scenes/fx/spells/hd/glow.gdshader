// Soft light on a quad: a halo facing the camera, or a pool on the floor. Rays split it into beams.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 core : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float amount = 0.0;
uniform float falloff = 2.0;
uniform float core_size : hint_range(0.0, 1.0) = 0.2;
uniform float ray_strength : hint_range(0.0, 1.0) = 0.0;
uniform float turn = 0.0;
uniform bool face_camera = false;
uniform float camera_pull = 0.0;

void vertex() {
	if (face_camera) {
		vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
		vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		centre.xyz += normalize(-centre.xyz) * camera_pull;
		MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
		VERTEX = vec3(VERTEX.xy * size, 0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float light = pow(max(0.0, 1.0 - r), falloff);
	float angle = atan(p.y, p.x) / 6.28318 + turn;
	float beams = texture(noise, vec2(angle * 1.0, 0.31)).b * 0.6 + texture(noise, vec2(angle * 3.0, 0.77)).b * 0.6;
	light *= mix(1.0, smoothstep(0.35, 0.85, beams) * 1.6, ray_strength);
	float grit = 0.75 + 0.5 * texture(noise, p * 0.45).r;
	vec3 colour = mix(tint.rgb, core.rgb, smoothstep(core_size, 0.0, r));
	ALBEDO = colour * light * energy * amount * grit;
	ALPHA = 1.0;
}
