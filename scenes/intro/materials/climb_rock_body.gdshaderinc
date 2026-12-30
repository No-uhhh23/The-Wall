// The cliff the intro climbs: warm sandstone in banded strata, dark water
// streaks running down the face, moss and grass on every shelf, pale lichen.
// Vertex colour: r = how sheltered the spot is (recesses darker),
// g = a per-rock tint shift (0.5 = none), b = trodden bare. Statues and boulders reuse it.
// climb_rock.gdshader is the stone, climb_turf.gdshader the torn turf: that one cuts holes (discard), and a shader
// that may do that costs more in every shadow, so the stone must not hold it.
// The photographs of the land beyond (rock_tri) carry the grain; the colours are laid in here.
// ClimbScenery.rock_material sets the textures.
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform bool use_vertex_color = true;
uniform bool color_is_openness = false;   // the Warden: a sculpt whose COLOR.r says how open a spot is
uniform vec4 stone_a : source_color = vec4(0.70, 0.53, 0.38, 1.0);
uniform vec4 stone_b : source_color = vec4(0.60, 0.42, 0.31, 1.0);
uniform vec4 stone_c : source_color = vec4(0.79, 0.66, 0.50, 1.0);
uniform vec4 stone_d : source_color = vec4(0.52, 0.39, 0.33, 1.0);
uniform vec4 moss_color : source_color = vec4(0.21, 0.25, 0.11, 1.0);
uniform vec4 moss_light : source_color = vec4(0.38, 0.37, 0.18, 1.0);
uniform vec4 lichen_color : source_color = vec4(0.86, 0.84, 0.62, 1.0);
uniform float band_scale = 0.027;
uniform float moss_amount : hint_range(0.0, 1.0) = 1.0;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float tint_shift : hint_range(-1.0, 1.0) = 0.0;
uniform float bare : hint_range(0.0, 1.0) = 0.0;       // 1: a broken stone: COLOR.g over .6 is a fresh pale break, COLOR.b where hands have rubbed it smooth
uniform bool carved = false;              // signs cut into it: cut_tex over UV, 1 at the bottom of a stroke
uniform sampler2D cut_tex : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform vec3 falls = vec3(9000.0, 9000.0, 0.0);   // x of the two waterfalls, y the first one starts at

#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM   // the bumps would catch it as hard white flecks
#define TOON_THIN   // rough rock in a wide soft band: no weave shows, and its own shade would only sharpen the grit
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 strata(float t) {
	t = fract(t) * 4.0;
	vec3 a = stone_a.rgb, b = stone_b.rgb, c = stone_c.rgb, d = stone_d.rgb;
	if (t < 1.0) return mix(a, b, smoothstep(0.55, 1.0, t));
	if (t < 2.0) return mix(b, c, smoothstep(1.7, 2.0, t));
	if (t < 3.0) return mix(c, a, smoothstep(2.6, 3.0, t));
	return mix(a, d, smoothstep(3.0, 3.25, t) * (1.0 - smoothstep(3.75, 4.0, t)));
}

vec4 nz(vec2 uv) {
	return texture(noise_tex, uv);
}

