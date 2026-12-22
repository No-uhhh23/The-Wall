shader_type spatial;
// The Shadow of the House (scripts/wonders/kinds/house_shadow.gd): UV in metres, x across,
// y away from its doorstep. It darkens the ground; its windows are lit from inside.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float door = 0.0;
uniform float night = 0.0;
varying float v_y;

float box(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.997;
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float gable(vec2 p, vec2 foot, float half_w, float rise) {       // a roof with a sagging ridge and deep eaves
	vec2 q = vec2(abs(p.x - foot.x), p.y - foot.y);
	return max(dot(q, normalize(vec2(rise, half_w))) - rise * half_w / length(vec2(rise, half_w)), -q.y);
}

void fragment() {
	vec2 p = UV;
	p.x += (p.y - 1.0) * 0.16;                                     // it leans away, as a low sun would have it
	p += (vec2(sn_noise(UV * 1.7), sn_noise(UV * 1.7 + 5.0)) - 0.5) * 0.10;
	float d = box(p, vec2(0.0, 5.2), vec2(4.4, 4.2));                                    // walls
	d = min(d, gable(p, vec2(0.0, 8.9), 5.5, 5.6 + 0.25 * sin(p.x * 0.5)));               // roof
	d = min(d, box(p, vec2(5.6, 3.2), vec2(1.8, 2.2)));                                   // lean-to
	d = min(d, gable(p, vec2(5.4, 5.2), 2.6, 1.4));
	d = min(d, box(p, vec2(2.7, 13.4), vec2(0.55, 2.3)));                                  // chimney
	d = min(d, box(p, vec2(2.7, 15.7), vec2(0.72, 0.16)));
	d = min(d, box(p, vec2(-0.1, 14.9), vec2(0.035, 0.9)));                                // weathercock, turning
	float turn = cos(TIME * 0.35);
	d = min(d, box(p, vec2(-0.1 + 0.25 * turn, 15.7), vec2(0.04 + 0.40 * abs(turn), 0.05)));
	d = min(d, length((p - vec2(-0.1 + 0.42 * turn, 15.95)) / vec2(0.35 * abs(turn) + 0.1, 1.0)) * 0.3 - 0.075);
	// The garden: a fence with a gap for the gate, and a washing line that stirs.
	float slat = abs(fract(p.x * 1.6) - 0.5) / 1.6 - 0.07;
	float fence = max(max(slat, abs(p.y - 0.65) - 0.65 - 0.08 * sin(floor(p.x * 1.6) * 7.0)), 5.0 - abs(p.x));
	fence = min(fence, max(abs(p.y - 0.75) - 0.045, 5.0 - abs(p.x)));
	d = min(d, max(fence, abs(p.x) - 11.4));
	float soft = 0.03 + 0.018 * p.y;                                // sharper at the foot, softer far out
	float a = smoothstep(soft, -soft, d);
	vec2 s = p - vec2(2.7, 16.0);
	float bend = s.y * 0.30 + 0.5 * sin(s.y * 0.55 - TIME * 0.6);
	float smoke = smoothstep(0.35, 0.75, sn_fbm(vec2(s.x * 0.7 - bend, s.y * 0.45 - TIME * 0.55)) + 0.30 - abs(s.x - bend) / (0.7 + s.y * 0.28) * 0.55);
	smoke *= smoothstep(0.0, 0.6, s.y) * smoothstep(9.0, 3.0, s.y);
	a = max(a, smoke * 0.6);
	// Two windows: light falls through them on to the ground. Now and then somebody crosses.
	float lit = 0.0;
	float walk = mod(TIME * 0.55, 17.0) - 6.0;
	for (int i = 0; i < 2; i++) {
		vec2 c = vec2(i == 0 ? -2.6 : 2.6, 5.4);
		float w = box(p, c, vec2(0.75, 0.95));
		float bars = min(abs(p.x - c.x), abs(p.y - c.y - 0.1)) - 0.045;
		float pane = smoothstep(0.05, -0.05, w) * smoothstep(-0.02, 0.03, bars);
		vec2 b = p - vec2(walk, 4.2);
		float body = min(length((b - vec2(0.0, 1.55)) / vec2(0.8, 1.0)) - 0.24, box(b, vec2(0.0, 0.2), vec2(0.30, 0.95)) - 0.12);
		pane *= smoothstep(-0.03, 0.05, body);
		lit = max(lit, pane * (0.62 + 0.38 * exp(-dot(p - c, p - c) * 1.6)) * (0.85 + 0.3 * sn_noise(p * 3.0)));
	}
	// The door, and whoever answers it.
	float leaf = box(p, vec2(0.0, 1.0 + 1.25), vec2(0.85, 1.25));
	float open = step(0.02, door) * step(0.85 - 1.7 * door, p.x) * smoothstep(0.03, -0.03, leaf);
	vec2 b = p - vec2(0.12, 1.0);
	float body = min(length((b - vec2(0.0, 1.62)) / vec2(0.8, 1.0)) - 0.20, box(b, vec2(0.0, 0.7), vec2(0.22, 0.62)) - 0.12);
	body = min(body, box(b, vec2(0.48, 1.05), vec2(0.22, 0.03)) - 0.035);                    // holding something out
	lit = max(lit, open * smoothstep(-0.03, 0.05, body) * (0.62 + 0.38 * exp(-dot(p - vec2(0.0, 2.0), p - vec2(0.0, 2.0)) * 0.7)));
	float spill = door * smoothstep(1.4, 0.0, abs(p.x) - 0.2 - (1.0 - p.y) * 0.5) * smoothstep(-3.0, 1.0, p.y) * step(p.y, 1.0) * 0.55;
	float edge = smoothstep(13.0, 11.6, abs(UV.x)) * smoothstep(30.0, 26.0, UV.y);
	vec3 warm = vec3(1.0, 0.62, 0.27) * (0.85 + 0.1 * sin(TIME * 3.1) * sin(TIME * 1.7));
	float glow = max(lit * mix(0.45 * (0.55 + 0.9 * open), 0.85, night), spill * mix(0.5, 1.0, night));
	ALBEDO = mix(vec3(0.012, 0.014, 0.024), warm * mix(0.9, 0.55, night), step(0.01, glow));
	ALPHA = (lit > 0.02 || spill > 0.01 ? glow : a * mix(0.66, 0.80, night)) * edge;
}
