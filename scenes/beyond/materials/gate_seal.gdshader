shader_type spatial;
// The ward across a sealed shaft gate: slow rings of runes in a pale glow,
// shaped to the arch (square below, round top). strength 1 = whole, 0 = gone.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float strength = 1.0;
uniform float worn = 0.0;      // 1: the old wards in the cave: dull runes scratched on the dark, no veil, no rim
uniform sampler2D old_ward : hint_default_black, filter_linear_mipmap;      // tools/cave/gates.py ward()
uniform float aspect = 0.66;   // width / height of the quad

varying flat float own;      // each gate has its own: where its runes begin, how wide its wheel is

void vertex() {
	own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271)));
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float patchy(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, 1.0 - UV.y);   // x in width units of height, y up from the floor
	float r = aspect * 0.5;
	float spring = 1.0 - r;
	// Outside the arch: nothing.
	float d = p.y > spring ? length(vec2(p.x, p.y - spring)) - r : abs(p.x) - r;
	if (d > 0.0) discard;
	float edge = smoothstep(0.0, -0.05, d);
	// Rings around the keystone, turning slowly.
	vec2 c = p - vec2(0.0, spring * 0.8);
	float ang = atan(c.y, c.x);
	float rad = length(c);
	float t = TIME * 0.25;
	float ring = abs(fract(rad * 7.0 - t) - 0.5);
	float glyph = step(0.55, hash(floor(vec2(ang * 9.0 + t * 3.0 * sign(sin(rad * 22.0)), rad * 7.0 - t))));
	float runes = smoothstep(0.12, 0.0, ring) * glyph;
	float veil = 0.12 + 0.08 * sin(p.y * 18.0 + TIME * 1.3) * sin(p.x * 13.0 - TIME * 0.7);
	float rim = smoothstep(-0.06, 0.0, d) * 0.9;
	// Dissolve from the edges inward as strength falls.
	float n = hash(floor(p * 40.0)) * 0.8 + (1.0 - edge) * 0.2;
	float hot = 0.0;
	float a = (veil + runes * 0.7 + rim) * step(n, strength) * strength;
	if (worn > 0.5) {      // scratched runes, half worn off, that breathe slowly in a little haze
		vec2 q = (p - vec2(0.0, 0.485)) / (0.24 + 0.10 * own);      // 1.75 m round, clear of the uneven walls
		float a0 = TIME * 0.02 + own * 40.0;
		vec2 back = mat2(vec2(cos(a0), -sin(a0)), vec2(sin(a0), cos(a0))) * q;
		float r0 = length(q);
		// The outer band of staves does not hang free: it runs up one wall, round under the vault and down the other, rooted in the rock.
		float in_ = -d - 0.012;
		float round_ = p.y > spring ? spring + r * (PI * 0.5 - atan(abs(p.x), p.y - spring)) * 1.0 : p.y;
		float whole_way = 2.0 * spring + PI * r;
		float walk = (p.x < 0.0 ? round_ : whole_way - round_) / whole_way;
		float on_band = clamp(1.0 - in_ / 0.15 * 0.31, 0.0, 1.0);
		walk = own + (own > 0.5 ? walk : -walk);
		vec2 band = vec2(sin(walk * TAU), -cos(walk * TAU)) * on_band;
		vec2 band_dx = dFdx(p) * 2.1, band_dy = dFdy(p) * 2.1;      // (even where the two ends meet)
		vec2 m = on_band > 0.685 && in_ > 0.0 ? textureGrad(old_ward, band * 0.5 + 0.5, band_dx, band_dy).rg * smoothstep(0.685, 0.72, on_band) : vec2(0.0);
		vec2 tilt = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) / max(abs(dot(VIEW, NORMAL)), 0.3);
		m *= smoothstep(0.0, 0.05, p.y);      // (its foot sinks into the ground)
		vec2 behind = back - tilt * 0.12;      // and a second, fainter wheel a hand behind the first
		if (r0 < 0.61) m += textureGrad(old_ward, back * vec2(0.5, -0.5) + 0.5, band_dx, band_dy).rg;
		if (length(behind) < 0.61) m += textureGrad(old_ward, behind * vec2(-0.5, -0.5) + 0.5, band_dx * 3.0, band_dy * 3.0).rg * vec2(0.22, 0.30);
		float near = smoothstep(0.8, 3.0, length(VERTEX));      // no wall of light in your face
		float breath = 0.75 + 0.25 * sin(TIME * 0.7 + p.y * 9.0) * sin(TIME * 0.43 + p.x * 11.0);
		// Each stave has its own life left in it: one still burns, the next is nearly out, and the strokes are broken.
		vec2 at = r0 < 0.61 ? back : p * 3.4;
		float life = patchy(at * 3.1 + 7.0) * 1.5 - 0.25 + 0.35 * sin(TIME * 0.5 + atan(at.y, at.x) * 5.0) * patchy(at * 5.0);
		float torn = smoothstep(0.02, 0.42, patchy(at * 26.0) + life * 0.35);
		life = clamp(life, 0.50, 1.15);
		float mist = patchy(q * 1.7 + vec2(TIME * 0.05, -TIME * 0.11)) * patchy(q * 3.9 - vec2(TIME * 0.08, TIME * 0.06));
		m.r = smoothstep(0.02 + 0.34 * patchy(at * 34.0 + 3.0), 1.0, m.r + m.g * 0.25);      // thick here, a hair there
		a = (m.r * torn * 0.95 * life + m.g * 0.62 * life) * breath * near + 0.17 * mist * smoothstep(1.15, 0.2, r0) * near;
		// Between the strokes hangs the ward itself: a thin skin of light from wall to wall, in slow folds, thickest where it is rooted in the rock.
		float fold = patchy(vec2(p.x * 9.0 + 1.5 * patchy(p * 5.0 + TIME * 0.06), p.y * 2.2 - TIME * 0.05));
		float skin = (0.075 + 0.17 * fold * fold) * mix(0.55, 1.5, smoothstep(-0.16, 0.0, d)) + 0.16 * smoothstep(-0.05, 0.0, d) * (0.4 + 0.6 * fold);
		a += skin * near * breath;
		a *= smoothstep(0.0, 0.035, -d);      // (no edge where it meets open air)
		hot = m.r * torn * smoothstep(0.7, 1.2, life);
		a *= step(n, strength) * strength;
	}
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.86, 0.62), hot * 0.6) * a * (1.6 + hot * 0.9);
	ALPHA = clamp(a, 0.0, 1.0);
}
