// Bloomcloak: moss wool with a season caught in it. Leaves of three sizes lie as they
// fell, thick on the shoulders, thinner and turning toward the hem, which is leaves alone.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 wool : source_color = vec3(0.105, 0.110, 0.055);
uniform vec3 deep : source_color = vec3(0.075, 0.125, 0.040);
uniform vec3 fresh : source_color = vec3(0.20, 0.26, 0.075);
uniform vec3 gold : source_color = vec3(0.42, 0.27, 0.070);
uniform vec3 rust : source_color = vec3(0.32, 0.105, 0.045);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

varying float crease;   // 1 in the valleys between folds

void vertex() {
	crease = CUSTOM0.w;
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

// One scattered layer: a leaf in every cell, its own size, lean and age. xyz colour, w how high it stands (0 none).
vec4 litter(vec2 uv, float cells, float seed, float fill) {
	vec2 g = uv * vec2(cells * 1.25, cells);
	vec4 best = vec4(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 id = floor(g) + vec2(float(i), float(j));
			float a = hash13(vec3(id, seed));
			float b = hash13(vec3(id, seed + 7.0));
			float c = hash13(vec3(id, seed + 13.0));
			if (c > fill) {
				continue;
			}
			vec2 q = g - id - 0.5 - (vec2(a, b) - 0.5) * 0.7;
			float t = (b - 0.5) * 2.2;
			q = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * q;
			float len = 0.62 + 0.45 * a;
			float y = q.y / len + 0.5;
			if (y < 0.0 || y > 1.0) {
				continue;
			}
			float w = 0.30 * len * pow(sin(3.14159 * pow(y, 0.75)), 0.8);
			float in_ = w - abs(q.x);
			float z = 0.2 + 0.8 * hash13(vec3(id, seed + 21.0));
			if (in_ > 0.0 && z > best.w) {
				float age = clamp(uv.y * 1.35 - 0.35 + (c / max(fill, 0.01) - 0.5) * 0.9, 0.0, 1.0);
				vec3 col = mix(mix(deep, fresh, a), mix(gold, rust, b), smoothstep(0.42, 0.75, age));
				float rib = 1.0 - smoothstep(0.0, 0.022, abs(q.x));
				float vein = 1.0 - smoothstep(0.0, 0.10, abs(fract((y - abs(q.x) * 1.6) * 6.0) - 0.5));
				col *= 0.80 + 0.45 * smoothstep(0.0, 0.10, in_) * (0.6 + 0.4 * y);
				col = mix(col, col * 1.55, rib * 0.7 + vein * 0.12);
				best = vec4(col, z);
			}
		}
	}
	return best;
}

void fragment() {
	v_paint = 0.5;
	vec2 uv = UV;
	vec4 big = litter(uv, 9.0, 3.0, mix(0.95, 0.75, uv.y));
	vec4 mid = litter(uv + 0.13, 14.0, 41.0, mix(0.90, 0.55, uv.y));
	vec4 low = litter(uv + 0.37, 20.0, 83.0, mix(0.85, 0.35, uv.y));
	vec3 c = wool * (0.8 + 0.4 * noise3(vec3(uv.x * 210.0, uv.y * 150.0, 0.0)));
	float h = 0.0;
	if (low.w > 0.0) {
		c = low.rgb * 0.70;
		h = 0.15 + 0.1 * low.w;
	}
	if (mid.w > 0.0) {
		c = mid.rgb * 0.86;
		h = 0.4 + 0.15 * mid.w;
	}
	if (big.w > 0.0) {
		c = big.rgb;
		h = 0.75 + 0.2 * big.w;
	}
	float hem = 0.90 + 0.03 * sin(uv.x * 9.0);
	if (uv.y > hem && h == 0.0) {
		discard;
	}
	NORMAL = bump_normal(NORMAL, VERTEX, h * 0.0045, 1.0);
	c *= 1.0 - 0.45 * crease;
	ALBEDO = FRONT_FACING ? c : wool * 0.8;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
