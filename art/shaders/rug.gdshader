shader_type spatial;
// The Wall: a hand-knotted rug, drawn from smooth shapes (never in steps:
// they read as pixels) under a pile of 4 mm knots. The whole
// pattern comes from the size of the rug, so no two sizes repeat: fringed ends,
// a border of rosettes on a running vine between two guard stripes, and one of
// four fields. Every repeat is fitted to a whole number, so nothing is cut off
// and both halves mirror. UV (see TownFurniture.rug): fract = 0..1 across and
// along, whole part = the size in decimetres.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 field : source_color = vec4(0.5, 0.13, 0.12, 1.0);
uniform vec4 dark : source_color = vec4(0.16, 0.1, 0.12, 1.0);
uniform vec4 cream : source_color = vec4(0.82, 0.72, 0.52, 1.0);
uniform vec4 accent : source_color = vec4(0.2, 0.34, 0.42, 1.0);
#define TOON_RIM_BODY
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

const float FRINGE = 0.07;
const float KNOT = 0.004;

// lays a colour where the signed distance is negative; px = metres in one pixel
void lay(inout vec3 col, vec3 with, float sd, float px) {
	col = mix(col, with, clamp(0.5 - sd / px, 0.0, 1.0));
}

// a leaf from the origin along +x
float leaf(vec2 q, float len, float wide) {
	float t = clamp(q.x / len, 0.0, 1.0);
	return max(abs(q.y) - wide * sin(PI * pow(t, 0.75)), max(-q.x, q.x - len));
}

float diamond(vec2 q, vec2 r) {
	return (abs(q.x) / r.x + abs(q.y) / r.y - 1.0) * r.x * r.y / length(r);
}

float octagon(vec2 q, vec2 r) {
	vec2 a = abs(q) / r;
	return (max(max(a.x, a.y), (a.x + a.y) * 0.72) - 1.0) * min(r.x, r.y);
}

// turns q into the first of n equal slices round the middle
vec2 slice(vec2 q, float n) {
	float w = TAU / n;
	float a = atan(q.y, q.x);
	a = a - w * floor(a / w + 0.5);
	return length(q) * vec2(cos(a), sin(a));
}

// a flower seen from above: outline, petals with a vein each, ring, heart
void rosette(inout vec3 col, vec2 q, float r, float n, vec3 line, vec3 petal, vec3 heart, float px) {
	float l = length(q);
	if (l > r * 1.25 + px) { return; }
	vec2 s = slice(q, n);
	float w = PI / n;
	vec2 at = s - vec2(r * 0.62, 0.0);
	float sd = length(at / vec2(1.0, min(1.0, w * 0.86 * 1.62))) - r * 0.38;
	lay(col, line, min(sd, l - r * 0.6) - r * 0.09, px);
	lay(col, petal, sd, px);
	lay(col, mix(petal, heart, 0.6), leaf(s - vec2(r * 0.34, 0.0), r * 0.42, r * 0.055), px);
	lay(col, line, l - r * 0.36, px);
	lay(col, heart, l - r * 0.29, px);
	lay(col, petal, l - r * 0.11, px);
}

// whole repeats of about `want` metres over 2 * h, one in the middle or a seam
vec2 fit(vec2 c, vec2 h, vec2 want, out vec2 step_, out vec2 id) {
	vec2 n = max(vec2(1.0), round(2.0 * h / want));
	step_ = 2.0 * h / n;
	vec2 t = c / step_ + n * 0.5;
	id = floor(t);
	return (fract(t) - 0.5) * step_;
}

