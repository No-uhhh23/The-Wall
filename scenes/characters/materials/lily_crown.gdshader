shader_type spatial;
render_mode cull_disabled;
// The daisies and leaves in Lily's hair (LilyDress._crown): coloured point by point.
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
void fragment() {
	v_paint = 0.5;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
