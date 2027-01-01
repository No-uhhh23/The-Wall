shader_type spatial;
// The Wall: the separate paving stones of a gate court (Cobbles.court). UV.x is
// the height mark (0 foot, 1 crown), UV2 the stone's middle.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 stone : source_color = vec4(0.6, 0.56, 0.5, 1.0);
uniform vec4 joint : source_color = vec4(0.2, 0.18, 0.15, 1.0);
uniform vec4 moss_color : source_color = vec4(0.33, 0.44, 0.2, 1.0);
uniform vec4 cover_color : source_color = vec4(1.0);
// the dressed face every cut stone in the game shares (tools/sculpt/stonework.py)
uniform sampler2D face_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float moss = 0.4;
uniform float cover = 0.0;
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying flat vec3 v_h;
varying vec3 v_w;

void vertex() {
	vec2 at = floor(((MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xz) * 8.0);
	v_h = fract(sin(vec3(dot(at, vec2(12.9, 78.2)), dot(at, vec2(39.3, 11.1)), dot(at, vec2(73.1, 52.2)))) * 4375.85);
	vec2 lean = (v_h.xy - 0.5) * 0.05;
	VERTEX.y += 0.115 + dot(VERTEX.xz - UV2, lean) - v_h.z * 0.018;
	NORMAL = normalize(NORMAL + vec3(-lean.x, 0.0, -lean.y));
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float n1 = sn_noise(v_w.xz * 4.0 + v_h.xy * 20.0);
	float n2 = sn_noise(v_w.xz * 21.0);
	vec3 c = stone.rgb * (0.62 + 0.4 * v_h.y) * (0.90 + 0.20 * n1);
	float turn = v_h.x * 6.2832;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * v_w.xz * 0.95 + v_h.yz * 9.0;
	vec4 cut = texture(face_relief, at);
	vec4 mark = texture(face_paint, at);
	c *= (0.78 + 0.44 * mark.b) * (1.0 + (mark.g - 0.5) * 0.8) * (0.35 + 0.65 * cut.a);
	c = mix(c, c * vec3(1.08, 0.98, 0.86), step(0.7, v_h.x));
	c = mix(joint.rgb * 0.6, c, smoothstep(0.05, 0.6, UV.x + (n2 - 0.5) * 0.2));
	float big = sn_fbm(v_w.xz * 0.4 + 5.0);
	float m = smoothstep(0.55, 0.85, big + moss * 0.45 - UV.x * 0.45 + (n2 - 0.5) * 0.3);
	c = mix(c, moss_color.rgb * (0.65 + 0.5 * n2), m * 0.85);
	float lay = smoothstep(0.6, 0.8, sn_fbm(v_w.xz * 0.7 - 9.0) + cover * 0.4 + (n2 - 0.5) * 0.2) * cover;
	c = mix(c, cover_color.rgb * (0.85 + 0.2 * n2), lay);
	// worn hollows, different on every stone
	float n3 = sn_noise(v_w.xz * 2.6 + v_h.zx * 30.0);
	c *= 0.86 + 0.26 * smoothstep(0.3, 0.7, n3);
	v_paint = n1;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