// little reciprocal lozenges between two lines
vec3 guard(float along, float len, float v, float w, vec3 ground, vec3 a, vec3 b, float px) {
	float n = max(1.0, 2.0 * round(len / (w * 1.5) * 0.5 - 0.5) + 1.0);
	float t = along / len * n + 0.5;
	vec2 q = vec2((fract(t) - 0.5) * len / n, v);
	vec3 col = ground;
	bool odd = mod(floor(t), 2.0) > 0.5;
	lay(col, odd ? a : b, diamond(q, vec2(w * 0.52, w * 0.40)), px);
	lay(col, ground, diamond(q, vec2(w * 0.24, w * 0.18)), px);
	q.x = len / n * 0.5 - abs(q.x);
	lay(col, a, length(q) - w * 0.09, px);
	return col;
}

vec3 border(vec2 c, vec2 h, float s, float d, float px) {
	vec2 e = h - abs(c);
	bool across = e.y < e.x;                 // the end borders run along x
	float along = across ? c.x : c.y;
	float side = across ? h.x : h.y;
	vec3 pale = mix(accent.rgb, cream.rgb, 0.45);
	vec3 deep = mix(field.rgb, dark.rgb, 0.35);
	vec3 col = dark.rgb;
	float g = 0.32 * s;
	if (d < 0.22 * s) {
		lay(col, cream.rgb, 0.15 * s - d, px);
	} else if (d < 0.22 * s + g) {
		col = guard(along, 2.0 * (side - 0.38 * s), d - 0.38 * s, g, deep, cream.rgb, pale, px);
	} else if (d < 1.66 * s) {
		// the broad band: rosettes in the hollows of a vine, a big one in each corner
		float v = d - 1.13 * s;
		float len = 2.0 * (side - 1.66 * s);
		if (max(e.x, e.y) < 1.66 * s) {
			vec2 q = e - 1.13 * s;
			vec2 f = abs(q);
			f = f.x > f.y ? f : f.yx;
			lay(col, pale, leaf((slice(vec2(q.x + q.y, q.y - q.x) * 0.7071, 4.0) - vec2(s * 0.26, 0.0)), s * 0.3, s * 0.07), px);
			rosette(col, q, s * 0.33, 8.0, mix(dark.rgb, field.rgb, 0.4), cream.rgb, field.rgb, px);
		} else {
			float n = max(1.0, 2.0 * round(len / (s * 1.05) * 0.5 - 0.5) + 1.0);
			float pitch = len / n;
			float t = along / pitch + 0.5;
			float id = floor(t);
			float up = mod(id + (n - 1.0) * 0.5, 2.0) > 0.5 ? 1.0 : -1.0;
			float x = (fract(t) - 0.5) * pitch;
			float bend = 0.36 * s * cos(PI * x / pitch);
			float steep = 0.36 * s * PI / pitch * sin(PI * x / pitch);
			lay(col, pale, abs(v * up + bend) / sqrt(1.0 + steep * steep) - s * 0.028, px);
			// a pair of leaves where the vine crosses the middle
			vec2 q = vec2(pitch * 0.5 - abs(x), v * up * 1.0);
			lay(col, accent.rgb, leaf(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (q - vec2(0.0, 0.04 * s)), s * 0.36, s * 0.075), px);
			lay(col, field.rgb, leaf(mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * (q + vec2(0.0, 0.1 * s)), s * 0.24, s * 0.05), px);
			rosette(col, vec2(x, v * up - 0.1 * s), s * 0.29, 6.0, mix(dark.rgb, field.rgb, 0.35),
				up > 0.0 ? cream.rgb : mix(field.rgb, cream.rgb, 0.28), up > 0.0 ? field.rgb : cream.rgb, px);
		}
		lay(col, cream.rgb, abs(d - 0.57 * s) - 0.03 * s, px);
		lay(col, cream.rgb, abs(d - 1.63 * s) - 0.03 * s, px);
	} else {
		col = guard(along, 2.0 * (side - 1.82 * s), d - 1.82 * s, g, accent.rgb, cream.rgb, deep, px);
	}
	return col;
}

