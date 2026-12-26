// The body of the shader a StandardMaterial3D surface of a house wears while its part dissolves, with the material's own values.
// HouseSkins.cs writes the render modes and defines TRIPLANAR and BLENDS where the material needs them.
#include "res://assets/shaders/house_dissolve.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec3 uv_scale = vec3(1.0);
uniform float scissor = 0.0;
uniform bool vertex_colour = false;
uniform float roughness = 1.0;
uniform float specular = 0.5;
uniform float metallic = 0.0;

#ifdef TRIPLANAR
varying vec3 tri_at;
varying vec3 tri_part;

void vertex() {
	tri_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * uv_scale * vec3(1.0, -1.0, 1.0);
	tri_part = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
	tri_part /= dot(tri_part, vec3(1.0));
}
#endif

void fragment() {
#ifdef TRIPLANAR
	vec4 colour = (texture(albedo_texture, tri_at.xy) * tri_part.z + texture(albedo_texture, tri_at.xz) * tri_part.y
		+ texture(albedo_texture, tri_at.zy * vec2(-1.0, 1.0)) * tri_part.x) * albedo;
#else
	vec4 colour = texture(albedo_texture, UV * uv_scale.xy) * albedo;
#endif
	if (vertex_colour) {
		colour *= COLOR;
	}
	if (view_share.z > 0.5 && !FRONT_FACING && !IN_SHADOW_PASS) {
		discard;
	}
	if (colour.a < scissor || house_dissolves((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) {
		discard;
	}
	ALBEDO = colour.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	METALLIC = metallic;
#ifdef BLENDS
	ALPHA = colour.a;
#endif
}
