shader_type spatial;
// The bath at Steamhollow: clear warm water over a tiled basin. The basin is not
// there: the shader follows the eye's ray down through the ripples to walls and a
// floor `deep` below the water. UV: metres from the middle of the pool.
// Sides, floor and the band round it are one grid of hand-cut glazed tiles, whole
// tiles from wall to wall; the colour is chosen per tile, so no line can cut one.
// The round picture and the tile sheet: tools/bath/mosaic.py.
render_mode unshaded, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec2 half_pool = vec2(4.0, 3.0);
uniform float deep = 1.25;
uniform sampler2D koi_paint : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D koi_relief : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D glaze : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 roof : source_color = vec3(0.34, 0.24, 0.16);

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

const float TILE = 0.058;
const float SHEET = 32.0;      // tiles along the sheet
const float KOI_HALF = 1.88;

float swell(vec2 p) {      // long and slow, so the picture sways but never breaks up
	float h = sn_noise(p * 1.1 + TIME * vec2(0.17, 0.11)) * 0.6 + sn_noise(p * 2.3 - TIME * vec2(0.19, -0.24)) * 0.26;
	float r = length(p - vec2(0.0, -half_pool.y + 0.31));      // rings from the spout
	return h * 0.034 + 0.010 * sin(r * 15.0 - TIME * 6.0) * exp(-r * 1.1) / (0.6 + r);
}

float net(vec2 p) {      // light gathered by the ripples
	vec2 w = vec2(sn_noise(p * 1.3 + TIME * 0.18), sn_noise(p * 1.3 + 31.0 - TIME * 0.15)) * 1.3;
	float a = abs(sn_noise(p * 2.1 + w + TIME * 0.12) - 0.5);
	float b = abs(sn_noise(p * 2.7 - w - TIME * 0.10 + 9.0) - 0.5);
	return pow(1.0 - min(a, b) * 2.0, 9.0);
}

// One glazed tile: its colour from a and b by its place in the grid, some paler.
vec3 fired(vec2 id, vec3 a, vec3 b) {
	float h = sn_hash(id + 7.0);
	vec3 c = mix(a, b, h);
	return c * (0.90 + 0.22 * sn_hash(id * 1.7 + 3.0)) + step(0.94, h) * vec3(0.05, 0.07, 0.06);
}

