shader_type spatial;
// The cave's rock and floor (models/cave, made by tools/cave). All the light
// that lives in the cave is baked into the points in three parts, mixed here:
// daylight through the roof and the mouth, lanterns, coloured glow.
// COLOR: flowstone, floor, trodden way, wet. CUSTOM0: glow rgb, lanterns.
// CUSTOM1: daylight, the way most light comes from, openness.
render_mode ambient_light_disabled, specular_schlick_ggx;

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray ground : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // (surfaces again, sharp at a slant)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 fog = vec4(0.6, 0.53, 0.45, 0.0005);      // linear colour, density
#include "res://art/shaders/include/cave_light.gdshaderinc"

varying vec3 v_p;
varying vec3 v_n;
varying vec4 v_w;
#ifdef MOUTH      // the pieces at the way in (CaveModel): out here the sun and moon fall on the rock too
varying float v_out;
varying float v_face;      // how far this is the Wall's own face, not yet the cave
varying float v_paint;
#include "res://art/shaders/include/wall_look.gdshaderinc"
#endif

#ifdef GATE      // the gates hewn into it (tools/cave/gates.py): the same rock, worked, with a name cut in it
uniform sampler2DArray carving : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 v_more;      // which picture, how deep in the dark of the passage
#endif

const float ROCK = 0.0;
const float PALE = 1.0;
const float FLOW = 2.0;
const float GRIT = 3.0;
const float RUBBLE = 4.0;
const float MOSSY = 5.0;

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	v_w = COLOR;
	LIGHT_IN
#ifdef MOUTH
	v_out = smoothstep(-313.0, -300.0, VERTEX.z);
#endif
#ifdef GATE
	v_more = UV2;
#endif
}

struct Skin { vec4 c; vec3 bump; float rough; float cav; };

// Walls: a plain lookup at a given level. This shader fills the screen, so
// every fetch counts; far off the relief is left out.
void lay(inout Skin s, float w, vec2 uv, float lod, float layer, vec3 ax, vec3 ay) {
	s.c += textureLod(surfaces, vec3(uv, layer), lod) * w;
	vec4 r = lod < 4.5 ? textureLod(relief, vec3(uv, layer), lod) : vec4(0.5, 0.5, 0.8, 0.7);
	vec2 t = r.xy * 2.0 - 1.0;
	s.bump += (ax * t.x + ay * t.y) * w;
	s.rough += r.z * w;
	s.cav += r.w * w;
}

Skin floor_of(vec2 uv, vec2 gx, vec2 gy, float layer) {
	vec4 r = textureGrad(relief, vec3(uv, layer), gx, gy);
	return Skin(textureGrad(ground, vec3(uv, layer), gx, gy), vec3(r.x * 2.0 - 1.0, 0.0, 1.0 - r.y * 2.0), r.z, r.w);
}

// One layer on the planes a point faces most.
// real: the way the surface truly faces (n is smoothed over ledges); a plane
// seen edge on is left out, it would only smear.
Skin wall(vec3 p, float lod, vec3 n, vec3 real, float layer, float size) {
	Skin s = Skin(vec4(0.0), vec3(0.0), 0.0, 0.0);
	vec3 w = pow(abs(n), vec3(8.0)) * smoothstep(0.15, 0.40, abs(real)) + 1e-4 * abs(real);
	w /= w.x + w.y + w.z;
	w = max(w - 0.18, 0.0);
	w /= w.x + w.y + w.z;
	p /= size; lod = max(lod - log2(size), 0.0);
	// Both sides run the same way round a corner. Without the turn one ran
	// backwards, and a hollow showed the same cracks mirrored left and right.
	vec2 turn = vec2(n.x < 0.0 ? 1.0 : -1.0, n.z < 0.0 ? -1.0 : 1.0);
	if (w.x > 0.0) lay(s, w.x, vec2(p.z * turn.x + 0.23, 0.31 - p.y), lod, layer, vec3(0, 0, turn.x), vec3(0, 1, 0));
	if (w.z > 0.0) lay(s, w.z, vec2(p.x * turn.y + 0.37, -p.y), lod, layer, vec3(turn.y, 0, 0), vec3(0, 1, 0));
	if (w.y > 0.0) lay(s, w.y, p.xz + 0.61, lod, layer, vec3(1, 0, 0), vec3(0, 0, -1));
	return s;
}

