shader_type spatial;
// The Wall: bones of things that died long ago (beyond_monuments.gd).
// COLOR.r = openness (0 in a crease), v_up = metres above the piece's foot.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 dry : source_color = vec3(0.74, 0.66, 0.52);
uniform vec3 stain : source_color = vec3(0.40, 0.30, 0.20);
uniform vec3 soot : source_color = vec3(0.14, 0.12, 0.115);   // ash lying in the hollows
varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_o;
varying float v_ground;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_o = VERTEX * length(MODEL_MATRIX[0].xyz);
	v_ground = NODE_POSITION_WORLD.y;
}

float tri(vec3 p, vec3 n) {
	vec3 w = abs(n); w *= w; w /= w.x + w.y + w.z;
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	float near = 1.0 - smoothstep(25.0, 70.0, length(VERTEX));
	float broad = tri(v_o * 0.22, n);
	float mid = tri(v_o * 1.1 + 4.0, n);
	float fine = tri(v_o * 7.0, n);
	float pores = smoothstep(0.62, 0.80, tri(v_o * 3.6 + 9.0, n)) * smoothstep(0.40, 0.65, broad);
	float crack = (1.0 - smoothstep(0.0, 0.05, abs(tri(v_o * vec3(0.9, 0.35, 0.9) + 20.0, n) - 0.5))) * smoothstep(0.35, 0.6, mid);
	float cav = COLOR.r;
	vec3 c = dry * (0.74 + 0.30 * mid + 0.10 * fine * near);
	c = mix(c, stain, smoothstep(0.45, 0.80, broad * 0.6 + (1.0 - cav) * 0.8) * 0.75);
	c = mix(c, c * vec3(1.06, 1.06, 1.04), smoothstep(0.3, 0.9, n.y) * 0.8);          // bleached on top
	c = mix(c, stain * 0.55, max(pores * 0.7, crack * 0.75) * (0.35 + 0.65 * near));
	c = mix(c, soot, smoothstep(0.75, 0.20, cav) * 0.75);
	float low = 1.0 - smoothstep(0.2, 3.2, v_w.y - v_ground + (mid - 0.5) * 2.2);
	c = mix(c, soot * 1.5, low * 0.7);
	float ash = smoothstep(0.62, 0.92, n.y + (mid - 0.5) * 0.45 + (broad - 0.5) * 0.5);
	c = mix(c, vec3(0.36, 0.33, 0.27) * (0.8 + 0.4 * fine), ash * 0.28);
	ALBEDO = c;
	AO = mix(0.35, 1.0, cav);
	AO_LIGHT_AFFECT = 0.45;
	float h = mid * 0.5 + fine * 0.15 * near - crack * 0.5 - pores * 0.5;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.16 * near, det));
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
}      // FIRST_PASS
}
