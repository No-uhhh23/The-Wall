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
uniform sampler2DArray keepers : filter_linear_mipmap_anisotropic;
uniform sampler2D runes : filter_linear_mipmap;      // the ward's (ward.webp): its outer band is cut into the rock itself
varying vec2 v_more;      // which picture (and behind the point how far it is to the ground, or from the ground to the wall), how deep in the dark of the passage
instance uniform float own = 0.0;      // each gate's runes begin elsewhere
instance uniform vec2 out_way = vec2(0.0, 1.0);      // which way the gate faces, x and z
instance uniform float warded = 0.0;      // the runes of its ward shine on the stone beside them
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
	vec3 w = pow(abs(n), vec3(8.0)) * smoothstep(0.34, 0.60, abs(real)) + 1e-4 * abs(real);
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

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	vec3 dx = dFdx(v_p);
	vec3 dy = dFdy(v_p);
	vec3 real = normalize(cross(dx, dy) + n * 1e-9);
	float lod = log2(sqrt(length(dx) * length(dy)) * float(textureSize(surfaces, 0).x) + 1e-5);      // for 1 m
	// Seen at a slant the grain is squeezed into lines along the edge, like combed fur: there only the broad stains are left.
	// And it is laid larger there: squeezed by the slant, it comes out the size it has elsewhere.
	float slant = smoothstep(0.42, 0.10, abs(dot(n, normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz))));
	float larger = smoothstep(0.66, 0.40, abs(dot(n, normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz))));
	lod += 0.7 * slant;
	vec4 big = textureLod(noise_tex, v_p.xz / 61.0 + v_p.y / 83.0, 2.0);
	vec4 mid = textureLod(noise_tex, v_p.zx / 17.0 + v_p.y / 11.0, 3.0);      // (soft: some slopes lie along this lookup, and its finer spots were drawn out there like combed fur)
	float fl = smoothstep(0.02, 0.6, v_w.g + (mid.r - 0.5) * 0.5 * step(0.02, v_w.g));
	// Loose ground lies only where it can: laid straight down, it smeared into
	// streaks on steep rock and stood up the walls as a brown patch.
	fl *= smoothstep(0.42, 0.70, n.y + (mid.b - 0.5) * 0.25) * smoothstep(0.30, 0.55, abs(real.y));
	Skin s;
#ifdef GATE
	vec2 ux = dFdx(UV), uy = dFdy(UV);      // which way the picture's right and its up lie on the stone
	float turned = sign(ux.x * uy.y - uy.x * ux.y + 1e-12);
	vec3 to_right = normalize((dx * uy.y - dy * ux.y) * turned + 1e-9);
	vec3 to_up = normalize((dx * uy.x - dy * ux.x) * turned + 1e-9);
	float area = abs(ux.x * uy.y - uy.x * ux.y) + 1e-12;
	vec2 pull = log2(vec2(length(dx * uy.y - dy * ux.y) / 4.0, length(dx * uy.x - dy * ux.x) / 3.5) / area + 1e-6);      // how far the lay of the passage is stretched there, in doublings
	float pulled = smoothstep(0.18, 0.50, max(abs(pull.x), abs(pull.y)) + 0.8 * abs(dot(to_right, to_up)));
