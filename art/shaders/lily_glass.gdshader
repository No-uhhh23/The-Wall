shader_type spatial;
// Bottles, lantern panes, leaded windows.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "res://art/shaders/include/lily_house.gdshaderinc"
#include "res://art/shaders/include/lily_vertex.gdshaderinc"

uniform float body = 0.16;      // how much of its own colour the glass has

void vertex() {
	unpack(COLOR, CUSTOM0, CUSTOM1, CUSTOM2);
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float f = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	vec3 way = normalize(v_way);
	vec3 r = reflect(-VIEW, n);
	vec4 m = reflected(transpose(house_basis) * (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz, 0.8);
	vec3 mirror = m.rgb * lamp_light + m.a * sky_light;
	float hot = pow(max(dot(r, way), 0.0), 70.0);
	vec3 lit = baked(n, n, way);
	vec3 col = v_tint * lit * 0.8 + mirror * (0.25 + f) + (lit + 0.15) * hot * 3.0;
	ALBEDO = col;
	ALPHA = clamp(body + f * 0.65 + hot * 0.8 + dot(mirror, vec3(0.12)), 0.0, 0.95);
}
