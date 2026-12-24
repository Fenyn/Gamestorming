// VFX Essential, alpha blend, pixel art. Nearest sampling of the shape textures, so palette
// frames keep hard texel edges, plus depth_pull. Bodies, droplets, puddles, smoke drawn on a palette.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#define VFX_FILTER filter_nearest
#define VFX_DEPTH_PULL
#include "vfx_essential.gdshaderinc"