#endif
	if (fl < 0.99) {
		float flow = smoothstep(0.35, 0.65, v_w.r + (mid.g - 0.5) * 0.35);
		// Round a gate only the plain broken stone, in the colours of what was there: the grain of the
		// dripstone and of the pale stone looks like bark next to worked rock.
		float hard = smoothstep(0.10, 0.60, v_w.b + (mid.r - 0.5) * 0.4 * step(0.01, v_w.b));
		float was = flow * hard;
		flow *= 1.0 - hard;
#ifdef GATE
		// In the passage the rock is laid round the way as one runs a hand along it: straight down or from the side it smeared in the vault.
		if (v_more.x > 19.5 && v_more.y < 0.9) {      // (but for the rock it ends at)
			const vec2 LAID = vec2(4.0, 3.5) / 4.1;
			s = floor_of(UV * LAID, ux * LAID, uy * LAID, ROCK);      // (sharp at a slant: most of it is seen along the wall)
			if (larger > 0.01) s = blend(s, floor_of(UV * LAID / 2.3 + 0.37, ux * LAID / 2.3, uy * LAID / 2.3, ROCK), larger);
			s.bump = to_right * s.bump.x - to_up * s.bump.z;
			// (where the way bends, or its end closes, the lay is pulled out of shape: there it is laid from the side again)
			if (pulled > 0.01) {
				Skin w = wall(v_p, lod, real, real, ROCK, 4.1);
				s = Skin(mix(s.c, w.c, pulled), mix(s.bump, w.bump, pulled), mix(s.rough, w.rough, pulled), mix(s.cav, w.cav, pulled));
			}
			s.c.rgb = mix(vec3(0.215, 0.172, 0.135), s.c.rgb, 0.92);      // (calmer than out on the face: seen along the wall it smeared)
			s.c.rgb *= 1.10;      // (as pale as the stone outside, which has the pale kind mixed in)
			flow = 1.0;
		} else
#endif
		if (flow < 0.99) {
			s = wall(v_p, lod, n, real, ROCK, larger < 0.99 ? 4.6 : 12.1);
			if (larger > 0.01 && larger < 0.99) s = blend(s, wall(v_p, lod, n, real, ROCK, 12.1), larger);
			float pale = smoothstep(0.50, 0.62, big.g + (mid.b - 0.5) * 0.3);
			bool plain = hard > 0.5;
			pale *= smoothstep(0.0, 0.3, abs(hard - 0.5));
			if (pale > 0.01) {
				Skin q = wall(plain ? v_p.zyx * vec3(1.0, 1.0, -1.0) + 1.7 : v_p, lod, plain ? n.zyx * vec3(1.0, 1.0, -1.0) : n, plain ? real.zyx : real, plain ? ROCK : PALE, plain ? 3.1 : 3.7);
				if (plain) {
					q.c.rgb *= textureLod(surfaces, vec3(0.5, 0.5, PALE), 10.0).rgb / textureLod(surfaces, vec3(0.5, 0.5, ROCK), 10.0).rgb;
					q.bump = q.bump.zyx * vec3(-1.0, 1.0, 1.0);
				}
				s = blend(s, q, pale);
			}
			float moss = smoothstep(0.55, 0.75, big.b) * smoothstep(0.1, 0.7, n.y + 0.3) * v_w.a;
			if (moss > 0.02) s = blend(s, wall(v_p, lod, n, real, MOSSY, 2.9), moss);
			if (was > 0.01) s.c.rgb *= mix(vec3(1.0), textureLod(surfaces, vec3(0.5, 0.5, FLOW), 10.0).rgb / textureLod(surfaces, vec3(0.5, 0.5, ROCK), 10.0).rgb, was * 0.8);
		}
#ifdef GATE
		if (v_more.x > 19.5 && v_more.y < 0.9) flow = 0.0;
#endif
		if (flow > 0.01) {
			// The dripstone's own picture is all long grain: drawn over the folds of a column it read as bark, or fur.
			// So it is broken stone too, in the dripstone's colours, which wash over it in broad stains.
			Skin f = wall(v_p, lod, n, real, ROCK, larger < 0.99 ? 5.3 : 13.7);
			if (larger > 0.01 && larger < 0.99) f = blend(f, wall(v_p, lod, n, real, ROCK, 13.7), larger);
			f.c.rgb *= mix(vec3(1.0), textureLod(surfaces, vec3(v_p.xz / 9.0 + v_p.y / 23.0, FLOW), 7.0).rgb / textureLod(surfaces, vec3(0.5, 0.5, ROCK), 10.0).rgb, 0.85);
			f.bump *= 0.75;
			if (flow < 0.99) s = blend(s, f, flow); else s = f;
		}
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
	// Toward its edge the cave takes on the grey and the gloom of the stones outside, by and by.
	float rim_of = smoothstep(-318.0, -302.0, v_p.z + (mid.b - 0.5) * 9.0) * (1.0 - fl);
	col = mix(col, dot(col, vec3(0.33)) * vec3(1.02, 1.0, 0.98), 0.8 * rim_of) * (1.0 - 0.58 * rim_of);
	face *= smoothstep(-282.0, -254.0, CAMERA_POSITION_WORLD.z);      // (only as seen from the town: who stands at the way in sees the cave's own rock, lit, right out to its edge)
	v_face = face;
#endif
#ifdef GATE
	float which = round(v_more.x);
	bool within = which > 19.5;
	bool between = fwidth(v_more.x) > 2.0 * length(fwidth(v_p));      // the one row of points between two pictures
	float near = between ? 2.5 : max(v_more.x - which, 0.0) * 6.25;      // metres from wall to ground, or from ground to wall
	vec4 cut = textureGrad(carving, vec3(UV, which), ux * (1.0 + 1.2 * slant), uy * (1.0 + 1.2 * slant));
	if (between || (!within && (abs(UV.x - 0.5) > 0.495 || UV.y < 0.005 || UV.y > 0.995))) cut = vec4(0.5, 0.5, 0.5, 0.4);      // (and past the picture's rim)
	// On the flanks of what stands out of the face the picture would be drawn out into stripes: there is only the rock.
	float flank = within ? 0.0 : smoothstep(0.9, 1.7, max(log2(length(dx * uy.y - dy * ux.y) / 10.24 / area + 1e-6), log2(length(dx * uy.x - dy * ux.x) / 8.96 / area + 1e-6)));
	vec2 from_keeper = vec2(abs(abs(UV.x - 0.5) * 10.24 - 3.28), 8.56 - UV.y * 8.96);
	cut = mix(cut, vec4(0.5, 0.5, 0.5, 0.5), flank);
	vec2 slope = (cut.rg * 2.0 - 1.0) * (1.0 - fl);
	// Who stands in the jambs (tools/cave/keepers.py). Their own points hold the shape; what is finer, eyes, fingers, folds, is in a picture of
	// the same figure, seen from the front: which way the stone looks there (RG), how hollow it lies (B), and how far out it is (A).
	bool figure = v_more.y < -0.5;
	float keeper = figure ? 1.0 : 0.0;
	float niche = 0.0;
	vec3 carved = n;
	if (!within && !between) {
		const int BARE[2] = {0x6112, 0x22102};      // (gates.BARE: jambs without a keeper, left and right, a bit a gate)
		int door = int(which), sd = UV.x > 0.5 ? 1 : 0;
		if (((BARE[sd] >> door) & 1) == 0) niche = smoothstep(0.62, 0.56, from_keeper.x) * smoothstep(0.20, 0.30, from_keeper.y) * smoothstep(3.66, 3.50, from_keeper.y) * (1.0 - fl);
		if (figure) {
			float out_of = max(-1.0 - v_more.y, 0.0) / 1.5;      // how far it stands out of the niche's ground there, in metres
			int kind = (door * 3 + door / 4 + sd * (door % 2)) % 4 + ((door * 7 / 3) % 2 == sd ? 4 : 0);
			float mirror = (door / 2 + sd) % 2 == 1 ? -1.0 : 1.0;
			vec2 at = vec2(((UV.x - 0.5) * 10.24 - (sd == 1 ? 3.28 : -3.28)) * mirror / 1.2 + 0.5, (3.25 - from_keeper.y + 0.35) / 3.4);
			vec2 per = vec2(mirror * 10.24 / 1.2, 8.96 / 3.4);
			vec4 f = textureGrad(keepers, vec3(at, float(kind)), dFdx(UV) * per, dFdy(UV) * per);
			vec2 flat_ = f.rg * 2.0 - 1.0;
			vec3 face_n = vec3(flat_.x * mirror, flat_.y, sqrt(max(1.0 - dot(flat_, flat_), 0.0)));
			vec3 to_side = vec3(out_way.y, 0.0, -out_way.x);
			vec3 outward = vec3(out_way.x, 0.0, out_way.y);
			// It holds where the stone is seen from the front and nothing stands before it.
			float whole = smoothstep(0.18, 0.45, dot(n, outward)) * smoothstep(0.045, 0.020, abs(f.a * 0.66 - 0.06 - out_of));
			carved = normalize(mix(n, to_side * (face_n.x + slope.x * 0.9) + vec3(0.0, face_n.y + slope.y * 0.9, 0.0) + outward * face_n.z, whole));
			float fold = mix(0.5, min(f.b, mix(0.62, max(cut.b, 0.36), step(cut.b, 0.45))), whole);
			cut = vec4(0.5, 0.5, mix(0.62, fold, 0.9), 0.35);
			slope = vec2(0.0);
			float slab = smoothstep(0.42, 0.34, from_keeper.y);      // what they stand on was never more than roughly squared
			vec4 worn = textureLod(noise_tex, vec2(UV.x * 10.24 / 3.1 + float(door) * 0.37, UV.y * 8.96 / 4.7 + float(sd) * 0.5), 1.0);
			vec4 runs = textureLod(noise_tex, vec2(UV.x * 10.24 / 3.3 + float(door) * 0.21, UV.y * 8.96 / 11.0 + 0.3 * float(sd)), 1.5);
			vec4 pore = textureGrad(surfaces, vec3(UV * vec2(10.24, 8.96) / 1.7 + vec2(float(door) * 0.31, 0.0), ROCK), ux * vec2(10.24, 8.96) / 1.7, uy * vec2(10.24, 8.96) / 1.7);
			s.bump *= mix(0.30, 1.0, slab);
			// The cave's own stone, a little paler where the chisel was; soot and dirt have stayed in the folds, knees, noses and hands are rubbed light, and damp comes up from the feet.
			vec3 old = mix(vec3(0.225, 0.183, 0.140), vec3(0.170, 0.142, 0.118), smoothstep(0.42, 0.62, worn.r)) * (0.62 + 0.72 * mix(s.c.a, pore.a, 0.6)) * (0.75 + 0.85 * dot(pore.rgb, vec3(1.1)));
			col = mix(col, old, 0.72 * (1.0 - 0.75 * slab));
			col *= 1.0 - 0.45 * smoothstep(0.50, 0.68, runs.g) * smoothstep(0.9, 1.6, from_keeper.y + worn.b) * (1.0 - slab);      // where water has run down them
			col = mix(col, vec3(0.30, 0.27, 0.225) * (0.5 + pore.a), 0.45 * smoothstep(0.60, 0.74, runs.b) * (1.0 - slab));      // and left its lime
			col *= mix(0.16, 1.0, smoothstep(0.30, 0.61, fold)) * (1.0 + 0.55 * smoothstep(0.62, 0.78, fold));
			col *= mix(0.34, 1.34, smoothstep(0.0, 0.96, dot(carved, normalize(to_side * (sd == 1 ? -0.62 : 0.62) + vec3(0.0, 0.50, 0.0) + outward * 0.52))));      // (the light in the cave comes from everywhere and would leave a face blank: the way's own glow models it)
			col *= mix(0.34, 1.0, smoothstep(0.00, 0.20, out_of)) * mix(0.50, 1.0, smoothstep(0.30, 0.95, from_keeper.y + (mid.g - 0.5) * 0.5));
			col = mix(col, vec3(0.105, 0.112, 0.062) * (0.6 + s.c.a), 0.55 * smoothstep(0.52, 0.72, big.g * 0.4 + mid.b * 0.6 + 0.20 * max(n.y, 0.0)) * smoothstep(0.1, 0.5, n.y + 0.25) * (1.0 - 0.6 * slab));      // lichen on what looks up
		} else if (niche > 0.0) {
			s.bump *= 1.0 - 0.3 * niche;
			cut = mix(cut, vec4(0.5, 0.5, 0.5, 0.45), niche);
			slope *= 1.0 - niche;
			col *= mix(1.0, 0.42, niche);      // dark gathers behind them: so their shape reads from afar
		}
	}
	// Close by, the rock's own grain once more and finer: what stands a step away isn't a blur.
	float close = smoothstep(7.0, 2.0, length(VERTEX)) * (1.0 - fl);
	if (close > 0.0 && !between) {
		vec4 grain = texture(relief, vec3(UV * (within ? vec2(4.0, 3.5) : vec2(10.24, 8.96)) / 1.1, ROCK));
		slope += (grain.rg * 2.0 - 1.0) * 0.55 * close * (1.0 - slant) * (1.0 - 0.75 * keeper) * (1.0 - (within ? pulled : flank));
		s.cav *= mix(1.0, 0.55 + 0.75 * grain.a, close);
	}
	vec3 along = normalize(vec3(n.z, 0.0, -n.x) + 1e-5);
	if (within) s.bump = s.bump * 1.25 + (to_right * slope.x + to_up * slope.y) * 2.3 * (1.0 - pulled);
	else s.bump = s.bump * 0.8 + (along * slope.x + vec3(0.0, slope.y, 0.0)) * 1.7;
	// Metres from the foot of the wall, and out from the edge of the way (the measures of tools/cave/gates.py).
	vec2 on = vec2(abs(UV.x - 0.5) * 10.24, 8.56 - UV.y * 8.96);
	float edge = (on.y < 3.7 ? on.x : length(on - vec2(0.0, 3.7))) - 2.3;
	// The band that bears the name was dressed smoother than the rest and has been wiped clean: the letters stand on even, paler stone.
	float name_band = within || between ? 0.0 : smoothstep(0.30, 0.42, edge) * smoothstep(1.72, 1.50, edge) * smoothstep(3.0, 3.9, on.y) * (1.0 - fl);
	col = mix(col, vec3(0.265, 0.222, 0.175) * (0.45 + 0.9 * s.c.a), 0.42 * name_band);
	s.bump *= 1.0 - 0.15 * name_band;
	cut.a *= 1.0 - 0.5 * name_band;
	if (within) col *= 1.0 - 0.50 * smoothstep(0.44, 0.10, abs(UV.x * 4.0 + 1.74) + (mid.g - 0.5) * 0.6) * (1.0 - fl) * smoothstep(0.25, 0.6, mid.r);      // the inner arch's front, black with the soot of old offerings
	float hollow = mix(cut.b, 0.5, fl);
	float deep = 1.0 - smoothstep(0.14, 0.47, hollow);
	float facet = smoothstep(-0.30, 0.42, -slope.y + slope.x * 0.35);      // the candles stand below: of a cut, the wall that looks down has the light
	col *= mix(vec3(1.0), mix(mix(vec3(0.25, 0.215, 0.18), vec3(0.50, 0.44, 0.37), smoothstep(0.35, 0.75, big.g + (mid.g - 0.5) * 0.9)), vec3(1.15, 1.09, 1.0), facet), deep) * (1.0 + 0.55 * smoothstep(0.6, 1.0, hollow) * (within ? 0.5 : 1.0));      // dirt sits in every cut, edges are rubbed pale
	float dirty = cut.a * (1.0 - fl);
	col = mix(col, vec3(dot(col, vec3(0.4))) * vec3(0.62, 0.56, 0.50), 0.62 * dirty);
	s.cav *= mix(1.0, mix(0.6, 1.0, facet), deep);
	col *= 1.0 + 0.40 * (within ? 0.0 : smoothstep(0.42, 0.05, abs(edge - 0.08))) * smoothstep(0.35, 0.65, mid.b * 0.5 + s.cav * 0.6) * (1.0 - fl);      // hands and packs have rubbed the edge
	// Soil creeps up the foot of the wall, unevenly, lies in its hollows, and it is dark where they meet.
	float soil = smoothstep(0.75, 0.05, near + (mid.r - 0.5) * 0.9 + (mid.g - 0.5) * 0.5 - (0.5 - s.cav) * 0.5) * (1.0 - fl);
	if (soil > 0.01) {
		Skin g = wall(v_p, lod, n, real, GRIT, 2.7);
		soil *= smoothstep(0.1, 0.6, soil + (g.c.a - s.c.a) * 0.5);
		col = mix(col, g.c.rgb * (0.72 + 0.56 * big.r), soil);
		s.bump = mix(s.bump, g.bump, soil);
		s.cav = mix(s.cav, g.cav, soil);
	}
	s.cav *= mix(1.0, 0.5, smoothstep(0.16, 0.0, near + (mid.b - 0.5) * 0.1));
#endif
	float wet = smoothstep(0.42, 0.80, v_w.a + (mid.g - 0.5) * 0.5) * (1.0 - v_w.b * fl * 0.7);
#ifdef GATE
	if (figure) wet *= 0.35;
#endif
	col *= 1.0 - 0.38 * wet;
#ifdef GATE
	vec3 fine = normalize(carved + s.bump * mix(1.15, 0.8, wet));
#else
	vec3 fine = normalize(n + s.bump * mix(1.15, 0.8, wet));
#endif
	vec3 way = normalize(v_way);
	vec3 lit = baked(n, fine, way) * mix(0.35, 1.0, smoothstep(0.1, 0.62, s.cav));
	float gloss = mix(0.12 * (1.0 - s.rough), 0.85, wet);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz);
	float hot = pow(max(dot(reflect(-eye, fine), way), 0.0), mix(8.0, 48.0, gloss)) * gloss;
	float rim = pow(1.0 - max(dot(fine, eye), 0.0), 4.0) * gloss;
	// From the town the fissure is the blackest thing in the Wall. Fully lit it stood
	// there like a pale wedge leaning on the rock. Walking up, the light inside comes out.
	float from_town = 1.0 - smoothstep(-282.0, -254.0, CAMERA_POSITION_WORLD.z);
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
	float dusk = max(v_more.y, 0.0) * 0.80;      // never quite black: a last of the rock
	float gloom = 1.0 - dusk;
	EMISSION *= mix(figure ? 0.95 : 0.42, figure ? 1.25 : 1.12, smoothstep(0.12, 0.75, v_open));      // under every ledge of the arch the dark gathers
	ALBEDO *= gloom;
	SPECULAR *= gloom;
	if (within) EMISSION *= mix(1.0, 0.16, smoothstep(-1.6, -7.5, UV.x * 4.0));      // the further in, the less comes back
	EMISSION *= gloom * (1.0 + 1.1 * smoothstep(0.0, 0.35, dusk));      // (one's eyes get used to it: it fades slowly)
	EMISSION += col * vec3(0.20, 0.135, 0.085) * smoothstep(0.0, 0.25, dusk) * (1.0 - smoothstep(0.25, 1.0, dusk));      // candle light that has gone from wall to wall: the last of the rock one makes out
	EMISSION += vec3(0.0070, 0.0052, 0.0038) * smoothstep(0.35, 1.0, dusk);      // dusk, not a hole
	// The ward hangs 1.6 m in: its worn runes, on the front of the inner arch, light the stone there, faintly.
	EMISSION += col * vec3(0.80, 0.56, 0.32) * (2.4 * warded * gloom * (within ? exp(-abs(UV.x * 4.0 + 1.6) * 1.0) : 0.0)) * mix(0.4, 1.0, s.cav);
	FOG.a *= gloom;
	if (within && fl < 0.5 && abs(UV.x * 4.0 + 1.74) < 0.25) {
		float way_ = UV.y * 3.5;
		float q = mix(0.685, 1.0, (UV.x * 4.0 + 1.74) / 0.50 + 0.5);
		float turned_ = way_ / 16.63 * TAU * 2.0 + own * TAU;
		vec2 m = textureLod(runes, vec2(sin(turned_), -cos(turned_)) * q * 0.5 + 0.5, max(lod - log2(float(textureSize(surfaces, 0).x) / 158.0), 0.0)).rg;
		vec2 round_it = textureLod(runes, vec2(sin(turned_), -cos(turned_)) * q * 0.5 + 0.5, max(lod - log2(float(textureSize(surfaces, 0).x) / 158.0), 0.0) + 2.2).rg;
		float staves = smoothstep(0.715, 0.74, q) * smoothstep(0.925, 0.90, q);      // the staves before the lines that frame them
		// Cut deep: dark lips, and the light only at the bottom. Whole stretches are dead or have been knocked off.
		float gone = smoothstep(0.66, 0.50, textureLod(noise_tex, vec2(way_ / 5.3 + own * 3.0, own), 1.0).b + (mid.g - 0.5) * 0.3);
		float live = smoothstep(0.34, 0.66, textureLod(noise_tex, vec2(way_ / 7.0 + own, TIME * 0.006), 0.0).g) * (0.8 + 0.2 * sin(TIME * 0.7 + way_));
		float worn_off = mix(0.25, 1.0, gone) * staves;
		EMISSION *= 1.0 - 0.72 * smoothstep(0.04, 0.34, round_it.r) * mix(0.35, 1.0, gone) * mix(0.25 * gone, 1.0, staves);
		float ember = smoothstep(0.25, 1.0, m.r);
		EMISSION += (vec3(1.0, 0.68, 0.34) * ember * (0.30 + 2.7 * live) + vec3(0.80, 0.46, 0.20) * round_it.r * (0.10 + 0.55 * live)) * worn_off * warded * (1.0 + 3.0 * smoothstep(3.5, 9.0, length(VERTEX)));      // (from afar the thin cuts would be lost)
	}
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
		r.fog.a *= 1.0 - smoothstep(-282.0, -254.0, CAMERA_POSITION_WORLD.z);      // as in wall_stone's dark
		FOG = mix(FOG, r.fog, face);
	}
#endif
}      // FIRST_PASS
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
