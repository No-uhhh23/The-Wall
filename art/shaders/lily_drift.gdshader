shader_type spatial;
// Small things in the air of Lily's house: petals coming down off the heart
// tree, motes turning in the light, fireflies, butterflies. All moved here, from
// a MultiMesh that never changes (LilyRooms._drift).
// Instance: its place = middle of the space it keeps to; custom = seed, kind
// (0 petal, 1 mote, 2 firefly, 3 butterfly), across, height; colour.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 light = vec3(1.0);        // on the ones that don't shine themselves
uniform float dark = 1.0;              // fireflies come out as it gets dark

varying vec2 v_p;
varying flat float v_kind;
varying float v_a;
varying vec3 v_c;

float h1(float n) { return fract(sin(n * 91.345) * 4758.545); }

void vertex() {
	float s = INSTANCE_CUSTOM.x;
	float kind = floor(INSTANCE_CUSTOM.y + 0.5);
	float across = INSTANCE_CUSTOM.z;
	float tall = INSTANCE_CUSTOM.w;
	vec3 mid = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 at = mid;
	v_p = UV * 2.0 - 1.0;
	v_kind = kind;
	v_c = COLOR.rgb;
	v_a = 1.0;
	vec3 corner;
	if (kind < 0.5) {
		float life = TIME * (0.055 + 0.03 * h1(s)) + h1(s + 2.0);
		float n = floor(life);
		float k = life - n;
		vec2 o = vec2(h1(s + n * 3.1), h1(s + n * 1.7 + 5.0)) - 0.5;
		at += vec3(o.x * across, -k * tall, o.y * across);
		at.xz += vec2(sin(TIME * 0.9 + s * 7.0), cos(TIME * 0.7 + s * 3.0)) * 0.16 * k;
		float turn = TIME * (0.8 + h1(s + 9.0)) + s * 6.0;
		float tip = 0.9 * sin(TIME * 1.3 + s * 5.0);
		vec3 a = vec3(cos(turn), 0.25 * tip, sin(turn));
		vec3 b = normalize(vec3(-sin(turn) * cos(tip), sin(tip), cos(turn) * cos(tip)));
		corner = (a * v_p.x * 0.62 + b * v_p.y) * 0.019;
		v_a = smoothstep(0.0, 0.06, k) * smoothstep(1.0, 0.94, k);
	} else if (kind < 1.5) {
		vec3 o = vec3(h1(s), h1(s + 3.0), h1(s + 6.0));
		o = fract(o + vec3(0.004, 0.006, 0.003) * TIME * (0.5 + h1(s + 8.0))) - 0.5;
		at += o * vec3(across, tall, across) + 0.12 * vec3(sin(TIME * 0.23 + s * 9.0), sin(TIME * 0.31 + s * 4.0), cos(TIME * 0.19 + s * 7.0));
		corner = (right * v_p.x + up * v_p.y) * (0.004 + 0.007 * h1(s + 4.0));
		v_a = (0.25 + 0.75 * pow(0.5 + 0.5 * sin(TIME * (0.5 + h1(s + 1.0)) + s * 30.0), 3.0)) * smoothstep(0.5, 0.42, max(abs(o.x), max(abs(o.y), abs(o.z))));
	} else if (kind < 2.5) {
		float t = TIME * 0.22;
		at += 0.5 * vec3(across * sin(t * 1.0 + s * 9.0) * cos(t * 0.37 + s), tall * sin(t * 0.83 + s * 5.0), across * cos(t * 0.71 + s * 3.0) * sin(t * 0.29 + s * 2.0 + 1.0));
		corner = (right * v_p.x + up * v_p.y) * 0.055;
		v_a = pow(0.5 + 0.5 * sin(TIME * (0.8 + 0.5 * h1(s)) + s * 40.0), 2.0) * dark;
	} else {
		float t = TIME * 0.35 + s * 10.0;
		vec3 p0 = vec3(sin(t) * across, sin(t * 1.7 + s) * tall, cos(t * 0.8 + s) * across) * 0.5;
		vec3 p1 = vec3(sin(t + 0.05) * across, sin((t + 0.05) * 1.7 + s) * tall, cos((t + 0.05) * 0.8 + s) * across) * 0.5;
		vec3 f = normalize(vec3(p1.x - p0.x, 0.0, p1.z - p0.z) + vec3(1e-4));
		vec3 sd = vec3(f.z, 0.0, -f.x);
		float flap = 1.05 * abs(sin(TIME * 5.5 + s * 9.0 + sin(TIME * 0.6 + s) * 3.0)) + 0.1;
		at += p0 + vec3(0.0, 0.03 * sin(TIME * 5.5 + s * 9.0), 0.0);
		corner = (sd * v_p.x * cos(flap) + vec3(0.0, 1.0, 0.0) * abs(v_p.x) * sin(flap) + f * v_p.y) * 0.042;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + corner, 1.0);
}

void fragment() {
	float r = length(v_p);
	if (v_kind < 0.5) {
		float edge = length(vec2(v_p.x / (0.55 + 0.4 * v_p.y), v_p.y));
		ALPHA = v_a * smoothstep(1.0, 0.86, edge) * 0.95;
		ALBEDO = v_c * light * (0.85 + 0.25 * v_p.y);
	} else if (v_kind < 1.5) {
		ALPHA = v_a * smoothstep(1.0, 0.0, r) * 0.7;
		ALBEDO = v_c * (light + 0.15);
	} else if (v_kind < 2.5) {
		ALPHA = v_a * (smoothstep(0.24, 0.10, r) + 0.35 * pow(max(1.0 - r, 0.0), 2.5));
		ALBEDO = mix(v_c, vec3(1.0, 1.0, 0.85), smoothstep(0.24, 0.05, r)) * 1.7;
	} else {
		// two pairs of wings: big round ones in front, small ones behind
		vec2 p = vec2(abs(v_p.x), v_p.y);
		float a = length((p - vec2(0.50, 0.34)) * vec2(1.0, 1.25)) - 0.44;
		float b = length((p - vec2(0.38, -0.42)) * vec2(1.2, 1.0)) - 0.33;
		float body = length(p * vec2(9.0, 1.5)) - 0.8;
		float d = min(a, b);
		float w = smoothstep(0.03, -0.03, d);
		vec3 c = mix(v_c, v_c * v_c * 0.35, smoothstep(-0.12, -0.02, d));
		c = mix(c, vec3(1.0, 0.95, 0.8), smoothstep(0.10, 0.07, length(p - vec2(0.62, 0.38))));
		c = mix(c, vec3(0.08, 0.05, 0.07), smoothstep(0.1, -0.1, body));
		ALPHA = max(w, smoothstep(0.1, -0.1, body));
		ALBEDO = c * (light + 0.25);
	}
}
