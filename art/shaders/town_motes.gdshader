shader_type spatial;
// Bees, fireflies and eyes in the dark (BeyondTownBody.motes): cards that turn
// to the viewer and wander on their own. UV corner, UV2 seeds.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform int look = 1;                 // 0 bee, 1 glow, 2 eyes
uniform float size = 0.1;
uniform float roam = 1.0;
uniform float speed = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float level = 1.0;

varying vec2 v_p;
varying flat vec2 v_seed;
varying float v_near;

void vertex() {
	float a = UV2.x * 6.283, b = UV2.y * 6.283, t = TIME * speed;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at += roam * vec3(sin(t * (0.7 + UV2.y) + a) + 0.4 * sin(t * 2.9 + b), 0.45 * sin(t * (0.9 + UV2.x) + b), cos(t * (0.6 + UV2.x) + b) + 0.4 * cos(t * 3.1 + a)) * 0.7;
	vec3 to = CAMERA_POSITION_WORLD - at;
	v_near = length(to);
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	vec3 up = normalize(cross(normalize(to), side));
	up *= sign(up.y + 1e-4);
	float s = size * mix(0.7, 1.3, UV2.y);
	v_p = UV;
	v_seed = UV2;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + (side * UV.x + up * UV.y) * s, 1.0);
}

void fragment() {
	float r = length(v_p);
	float a;
	vec3 c = tint.rgb;
	if (look == 0) {                                   // a bee: a banded body, a blur of wings
		float body = 1.0 - smoothstep(0.75, 1.0, length(v_p * vec2(2.0, 3.6)));
		float wing = (1.0 - smoothstep(0.5, 1.0, length((v_p - vec2(0.0, 0.35)) * vec2(1.6, 2.4)))) * 0.35;
		c = mix(vec3(0.8, 0.85, 0.9), mix(c, vec3(0.08, 0.05, 0.03), step(0.5, fract(v_p.x * 4.0))), step(0.01, body));
		a = max(body, wing);
	} else if (look == 1) {
		float pulse = 0.35 + 0.65 * smoothstep(0.1, 0.9, 0.5 + 0.5 * sin(TIME * (0.8 + v_seed.x) + v_seed.y * 40.0));
		a = (pow(max(1.0 - r, 0.0), 2.6) * 0.6 + smoothstep(0.22, 0.08, r)) * pulse;
	} else {                                           // two pale eyes that now and then shut, and go when you come close
		float t = TIME * (0.5 + 0.4 * v_seed.x) + v_seed.y * 50.0;
		float lid = mix(0.05, 1.0, smoothstep(0.02, 0.06, fract(t * 0.23))) * smoothstep(-0.6, -0.3, sin(t * 0.17));
		vec2 e = vec2(abs(v_p.x) - 0.34, v_p.y + 0.10 * abs(v_p.x));
		float d = length(e * vec2(1.0, 1.7 / max(lid, 0.05)));
		float slit = smoothstep(0.015, 0.05, abs(abs(v_p.x) - 0.34 - 0.03 * sin(t * 0.7)));
		a = (smoothstep(0.17, 0.11, d) * mix(0.15, 1.0, slit) + 0.18 * pow(max(1.0 - d * 1.6, 0.0), 3.0)) * step(0.06, lid);
		a *= smoothstep(9.0, 17.0, v_near);
	}
	ALBEDO = c * (look == 0 ? 0.6 : 1.6);
	ALPHA = clamp(a, 0.0, 1.0) * level;
}
