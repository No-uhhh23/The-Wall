shader_type spatial;
// What is in Lily's cauldron: a glowing liquid that turns slowly, with rings of
// foam, stars drifting in it and bubbles that swell and burst.
// UV: -1..1 across the pot.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.35, 0.95, 0.6);
uniform float bubbling = 0.35;
uniform float glow = 0.5;
uniform float flash = 0.0;

varying vec2 v_p;

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sn_hash(i), sn_hash(i + vec2(1.0, 0.0)), f.x), mix(sn_hash(i + vec2(0.0, 1.0)), sn_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Bubbles in cells, each on its own clock: x height (a dome), y ring where one just burst.
vec2 bubbles(vec2 p, float size, float t) {
	vec2 g = p / size;
	vec2 out_ = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = floor(g) + vec2(float(i), float(j));
			float h = sn_hash(c + 3.7);
			float life = t * (0.35 + 0.5 * h) + h * 19.0;
			float n = floor(life);
			float k = life - n;
			vec2 at = c + 0.5 + (vec2(sn_hash(c + n * 1.3), sn_hash(c.yx + n * 2.1 + 7.0)) - 0.5) * 0.7;
			if (sn_hash(c + n * 0.77 + 11.0) > 0.25 + bubbling * 0.7) continue;
			float r = length(g - at);
			float big = 0.42 * smoothstep(0.0, 0.7, k) * (0.5 + 0.5 * h);
			if (k < 0.75) out_.x = max(out_.x, sqrt(max(1.0 - r * r / (big * big + 1e-4), 0.0)) * big * 2.0);
			else out_.y = max(out_.y, smoothstep(0.09, 0.0, abs(r - big - (k - 0.75) * 1.2)) * (1.0 - k) * 4.0);
		}
	}
	return out_;
}

void vertex() {
	v_p = UV;
	float r = length(UV);
	float b = bubbles(UV + 0.02 * TIME, 0.30, TIME).x + bubbles(UV * 1.0 + 4.0, 0.17, TIME * 1.3).x * 0.5;
	VERTEX.y += (0.004 * sin(TIME * 2.0 + UV.x * 7.0) + b * 0.035) * smoothstep(1.0, 0.8, r) * (0.4 + bubbling);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float r = length(v_p);
	float a = atan(v_p.y, v_p.x);
	float t = TIME;
	float turn = t * 0.35 + 1.4 * (1.0 - r);          // it turns faster in the middle
	vec2 q = vec2(cos(a + turn), sin(a + turn)) * r;
	float swirl = vn(q * 3.0 + vec2(0.0, t * 0.1)) * 0.6 + vn(q * 7.0 - t * 0.16) * 0.4;
	float arm = 0.5 + 0.5 * sin(a * 2.0 + turn * 2.0 + r * 7.0 + swirl * 4.0);
	vec2 b = bubbles(v_p + 0.02 * t, 0.30, t) + bubbles(v_p + 4.0, 0.17, t * 1.3) * vec2(0.6, 0.7);
	float foam = smoothstep(0.80, 0.97, r + 0.12 * (swirl - 0.5)) * 0.7;
	vec3 deep = color * color * 0.35;
	vec3 c = mix(deep, color, 0.25 + 0.5 * swirl * arm + 0.25 * (1.0 - r));
	c += color * (b.x * 0.9 + b.y * 0.8);
	c = mix(c, mix(color, vec3(1.0), 0.65), clamp(foam + 0.6 * b.y, 0.0, 1.0));
	// flecks of starlight turning with it
	vec2 s = q * 13.0;
	vec2 cell = floor(s);
	float h = sn_hash(cell + 31.0);
	float star = step(0.86, h) * smoothstep(0.30, 0.0, length(s - cell - 0.5)) * (0.5 + 0.5 * sin(t * (1.0 + 3.0 * h) + h * 50.0));
	c += mix(vec3(1.0), color, 0.3) * star * 1.6;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	c *= 0.45 + 1.15 * glow;
	c += vec3(1.0, 0.8, 0.55) * f * 0.25 + (color + 0.4) * flash * 2.5;
	ALBEDO = c;
}      // FIRST_PASS
}
