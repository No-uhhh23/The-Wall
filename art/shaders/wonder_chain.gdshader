shader_type spatial;
// The Mooring (scripts/wonders/kinds/sky_chain.gd): iron links as long as a cart.
// INSTANCE_CUSTOM.x = metres up the chain. It sways as one line, jolts where a
// knock is passing, and is lost in the sky at the top. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float total = 620.0;      // metres of chain
uniform float knock = -999.0;     // metres up, where the knock is now
uniform float swing = 1.0;
varying vec3 v_o;
varying vec3 v_n;
varying float v_up;

void vertex() {
	v_up = INSTANCE_CUSTOM.x;
	float t = v_up / total;
	v_o = VERTEX * length(MODEL_MATRIX[0].xyz) + vec3(v_up * 0.37, 0.0, v_up * 0.21);
	v_n = NORMAL;
	vec3 off = vec3(sin(TIME * 0.23 + t * 2.2), 0.0, cos(TIME * 0.17 + t * 1.7)) * 9.0 * pow(t, 1.5) * swing;
	float k = (v_up - knock) / 14.0;
	off += vec3(sin(knock * 0.9), 0.0, cos(knock * 0.7)) * 0.8 * exp(-k * k);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * off);
}

void fragment() {
	vec3 w = v_n * v_n;
	float broad = sn_noise(v_o.zy * 0.6) * w.x + sn_noise(v_o.xz * 0.6) * w.y + sn_noise(v_o.xy * 0.6) * w.z;
	float mid = sn_noise(v_o.zy * 2.6 + 5.0) * w.x + sn_noise(v_o.xz * 2.6 + 5.0) * w.y + sn_noise(v_o.xy * 2.6 + 5.0) * w.z;
	float fine = sn_noise(v_o.zy * 11.0) * w.x + sn_noise(v_o.xz * 11.0) * w.y + sn_noise(v_o.xy * 11.0) * w.z;
	float rust = smoothstep(0.40, 0.70, broad * 0.45 + mid * 0.35 + fine * 0.2 + (1.0 - COLOR.r) * 0.35);
	vec3 c = mix(vec3(0.115, 0.11, 0.12) * (0.7 + 0.6 * mid), vec3(0.29, 0.13, 0.065) * (0.55 + 0.8 * fine), rust);
	float worn = smoothstep(0.80, 1.0, COLOR.r + (fine - 0.5) * 0.3) * (1.0 - rust);
	c = mix(c, vec3(0.42, 0.40, 0.38), worn * 0.45);
	ALBEDO = c * mix(0.35, 1.0, COLOR.r);
	METALLIC = 0.75 * (1.0 - rust);
	ROUGHNESS = mix(0.48, 0.92, rust);
	SPECULAR = 0.35;
	AO = mix(0.4, 1.0, COLOR.r);
	// The sky takes it.
	float gone = smoothstep(total * 0.55, total * 0.97, v_up);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA = gone < 0.001 ? 1.0 : step(gone, fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))));
}
