shader_type spatial;
// Nevertide's night tide: a sea with no water in it. A skin of light at the
// height of a man on another's shoulders, seen from above and from under.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 1.0;
uniform vec3 deep : source_color = vec3(0.02, 0.10, 0.22);
uniform vec3 crest : source_color = vec3(0.35, 0.80, 1.0);
uniform float reach = 74.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec3 v_at;

float net(vec2 p, float t) {                        // light the way it lies on the floor of a pool
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.35 + vec2(t * 0.11, -t * 0.07);
		vec2 q = p + 0.55 * vec2(sin(p.y * 1.7 + t * 0.5), cos(p.x * 1.6 - t * 0.4));
		s += 1.0 - abs(sin(q.x) * 0.5 + sin(q.y) * 0.5);
	}
	return s / 3.0;
}

void vertex() {
	vec2 p = VERTEX.xz;
	VERTEX.y += 0.10 * sin(p.x * 0.35 + TIME * 0.6) + 0.08 * sin(p.y * 0.42 - TIME * 0.5) + 0.05 * sin((p.x + p.y) * 0.9 + TIME);
	v_at = VERTEX;
}

void fragment() {
	float edge = 1.0 - smoothstep(reach * 0.62, reach, length(v_at.xz));
	float n = net(v_at.xz * 0.55, TIME);
	float line = pow(clamp(n, 0.0, 1.0), 7.0);
	float graze = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
	float gap = abs(w.z / w.w - VERTEX.z);
	float foam = (1.0 - smoothstep(0.0, 0.35, gap)) * step(0.0001, gap);
	ALBEDO = (deep * (0.55 + 1.3 * graze) + crest * (line * 0.30 + foam * 0.35)) * edge * level * smoothstep(0.0, 0.16, 1.0 - graze)   // edge on, a skin has no thickness to see
			* smoothstep(0.4, 3.0, length(VERTEX));   // nor does it end in a line where it meets the eye
}