// small flowers and leaves scattered over the ground, row against row
void sprigs(inout vec3 col, vec2 c, vec2 h, float want, float px) {
	vec2 st;
	vec2 id;
	vec2 q = fit(c, h, vec2(want), st, id);
	float m = min(st.x, st.y);
	vec2 k = st * 0.5 - abs(q);
	vec3 stem = mix(col, accent.rgb, 0.75);
	lay(col, stem, abs(length(q) - m * 0.36) - m * 0.018, px);
	lay(col, stem, leaf(slice(vec2(q.x + q.y, q.y - q.x) * 0.7071, 4.0) - vec2(m * 0.36, 0.0), m * 0.2, m * 0.05), px);
	rosette(col, q, m * 0.17, 5.0, dark.rgb, cream.rgb, field.rgb, px);
	rosette(col, k, m * 0.12, 6.0, dark.rgb, mix(accent.rgb, cream.rgb, 0.35), cream.rgb, px);
}

vec3 medallions(vec2 c, vec2 h, float px) {
	if (h.x > h.y) { c = c.yx; h = h.yx; }
	float n = max(1.0, round(h.y / h.x / 1.5));
	float len = 2.0 * h.y / n;
	vec2 half_ = vec2(h.x, len * 0.5);
	vec2 q = vec2(c.x, (fract(c.y / len + n * 0.5) - 0.5) * len);
	vec3 col = field.rgb;
	vec3 deep = mix(accent.rgb, dark.rgb, 0.55);
	sprigs(col, c, h, clamp(h.x * 0.3, 0.15, 0.24), px);
	// quarter medallions in the corners
	vec2 k = half_ - abs(q);
	float cr = half_.x * 0.56;
	float ca = atan(k.y, k.x);
	float corner = length(k) - cr * (0.88 + 0.12 * abs(cos(ca * 6.0)));
	lay(col, dark.rgb, corner - 0.022 * h.x, px);
	lay(col, cream.rgb, corner, px);
	lay(col, deep, corner + 0.028 * h.x, px);
	lay(col, accent.rgb, abs(corner + 0.075 * h.x) - 0.008 * h.x, px);
	rosette(col, k - cr * 0.40, cr * 0.2, 8.0, dark.rgb, cream.rgb, field.rgb, px);
	lay(col, mix(accent.rgb, cream.rgb, 0.4), leaf(k - vec2(cr * 0.1, cr * 0.1), cr * 0.5, cr * 0.06), px);
	lay(col, mix(accent.rgb, cream.rgb, 0.4), leaf(k.yx - vec2(cr * 0.1, cr * 0.1), cr * 0.5, cr * 0.06), px);
	// the great one in the middle, a drop hung from either end
	float tall = clamp(half_.y / half_.x, 1.0, 1.3);
	float r = half_.x * 0.60;
	vec2 e = q / vec2(1.0, tall);
	float l = length(e);
	float a = atan(e.y, e.x);
	vec2 drop = vec2(abs(q.y) - r * tall * 0.98, q.x);
	if (half_.y > half_.x * 1.12) {
		lay(col, dark.rgb, leaf(drop, r * 0.52, r * 0.135), px);
		lay(col, cream.rgb, leaf(drop, r * 0.48, r * 0.115), px);
		lay(col, deep, leaf(drop, r * 0.43, r * 0.08), px);
	}
	float rim_ = l - r * (0.92 + 0.08 * abs(cos(a * 8.0)));
	lay(col, dark.rgb, rim_ - 0.035 * r, px);
	lay(col, cream.rgb, rim_, px);
	lay(col, deep, rim_ + 0.045 * r, px);
	lay(col, accent.rgb, abs(rim_ + 0.10 * r) - 0.012 * r, px);
	vec2 s = slice(e, 16.0);
	lay(col, mix(accent.rgb, cream.rgb, 0.4), leaf(s - vec2(r * 0.60, 0.0), r * 0.22, r * 0.045), px);
	rosette(col, slice(e * mat2(vec2(0.9239, 0.3827), vec2(-0.3827, 0.9239)), 8.0) - vec2(r * 0.70, 0.0), r * 0.085, 6.0, dark.rgb, cream.rgb, field.rgb, px);
	float in_ = l - r * (0.52 + 0.06 * abs(cos(a * 4.0)));
	lay(col, cream.rgb, in_, px);
	lay(col, mix(field.rgb, dark.rgb, 0.25), in_ + 0.03 * r, px);
	lay(col, accent.rgb, leaf(slice(e * mat2(vec2(0.9239, 0.3827), vec2(-0.3827, 0.9239)), 8.0) - vec2(r * 0.26, 0.0), r * 0.23, r * 0.05), px);
	rosette(col, e, r * 0.34, 8.0, dark.rgb, cream.rgb, accent.rgb, px);
	return col;
}