// The band round the floor: `row` tiles from the wall, `along` tiles from the middle.
vec3 band(float row, float along, float corner, vec3 field) {
	const vec3 gold = vec3(0.72, 0.46, 0.13);
	const vec3 cream = vec3(0.80, 0.77, 0.66);
	const vec3 cobalt = vec3(0.030, 0.110, 0.330);
	const vec3 sky = vec3(0.22, 0.56, 0.66);
	float r = row - 4.0;
	if (r < 0.0 || r > 7.0) return field;
	if (r == 0.0 || r == 7.0) return cream;
	if (r == 1.0 || r == 6.0) return cobalt;
	vec2 m = vec2(abs(mod(along + 4.0, 8.0) - 3.5), abs(r - 3.5));      // diamonds
	if (along > corner - 4.0) m.x = abs(corner - along + 0.5);      // one of its own in the corner
	float d = m.x + m.y;
	if (along > corner - 4.0 && along < corner - 1.0) return cobalt;
	return d < 1.5 ? gold : (d < 2.5 ? cream : (d < 3.5 ? sky : cobalt));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 d = normalize(v_p - eye);
	vec2 p = UV;
	float e = 0.04;
	float h = swell(p);
	vec3 n = normalize(vec3((h - swell(p + vec2(e, 0.0))) / e, 1.0, (h - swell(p + vec2(0.0, e))) / e));
	vec3 r = refract(d, n, 0.75);
	vec2 to = vec2(r.x < 0.0 ? -1.0 : 1.0, r.z < 0.0 ? -1.0 : 1.0);
	vec2 side = (half_pool - p * to) / (abs(r.xz) + vec2(1e-5));      // never by zero: that burns white spots
	float t_floor = deep / max(-r.y, 0.05);
	float t = min(t_floor, min(side.x, side.y));
	vec3 at = vec3(p.x, 0.0, p.y) + r * t;
	float far = length(v_p - eye);
	// how much of the bed one pixel covers, free of the jump at the foot of the walls
	float reach = 1.0 + t * 0.75 / max(far, 0.2);
	vec2 px = dFdx(p) * reach;
	vec2 py = dFdy(p) * reach;
	vec2 n_tiles = round(half_pool / TILE);
	vec2 cell = half_pool / n_tiles;
	vec3 bed;
	vec4 sheet;
	vec3 up_n;      // the way the glaze leans, x and z along the pool
	if (t < t_floor) {      // the side of the basin
		bool on_x = side.x < side.y;
		vec2 q = vec2(on_x ? at.z / cell.y : at.x / cell.x, -at.y / TILE);
		vec2 g = vec2(max(length(px), length(py))) / TILE / SHEET;
		sheet = textureGrad(glaze, q / SHEET + (on_x ? 0.37 : 0.0), vec2(g.x, 0.0), vec2(0.0, g.y));
		vec2 id = floor(q);
		float low = id.y * TILE / deep;
		bed = fired(id + (on_x ? 211.0 : 0.0), mix(vec3(0.16, 0.50, 0.52), vec3(0.06, 0.29, 0.38), low), mix(vec3(0.30, 0.64, 0.60), vec3(0.11, 0.40, 0.46), low));
		if (id.y == 2.0 || id.y == 6.0) bed = vec3(0.80, 0.77, 0.66);
		else if (id.y > 2.0 && id.y < 6.0) bed = abs(mod(id.x, 6.0) - 2.5) + abs(id.y - 4.0) < 1.6 ? vec3(0.72, 0.46, 0.13) : vec3(0.03, 0.11, 0.33);
		if (id.y >= 2.0 && id.y <= 6.0) bed *= 0.88 + 0.24 * sn_hash(id * 1.7 + 3.0);
		vec2 lean = sheet.xy * 2.0 - 1.0;
		up_n = on_x ? vec3(-sign(r.x), -lean.y, lean.x) : vec3(lean.x, -lean.y, -sign(r.z));
	} else {
		vec2 q = at.xz / cell;
		vec2 id = floor(q);
		sheet = textureGrad(glaze, q / SHEET, px / cell / SHEET, py / cell / SHEET);
		vec2 from_wall = n_tiles - 1.0 - floor(abs(q));
		bed = fired(id, vec3(0.24, 0.56, 0.55), vec3(0.40, 0.70, 0.65));
		float row = min(from_wall.x, from_wall.y);
		if (row >= 4.0 && row <= 11.0) {
			bool runs_z = from_wall.x < from_wall.y;
			float along = floor(abs(runs_z ? q.y : q.x));
			float corner = (runs_z ? n_tiles.y : n_tiles.x) - 1.0 - 7.5;
			bed = band(row, along, corner, bed) * (0.88 + 0.24 * sn_hash(id * 1.7 + 3.0));
		}
		up_n = vec3(sheet.x * 2.0 - 1.0, 1.0, sheet.y * 2.0 - 1.0);
	}
	bed = mix(vec3(0.42, 0.47, 0.44), bed * (0.80 + 0.40 * sheet.a), sheet.b);
	float stone = sheet.b;
	if (t >= t_floor && length(at.xz) < KOI_HALF) {      // two carp round a lotus, stone by stone
		vec2 m = at.xz / KOI_HALF * 0.5 + 0.5;
		vec4 paint = textureGrad(koi_paint, m, px / KOI_HALF * 0.5, py / KOI_HALF * 0.5);
		vec3 rel = textureGrad(koi_relief, m, px / KOI_HALF * 0.5, py / KOI_HALF * 0.5).xyz;
		bed = mix(bed, paint.rgb, paint.a);
		up_n = mix(up_n, vec3(rel.x * 2.0 - 1.0, 1.0, rel.y * 2.0 - 1.0), paint.a);
		stone = mix(stone, rel.z * 0.7, paint.a);
	}
	up_n = normalize(up_n);
	// light through the roof, and what the glaze gives back of it
	const vec3 sun = vec3(0.36, 0.84, 0.41);
	bed *= t < t_floor ? 0.62 + 0.45 * max(dot(up_n, sun), 0.0) : 0.25 + 0.90 * max(dot(up_n, sun), 0.0);
	bed += vec3(0.80, 0.92, 0.88) * pow(max(dot(reflect(r, up_n), sun), 0.0), 40.0) * 0.30 * stone;
	bed *= 0.84 + 0.42 * net(at.xz + at.y);
	vec3 col = mix(vec3(0.07, 0.27, 0.29), bed, exp(-t * vec3(0.30, 0.10, 0.10))) * 0.85;
	// the room in it: rafters, and the candles at its corners
	vec3 m = reflect(d, n);
	float f = 0.03 + 0.85 * pow(1.0 - max(dot(-d, n), 0.0), 4.5);
	vec3 up = roof * (0.75 + 0.35 * step(0.55, fract((p.x + m.x / max(m.y, 0.1) * 3.6) * 0.9)));
	col = mix(col, up, clamp(f, 0.0, 0.8));
	for (int k = 0; k < 4; k++) {
		vec2 corner = vec2(k < 2 ? -1.0 : 1.0, k % 2 == 0 ? -1.0 : 1.0) * (half_pool + 0.2);
		vec3 lamp = normalize(vec3(corner.x - p.x, 0.75, corner.y - p.y));
		col += vec3(1.0, 0.66, 0.30) * pow(max(dot(m, lamp), 0.0), 260.0) * 1.6;
	}
	float splash = length(p - vec2(0.0, -half_pool.y + 0.31));
	col = mix(col, vec3(0.78, 0.86, 0.84), smoothstep(0.22, 0.03, splash) * (0.35 + 0.5 * sn_noise(p * 40.0 + TIME * 5.0)));
	ALBEDO = col;
}      // FIRST_PASS
}
