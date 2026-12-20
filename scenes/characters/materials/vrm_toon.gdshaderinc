// The Wall: a VRoid/VRM model's surfaces in the game's own toon light.
// VrmBody builds shaders from this with "#define VRM_MASK" (cut-out) or
// "#define VRM_BLEND" (see-through) and its own render_mode line.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.5;
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	UV = UV * uv_scale + uv_offset;
}

void fragment() {
	v_paint = 0.5;
	vec4 c = texture(tex, UV) * tint;
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
#ifdef VRM_MASK
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
#endif
#ifdef VRM_BLEND
	ALPHA = c.a;
#endif
}