// lozenges one inside the other, half ones closing the gaps
vec3 lozenges(vec2 c, vec2 h, float px) {
	vec2 st;
	vec2 id;
	vec2 q = fit(c, h, vec2(0.62, 0.78), st, id);
	vec2 k = abs(q) - st * 0.5;
	vec2 at = abs(q.x) / st.x + abs(q.y) / st.y < 0.5 ? q : k;   // which lozenge this knot is in
	bool other = at != q;
	vec2 r = st * 0.5;
	float unit = r.x * r.y / length(r);
	float t = (abs(at.x) / r.x + abs(at.y) / r.y);
	vec3 col = dark.rgb;
	vec3 pale = mix(accent.rgb, cream.rgb, 0.4);
	// fine teeth along two of the edges
	float teeth = abs(fract(at.y / st.y * 24.0) - 0.5) * 0.05;
	lay(col, cream.rgb, (t - 0.965) * unit, px);
	lay(col, other ? accent.rgb : field.rgb, (t - 0.925) * unit, px);
	lay(col, dark.rgb, (t - 0.76 + teeth) * unit, px);
	lay(col, other ? field.rgb : pale, (t - 0.69 + teeth) * unit, px);
	lay(col, dark.rgb, (t - 0.60) * unit, px);
	lay(col, cream.rgb, (t - 0.575) * unit, px);
	lay(col, other ? mix(accent.rgb, dark.rgb, 0.4) : mix(field.rgb, dark.rgb, 0.3), (t - 0.54) * unit, px);
	float m = min(r.x, r.y);
	lay(col, pale, leaf(slice(at, 4.0) - vec2(m * 0.1, 0.0), m * 0.38, m * 0.045), px);
	rosette(col, at, m * 0.21, 8.0, dark.rgb, cream.rgb, other ? accent.rgb : field.rgb, px);
	return col;
}

// a curved trellis with a flower in every space
vec3 trellis(vec2 c, vec2 h, float px) {
	vec2 st;
	vec2 id;
	vec2 q = fit(c, h, vec2(0.46, 0.60), st, id);
	vec2 w = TAU / st;
	// zero along the bars, which swell and narrow like an onion dome
	float g = cos(q.x * w.x) + cos(q.y * w.y) + 0.14 * (cos(q.x * w.x) - cos(3.0 * q.y * w.y));
	vec2 grad = vec2(1.14 * sin(q.x * w.x) * w.x, (sin(q.y * w.y) - 0.42 * sin(3.0 * q.y * w.y)) * w.y);
	float sd = abs(g) / max(length(grad), 0.35 * w.y);
	bool other = g < 0.0;
	vec2 k = abs(q) - st * 0.5;
	vec2 at = other ? k : q;
	float m = min(st.x, st.y);
	vec3 col = other ? mix(field.rgb, dark.rgb, 0.42) : field.rgb;
	vec3 pale = mix(accent.rgb, cream.rgb, 0.4);
	lay(col, dark.rgb, sd - m * 0.034, px);
	lay(col, pale, sd - m * 0.020, px);
	vec2 up = vec2(abs(at.y), at.x);
	lay(col, accent.rgb, leaf(up - vec2(m * 0.14, 0.0), m * 0.26, m * 0.04), px);
	vec2 bent = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82)) * (vec2(up.x, abs(up.y)) - vec2(m * 0.10, 0.0));
	lay(col, pale, leaf(bent - vec2(m * 0.05, 0.0), m * 0.22, m * 0.03), px);
	rosette(col, at, m * 0.17, other ? 6.0 : 8.0, dark.rgb, other ? mix(accent.rgb, cream.rgb, 0.55) : cream.rgb, other ? cream.rgb : accent.rgb, px);
	// a bud where the bars of the trellis meet
	vec2 meet = min(abs(vec2(abs(q.x), abs(q.y) - st.y * 0.5)), vec2(9.0));
	vec2 meet2 = vec2(abs(q.x) - st.x * 0.5, q.y);
	float bud = min(length(meet), length(meet2));
	lay(col, dark.rgb, bud - m * 0.055, px);
	lay(col, cream.rgb, bud - m * 0.040, px);
	lay(col, field.rgb, bud - m * 0.018, px);
	return col;
}

