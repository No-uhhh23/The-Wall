shader_type spatial;
// Wood, crust, pewter and stoneware of the wonders beyond the Wall, for sculpts
// from tools/sculpt/feast.py. COLOR.r = openness: creases stay dark, edges wear.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 base : source_color = vec3(0.5, 0.35, 0.2);
uniform vec3 deep : source_color = vec3(0.15, 0.09, 0.05);     // creases, grain, char
uniform vec3 high : source_color = vec3(0.7, 0.55, 0.38);      // worn edges
uniform vec3 spot : source_color = vec3(0.4, 0.2, 0.1);        // patches of another colour
uniform float spots = 0.0;
uniform vec3 grain = vec3(8.0);                                // noise per metre along each axis
uniform float grain_amount = 0.6;
uniform float gloss = 0.3;
uniform float metal = 0.0;
uniform float baked = 1.0;                                     // 0: the mesh has no openness in COLOR.r
varying vec3 v_o;
varying vec3 v_n;

void vertex() {
	v_o = VERTEX + (INSTANCE_ID > 0 ? vec3(float(INSTANCE_ID) * 1.73) : vec3(0.0));
	v_n = NORMAL;
}

float tri(vec3 p, vec3 w) {
	return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float open = mix(0.78, COLOR.r, baked);
	vec3 w = v_n * v_n;
	float g1 = tri(v_o * grain, w);
	float g2 = tri(v_o * grain * 3.1 + 4.0, w);
	float broad = tri(v_o * 7.0 + 2.0, w);
	float g = g1 * 0.6 + g2 * 0.4;
	vec3 c = mix(base, deep, smoothstep(0.42, 0.80, g) * grain_amount);
	c = mix(c, spot, smoothstep(0.48, 0.62, broad) * spots);
	c *= 0.86 + 0.28 * broad;
	c = mix(deep * 0.55, c, smoothstep(0.10, 0.62, open));
	c = mix(c, high, smoothstep(0.86, 1.0, open + (g2 - 0.5) * 0.18) * 0.5);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(1.0 - gloss + (g - 0.5) * 0.35, 0.12, 1.0);
	SPECULAR = 0.4;
	AO = mix(0.45, 1.0, open);
}      // FIRST_PASS
}
