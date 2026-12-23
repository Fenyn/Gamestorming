// Faceted ice or stone. Flat faces step through a ramp; veins and the rim catch light.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_nearest;
uniform vec4 dark : source_color = vec4(0.05, 0.2, 0.5, 1.0);
uniform vec4 mid : source_color = vec4(0.25, 0.65, 0.95, 1.0);
uniform vec4 bright : source_color = vec4(0.9, 1.0, 1.0, 1.0);
uniform float energy = 1.0;
uniform float rim = 1.0;
uniform float vein = 0.5;
uniform float veil : hint_range(0.0, 1.0) = 1.0;
uniform float dissolve : hint_range(0.0, 1.1) = 0.0;
varying vec3 local;
varying float height;

void vertex() {
	local = VERTEX;
	height = UV.y;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(dot(face, VIEW));
	float light = dot(face, normalize(vec3(-0.45, 0.75, 0.5))) * 0.5 + 0.5;
	float crack = texture(noise, local.xy * 0.55 + local.z * 0.3).g;
	float cloud = texture(noise, local.xy * 0.35 + local.zy * 0.2).r;
	if (cloud < dissolve) discard;
	float edge = pow(1.0 - clamp(dot(face, VIEW), 0.0, 1.0), 2.0) * rim;
	vec3 colour = mix(dark.rgb, mid.rgb, smoothstep(0.25, 0.65, light + cloud * 0.2 - 0.1));
	colour = mix(colour, bright.rgb, smoothstep(0.68, 0.9, light + cloud * 0.25 - 0.1));
	colour += bright.rgb * (edge * 0.6 + smoothstep(0.55, 0.8, crack) * vein);
	colour += bright.rgb * 2.0 * smoothstep(0.1, 0.0, cloud - dissolve) * step(0.02, dissolve);
	ALBEDO = colour * energy;
	ALPHA = veil;
}
