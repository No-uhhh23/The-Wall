shader_type spatial;
// The long glass grass of the first land beyond: silver at the tips, dark at the foot, laid over by the wind
// in bands that run through it like waves (scripts/beyond/gate_sights.gd `_silver_sea`).
// UV.y: 0 at the foot, 1 at the tip. UV2.x: chance of each blade. COLOR: the tuft's own shade.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 foot : source_color = vec3(0.022, 0.028, 0.045);
uniform vec3 tip : source_color = vec3(0.72, 0.80, 0.90);
varying float gust;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 way = normalize(vec2(0.8, 0.6));
	float along = dot(at.xz, way);
	gust = sn_noise(vec2(along * 0.09 - TIME * 0.55, dot(at.xz, vec2(-way.y, way.x)) * 0.035));
	gust = smoothstep(0.25, 0.9, gust);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = UV.y * UV.y * length(MODEL_MATRIX[1].xyz);
	float sway = 0.22 + 0.55 * gust + 0.07 * sin(TIME * 2.3 + UV2.x * 20.0 + along);
	w.xz += way * bend * sway;
	w.y -= bend * sway * sway * 0.45;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec3 c = mix(foot, tip * (0.72 + 0.5 * gust), pow(UV.y, 1.9));
	c *= mix(0.78, 1.16, smoothstep(0.44, 0.56, UV.x));      // folded along its midrib
	c *= 0.88 + 0.24 * sn_noise(vec2(UV2.x * 90.0 + UV.x * 5.0, UV.y * 2.5));
	ALBEDO = c * (0.75 + 0.45 * UV2.x) * COLOR.rgb;
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = tip * COLOR.rgb * UV.y * UV.y * 0.5;
}
