shader_type spatial;
// The flowers that watch (scripts/wonders/small/watching_flowers.gd). UV2.x: 1 petal, 0 heart.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 petal : source_color = vec3(0.8, 0.75, 0.62);
uniform vec3 heart : source_color = vec3(0.1, 0.045, 0.02);
varying float v_r;

void vertex() { v_r = INSTANCE_CUSTOM.x; }

void fragment() {
	float vein = abs(sin((UV.x - 0.5) * 24.0)) * 0.12;
	vec3 p = petal * (0.80 + 0.3 * v_r - vein) * mix(0.35, 1.0, smoothstep(0.22, 0.6, UV.y));
	p = mix(p, heart * 2.5 + vec3(0.10, 0.02, 0.02), smoothstep(0.55, 0.25, UV.y) * 0.7);
	float r = length(UV);
	float dots = smoothstep(0.35, 0.7, sin(r * 34.0 + atan(UV.y, UV.x) * 5.0) * 0.5 + 0.5);
	vec3 h = heart * (0.5 + 1.6 * dots * smoothstep(0.35, 0.8, r));
	h = mix(vec3(0.004), h, smoothstep(0.34, 0.42, r));                        // very like a pupil
	ALBEDO = mix(h, p, UV2.x);
	BACKLIGHT = petal * 0.35 * UV2.x;
	ROUGHNESS = mix(0.22, 0.75, UV2.x);
	SPECULAR = mix(0.6, 0.2, UV2.x);
	NORMAL = dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL;
}
