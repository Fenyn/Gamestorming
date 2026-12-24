// VFX Essential, additive, pixel art. Nearest sampling of the shape textures plus depth_pull.
// Flashes, glints and sparks drawn on a palette.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#define VFX_FILTER filter_nearest
#define VFX_DEPTH_PULL
#include "vfx_essential.gdshaderinc"
