// The outline of every blueprint, and of a machine's hologram part while its build line rises:
// drawn where no blueprint hologram left stencil 1.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

#include "res://shaders/machines/ghost_outline.gdshaderinc"