// rows of quartered eight-sided medallions, little stars between
vec3 guls(vec2 c, vec2 h, float px) {
	vec2 st;
	vec2 id;
	vec2 q = fit(c, h, vec2(0.38, 0.32), st, id);
	vec2 r = st * vec2(0.415, 0.385);
	float m = min(r.x, r.y);
	vec3 col = field.rgb;
	vec3 pale = mix(accent.rgb, cream.rgb, 0.35);
	float o = octagon(q, r);
	bool quarter = q.x * q.y > 0.0;
	lay(col, dark.rgb, o, px);
	lay(col, cream.rgb, o + m * 0.07, px);
	lay(col, quarter ? accent.rgb : mix(field.rgb, dark.rgb, 0.5), o + m * 0.15, px);
	// three-leaved sprigs in the quarters
	vec2 f = abs(q) - r * vec2(0.55, 0.52);
	vec2 spr = slice(vec2(f.x + f.y, f.y - f.x) * 0.7071, 4.0);
	lay(col, quarter ? cream.rgb : pale, leaf(spr, m * 0.21, m * 0.055), px);
	float i = octagon(q, r * 0.48);
	lay(col, dark.rgb, i - m * 0.03, px);
	lay(col, cream.rgb, i, px);
	lay(col, quarter ? field.rgb : accent.rgb, i + m * 0.055, px);
	rosette(col, q, m * 0.27, 8.0, dark.rgb, cream.rgb, field.rgb, px);
	// the small star between four of them
	vec2 k = abs(q) - st * 0.5;
	float s = min(st.x, st.y) * 0.20;
	lay(col, mix(field.rgb, dark.rgb, 0.45), abs(diamond(k, vec2(s * 1.55, s * 1.45))) - s * 0.05, px);
	lay(col, pale, leaf(vec2(abs(k.x) - s * 1.6, k.y), s * 0.8, s * 0.13), px);
	lay(col, pale, leaf(vec2(abs(k.y) - s * 1.5, k.x), s * 0.7, s * 0.13), px);
	lay(col, dark.rgb, diamond(k, vec2(s * 1.25, s * 1.15)), px);
	lay(col, accent.rgb, diamond(k, vec2(s, s * 0.92)), px);
	rosette(col, k, s * 0.42, 4.0, dark.rgb, cream.rgb, field.rgb, px);
	return col;
}

