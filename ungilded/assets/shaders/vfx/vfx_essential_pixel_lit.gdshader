// VFX Essential, alpha blend, pixel art, lit by the scene. Nearest sampling, depth_pull, and the
// VFX_LIT block: frame colour as albedo, a normal page flipbook, lit_sprite's wrapped diffuse,
// a hard pixel glint, emission only on the palest texels. For liquid and other matter that
// should take the torches and the effect's own light: splats, puddles.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;

#define VFX_FILTER filter_nearest
#define VFX_DEPTH_PULL
#define VFX_LIT
#include "vfx_essential.gdshaderinc"
