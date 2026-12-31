shader_type spatial;
// The river of light before the first gate beyond the Wall (scripts/beyond/gate_sights.gd): dark clear water with
// threads of light carried along in it. UV in metres: across, along. COLOR.r: how deep.
render_mode cull_disabled, blend_mix, depth_draw_opaque;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.30, 0.62, 1.0);
uniform float strength = 1.5;

uniform vec4 she = vec4(0.0);      // where the Weeper stands, and her size

varying vec3 here;

void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV;
	float far = clamp(fwidth(q.y) * 1.2, 0.0, 1.0);      // too fine to see from afar: an even shine
	float bend = sn_noise(q * vec2(0.25, 0.12) + vec2(3.0, -TIME * 0.06)) * 2.0;
	// Fine ripples, drawn out along the current.
	vec2 w = here.xz;
	float r1 = sn_noise(w * 1.7 + vec2(TIME * 0.5, bend)) + 0.5 * sn_noise(w * 4.6 - vec2(TIME * 0.7, bend));
	float r2 = sn_noise(w * 1.9 + vec2(7.0 - bend, TIME * 0.45)) + 0.5 * sn_noise(w * 5.1 + vec2(bend, TIME * 0.8));
	vec3 n = normalize(vec3((r1 - 0.75) * (0.10 + 0.16 * COLOR.g), 1.0, (r2 - 0.75) * (0.10 + 0.16 * COLOR.g)));
	float depth = COLOR.r;
	float near = COLOR.g;      // brightest where it falls in
	// Threads of light down in it, soft and broken.
	float a = sn_noise(vec2(q.x * 1.3 + bend + r1 * 0.25, q.y * 0.22 - TIME * 0.32));
	float drift = smoothstep(0.42, 0.80, sn_noise(vec2(q.x * 0.6, q.y * 0.14 - TIME * 0.2) + 4.0));
	float thread = mix(exp(-abs(a - 0.5) * 26.0), 0.22, far) * drift;
	float shore = smoothstep(0.0, 0.05, depth) * smoothstep(0.22, 0.05, depth + (r1 - 0.75) * 0.12);
	float froth = near * near * smoothstep(0.55, 0.95, r1 * 0.6 + r2 * 0.4 + near * 0.35);      // foam round the foot of the fall
	float off = -16.0 * log(max(near, 0.001));      // metres from where it strikes
	float swell = off * 1.5 - TIME * 2.2 + (sn_noise(w * 0.35) - 0.5) * 5.0;
	float rings = pow(0.5 + 0.5 * sin(swell), 7.0) * smoothstep(34.0, 6.0, off) * smoothstep(0.30, 0.62, sn_noise(w * 0.8 + vec2(TIME * 0.15, 0.0)));
	n = normalize(n + vec3(cos(swell) * 0.10, 0.0, cos(swell) * 0.10) * smoothstep(30.0, 4.0, off));
	vec3 light = vec3(0.75, 0.88, 1.0) * (froth * 0.85 + rings * 0.62) + colour * (0.045 * smoothstep(0.75, 0.2, depth) + 0.02 + near * 0.07 + thread * 0.55 * (0.4 + near) + shore * 0.30);
	if (she.w > 0.0) {      // her, the light she pours, upside down in the ripples
		vec3 view = normalize(here - CAMERA_POSITION_WORLD);
		vec3 up = reflect(view, n);
		up.y = abs(up.y);
		vec2 to = she.xz - here.xz;
		vec2 dir = normalize(to);
		float t = length(to) / max(dot(up.xz, dir), 0.05);
		vec3 hit = here + up * t;
		float x = dot(hit.xz - she.xz, vec2(-dir.y, dir.x)) / she.w;
		float y = (hit.y - she.y) / she.w;
		float body = max(smoothstep(0.03, -0.03, abs(x) - mix(0.44, 0.10, clamp(y / 1.8, 0.0, 1.0))) * smoothstep(1.95, 1.8, y), 0.8 * smoothstep(0.06, -0.06, abs(x) - 0.84) * smoothstep(0.35, 0.55, y) * smoothstep(1.95, 1.75, y));
		float pour = exp(-x * x / 0.006) * smoothstep(1.06, 0.98, y);
		float fresnel = 0.10 + 0.90 * pow(1.0 - max(dot(-view, n), 0.0), 3.0);
		light += (vec3(0.26, 0.25, 0.31) * body + vec3(0.72, 0.86, 1.0) * pour * 1.2) * min(fresnel, 0.75) * smoothstep(0.35, 0.75, r1 * 0.5 + r2 * 0.5);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(vec3(0.03, 0.10, 0.18), vec3(0.008, 0.02, 0.06), smoothstep(0.1, 0.75, depth));
	ROUGHNESS = 0.06;
	SPECULAR = 0.2;
	EMISSION = light * strength;
	ALPHA = smoothstep(0.0, 0.10, depth) * 0.95;
}