void fragment() {
	vec2 size = floor(UV) * 0.1;
	vec2 p = fract(UV) * size;              // metres from one corner
	vec2 dx = dFdx(UV) * size;
	vec2 dy = dFdy(UV) * size;
	float lx = length(dx);
	float ly = length(dy);
	float px = max(mix(max(lx, ly), min(lx, ly), 0.4), 0.0006);
	// the knots show where they can be told apart, and are gone before they could shimmer
	float near = 1.0 - smoothstep(0.35, 0.9, max(lx, ly) / KNOT);
	vec2 knot = floor(p / KNOT);
	vec2 h = size * 0.5 - vec2(0.0, FRINGE);
	vec2 c = p - size * 0.5;
	vec2 e = h - abs(c);
	float d = min(e.x, e.y);
	float s = clamp(min(h.x, h.y) * 0.19, 0.06, 0.24);
	float wide = 1.98 * s;
	// which loom it came from: settled by its size, like everything else in it
	float loom = floor(sn_hash(size * 3.7 + field.rb) * 4.0);
	vec3 col;
	if (d < wide) {
		col = border(c, h, s, d, px);
	} else if (loom < 1.0) {
		col = lozenges(c, h - wide, px);
	} else if (loom < 2.0) {
		col = guls(c, h - wide, px);
	} else if (loom < 3.0) {
		col = medallions(c, h - wide, px);
	} else {
		col = trellis(c, h - wide, px);
	}
	lay(col, dark.rgb, abs(d - wide) - 0.04 * s, px);

	// wool dyed a skein at a time: soft bands along the rows, and a walked-on middle
	float n1 = sn_noise(p * 2.3 + size * 7.0);
	col *= 0.90 + 0.20 * sn_noise(vec2(p.x * 0.7 + size.y, p.y * 17.0 + size.x * 9.0));
	col = mix(col, col * vec3(1.06, 1.0, 0.9) + 0.02, smoothstep(0.45, 0.8, n1) * 0.5);
	col *= 1.0 + (sn_hash(knot) - 0.5) * 0.22 * near;

	vec2 slope = vec2(0.0);
	float out_ = min(p.y, size.y - p.y);
	if (out_ < FRINGE) {
		// warp ends knotted into tassels
		float n = round(size.x / 0.034);
		float t = p.x / size.x * n;
		float x = abs(fract(t) - 0.5);
		float y = FRINGE - out_;             // metres from the woven edge
		float knob = 1.0 - smoothstep(0.004, 0.008, abs(y - 0.016));
		float half_w = y < 0.016 ? mix(0.5, 0.2, y / 0.016) : mix(0.2, 0.40, smoothstep(0.016, 0.05, y));
		half_w = max(half_w, knob * 0.27);
		float tip = FRINGE - 0.014 * sn_hash(vec2(floor(t * 4.0), size.x + step(size.y * 0.5, p.y)));
		if (x > half_w || y > tip) { discard; }
		float strand = abs(fract(t * 4.0) - 0.5) * 2.0;
		col = cream.rgb * (0.92 - 0.30 * smoothstep(0.55, 1.0, strand) * (1.0 - knob) - 0.22 * smoothstep(0.6, 1.0, x / half_w));
	} else {
		// every knot a small round tuft
		slope = -cos((p / KNOT - knot - 0.5) * PI) * sign(fract(p / KNOT) - 0.5) * vec2(0.30, 0.42) * near;
		slope *= smoothstep(0.0, 0.5, abs(fract(p / KNOT) - 0.5) * 2.0);
		// and it never lies quite flat
		slope += 0.05 * vec2(sin(p.x * 11.0 + 3.0 * sin(p.y * 2.3 + size.x)), sin(p.y * 9.0 + 3.0 * sin(p.x * 2.9 + size.y)));
	}
	v_body = NORMAL;
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) > 1e-12) {
		vec3 vx = dFdx(VERTEX);
		vec3 vy = dFdy(VERTEX);
		vec3 tx = (vx * dy.y - vy * dx.y) / det;
		vec3 ty = (vy * dx.x - vx * dy.x) / det;
		NORMAL = normalize(NORMAL - tx * slope.x - ty * slope.y);
	}
	v_paint = n1;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