Skin blend(Skin a, Skin b, float t) {      // the higher stone shows first
	float h = clamp((b.c.a - a.c.a) * 0.6 + t * 2.0 - 0.5, 0.0, 1.0);
	t = mix(t, smoothstep(0.2, 0.8, h), 0.75) * step(0.004, t);
	return Skin(mix(a.c, b.c, t), mix(a.bump, b.bump, t), mix(a.rough, b.rough, t), mix(a.cav, b.cav, t));
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 dx = dFdx(v_p);
	vec3 dy = dFdy(v_p);
	vec3 real = normalize(cross(dx, dy) + n * 1e-9);
	float lod = log2(sqrt(length(dx) * length(dy)) * float(textureSize(surfaces, 0).x) + 1e-5);      // for 1 m
	vec4 big = textureLod(noise_tex, v_p.xz / 61.0 + v_p.y / 83.0, 1.0);
	vec4 mid = textureLod(noise_tex, v_p.zx / 17.0 + v_p.y / 11.0, 1.0);
	float fl = smoothstep(0.02, 0.6, v_w.g + (mid.r - 0.5) * 0.5 * step(0.02, v_w.g));
	// Loose ground lies only where it can: laid straight down, it smeared into
	// streaks on steep rock and stood up the walls as a brown patch.
	fl *= smoothstep(0.42, 0.70, n.y + (mid.b - 0.5) * 0.25) * smoothstep(0.30, 0.55, abs(real.y));
	Skin s;
	if (fl < 0.99) {
		float flow = smoothstep(0.35, 0.65, v_w.r + (mid.g - 0.5) * 0.35);
#ifdef GATE
		float was = flow * v_w.b;      // where it was dripstone, the worked stone keeps its colour
		flow *= 1.0 - 0.72 * smoothstep(0.35, 0.65, v_w.b + (mid.r - 0.5) * 0.4);      // (it still shows through in places: one stone)
#endif
		if (flow < 0.99) {
			s = wall(v_p, lod, n, real, ROCK, 4.6);
			float pale = smoothstep(0.50, 0.62, big.g + (mid.b - 0.5) * 0.3);
			if (pale > 0.01) s = blend(s, wall(v_p, lod, n, real, PALE, 3.7), pale);
			float moss = smoothstep(0.55, 0.75, big.b) * smoothstep(0.1, 0.7, n.y + 0.3) * v_w.a;
			if (moss > 0.02) s = blend(s, wall(v_p, lod, n, real, MOSSY, 2.9), moss);
		}
		if (flow > 0.01) {
			Skin f = wall(v_p, lod, n, real, FLOW, 3.4);
			if (flow < 0.99) s = blend(s, f, flow); else s = f;
		}
#ifdef GATE
		s.c.rgb *= mix(vec3(1.0), textureLod(surfaces, vec3(0.5, 0.5, FLOW), 10.0).rgb / textureLod(surfaces, vec3(0.5, 0.5, ROCK), 10.0).rgb, was * 0.8);
#endif
	}
	if (fl > 0.01) {
		Skin g = floor_of(v_p.xz / 2.7, dx.xz / 2.7, dy.xz / 2.7, GRIT);
		float loose = 0.85 * smoothstep(0.45, 0.85, mid.r + (big.r - 0.5) * 0.7 + 0.15) * (1.0 - v_w.b * 0.95);
		if (loose > 0.01) g = blend(g, floor_of(v_p.xz / 1.35, dx.xz / 1.35, dy.xz / 1.35, RUBBLE), loose);
		float bare = smoothstep(0.52, 0.62, big.b + (mid.g - 0.5) * 0.35) * (1.0 - v_w.b * 0.85);      // bedrock showing through
		if (bare > 0.01) g = blend(g, floor_of(v_p.xz / 4.1, dx.xz / 4.1, dy.xz / 4.1, ROCK), bare);
		g.c.rgb *= mix(vec3(1.0), vec3(1.30, 1.22, 1.10), v_w.b);      // feet have worn the way pale
		if (fl < 0.99) s = blend(s, g, fl); else s = g;
	}
	vec3 col = s.c.rgb * (0.72 + 0.56 * big.r) * mix(vec3(0.94, 0.98, 1.06), vec3(1.10, 0.99, 0.86), mid.b);
#ifdef MOUTH
	// Where it comes round the edge it is the Wall's rock: the same colours, grain, light and haze (wall_look).
	float face = smoothstep(-307.5, -301.5, v_p.z + (mid.b - 0.5) * 5.0 + (mid.r - 0.5) * 3.0) * (1.0 - fl);
	v_face = face;
#endif
#ifdef GATE
	vec4 cut = texture(carving, vec3(UV, round(v_more.x)));
	vec2 slope = (cut.rg * 2.0 - 1.0) * (1.0 - fl);
	s.bump = s.bump * 0.8 + (normalize(vec3(n.z, 0.0, -n.x) + 1e-5) * slope.x + vec3(0.0, slope.y, 0.0)) * 1.7;
	float hollow = mix(cut.b, 0.5, fl);
	float deep = 1.0 - smoothstep(0.14, 0.47, hollow);
	float facet = smoothstep(-0.30, 0.42, -slope.y + slope.x * 0.35);      // the candles stand below: of a cut, the wall that looks down has the light
	col *= mix(vec3(1.0), mix(vec3(0.21, 0.18, 0.15), vec3(1.0, 0.95, 0.88), facet), deep) * (1.0 + 0.55 * smoothstep(0.55, 0.9, hollow));      // dirt sits in every cut, edges are rubbed pale
	float dirty = cut.a * (1.0 - fl);
	col = mix(col, vec3(dot(col, vec3(0.4))) * vec3(0.62, 0.56, 0.50), 0.62 * dirty);
	s.cav *= mix(1.0, mix(0.6, 1.0, facet), deep);
#endif
	float wet = smoothstep(0.42, 0.80, v_w.a + (mid.g - 0.5) * 0.5) * (1.0 - v_w.b * fl * 0.7);
	col *= 1.0 - 0.38 * wet;
	vec3 fine = normalize(n + s.bump * mix(1.15, 0.8, wet));
	vec3 way = normalize(v_way);
	vec3 lit = baked(n, fine, way) * mix(0.35, 1.0, smoothstep(0.1, 0.62, s.cav));
	float gloss = mix(0.12 * (1.0 - s.rough), 0.85, wet);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz);
	float hot = pow(max(dot(reflect(-eye, fine), way), 0.0), mix(8.0, 48.0, gloss)) * gloss;
	float rim = pow(1.0 - max(dot(fine, eye), 0.0), 4.0) * gloss;
	// From the town the fissure is the blackest thing in the Wall. Fully lit it stood
	// there like a pale wedge leaning on the rock. Walking up, the light inside comes out.
	float from_town = 1.0 - smoothstep(-290.0, -262.0, CAMERA_POSITION_WORLD.z);
	col *= from_town;
	lit *= from_town;
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(fine, 0.0)).xyz);
	ROUGHNESS = mix(0.95, 0.35, wet);
	SPECULAR = 0.3 * from_town;
	EMISSION = col * lit + lit * (hot * 0.32 + rim * 0.2);
	// Its own fog (CaveModel): the scene's, but thin seen from outside, like the Wall's (wall_rock).
	FOG = vec4(fog.rgb, (1.0 - exp(-length(VERTEX) * fog.a)) * from_town);
	EMISSION *= 1.0 - 0.45 * smoothstep(-330.0, -300.0, v_p.z);      // no brighter at the mouth than the shade outside
