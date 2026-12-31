shader_type spatial;
render_mode cull_disabled;
// Lily's skirt (scripts/characters/lily_skirt.gd). The cloth is worked out as a coarse net of points, `net`,
// ROUND of them in each of ROWS rings from the waist to the hem; every vertex lies on the smooth surface through it.
// UV2 = where on the net (x round, y down).
const int ROUND = 12;
const int ROWS = 6;
uniform vec3 net[72];
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float folds = 18.0;
uniform float lift = 0.0;        // how far out this layer lies
uniform float deep = 0.0;        // how deep its folds are
uniform float glint = 0.0;       // how much the gold thread catches the light
varying vec3 v_at;
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

vec4 spline(float t) {           // Catmull-Rom
	float t2 = t * t, t3 = t2 * t;
	return 0.5 * vec4(-t3 + 2.0 * t2 - t, 3.0 * t3 - 5.0 * t2 + 2.0, -3.0 * t3 + 4.0 * t2 + t, t3 - t2);
}
vec4 spline_slope(float t) {
	float t2 = t * t;
	return 0.5 * vec4(-3.0 * t2 + 4.0 * t - 1.0, 9.0 * t2 - 10.0 * t, -9.0 * t2 + 8.0 * t + 1.0, 3.0 * t2 - 2.0 * t);
}

void vertex() {
	float u = UV2.x * float(ROUND);
	float v = clamp(UV2.y, 0.0, 1.0) * float(ROWS - 1);
	int iu = int(floor(u));
	int iv = min(int(floor(v)), ROWS - 2);
	vec4 wu = spline(u - float(iu)), su = spline_slope(u - float(iu));
	vec4 wv = spline(v - float(iv)), sv = spline_slope(v - float(iv));
	vec3 p = vec3(0.0), du = vec3(0.0), dv = vec3(0.0);
	for (int r = 0; r < 4; r++) {
		int row = clamp(iv + r - 1, 0, ROWS - 1) * ROUND;
		vec3 a = vec3(0.0), b = vec3(0.0);
		for (int c = 0; c < 4; c++) {
			vec3 q = net[row + (iu + c - 1 + ROUND) % ROUND];
			a += q * wu[c];
			b += q * su[c];
		}
		p += a * wv[r];
		du += b * wv[r];
		dv += a * sv[r];
	}
	vec3 n = normalize(cross(dv, du));
	float ang = UV2.x * TAU * folds + 1.3 * sin(UV2.x * TAU * 3.0);
	float fold = deep * smoothstep(0.1, 1.0, UV2.y);
	float slope = -sin(ang) * fold * TAU * folds / float(ROUND) / max(length(du), 0.01);
	VERTEX = p + n * (lift + cos(ang) * fold);
	NORMAL = normalize(n - normalize(du) * slope * 0.8);
	v_at = VERTEX;
}

void fragment() {
	v_paint = 0.5;
	vec4 c = texture(tex, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c.rgb * (FRONT_FACING ? 0.92 : 0.6);
	if (glint > 0.0) {           // gold thread: a slow glimmer that wanders over the cloth
		float gold = smoothstep(0.16, 0.34, c.r - c.b) * smoothstep(0.5, 0.75, c.r);
		float run = sin(v_at.x * 31.0 + v_at.y * 19.0 + TIME * 0.9) * sin(v_at.z * 27.0 - v_at.y * 23.0 - TIME * 0.7);
		EMISSION = vec3(1.0, 0.86, 0.5) * gold * glint * (0.15 + smoothstep(0.35, 1.0, run));
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
