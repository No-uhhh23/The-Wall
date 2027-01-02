shader_type spatial;
// The dark water in the smithy's quenching trough: slow ripples, lamps swimming in it, and the
// red of a blade going under (hot), with bubbles while it hisses (boil).
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform sampler2D room : filter_linear_mipmap, repeat_enable;
uniform vec3 lamp_light = vec3(1.0);
uniform vec3 sky_light = vec3(0.0);
uniform vec3 hot = vec3(0.0);
uniform vec2 at = vec2(0.1, 0.0);      // where the blade goes in, in the water's own metres
uniform float boil = 0.0;
uniform vec2 size = vec2(1.02, 0.42);
uniform mat3 house_basis = mat3(1.0);

varying vec2 v_m;
varying vec3 v_n;

float cell(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}

void vertex() {
	v_m = VERTEX.xz;
}

void fragment() {
	float t = mod(TIME, 3600.0);
	vec2 d = v_m - at;
	float r = length(d * vec2(0.55, 1.0));
	vec2 slope = 0.035 * vec2(cos(v_m.x * 21.0 + v_m.y * 9.0 + t * 1.3), cos(v_m.y * 27.0 - v_m.x * 7.0 + t * 1.7));
	slope += 0.03 * vec2(cos(v_m.x * 47.0 - t * 2.1 + v_m.y * 31.0), sin(v_m.y * 53.0 + t * 1.9));
	slope += d / max(r, 0.02) * cos(r * 95.0 - t * 17.0) * exp(-r * 5.0) * 0.42 * boil;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 vn = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec3 w = transpose(house_basis) * (INV_VIEW_MATRIX * vec4(reflect(-VIEW, vn), 0.0)).xyz;
	vec2 uv = vec2(atan(w.x, -w.z) / TAU + 0.5, acos(clamp(w.y, -1.0, 1.0)) / PI);
	vec4 c = textureLod(room, uv, 1.5);
	c = c * c * 4.0;
	float f = 0.22 + 0.75 * pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 4.0);
	vec3 col = vec3(0.038, 0.080, 0.088) * (lamp_light + sky_light * 0.4) + (c.rgb * lamp_light + c.a * sky_light * 0.35) * f * 2.2;
	// the blade's glow, broken up by the ripples
	float glow = exp(-dot(d * vec2(3.2, 9.0), d * vec2(3.2, 9.0))) * (0.8 + 2.2 * slope.y + 1.6 * slope.x);
	col += hot * (max(glow, 0.0) * 0.9 + 0.10 * exp(-r * 4.0) * max(0.0, 1.0 + 9.0 * slope.y));
	// bubbles round it, each with a bright rim
	vec2 g = v_m * 30.0;
	float froth = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 q = floor(g);
		float life = fract(cell(q) * 7.0 + t * (1.5 + cell(q + 3.0)));
		vec2 o = fract(g) - 0.5 - 0.22 * (vec2(cell(q + 1.0), cell(q + 2.0)) - 0.5);
		float rad = 0.34 * life * (0.5 + 0.5 * cell(q + 5.0));
		float l = length(o);
		froth += (smoothstep(rad, rad - 0.10, l) * 0.25 + smoothstep(0.08, 0.0, abs(l - rad)) * 0.8) * step(cell(q + 9.0), 0.75) * (1.0 - life * life) * 1.1;
		g = g * 1.57 + 17.3;
	}
	froth *= boil * smoothstep(0.26, 0.06, r + 0.05 * sin(v_m.x * 40.0 + t * 3.0));
	col += froth * (vec3(0.16, 0.15, 0.14) * lamp_light + hot * 0.30);
	vec2 edge = size * 0.5 - abs(v_m);
	col *= 0.55 + 0.45 * smoothstep(0.0, 0.05, min(edge.x, edge.y));
	ALBEDO = col;
	ALPHA = clamp(0.62 + froth + f * 0.35 + 0.2 * (1.0 - boil), 0.0, 1.0);
}
