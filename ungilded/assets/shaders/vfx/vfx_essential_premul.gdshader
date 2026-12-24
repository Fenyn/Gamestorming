// VFX Essential, premultiplied alpha. One texture carries both an opaque body (alpha 1)
// and additive glow (colour under alpha 0): fire, plasma, magic. Import such textures with
// process/premult_alpha on and fix_alpha_border off, or set premultiply_in_shader for a
// straight-alpha PNG.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#define VFX_PREMUL
#include "vfx_essential.gdshaderinc"
