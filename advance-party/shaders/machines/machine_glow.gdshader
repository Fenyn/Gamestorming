// Lit parts of a machine: the status lamp and surfaces baked with pal_orange_glow. Each machine view
// sets `level` (0 idle, rising with the cycle while it works), `power` (its satisfaction) and
// `phase` (from its entity id).
shader_type spatial;

#include "res://shaders/machines/supply.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.96, 0.45, 0.12, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.42, 0.05, 1.0);
uniform float energy_max = 4.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.5;
instance uniform float level = 0.0;
instance uniform float power = 1.0;
instance uniform float phase = 0.0;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness_value;
	EMISSION = glow.rgb * energy_max * level * supply_light(power, phase, TIME);
}
