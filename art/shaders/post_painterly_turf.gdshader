shader_type spatial;
// The Wall: the finishing pass (post_painterly.gdshader) for blades of turf:
// the same grade, vignette and grain, without ink lines.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
stencil_mode read, compare_equal, 2;

#define POST_NO_LINES
#include "res://art/shaders/include/post_painterly.gdshaderinc"
