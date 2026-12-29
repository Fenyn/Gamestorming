shader_type spatial;
// The shadow of a fish seen from above, in square pixels as wide as a sprite's. The nose points to +X.
render_mode blend_mix, cull_back, depth_draw_never, unshaded, shadows_disabled;

uniform vec3 dark : source_color = vec3(0.01, 0.05, 0.09);
uniform float pixel = 0.025;
// The plane's length and width for a fish one metre long, as in FishShadow.
uniform vec2 room = vec2(1.1, 0.8);
instance uniform float body_length = 1.0;
instance uniform float girth = 0.1;
instance uniform float wag = 0.09;
instance uniform float beat = 0.0;
instance uniform float shade = 0.5;

void fragment() {
	vec2 size = room * body_length;
	vec2 at = (floor(UV * size / pixel) + 0.5) * pixel / body_length;
	// 0 at the nose, 1 at the end of the tail.
	float along = room.x - 0.05 - at.x;
	float side = at.y - room.y * 0.5 - wag * along * along * sin(beat - along * 4.5);
	float body = girth * sin(PI * pow(clamp(along / 0.88, 0.0, 1.0), 0.62));
	float half_width = max(body, 0.014);
	half_width += girth * 0.9 * max(0.0, 1.0 - abs(along - 0.36) / 0.07);
	if (along > 0.82) half_width = 0.014 + min(girth, 0.1) * (along - 0.82) * 6.5;
	ALBEDO = dark;
	ALPHA = step(0.0, along) * step(along, 1.0) * step(abs(side), half_width) * shade;
}
