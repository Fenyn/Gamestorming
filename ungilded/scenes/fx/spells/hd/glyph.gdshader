// Pixel pictures cut from the pack atlas: coins, bones, leaves, or one sign over the head.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D atlas : source_color, filter_nearest;
uniform int first = 0;
uniform int choices = 1;
uniform vec4 dark : source_color = vec4(0.1, 0.05, 0.05, 1.0);
uniform vec4 mid : source_color = vec4(0.6, 0.4, 0.2, 1.0);
uniform vec4 bright : source_color = vec4(1.0);
// 0 keeps the picture's own colours, 1 uses the three above.
uniform float recolour : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 1.0;
uniform float amount = 1.0;
// Turning coins and leaves show their edge.
uniform float flip = 0.0;
uniform float camera_pull = 0.0;
// -1 draws the picture turned left to right.
uniform float mirror = 1.0;
varying flat int cell;

void vertex() {
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1) * 43758.5453);
	cell = first + int(floor(seed * float(choices) * 0.999));
	float turn = floor(INSTANCE_CUSTOM.x / 0.3927 + 0.5) * 0.3927;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = VERTEX.xy;
	corner.x *= mix(1.0, max(0.18, abs(cos(INSTANCE_CUSTOM.y * 16.0 + seed * 6.28))), flip);
	corner.x *= mirror;
	corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * corner * size;
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	centre.xyz += normalize(-centre.xyz) * camera_pull;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), centre);
	VERTEX = vec3(corner, 0.0);
}

void fragment() {
	vec2 at = (vec2(float(cell % 8), float(cell / 8)) + clamp(UV, 0.01, 0.99)) / 8.0;
	vec4 drawn = texture(atlas, at);
	if (drawn.a < 0.5 || amount * COLOR.a < 0.02) discard;
	float light = dot(drawn.rgb, vec3(0.3, 0.55, 0.15));
	vec3 ramp = light < 0.18 ? mix(dark.rgb, mid.rgb, light / 0.18 * 0.5) : mix(mid.rgb, bright.rgb, clamp((light - 0.18) / 0.55, 0.0, 1.0));
	ALBEDO = mix(drawn.rgb, ramp, recolour) * energy;
	ALPHA = clamp(amount * COLOR.a, 0.0, 1.0);
}
