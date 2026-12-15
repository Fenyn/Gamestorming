// The build ghost's outline: drawn where the ghost's hologram did not leave stencil 2.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 2;

#include "res://shaders/machines/ghost_outline.gdshaderinc"