#ifdef GATE
	float gloom = 1.0 - v_more.y;
	ALBEDO *= gloom;
	SPECULAR *= gloom;
	EMISSION *= gloom * gloom;
	FOG.a *= gloom;
#endif
#ifdef MOUTH
	AO = 0.0;                    // the cave has its light in its points; only the face takes the sky's
	AO_LIGHT_AFFECT = 0.0;
	v_paint = 0.5;
	if (face > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(v_p, 1.0)).xyz;
		WallLook r = wall_look(wp, normalize(mat3(MODEL_MATRIX) * n), v_p.y, vec4(0.268, 0.251, 0.272, clamp(0.45 + 0.3 * s.cav + 0.25 * (mid.g - 0.5), 0.0, 1.0)), length(VERTEX), CAMERA_POSITION_WORLD);
		// Round the edge it sinks into the dark, so that the way in stands as wide and black in the Wall as ever.
		// (It lies at the back of the great maw: tools/wall/carve_foot.py makes that as black.)
		float sink = mix(0.03, 0.0, smoothstep(20.0, 80.0, length(VERTEX)));
		r.albedo *= sink;
		r.emission *= sink;
		v_paint = r.paint;
		ALBEDO = mix(col, r.albedo, face);
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(fine, r.normal, face), 0.0)).xyz);
		EMISSION = mix(EMISSION, r.emission, face);
		AO = r.ao * face;
		ROUGHNESS = mix(ROUGHNESS, 0.75, face);
		SPECULAR = mix(SPECULAR, r.specular, face);
		r.fog.a *= 1.0 - smoothstep(-290.0, -262.0, CAMERA_POSITION_WORLD.z);      // as in wall_stone's dark
		FOG = mix(FOG, r.fog, face);
	}
#endif
}

#ifdef MOUTH
void light() {
	float to = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_out : 1.0);
	DIFFUSE_LIGHT += to * LIGHT_COLOR / PI * (1.0 - v_face);
	if (LIGHT_IS_DIRECTIONAL && v_face > 0.0) {      // the Wall's light (toon_lighting with TheWall.light_like_rock)
		float x = dot(NORMAL, LIGHT) - 0.05 + (v_paint - 0.5) * 0.04;
		float amount = max(smoothstep(-0.22, 0.22, x), smoothstep(-0.67, -0.23, x) * 0.5) * smoothstep(0.299, 0.701, ATTENUATION);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * (vec3(amount) + vec3(0.1070, 0.0891, 0.1559) * 0.26 * (1.0 - amount)) * v_face;
	}
}
#endif