// The photograph is laid on from the nearest of 26 sides, not three: on a slope that faces none of the
// three it would be pulled out into long streaks. `n` the way the stone faces here.
Surf rock_lay(int layer, vec3 p, vec3 dpx, vec3 dpy, vec3 n, float tile, float detail, float nstrength) {
	// Seen nearly edge on, the graphics card's own filter gives up and smears across: sharper is better.
	float lx = length(dpx);
	float ly = length(dpy);
	dpx *= min(1.0, 5.0 * ly / max(lx, 1e-6));
	dpy *= min(1.0, 5.0 * lx / max(ly, 1e-6));
	const float STEP = PI / 4.0;
	float el = asin(clamp(n.y, -1.0, 1.0)) / STEP;
	float az = atan(n.x, n.z) / STEP;
	float e0 = floor(el);
	float a0 = floor(az);
	float we = smoothstep(0.42, 0.58, el - e0);
	float wa = smoothstep(0.42, 0.58, az - a0);
	bool want_n = detail > 0.0;
	Surf s;
	s.albedo = vec3(0.0); s.height = 0.0; s.rough = 0.0;
	vec3 sum = vec3(0.0);
	vec4 t;
	for (int k = 0; k < 4; k++) {
		float up = float(k / 2);
		float on = float(k % 2);
		float w = mix(1.0 - we, we, up) * mix(1.0 - wa, wa, on);
		if (w < 0.02) continue;
		float e = (e0 + up) * STEP;
		float a = (a0 + on) * STEP;
		vec3 u = vec3(cos(a), 0.0, -sin(a));
		vec3 v = vec3(-sin(a) * sin(e), cos(e), -cos(a) * sin(e));
		vec2 uv = (vec2(dot(p, u), -dot(p, v)) + vec2(3.1, 7.7) * (e0 + up) + 5.3 * mod(a0 + on, 8.0)) / tile;
		vec2 gx = vec2(dot(dpx, u), -dot(dpx, v)) / tile;
		vec2 gy = vec2(dot(dpy, u), -dot(dpy, v)) / tile;
		vec4 field = textureGrad(noise_tex, uv / 32.0, gx / 32.0, gy / 32.0);      // region_at, but the jump from side to side may not break it
		vec4 c = tex_free(float(layer), uv, gx, gy, field.g * 5.0 + field.r * 7.0, 0.45, want_n, t);
		s.albedo += c.rgb * w; s.height += c.a * w; s.rough += t.b * w;
		if (want_n) {
			vec3 tn = unpack_n(t, nstrength);
			sum += (tn.x * u + tn.y * v + n * tn.z) * w;
		}
	}
	s.n = want_n ? normalize(mix(n, normalize(sum + n * 1e-3), detail)) : n;
	return s;
}

float n_stain(vec3 p) {
	return texture(noise_tex, vec2((p.x + p.z * 0.8) / 5.3, p.y / 71.0)).g;
}

