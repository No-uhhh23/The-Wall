shader_type spatial;
// The Wall: the sawn end of a trunk (Kit.trunk). UV in metres from its heart; UV.x also carries which log, 16 m for each.
// Rings that wander, dark heartwood, pale sapwood, cracks from drying, the marks of the saw.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform vec3 heart : source_color = vec3(0.31, 0.215, 0.14);
uniform vec3 sap : source_color = vec3(0.43, 0.345, 0.24);
uniform float bold = 0.0;      // firewood in a stack is seen from further off: fewer, stronger rings
uniform vec3 grey : source_color = vec3(0.30, 0.275, 0.24);

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float id = floor(UV.x / 16.0 + 0.5);
	vec2 p = vec2(UV.x - id * 16.0, UV.y);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float a = atan(p.y, p.x);
	vec2 d = vec2(cos(a), sin(a));
	float r = length(p) * (1.0 + 0.16 * (sn_noise(d * 1.3 + id * 7.1) - 0.5)) + 0.008 * (sn_noise(p * 14.0 + id) - 0.5);
	float width = 0.011 + 0.010 * bold + 0.004 * sn_noise(vec2(r * 30.0, id));
	float ring = smoothstep(0.35, 0.95, fract(r / width)) * (1.0 - smoothstep(0.002 + 0.004 * bold, 0.008 + 0.014 * bold, px));
	vec3 c = mix(heart, sap, smoothstep(0.06, 0.19, r + 0.03 * sn_noise(d * 2.0 + id * 3.0)));
	c *= 1.0 - (0.30 + 0.16 * bold) * ring;
	// cracks run out from the heart, one or two long ones
	float w = a * 0.9549 + id * 0.37;      // six to the round
	float n = floor(w);
	float at = abs(fract(w) - 0.25 - 0.5 * sn_hash(vec2(mod(n + 60.0, 6.0), id)));
	float reach = 0.26 * pow(sn_hash(vec2(mod(n + 60.0, 6.0) + 9.0, id)), 2.2);
	float crack = (1.0 - smoothstep(0.0012, 0.0032 + 0.003 * bold + px * 0.6, at * r)) * smoothstep(0.008, 0.02, r) * (1.0 - smoothstep(reach * 0.7, reach, r));
	c *= 1.0 - (0.6 + 0.2 * bold) * crack * (1.0 - smoothstep(0.004 + 0.006 * bold, 0.014 + 0.014 * bold, px));
	float saw = sn_noise(vec2((p.x + p.y * 0.35) * 190.0, p.y * 4.0));
	c *= 0.93 + 0.14 * saw * (1.0 - smoothstep(0.002, 0.006, px));
	c = mix(c, grey * (0.85 + 0.3 * saw), (0.35 + 0.55 * sn_hash(vec2(id, 5.0))) * smoothstep(0.2, 0.55, sn_fbm(p * 6.0 + id)));
	c *= 1.0 - 0.45 * smoothstep(0.48, 0.70, sn_fbm(p * 9.0 + id * 3.0 + 40.0));      // mould
	v_paint = sn_noise(p * 5.0 + id);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
