shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Far-off things seen through a spyglass (VistaSights): vertex colour, the
// vista's haze, COLOR.a = how much it glows. flap: wings beat, by |x|.

#include "res://scenes/vista/materials/vista_common.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

instance uniform float flap = 0.0;

varying vec3 wp;

void vertex() {
	if (flap > 0.0) {
		float x = abs(VERTEX.x);
		float beat = sin(TIME * 1.5 - x * 0.022) * (0.55 + 0.45 * sin(TIME * 0.31));
		VERTEX.y += (beat * flap + 0.10) * max(x - 5.0, 0.0);
		VERTEX.x *= 1.0 - 0.10 * abs(beat);
	}
	if (COLOR.a > 0.95 && flap <= 0.0) {
		VERTEX.xz += vec2(sin(TIME * 7.0 + VERTEX.y * 0.6), cos(TIME * 5.3 + VERTEX.y * 0.8)) * 0.05 * max(VERTEX.y - 94.0, 0.0);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float n = texture(cloud_noise, vec2(wp.x + wp.z, wp.y) / 34.0).r;
	float h = vista_haze(wp, CAMERA_POSITION_WORLD);
	v_paint = n;
	float glow = COLOR.a;
	ALBEDO = c * (0.75 + 0.5 * n) * (1.0 - h) * (1.0 - glow);
	EMISSION = haze_color * h * (1.0 - glow * 0.7) + c * glow * (2.6 + 0.5 * sin(TIME * 9.0) * sin(TIME * 5.3)) * (1.0 - h * 0.5);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
