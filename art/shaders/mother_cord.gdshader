shader_type spatial;
// The root her heart hangs by (mother_body.gd): a tube drawn along a curve through `a`, `m`, `b` in her own space. UV.y runs along it.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 a;
uniform vec3 m;
uniform vec3 b;
uniform vec3 aside = vec3(1.0, 0.0, 0.0);
uniform float thick = 0.3;
uniform vec3 wood : source_color = vec3(0.24, 0.13, 0.07);
uniform vec3 sap_color : source_color = vec3(1.0, 0.46, 0.10);
uniform float sap : hint_range(0.0, 1.0) = 0.0;
varying vec2 v_q;
void vertex() {
	float t = UV.y;
	float who = floor(COLOR.r * 6.0 + 0.5);
	float q = who * 2.39996;
	vec3 m2 = m;
	vec3 a2 = a;
	vec3 b2 = b;
	float girth = 1.0;
	if (who > 0.5) {      // the thin ones: some still hold, some tore off and hang
		vec3 off = aside * cos(q) + vec3(0.0, sin(q), 0.0);
		a2 += off * 1.15;
		m2 += off * (1.1 + 0.4 * sin(q * 3.0)) - vec3(0.0, 0.6 * who * 0.3, 0.0);
		b2 += vec3(cos(q * 1.7), 0.6 * sin(q), sin(q * 1.7)) * 0.9;
		if (mod(who, 2.0) < 0.5) b2 = mix(a2, m2, 0.9) - vec3(0.0, 1.6, 0.0);
		girth = 0.42 * mix(1.0, 0.15, mod(who, 2.0) < 0.5 ? t : 0.0);
	}
	vec3 p = mix(mix(a2, m2, t), mix(m2, b2, t), t);
	vec3 d = normalize(mix(m2 - a2, b2 - m2, t) + vec3(0.0001));
	vec3 s = normalize(cross(d, abs(d.x) < 0.8 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)));
	vec3 n = cross(s, d);
	float th = UV.x * TAU;
	float rope = 1.0 + 0.24 * abs(sin(th * 2.0 + t * 34.0));
	vec3 way = s * cos(th) + n * sin(th);
	p += way * thick * girth * rope * mix(0.75, 1.15, t) + n * sin(t * 19.0 + INSTANCE_CUSTOM.x) * 0.10;
	VERTEX = p;
	NORMAL = way;
	v_q = vec2(th, t);
}
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float rope = abs(sin(v_q.x * 2.0 + v_q.y * 34.0));
	float g = sn_noise(vec2(v_q.x * 5.0 + v_q.y * 40.0, v_q.y * 60.0));
	ALBEDO = wood * (0.35 + 0.75 * rope) * (0.7 + 0.6 * g);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	float run = 0.5 + 0.5 * sin(v_q.y * 9.0 - TIME * 2.2);
	EMISSION = sap_color * (1.0 - smoothstep(0.0, 0.35, rope)) * (0.35 + 0.65 * run) * sap * 1.8;
}
}
