shader_type spatial;
// Glowing mushrooms in the cave (mesh: tools/cave/mushroom.gd). They light
// themselves. UV: which part (0 stem, 0.5 cap, 1 gills), way along it.
// COLOR: the patch's glow. INSTANCE_CUSTOM: cap width, how flat, a number of
// its own, how bright.
render_mode ambient_light_disabled, specular_schlick_ggx;
uniform vec3 glow_light = vec3(1.0);

varying vec3 v_l;
varying vec3 v_n;
varying vec4 v_own;

void vertex() {
	v_l = VERTEX;
	v_own = INSTANCE_CUSTOM;
	float own = v_own.z * TAU;
	vec3 p = VERTEX;
	if (UV.x > 0.25) {
		float r = length(p.xz);
		float t = atan(p.z, p.x);
		float out_ = smoothstep(0.10, 0.42, r);
		// lobed, never a perfect circle; the rim dips and lifts
		float lobe = 0.055 * sin(t * 2.0 + own) + 0.035 * sin(t * 3.0 - own * 2.3) + 0.02 * sin(t * 5.0 + own * 4.1);
		p.xz *= v_own.x * (1.0 + lobe * out_);
		p.y = 1.0 + (p.y - 1.0) * v_own.x * mix(0.70, 1.25, v_own.y) + out_ * out_ * 0.05 * (sin(t * 2.0 - own * 1.7) + 0.6 * sin(t * 3.0 + own * 3.0));
		NORMAL = normalize(NORMAL * vec3(1.0, 1.0 / mix(0.70, 1.25, v_own.y), 1.0));
	} else {
		p.xz *= mix(1.0, v_own.x, 0.7);
	}
	p.xz += vec2(cos(own * 3.0), sin(own * 3.0)) * 0.10 * sin(clamp(UV.x > 0.25 ? 1.0 : p.y, 0.0, 1.0) * PI);      // the stem bows
	VERTEX = p;
	v_n = NORMAL;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	float r = length(v_l.xz) / 0.42;
	float t = atan(v_l.z, v_l.x);
	float near = 1.0 - smoothstep(6.0, 16.0, -VERTEX.z);      // fine marks melt away before they shimmer
	vec3 glow = COLOR.rgb;
	vec3 pale = mix(glow, vec3(1.0), 0.45);
	vec3 col;
	float rough = 0.55;
	if (UV.x > 0.75) {              // gills: long and short ones by turns, bright between
		float g = 0.5 + 0.5 * cos(t * 44.0);
		float half_ = (0.5 + 0.5 * cos(t * 88.0)) * smoothstep(0.45, 0.70, r);
		float blade = mix(0.55, max(pow(g, 1.5), 0.8 * pow(half_, 1.5)), near);
		col = mix(glow * 0.75, pale * 1.55, blade) * mix(0.55, 1.0, smoothstep(0.1, 0.9, r));
	} else if (UV.x > 0.25) {       // cap: deeper at the crown, light shining through toward the rim
		float rim = smoothstep(0.35, 1.0, r);
		col = mix(glow * 0.30, mix(glow, pale, 0.35) * 0.95, rim * rim * 0.85 + 0.12);
		float streak = 0.5 + 0.5 * sin(t * 37.0 + 2.0 * sin(t * 5.0 + v_own.z * 20.0));
		col *= 1.0 - 0.16 * near * streak * smoothstep(0.35, 0.95, r);      // the gills show faintly through
		// warts, thick at the crown, thinning out
		vec2 q = v_l.xz / 0.42 * 4.6 + v_own.z * 37.0;
		vec2 cell = floor(q);
		float wart = 0.0;
		vec2 lean = vec2(0.0);
		for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
			vec2 c = cell + vec2(float(i), float(j));
			float h = hash(c);
			vec2 d = q - c - 0.5 - (vec2(hash(c + 7.1), hash(c + 3.7)) - 0.5) * 0.7;
			float size = mix(0.14, 0.36, fract(h * 7.0)) * step(0.35, h);
			float w = 1.0 - smoothstep(size * 0.75, size + 0.05, length(d) * (1.0 + 0.07 * sin(atan(d.y, d.x) * 2.0 + h * 20.0) + 0.05 * sin(atan(d.y, d.x) * 5.0 + h * 40.0)));
			if (size > 0.0 && w > wart) { wart = w; lean = d / size; }
		}
		wart *= 1.0 - smoothstep(0.80, 0.95, r);
		wart *= mix(0.35, 1.0, near);
		col = mix(col, pale * (0.85 + 0.25 * rim), wart * 0.85);
		n = normalize(n + vec3(lean.x, 0.0, lean.y) * 0.5 * wart);
		rough = mix(0.32, 0.8, wart);
	} else {                        // stem: lit by its own cap, with fine threads
		float thread = 0.5 + 0.5 * sin(t * 13.0 + v_l.y * 4.0 + v_own.z * 9.0);
		col = mix(glow, vec3(0.9, 1.0, 0.95), 0.45) * (0.20 + 0.55 * pow(UV.y, 2.2)) * (1.0 - 0.3 * thread * near);
	}
	// round, not flat: lighter from above, and light through the thin edge
	vec3 wn = normalize(mat3(MODEL_MATRIX) * n);
	vec3 vn = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float edge = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 2.5);
	col *= UV.x > 0.75 ? 1.0 : 0.80 + 0.30 * wn.y;
	col += glow * edge * 0.30;
	ALBEDO = glow * 0.25;
	NORMAL = vn;
	ROUGHNESS = rough;
	EMISSION = col * 1.35 * v_own.w * glow_light;
}      // FIRST_PASS
}
