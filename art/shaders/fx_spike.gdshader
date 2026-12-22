shader_type spatial;
// Thorns, roots and splinters of shadow that break out of the ground: paint in
// the vertex colour, its alpha glows.
render_mode diffuse_lambert_wrap, specular_disabled, cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 glow : source_color = vec4(0.5, 0.2, 1.0, 1.0);
uniform float energy = 1.2;
uniform vec4 wash : source_color = vec4(1.0, 1.0, 1.0, 0.0);      // repaints it (ice, crystal); alpha = how much
uniform float edge = 0.0;
void fragment() {
	float g = sn_noise(vec2(UV.x * 7.0, UV.y * 26.0)) * 0.5 + sn_noise(vec2(UV.x * 23.0, UV.y * 5.0)) * 0.5;
	ALBEDO = mix(COLOR.rgb, wash.rgb * (0.55 + 0.45 * UV.y), wash.a) * (0.65 + 0.7 * g);
	ROUGHNESS = 0.9;
	EMISSION = glow.rgb * energy * (COLOR.a * COLOR.a + edge * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5));
}
