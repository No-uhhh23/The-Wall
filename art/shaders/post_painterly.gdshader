shader_type spatial;
// The Wall: full-screen finishing pass. Put res://art/post/painterly_post.tscn
// under the active Camera3D (ArtStyle.add_post(camera) does this).
// - thin ink lines from depth edges on nearby objects, fading with distance
// - colour grade: cool lifted shadows, warm highlights (BotW / E33 light)
// - gentle saturation boost and vignette (no grain: Noah wants a clean picture)
// The quad has render_priority -128 so every transparent object (water,
// the water class, slashes, Label3D) draws AFTER it, on top. They get no
// lines or grade, which is intended. Do not raise that priority: anything
// drawn before the quad would be painted over.
// Turf marks the stencil with 2 and gets no ink: on something two pixels wide
// the lines broke up into rows of black dots. post_painterly_turf.gdshader
// (the next pass) finishes those pixels.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
stencil_mode read, compare_not_equal, 2;

#include "res://art/shaders/include/post_painterly.gdshaderinc"