void fragment() {
	vec3 p = v_wp;
	vec2 q = vec2(p.x + p.z * 0.23, p.y + p.z * 0.41);   // the face laid flat
	vec4 broad = nz(vec2(0.91 * q.x - 0.41 * q.y, 0.41 * q.x + 0.91 * q.y) / 251.0);
	// Band height varies: bands thicken, thin and change order up the cliff.
	vec4 layer = nz(vec2(p.x / 1900.0, p.y / 163.0));
	float warp = (broad.r - 0.5) * 0.9 + (layer.r - 0.5) * 0.9;
	float sheltered = use_vertex_color ? COLOR.r : 0.0;
	float worn = use_vertex_color ? COLOR.b : 0.0;
	float tint = (use_vertex_color ? COLOR.g - 0.5 : 0.0) + tint_shift;
	if (color_is_openness) {
		sheltered = clamp(1.15 - COLOR.r * 1.25, 0.0, 1.0);
		tint = tint_shift;
		worn = 0.0;
	}
	// Old faults: every fifty metres or so the whole pile has slipped up or down.
	float fault = p.x / 57.0 + p.y / 410.0 + (broad.g - 0.5) * 0.35 + 0.31;
	float slip = fract(sin(floor(fault) * 12.9898) * 437.585) - 0.5;
	float gap = min(fract(fault), 1.0 - fract(fault)) * 57.0;
	if (color_is_openness) {
		slip = 0.0;
		gap = 9.0;
	}
	float level = p.y * band_scale * (0.62 + 0.5 * layer.b) + warp + slip * 0.9 + tint * 0.5 + 0.3;
	vec3 c = strata(level);
	// Whole stretches where the colours have run together: no neat layer cake.
	vec3 plain = (stone_a.rgb * 1.6 + stone_b.rgb + stone_c.rgb * 0.7) / 3.3;
	c = mix(c, plain, 0.25 + 0.55 * smoothstep(0.38, 0.62, nz(vec2(p.x / 233.0 + 0.4, p.y / 139.0 + p.x / 710.0)).g));
	c *= 1.0 - 0.38 * smoothstep(0.9, 0.1, gap + (broad.r - 0.5) * 0.8);
	// Fine bedding lines inside each band.
	float bed = nz(vec2((p.x + p.z) / 127.0 + p.y / 7.3, p.y / 2.9 + broad.g * 2.0)).g;
	c *= (0.94 + bed * 0.12) * (0.9 + layer.g * 0.2);
	// Dark water streaks running down from the shelves.
	float h = p.x + p.z * 0.5 + (broad.g - 0.5) * 7.0;
	float st = nz(vec2(h / 21.0, p.y / 530.0 + h / 67.0)).g;
	st = smoothstep(0.58, 0.85, st) * (0.6 + 0.4 * nz(vec2(h / 7.7, p.y / 61.0)).g);
	c *= 1.0 - st * streaks * 0.45;
	// And here and there a broad black stain below a seep, frayed at its edges.
	float seep = nz(vec2(p.x / 171.0 + 0.13, p.y / 613.0 + 0.5)).g;
	seep = smoothstep(0.55, 0.70, seep + (nz(vec2(h / 9.1, p.y / 97.0)).g - 0.5) * 0.30);
	c = mix(c, c * vec3(0.50, 0.49, 0.53), seep * streaks * 1.1 * (0.5 + 0.5 * n_stain(p)));
	// Recesses and cracks.
	c *= 1.0 - sheltered * 0.38 - 0.5 * smoothstep(0.88, 1.0, sheltered) * float(!color_is_openness);
	// Upright joints: the face is split into buttresses, which is what one sees of it from far off.
	float joint = nz(vec2(p.x / 143.0 + (broad.r - 0.5) * 0.06, p.y / 890.0 + 0.2)).g;
	c *= 1.0 - 0.30 * smoothstep(0.045, 0.0, abs(joint - 0.5)) * float(!color_is_openness);
	// Never dry beside the falls: dark, and green lower on.
	float splash = nz(vec2(p.x / 19.0, p.y / 57.0)).g;
	float wet = smoothstep(8.5, 2.0, min(abs(p.x - falls.x) + max(p.y - falls.z - 1.0, 0.0) * 4.0, abs(p.x - falls.y)) + (splash - 0.5) * 9.0);
	c *= mix(vec3(1.0), vec3(0.40, 0.42, 0.40), wet);
	float n_paint = nz(vec2(0.74 * q.x + 0.67 * q.y, -0.67 * q.x + 0.74 * q.y) / 17.3 + broad.gr * 0.5).g;
	// Moss and grass on anything facing up.
	float up = v_wn.y + (n_paint - 0.5) * 0.5;
	// Laid out so that it runs down no slope in strokes: the face climbs as it falls back, and so must these.
	float aside = smoothstep(0.55, 0.75, abs(v_wn.x) / max(length(v_wn.xz) + v_wn.y * 0.6, 1e-3));
	vec2 lie = mix(vec2(p.x - p.z * 0.23, p.y * 0.92 - p.z * 0.78), vec2(p.z, p.y * 0.92 - p.x * sign(v_wn.x) * 0.78), step(0.5, aside));
	float patchy = smoothstep(0.25, 0.65, nz(lie / 89.0).g);
	float tuft = nz(vec2(0.8 * lie.x - 0.6 * lie.y, 0.6 * lie.x + 0.8 * lie.y) / 9.7).g;
	float tufty = nz(lie / 2.9 + 0.37).g;
	// where it lies is up to the noise; the slope only makes it likelier, or it would follow the long facets
	float moss = smoothstep(0.50, 0.92, smoothstep(0.15, 1.0, up) * 0.42 + patchy * 0.26 + tuft * 0.48 + (tufty - 0.5) * 0.30) * moss_amount * (1.0 - worn) * smoothstep(0.12, 0.34, v_wn.y);
	moss = max(moss, wet * 0.6 * smoothstep(0.45, 0.7, splash) * smoothstep(-0.2, 0.3, v_wn.y));
	vec3 mc = mix(moss_color.rgb, moss_light.rgb, smoothstep(0.4, 0.8, nz(p.zx / 41.0).g));
	c = mix(c, moss_color.rgb * 0.8, smoothstep(0.55, 0.9, sheltered) * smoothstep(0.52, 0.8, n_paint) * 0.45 * moss_amount);   // creeping down sheltered cracks
	// The stone itself: split beds from a photograph, twice, the finer one only near enough to touch.
	vec3 n = normalize(v_wn);
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	float dist = length(VERTEX);
	// Where the shading is rounded over a hard corner, the photograph goes by the facet: it would smear otherwise.
	vec3 facet = normalize(cross(dx, dy) + vec3(0.0, 1e-9, 0.0));
	facet *= dot(facet, n) < 0.0 ? -1.0 : 1.0;
	vec3 lay = normalize(mix(n, facet, smoothstep(0.04, 0.22, 1.0 - dot(facet, n))));
	float detail = 1.0 - smoothstep(70.0, 150.0, dist);
	Surf r = rock_lay(L_STRATA, p, dx, dy, lay, dist > 260.0 ? 26.0 : 7.5, detail, 1.7);
	vec3 mean = vec3(0.299, 0.587, 0.114);
	float grain = dot(r.albedo, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_STRATA)), 9.0).rgb, mean), 0.03);
	float touch = 1.0 - smoothstep(5.0, 22.0, dist);
	vec3 rn = normalize(r.n - lay + n);
	if (touch > 0.0) {
		Surf f = rock_lay(L_ROCK, p, dx, dy, lay, 2.3, touch, 1.3);
		float g2 = dot(f.albedo, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_ROCK)), 9.0).rgb, mean), 0.03);
		grain *= mix(1.0, g2, 0.55 * touch);
		rn = normalize(rn + (f.n - lay) * 0.8 * touch);
	}
	c *= clamp(mix(1.0, grain, mix(0.92, 0.16, smoothstep(35.0, 190.0, dist))), 0.30, 1.55);
	if (bare > 0.0) {
		c *= 1.0 + bare * max(tint - 0.1, 0.0) * 1.7;
		c = mix(c, plain * vec3(1.06, 1.0, 0.91) * mix(1.32, 1.3 * grain, 0.55), worn * bare * 0.9);
		rn = normalize(mix(rn, n, worn * bare * 0.7));
	}
	// Moss lies on it: cushions that stop where the stone stands proud.
	if (moss > 0.01) {
		vec4 turf = texture(albedo_height, vec3(lie / 1.3, float(L_GRASS)));
		// towards its edge it thins out: first the low places go bare, at last single tufts are left
		float thin = moss;
		float blades = turf.a * 0.45 + nz(lie / 1.9).g * 0.30 + nz(lie.yx / 0.47).g * 0.25;
		moss = smoothstep(-0.05, 0.62, moss * 1.75 - (1.0 - blades) * 1.35 + (0.5 - r.height) * 0.3);
		mc = mix(mix(mc, c, 0.35) * vec3(1.15, 1.0, 0.8), mc, smoothstep(0.35, 0.95, thin));      // dry at the rim
		float tl = dot(turf.rgb, mean) / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(L_GRASS)), 9.0).rgb, mean), 0.03);
		c = mix(c, mc * clamp(tl, 0.25, 1.6) * (0.55 + 0.75 * tuft), moss * 0.93);
		rn = normalize(mix(rn, n, moss * 0.6));
	}
	// Pale lichen on the sunny faces.
	float li = smoothstep(0.72, 0.90, nz(q / 2.3 + broad.rg).g) * smoothstep(0.45, 0.7, nz(q.yx / 23.0).g);
	c = mix(c, lichen_color.rgb * clamp(grain, 0.5, 1.2), li * 0.22 * (1.0 - moss) * detail);
