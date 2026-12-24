// VFX Essential, premultiplied alpha, pixel art. Nearest sampling of the shape textures plus
// depth_pull. One palette frame with an opaque body and additive glow texels (colour under alpha 0).
// Import with process/premult_alpha on and fix_alpha_border off, or set premultiply_in_shader.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#define VFX_FILTER filter_nearest
#define VFX_DEPTH_PULL
#define VFX_PREMUL
#include "vfx_essential.gdshaderinc"
