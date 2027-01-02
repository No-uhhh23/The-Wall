shader_type spatial;
// Stillreed's own water: a dark skin over the land's bright one, brown and green
// with peat, nearly a mirror. It thins out toward the shore of the mere.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 peat : source_color = vec3(0.085, 0.115, 0.060);
uniform vec3 weed : source_color = vec3(0.17, 0.21, 0.075);
uniform float reach = 56.0;
uniform float dark = 0.0;                  // 1 at night: the jars on the walks lie long on the water
uniform vec3 jar_tint : source_color = vec3(0.42, 1.0, 0.62);
uniform vec4 jars[64];                     // where they hang above this sheet, and how strong
uniform int jar_count = 0;
varying vec2 v_at;
varying flat vec3 v_eye;

// In whole numbers: with fract() and sin() of large ones a graphics card may round the same corner differently for the
// two cells that share it, and the water fell apart into square tiles.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_at = VERTEX.xz;
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float r = length(v_at) + 7.0 * (noise(v_at * 0.11) - 0.5);
	float scum = smoothstep(0.56, 0.80, noise(v_at * 0.23) * 0.6 + noise(v_at * 1.3 + 7.0) * 0.4);
	vec2 q = v_at * 0.9;
	float e = 0.12, t = TIME * 0.12;
	float a = noise(q + t), b = noise(q + vec2(e, 0) + t), c = noise(q + vec2(0, e) + t);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((a - b) * 0.22, 1.0, (a - c) * 0.22)), 0.0)).xyz);
	ALBEDO = mix(peat, weed, scum * 0.8);
	ROUGHNESS = mix(0.10, 0.65, scum);
	SPECULAR = 0.28;
	ALPHA = (1.0 - smoothstep(reach * 0.72, reach, r)) * mix(0.90, 0.96, scum);
	if (dark > 0.02) {
		vec3 ray = normalize(vec3(v_at.x, 0.0, v_at.y) - v_eye);
		vec2 side = normalize(ray.xz + 1e-5);
		float sway = (a - b) * 0.16 + (noise(v_at * vec2(3.1, 3.7) + TIME * 0.5) - 0.5) * 0.022;
		float lie = 0.0, pool = 0.0;
		for (int i = 0; i < jar_count; i++) {
			vec3 to = vec3(jars[i].x, -jars[i].y, jars[i].z) - v_eye;      // its mirror image
			float far = length(to);
			float along = dot(to.xz, side);
			float off = (to.x * side.y - to.z * side.x) / far + sway;
			float tall = (to.y / far - ray.y) / 0.085;
			float wide = 0.0055 + 0.12 / far;
			lie += step(0.0, along) * exp(-off * off / (wide * wide) - tall * tall) * jars[i].w;
			vec2 near = jars[i].xz - v_at;
			pool += jars[i].w / (1.0 + dot(near, near) * 0.9);
		}
		float graze = pow(1.0 - abs(ray.y), 4.0);
		EMISSION = dark * (jar_tint * lie * (0.35 + 0.65 * graze) * mix(1.0, 0.25, scum)
				+ jar_tint * mix(peat, weed, scum) * pool * 0.55
				+ vec3(0.012, 0.022, 0.036) * graze);
	}
}