#ifdef TORN_TURF      // hanging over the edge; COLOR.r .3 at the top .. .8 at the torn end
	{
		float down = (COLOR.r - 0.3) * 2.0;
		vec4 tf = texture(albedo_height, vec3(vec2(p.x, p.y + p.z) / 1.3, float(L_GRASS)));
		vec4 so = texture(albedo_height, vec3(vec2(p.x, p.y) / 1.1, float(L_DIRT)));
		float torn = nz(vec2(p.x / 1.9, p.y / 9.0)).g;
		if (down > 0.35 + torn * 0.95) discard;
		vec3 g = mix(moss_color.rgb, moss_light.rgb, tf.a) * (0.35 + 1.5 * dot(tf.rgb, mean) / 0.25 * 0.5);
		c = mix(g, so.rgb * vec3(0.55, 0.48, 0.42), smoothstep(0.32, 0.62, down + (torn - 0.5) * 0.5));
		rn = n;
	}
#endif
	float cut = 0.0;
	if (carved) {
		cut = texture(cut_tex, UV).r;
		c *= 1.0 - 0.72 * cut;
		c = mix(c, mc * 0.55, 0.45 * cut * smoothstep(0.45, 0.6, tuft));
		vec3 r1 = cross(dy, n);
		vec3 r2 = cross(n, dx);
		float det = dot(dx, r1);
		rn = normalize(rn + 0.9 * clamp(sign(det) * (dFdx(cut) * r1 + dFdy(cut) * r2) / max(abs(det), 1e-7) * 0.03, vec3(-1.0), vec3(1.0)));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(rn, 0.0)).xyz);
	// Painterly breakup.
	c *= 0.92 + n_paint * 0.16;
	v_paint = n_paint;
	c = mix(c, c * 1.12 + 0.02, worn);
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = mix(1.0, 0.35, wet);
	SPECULAR = 0.35 * wet;
}
