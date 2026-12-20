// The Wall: a VRoid/VRM model's surfaces in the game's own toon light.
// VrmBody builds shaders from this with "#define VRM_MASK" (cut-out) or
// "#define VRM_BLEND" (see-through) and its own render_mode line.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float cutoff : hint_range(0.0, 1.0) = 0.5;
// Shared base bodies: vertex colour red marks the skin under the class clothes,
// drawn as a close-fitting suit in the class colour instead.
uniform float suit = 0.0;
// Hair: pushes the surface out along its normals (metres, model space) for fuller hair.
uniform float puff = 0.0;
// Below this height (model space, about the brows) and on faces toward the front, no puff,
// so fringes keep their gaps and the eyes stay clear.
uniform float puff_from_y = 0.0;
uniform vec4 suit_color : source_color = vec4(0.1, 0.1, 0.12, 1.0);
varying float v_suit;
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	UV = UV * uv_scale + uv_offset;
	v_suit = COLOR.r * suit;
	if (puff > 0.0) {
		float w = smoothstep(puff_from_y - 0.01, puff_from_y + 0.05, VERTEX.y) * clamp(1.0 - max(NORMAL.z, 0.0) * 1.3, 0.0, 1.0);
		VERTEX += NORMAL * puff * w;
	}
}

void fragment() {
	v_paint = 0.5;
	vec4 c = texture(tex, UV) * tint;
	ALBEDO = c.rgb;
	if (v_suit > 0.5) {
		float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
		ALBEDO = suit_color.rgb * (0.75 + 0.35 * lum);
	}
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
