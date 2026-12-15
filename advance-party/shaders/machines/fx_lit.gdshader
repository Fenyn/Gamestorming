// A lit part an effect adds to a machine: a lamp bar, a progress strip, a beacon band. Each mesh
// sets `level` (0 idle to 1 working), `power` (satisfaction) and `phase` (from the entity id);
// a progress strip also sets `fill` (0..1 along UV.x).
//   mode 0: lit evenly
//   mode 1: progress strip, lit up to `fill` with a brighter head
//   mode 2: beacon band with a bright patch running round it
shader_type spatial;

#include "res://shaders/machines/supply.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.16, 0.16, 0.18, 1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform float energy = 4.0;
uniform int mode = 0;
uniform float sweep_speed = 2.5;
instance uniform float level = 0.0;
instance uniform float power = 1.0;
instance uniform float phase = 0.0;
instance uniform float fill = 0.0;

void fragment() {
	float lit = level;
	if (mode == 1) {
		float on = step(UV.x, fill);
		float head = 1.0 - smoothstep(0.0, 0.05, abs(UV.x - fill));
		lit = level * (0.1 + 0.9 * on + 1.2 * head * step(0.001, fill));
	} else if (mode == 2) {
		float sweep = pow(0.5 + 0.5 * sin(UV.x * 6.2831853 - TIME * sweep_speed), 6.0);
		lit = level * (0.3 + 0.9 * sweep);
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.45;
	EMISSION = glow.rgb * energy * lit * supply_light(power, phase, TIME);
}
