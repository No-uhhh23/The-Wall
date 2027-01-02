shader_type spatial;
// The Wall: giant things carved or forged long ago (beyond_monuments.gd):
// the Sunken Colossus and its sword, the Ember Forge's anvil and hammer.
// Stone: wind-cut beds, cracks, dust lying on every ledge. Iron (metal = 1):
// forge scale, rust in the hollows, bright worn edges.
// COLOR.r = openness (0 in a crease, 1 on an edge).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.70, 0.47, 0.31);
uniform vec3 band : source_color = vec3(0.50, 0.28, 0.18);     // the other beds; rust on iron
uniform vec3 deep : source_color = vec3(0.17, 0.10, 0.08);     // creases
uniform vec3 dust : source_color = vec3(0.80, 0.60, 0.40);     // sand, ash or snow
uniform float dust_amount : hint_range(0.0, 1.0) = 0.6;
uniform float buried = 2.5;       // metres of dust climbing up from the ground
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float bed_size = 1.6;     // metres
uniform float heat : hint_range(0.0, 1.0) = 0.0;               // coals' light caught in the lowest creases
uniform float lichen : hint_range(0.0, 1.0) = 0.0;            // pale and rust-coloured crusts on old stone
uniform float cracked : hint_range(0.0, 1.0) = 1.0;             // the wide dark cracks
uniform float form : hint_range(0.0, 1.0) = 0.0;               // a soft light from the open side, for what always stands with its back to the sun
uniform float weathered : hint_range(0.0, 1.0) = 0.0;         // seen from afar and huge: rain streaks, chiselled folds, detail that lasts further
uniform float embers : hint_range(0.0, 1.0) = 0.0;            // burnt through: fire still lives in the cracks of the crust
uniform float taper : hint_range(0.0, 1.0) = 0.0;             // a blade: slimmer toward the ground, a dark fuller, bright ground edges (giant_sword's own metres)
uniform float tears : hint_range(0.0, 1.0) = 0.0;             // the Weeper (her own units, 2 tall, front -z): wet where the light runs, moss in the damp
uniform float cliff : hint_range(0.0, 1.0) = 0.0;             // living rock: level beds with ledges, moss on them, and here and there somebody's window
uniform float molten : hint_range(0.0, 1.0) = 0.0;           // the smith king (his own units, front -z): his beard is running metal
uniform float knoll : hint_range(0.0, 1.0) = 0.0;            // the sleeper: where COLOR.r is full it is the hill he lies on, grown with grass
uniform float breath : hint_range(0.0, 1.0) = 0.0;           // the sleeper (own units): the breast rises and falls
uniform float bark : hint_range(0.0, 1.0) = 0.0;              // grown, not hewn: furrows along the limbs
uniform float carved : hint_range(0.0, 1.0) = 0.0;            // dark in the depth of every fold, as on the Weeper
uniform bool crown = false;       // the giant head's gilded crown and its gem (model space)

// Real rock (photo scans, the cave's own: tools/cave/textures.py) over it at two sizes: great fractures to be seen from afar, grain for close by.
uniform float rock : hint_range(0.0, 1.0) = 0.0;
uniform sampler2DArray rock_paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rock_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rim_light = vec3(0.0);       // what shines round its edge from the air behind it (gate_sights.gd RIM)
uniform float sound : hint_range(0.0, 1.0) = 0.0;          // 1: its stone has hardly split
uniform vec4 face_at = vec4(0.0);           // where his face is (his own units), and its radius
uniform float fevered = 0.0;      // the forge king: hammered by hand, and what boils in him shows through the splits of his skin
uniform vec4 face_in_light = vec4(0.0);    // the same for the others: the light gathers there and the rest falls back
uniform vec3 edge_light = vec3(0.0);      // the low light behind it, caught along the edge that is turned to it: this is what parts a giant from the sky
uniform vec3 shade_tint = vec3(0.20, 0.24, 0.34);      // its dark side and its bright one
uniform vec3 light_tint = vec3(1.42, 1.30, 1.14);
uniform vec4 haze = vec4(0.0);             // the land's air, lying over its far parts and about its feet
uniform vec3 key = vec3(0.0);              // a giant before a gate: the one great light it stands in comes from here; its other side falls dark
uniform vec3 drifted = vec3(-9000.0, 1.0, 0.0);    // the land has blown up against its foot: to this height in the world, this many metres of it, and how the ground climbs along its own z
uniform float hour = 1.0;                 // how much of that there is
uniform float tint : hint_range(0.0, 1.0) = 1.0;            // how much of the rock's blotches show; its relief always does
uniform float eroded : hint_range(0.0, 1.0) = 0.0;          // sandstone the wind has cut: hard beds stand out, a shadow under each
uniform vec2 rock_size = vec2(21.0, 4.3);       // metres to a square: the great one, the fine one

varying vec3 v_mn;
varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_m;
varying vec3 v_o;
varying float v_ground;

void vertex() {
	if (tears > 0.0 && IN_SHADOW_PASS) {
		VERTEX -= NORMAL * 0.006;      // she casts a slightly leaner shadow, or its coarse edge breaks the light along her folds into specks
	}
	if (breath > 0.0) {
		vec3 from = (VERTEX - vec3(-0.30, 0.24, 0.05)) / vec3(0.26, 0.20, 0.22);
		VERTEX += vec3(0.0, 0.016, -0.010) * breath * exp(-dot(from, from)) * (0.5 + 0.5 * sin(TIME * 0.75));
	}
	VERTEX.x *= 1.0 - taper * 0.42 * (1.0 - smoothstep(0.0, 1.6, VERTEX.y));
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_m = VERTEX;
	v_mn = NORMAL;
	v_o = VERTEX * length(MODEL_MATRIX[0].xyz);
	v_ground = MODEL_MATRIX[3].y;      // (each one of a MultiMesh for itself: the node may lie anywhere)
}

float tri(vec3 p, vec3 w) {
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

// One size of it. Returns its shade (1 on the whole), and adds its lean, in the sculpt's own axes.
vec3 rock_at(vec3 p, vec3 dx, vec3 dy, vec3 b, float layer, vec3 mean, float deep_, inout vec3 lean) {
	vec3 c = vec3(0.0);
	if (b.x > 0.02) {
		c += textureGrad(rock_paint, vec3(p.zy, layer), dx.zy, dy.zy).rgb * b.x;
		vec2 r = (textureGrad(rock_relief, vec3(p.zy, layer), dx.zy, dy.zy).xy - 0.5) * vec2(2.0, -2.0);
		lean += vec3(0.0, r.y, r.x) * b.x * deep_;
	}
	if (b.y > 0.02) {
		c += textureGrad(rock_paint, vec3(p.xz, layer), dx.xz, dy.xz).rgb * b.y;
		vec2 r = (textureGrad(rock_relief, vec3(p.xz, layer), dx.xz, dy.xz).xy - 0.5) * vec2(2.0, -2.0);
		lean += vec3(r.x, 0.0, r.y) * b.y * deep_;
	}
	if (b.z > 0.02) {
		c += textureGrad(rock_paint, vec3(p.xy, layer), dx.xy, dy.xy).rgb * b.z;
		vec2 r = (textureGrad(rock_relief, vec3(p.xy, layer), dx.xy, dy.xy).xy - 0.5) * vec2(2.0, -2.0);
		lean += vec3(r.x, r.y, 0.0) * b.z * deep_;
	}
	return clamp(c / (max(b.x + b.y + b.z, 0.01) * mean), vec3(0.22), vec3(2.0));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float metal_ = knoll > 0.0 ? metal * (1.0 - step(0.95, COLOR.r)) : metal;      // (the hill a man in iron lies on is not iron)
	vec3 n = normalize(v_n);
	vec3 w = abs(n);
	w *= w;
	w /= w.x + w.y + w.z;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(mix(30.0, 60.0, weathered), mix(90.0, 190.0, weathered), dist);
	float giant = step(0.01, dot(key, key));
	near = mix(near, 1.0 - smoothstep(150.0, 420.0, dist), giant);
	// What is finer than a few pixels is left out: up on a giant it only broke her face up into blocks.
	float px = max(length(dFdx(v_o)), length(dFdy(v_o))) / (1.0 + 1.3 * cliff);
	float see_fine = smoothstep(0.070, 0.020, px);      // details of 0.2 m
	float see_cut = smoothstep(0.20, 0.050, px);        // of 0.6 m
	float see_mid = smoothstep(0.45, 0.12, px);         // of 1.2 m
	float broad = tri(v_o * 0.17, w);
	float mid = mix(tri(v_o * 0.06 + 4.0, w), tri(v_o * 0.8 + 4.0, w), see_mid);
	float fine = near * see_fine > 0.0 ? mix(0.5, tri(v_o * 5.0, w), see_fine) : 0.5;
	float grit = near * see_fine > 0.0 ? mix(0.5, tri(v_o * 17.0, w), smoothstep(0.020, 0.006, px)) : 0.5;
	float cav = COLOR.r;
	float line = abs(tri(v_o * vec3(0.5, 0.22, 0.5) + 20.0 + fine * 0.05, w) - 0.5);
	float chisel = weathered > 0.0 ? mix(0.35, abs(tri(v_o * vec3(1.7, 0.5, 1.7) + 7.0, w) - 0.5) * 2.0, see_cut) : 0.0;
	float crack = (1.0 - smoothstep(0.0, 0.022, line)) * smoothstep(0.45, 0.62, broad) * cracked;

	// Stone: soft and hard beds, lying level however the piece leans.
	float by = v_w.y / bed_size + (broad - 0.5) * 2.6 + (mid - 0.5) * 0.5;
	float beds = smoothstep(0.35, 0.65, sn_noise(vec2(by * 1.1, 3.7)) * 0.7 + sn_noise(vec2(by * 3.1, 9.1)) * 0.3);
	beds = mix(0.5, beds, smoothstep(0.60, 0.15, px / bed_size));      // beds thinner than a pixel wove a sackcloth over far things
	vec3 c = mix(base, band, beds * 0.55);
	c *= 0.78 + 0.34 * mid + (fine - 0.5) * 0.16 + (grit - 0.5) * 0.10;
	// Iron: dark scale, blotched with rust where water sits.
	float rust = smoothstep(0.46, 0.72, broad * 0.45 + mid * 0.35 + fine * 0.15 + (1.0 - cav) * 0.35);
	vec3 iron = mix(base * (0.75 + 0.4 * mid + (fine - 0.5) * 0.25), band * (0.65 + 0.7 * fine), rust);
	float edge = smoothstep(0.72, 0.98, cav + (fine - 0.5) * 0.25) * (1.0 - rust * 0.8);
	iron = mix(iron, base * 2.6 + 0.04, edge * 0.45);
	c = mix(c, iron, metal_);
	float shine = metal_ * (1.0 - rust) * 0.85;
	float rough = mix(0.9, mix(0.50, 0.90, rust), metal_);
	if (knoll > 0.0) {      // the knight's harness: worn gilding on every raised border of the plates, tarnish in the joints
		// Blue-grey steel, and the rust has run down it in streaks from the joints, not in spots.
		float round_ = atan(v_m.x + 0.37, v_m.z) * 0.30 + (v_m.x + v_m.z) * 0.55;
		float ran = sn_noise(vec2(round_ * 62.0, v_m.y * 3.4)) * 0.55 + sn_noise(vec2(round_ * 150.0 + 7.0, v_m.y * 8.0)) * 0.25 + broad * 0.20;
		float streak = smoothstep(0.44, 0.58, ran + (0.55 - cav) * 0.45) * smoothstep(1.0, 0.55, w.y);
		rust = streak;
		edge = smoothstep(0.62, 0.90, cav);
		vec3 steel = mix(vec3(0.022, 0.030, 0.046), vec3(0.105, 0.148, 0.230), smoothstep(0.20, 0.95, cav)) * (0.84 + 0.20 * mid + 0.12 * fine);
		c = mix(c, mix(steel, mix(vec3(0.115, 0.045, 0.020), vec3(0.235, 0.100, 0.040), fine * 0.5 + mid * 0.5), streak * 0.78), metal_);
		shine = metal_ * (0.75 - 0.6 * streak);
		rough = mix(rough, mix(0.42, 0.88, streak), metal_);
		float keeps = smoothstep(0.66, 0.40, rust + 0.3 * (mid - 0.5)) * metal_;
		float gilt = smoothstep(0.55, 0.85, edge) * smoothstep(0.50, 0.62, sn_noise(v_m.xy * 9.0 + v_m.z * 7.0) * 0.6 + fine * 0.4) * keeps;
		c = mix(c, vec3(0.62, 0.43, 0.15), gilt * 0.7);
		shine = mix(shine, 0.8, gilt);
		rough = mix(rough, 0.42, gilt);
		// Across each plate runs an engraved border: two cords wound round each other between two raised lines, gilt where it lasted.
		float along_ = mix(v_m.x, v_m.z, step(w.z, w.x));
		float at_b = (fract(v_m.y * 6.3 + 0.10 * sin(along_ * 9.0) + 0.2) - 0.5) * 11.0;      // -1..1 across the border
		float in_b = smoothstep(1.25, 1.10, abs(at_b)) * see_mid * metal_ * (1.0 - smoothstep(0.55, 0.9, w.y));
		float wave_ = 0.62 * sin(along_ * 165.0);
		float cords = smoothstep(0.34, 0.14, min(abs(at_b - wave_), abs(at_b + wave_)));
		float lines_ = smoothstep(0.16, 0.06, abs(abs(at_b) - 1.02));
		float worn_ = smoothstep(0.62, 0.35, rust * 0.7 + 0.3 * mid);
		c = mix(c, mix(c * 0.28, mix(c * 1.7 + 0.03, vec3(0.62, 0.42, 0.14), 0.85 * worn_), max(cords, lines_)), in_b * 0.9);
		rough = mix(rough, mix(0.75, 0.38, max(cords, lines_)), in_b);
		c *= mix(1.0, smoothstep(0.10, 0.80, cav) * 0.85 + 0.15, metal_);
	}

	if (crown) {
		// Same shapes as giant_head() in tools/sculpt/monuments.py (its Z is -z here).
		float z = -v_m.z;
		float r = length(vec2(v_m.x / 0.83, (z + 0.13) / 0.97));
		float y = v_m.y - 0.06 * cos(atan(v_m.x, z + 0.13)) - 0.74;
		float gold = smoothstep(0.945, 0.965, r) * smoothstep(-0.055, -0.035, y);
		float left = gold * smoothstep(0.42, 0.70, cav + (mid - 0.5) * 1.2) * 0.8;   // gilding rubbed off in places
		c = mix(c, vec3(0.46, 0.34, 0.17) * (0.7 + 0.5 * mid), left);
		shine = mix(shine, 0.6, left);
		rough = mix(rough, 0.40 + 0.25 * fine, left);
		float gem = 1.0 - smoothstep(0.112, 0.122, length(vec3(v_m.x, (y - 0.17) / 1.3, z - 0.93)));
		c = mix(c, vec3(0.10, 0.13, 0.17), gem);
		shine *= 1.0 - gem;
		rough = mix(rough, 0.12, gem);
		EMISSION = vec3(0.36, 0.44, 0.52) * gem * (0.06 + 0.5 * pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0));
	}

	if (lichen > 0.0) {
		// Round patches with a paler rim, thickest on what looks up and out.
		float where = broad * 0.6 + mid * 0.4 + n.y * 0.10 + cav * 0.12;
		float patch_ = smoothstep(0.62, 0.66, where + (fine - 0.5) * 0.16) * lichen;
		float rim = patch_ * (1.0 - smoothstep(0.66, 0.72, where + (fine - 0.5) * 0.16));
		vec3 crust = mix(vec3(0.42, 0.44, 0.34), vec3(0.46, 0.30, 0.10), smoothstep(0.52, 0.60, sn_noise(v_w.xz * 1.3 + v_w.y)));
		c = mix(c, crust * (0.75 + 0.5 * grit), patch_ * 0.75);
		c = mix(c, vec3(0.62, 0.62, 0.54), rim * 0.5);
	}
	if (weathered > 0.0) {
		// Rain has run down it for an age: dark streaks under every ledge, pale where it washed clean.
		float run = mix(sn_noise(vec2((v_o.x + v_o.z * 0.8) * 0.12, v_w.y * 0.012)), sn_noise(vec2((v_o.x + v_o.z * 0.8) * 1.9, v_w.y * 0.09)), see_cut) * 0.65 + mix(0.5, sn_noise(vec2((v_o.x - v_o.z) * 5.3, v_w.y * 0.16)), see_fine) * 0.35;
		c *= mix(1.0, mix(0.70, 1.15, smoothstep(0.30, 0.68, run)), weathered * (1.0 - abs(n.y)));
		c *= mix(1.0, 0.86 + 0.26 * chisel, weathered);
		c *= mix(1.0, smoothstep(0.05, 0.75, cav) * 0.75 + 0.42, weathered);
	}
	if (taper > 0.0 && v_m.y < 1.70) {
		float half_ = 0.245 * (1.0 - 0.42 * taper * (1.0 - smoothstep(0.0, 1.6, v_m.y)));
		float out_ = abs(v_m.x) / half_;
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.16, 0.30, out_));
		float keen = smoothstep(0.74, 0.86, out_ + (fine - 0.5) * 0.10);
		c = mix(c, vec3(0.62, 0.70, 0.80), keen * 0.75);
		shine = mix(shine, 0.7, keen);
		rough = mix(rough, 0.34, keen);
	}
	float joint_ = 0.0;
	if (tears > 0.0) {
		float up_ = v_m.y;
		float strand = sn_noise(vec2(v_m.x * 34.0 + 2.0 * sn_noise(vec2(up_ * 3.0, v_m.x * 6.0)), up_ * 1.1));
		float under = smoothstep(1.20, 1.10, up_) * smoothstep(0.15, 0.03, abs(v_m.x - 0.055) - 0.06 * (1.2 - up_));      // below her heart
		float cheek = smoothstep(0.016, 0.005, abs(abs(v_m.x - 0.0465) - 0.036)) * smoothstep(1.684, 1.669, up_) * smoothstep(1.535, 1.575, up_);
		float front = smoothstep(0.1, -0.05, v_m.z);
		float soaked = clamp(under * smoothstep(0.30, 0.62, strand) + cheek, 0.0, 1.0) * front * tears;
		c *= mix(1.0, 0.30, soaked);
		rough = mix(rough, 0.28, soaked);
		float streak = smoothstep(0.55, 0.80, sn_noise(vec2((v_m.x + v_m.z * 0.7) * 21.0, up_ * 0.9 + 5.0)));      // soot-dark runs over shoulders and sleeves
		c *= mix(1.0, 0.45, streak * smoothstep(1.70, 1.45, up_) * tears);
		float damp = smoothstep(0.55, 0.05, up_ + (mid - 0.5) * 0.35) + smoothstep(0.45, 0.8, n.y) * smoothstep(0.50, 0.62, broad * 0.5 + mid * 0.5);
		// She was built, block on block: level joints, the upright ones staggered, their edges bitten. None on her face or hands.
		float bare = max(smoothstep(1.40, 1.50, up_), smoothstep(-0.24, -0.30, v_m.z) * smoothstep(0.86, 0.94, up_));
		float turn_ = atan(v_m.x, -v_m.z - 0.02) * 0.30;
		float row = up_ / 0.105 + (mid - 0.5) * 0.10;
		float lay = abs(fract(row) - 0.5);
		float post = abs(fract(turn_ / 0.17 + floor(row) * 0.37 + (mid - 0.5) * 0.12) - 0.5);
		float bite = 0.6 + 1.6 * smoothstep(0.45, 0.8, broad * 0.4 + fine * 0.6);
		joint_ = max(smoothstep(0.5 - 0.050 * bite, 0.5, lay), smoothstep(0.5 - 0.030 * bite, 0.5, post)) * (1.0 - bare) * tears;
		joint_ *= smoothstep(0.50, 0.70, sn_noise(vec2(turn_ * 7.0 + 3.0, up_ * 5.5)) * 0.7 + broad * 0.3);      // most have worn shut; here and there they gape
		c *= 1.0 - joint_ * 0.40;
		c *= mix(1.0, 0.80 + 0.40 * sn_noise(vec2(floor(row) * 3.7, floor(turn_ / 0.17 + floor(row) * 0.37) * 5.3)), (1.0 - bare) * tears * 0.7);      // no two blocks alike
		c = mix(c, mix(vec3(0.055, 0.08, 0.055), vec3(0.15, 0.19, 0.10), fine), clamp(damp, 0.0, 1.0) * smoothstep(0.42, 0.60, mid * 0.6 + fine * 0.4) * 0.8 * tears);
	}
	vec3 lean = vec3(0.0);
	if (rock > 0.0) {
		vec3 b = pow(abs(normalize(v_mn)), vec3(5.0));
		b /= b.x + b.y + b.z;
		c *= mix(1.0, smoothstep(0.08, 0.66, cav) * 0.92 + 0.18, max(tears, carved));      // heavy stone: black in the depth of every fold
		float quill = smoothstep(0.27, 0.36, abs(v_m.x)) * smoothstep(0.35, 0.60, v_m.y) * tears;
		vec2 lie = vec2(floor(abs(v_m.x) * 21.0 + 0.8 * sn_noise(v_m.xy * 5.0)), floor(v_m.y * 5.0 + sn_noise(v_m.xy * 9.0) * 1.5));
		c *= mix(1.0, mix(0.62, 1.18, sn_noise(lie * vec2(3.7, 5.3) + 1.3)), quill);      // no two feathers weathered alike
		float smooth_ = tears * smoothstep(1.50, 1.58, v_m.y) * smoothstep(0.22, 0.17, abs(v_m.x)) * 0.7;      // her face keeps more of its polish
		c *= 1.0 - 0.34 * smoothstep(1.50, 1.58, v_m.y) * smoothstep(0.26, 0.18, abs(v_m.x)) * tears;      // and it is no paler than her robe, so its shadows show
		c *= mix(1.0, smoothstep(0.15, 0.62, cav) * 0.95 + 0.12, smoothstep(1.46, 1.54, v_m.y) * smoothstep(0.24, 0.18, abs(v_m.x)) * tears);      // eyes, nose and mouth cut deep enough to read from the gate
		vec3 dx = dFdx(v_o);
		vec3 dy = dFdy(v_o);
		vec3 great = rock_at(v_o / rock_size.x + 0.31, dx / rock_size.x, dy / rock_size.x, b, 0.0, vec3(0.137, 0.107, 0.088), 1.0, lean);      // (over its own mean: only its structure, never its brown)
		vec3 small = vec3(1.0);
		float seen = smoothstep(0.30, 0.12, px * (1.0 + 1.3 * cliff) / rock_size.y * 4.3);
		if (seen > 0.0) {
			small = mix(vec3(1.0), rock_at(v_o / rock_size.y + 0.77, dx / rock_size.y, dy / rock_size.y, b, 1.0, vec3(0.227, 0.199, 0.181), 0.8 * near * seen, lean), seen);
		}
		c *= mix(vec3(1.0), pow(great, vec3(1.15)) * pow(small, vec3(0.85)), rock * tint * (1.0 - smooth_));
		if (giant > 0.0) {      // between the great fractures and the grain: breaks as large as a door, and gullies between them
			float s_ = rock_size.y * 2.3;
			vec3 door_ = rock_at(v_o / s_ + 0.13, dx / s_, dy / s_, b, 0.0, vec3(0.137, 0.107, 0.088), 0.9, lean);
			c *= mix(vec3(1.0), pow(door_, vec3(0.75)), rock * max(tint, 0.6));
		}
		lean *= rock * (1.0 - smooth_);
	}
	vec3 tb = pow(abs(normalize(v_mn)), vec3(4.0));
	tb /= tb.x + tb.y + tb.z;
	float ridge = 0.0;
	if (eroded > 0.0) {
		float bow = 1.0 - 0.55 * smoothstep(1.15, 1.35, v_m.y) * smoothstep(0.1, -0.3, v_m.z);      // the face has kept more of itself
		float lay = v_w.y / 2.3 + (broad - 0.5) * 2.4 + (mid - 0.5) * 0.35;
		float t_ = fract(lay);
		float hard = sn_hash(vec2(floor(lay), 4.0));
		float ledge = smoothstep(0.0, 0.16, t_) * (1.0 - 0.5 * smoothstep(0.72, 1.0, t_));
		float thin = smoothstep(0.30, 0.62, sn_noise(vec2(v_w.y * 2.6 + (broad - 0.5) * 9.0, hard * 7.0)));
		ridge = ledge * (0.35 + 0.65 * hard) * eroded * bow * (1.0 - abs(n.y) * 0.8);
		c *= mix(1.0, (0.50 + 0.62 * ledge) * (0.80 + 0.34 * hard) * (0.88 + 0.20 * thin), eroded * bow * (1.0 - abs(n.y) * 0.7));
	}
	if (bark > 0.0) {
		vec2 q = vec2((v_m.x + v_m.z * 0.8) * 30.0 + 2.6 * sn_noise(v_m.xy * 5.0 + v_m.z * 4.0), v_m.y * 4.5 + v_m.z * 2.0);
		float furrow = sn_noise(q) * 0.65 + sn_noise(q * vec2(2.3, 1.6) + 5.0) * 0.35 * near + 0.17 * (1.0 - near);
		ridge = smoothstep(0.24, 0.66, furrow) * bark;
		c *= mix(1.0, 0.10 + 1.15 * smoothstep(0.24, 0.66, furrow), bark);
		vec2 Q = vec2((v_m.x + v_m.z * 0.8) * 10.5 + 1.9 * sn_noise(v_m.xy * 3.1 + v_m.z * 2.0), v_m.y * 2.1 + v_m.z);      // plates as wide as a man, split apart as the limbs grew
		float plate = smoothstep(0.30, 0.52, abs(sn_noise(Q) - 0.5) * 2.6 + 0.22 * sn_noise(Q * vec2(2.0, 5.0)));
		ridge = ridge * 0.5 + plate * 0.9 * bark;
		c *= mix(1.0, 0.16 + 1.0 * plate, bark);
		// Old bark is never one brown: silver where it is weathered, near black where it stays wet, rust where it has split.
		float worn_ = tri(v_m * 3.1 + 9.0, tb) * 0.6 + tri(v_m * 9.0, tb) * 0.4;
		c = mix(c, c * vec3(1.35, 1.38, 1.36), bark * smoothstep(0.40, 0.90, worn_) * 0.6);
		c = mix(c, c * vec3(0.50, 0.52, 0.50), bark * smoothstep(0.52, 0.20, worn_));
	}
	c = mix(c, deep, smoothstep(0.62, 0.12, cav) * 0.85);
	c = mix(c, deep * 0.7, crack * 0.8 * (0.4 + 0.6 * near) * (1.0 - metal_));
	float low = (1.0 - smoothstep(0.0, max(buried, 0.01), v_w.y - v_ground + (mid - 0.5) * 2.0 + (sn_noise(vec2(v_w.x + v_w.z * 0.7, v_w.y * 0.5) * 0.16) - 0.5) * max(buried - 1.5, 0.0) * 2.0)) * step(0.05, buried);      // buried 0: it does not stand on the ground
	float lies = smoothstep(0.50, 0.86, n.y + (mid - 0.5) * 0.5 + (1.0 - cav) * 0.25);
	float d = clamp(max(lies, low * 0.8) * dust_amount, 0.0, 1.0);
	float sanded = 0.0;
	if (drifted.x > -8000.0) {
		float over = v_w.y - drifted.x - drifted.z * v_m.z;
		sanded = 1.0 - smoothstep(0.0, drifted.y, over + (mid - 0.5) * drifted.y * 0.8 + (broad - 0.5) * drifted.y * 1.4 - n.y * drifted.y * 0.4);
		d = max(d, sanded);
	}
	c = mix(c, dust * (0.85 + 0.25 * fine) * mix(vec3(1.0), vec3(0.62, 0.50, 0.42), sanded), d);
	if (bark > 0.0) {      // moss lies thick on whatever faces up and creeps down the sides in tongues
		float creep = tri(vec3(v_m.x * 9.0, v_m.y * 3.2, v_m.z * 9.0), tb) * 0.55 + tri(v_m * 27.0, tb) * 0.25 + tri(v_m * 70.0, tb) * 0.16 - 0.08;
		float moss_ = smoothstep(0.52, 0.86, creep + n.y * 0.48 + (1.0 - cav) * 0.12) * bark;
		c = mix(c, mix(vec3(0.018, 0.042, 0.010), vec3(0.075, 0.125, 0.026), tri(v_m * 40.0, tb) * 0.6 + fine * 0.4), moss_ * 0.88 * (0.55 + 0.45 * ridge));
		c = mix(c, vec3(0.105, 0.12, 0.085), smoothstep(0.60, 0.85, tri(v_m * 13.0 + 31.0, tb)) * (1.0 - moss_) * 0.45 * bark);
		d = max(d, moss_);
	}
	if (knoll > 0.0) {
		// The man himself: moss in his folds and wherever the wet runs down, pale where the rain has washed him, stained under every ledge.
		float man = (1.0 - step(0.95, COLOR.r)) * knoll;
		float wet_ = sn_noise(vec2((v_w.x + v_w.z) * 0.16, v_w.y * 0.022)) * 0.6 + sn_noise(vec2((v_w.x - v_w.z) * 0.42, v_w.y * 0.05)) * 0.4;
		c = mix(c * mix(0.62, 1.38, smoothstep(0.30, 0.68, wet_)), c, 1.0 - man);
		float moss_ = smoothstep(0.50, 0.66, sn_noise(v_w.xy * 0.085 + v_w.z * 0.06) * 0.50 + sn_noise(v_w.xy * 0.36 + v_w.z * 0.2) * 0.20 + (1.0 - cav) * 0.42 + max(n.y, 0.0) * 0.16);
		c = mix(c, mix(vec3(0.07, 0.13, 0.03), vec3(0.19, 0.25, 0.06), sn_noise(v_w.xz * 0.5 + v_w.y * 0.3)), moss_ * 0.82 * man);
		float grown = smoothstep(0.95, 0.985, COLOR.r) * knoll;
		float mat_ = smoothstep(0.28, 0.62, n.y + (mid - 0.5) * 0.7 + (sn_noise(v_w.xz * 0.055) - 0.5) * 0.35);      // bare rock shows on the steep
		vec3 sward = mix(vec3(0.065, 0.135, 0.025), vec3(0.20, 0.25, 0.055), smoothstep(0.30, 0.72, sn_noise(v_w.xz * 0.045 + 3.0) * 0.5 + sn_noise(v_w.xz * 0.21) * 0.3 + sn_noise(v_w.xz * vec2(1.1, 0.5)) * 0.2));
		sward *= 0.55 + 0.80 * smoothstep(0.25, 0.70, sn_noise(vec2(v_w.x * 1.9, v_w.y * 1.2 + v_w.z * 0.9)) * 0.6 + sn_noise(vec2(v_w.x * 4.6, v_w.y * 2.2 + v_w.z * 1.7)) * 0.4);      // tussocks
		sward *= mix(0.50, 1.12, smoothstep(0.36, 0.62, sn_noise(v_w.xz * 0.014 + TIME * 0.012)));      // the shadows of clouds go over it
		sward *= 0.72 + 0.56 * mix(0.5, sn_noise(v_w.xz * 1.3), near);
		c = mix(c, sward, grown * mat_);
		d = mix(d, mat_, grown);
	}
	c *= mix(vec3(1.0), (0.42 + 1.30 * smoothstep(-0.55, 0.95, dot(n, vec3(-0.50, 0.62, 0.60)))) * vec3(1.15, 1.0, 0.82), form);
	ALBEDO = c;
	METALLIC = shine * (1.0 - d);
	ROUGHNESS = mix(rough, 0.95, d);
	SPECULAR = 0.3;
	AO = mix(0.35, 1.0, cav);
	AO_LIGHT_AFFECT = mix(0.45, 0.95, tears);      // no stray light deep in her folds
	if (heat > 0.0) {
		EMISSION += vec3(1.0, 0.28, 0.05) * heat * low * smoothstep(0.75, 0.35, cav + (mid - 0.5) * 0.4);
	}

	float hewn_ = 0.0;      // the blocks under the throne: rough from the pick and chipped along their edges
	float hewn_high = 0.0;
	if (molten > 0.0) {
		float up_ = v_m.y;
		float mid_x = mix(-0.090, -0.045, smoothstep(1.0, 1.6, up_));
		float wide = mix(0.050, 0.085, smoothstep(1.0, 1.25, up_)) - 0.030 * smoothstep(1.55, 1.68, up_);
		float front = -v_m.z - mix(-0.045, -0.125, smoothstep(1.30, 1.62, up_));
		float beard = smoothstep(wide + 0.018, wide - 0.012, abs(v_m.x - mid_x)) * smoothstep(0.0, 0.03, front) * smoothstep(0.96, 1.02, up_) * smoothstep(1.675, 1.62, up_) * smoothstep(0.35, -0.1, n.y) ;
		float runs = sn_noise(vec2(v_m.x * 70.0 + 3.0 * sn_noise(vec2(up_ * 9.0, v_m.x * 14.0)), up_ * 7.0 + TIME * 0.35));
		float hot = beard * clamp(0.30 + 0.9 * runs + 0.7 * (0.65 - cav), 0.0, 1.0);
		float near_ = smoothstep(0.30, 0.0, abs(v_m.x + 0.06)) * smoothstep(0.80, 1.0, up_) * smoothstep(1.75, 1.55, up_) * smoothstep(0.55, 0.25, cav) * (1.0 - beard);      // the hollows about it glow
		hot = max(hot, near_ * 0.5) * molten;
		// His helmet is a furnace with the door shut: white heat deep behind the bars, and its light on their edges.
		vec3 helm = v_m - vec3(-0.075, 1.790, 0.215);
		float fore = helm.x * 0.3894 - helm.z * 0.9211;
		float in_helm = smoothstep(0.34, 0.31, length(helm)) * smoothstep(-0.24, -0.20, helm.y) * step(1.50, up_);
		vec2 at_ = vec2(abs(helm.x * 0.9211 + helm.z * 0.3894), helm.y * 0.9872 + fore * 0.1593) / 0.56;      // on his visor: one long slit for the eyes, three broken ones under it, each bent down to the ridge
		float row = abs(at_.y - 0.077) - 0.017;
		row = min(row, abs(at_.y - (-0.040 + 0.16 * at_.x)) - 0.013);
		row = min(row, abs(at_.y - (-0.132 + 0.30 * at_.x)) - 0.013);
		row = min(row, abs(at_.y - (-0.220 + 0.40 * at_.x)) - 0.013);
		row = max(row, max(0.016 - at_.x, at_.x - 0.215));
		if (at_.y < 0.03) row = max(row, 0.010 - abs(at_.x - 0.122));
		float bars = smoothstep(0.02, 0.10, fore);
		float fire_ = 0.78 + 0.22 * sin(TIME * 2.1 + up_ * 9.0) * sin(TIME * 0.83);
		hot = mix(hot, (smoothstep(0.004, -0.004, row) * 1.2 + 0.26 * exp(-max(row, 0.0) * 42.0)) * fire_ * bars, in_helm * molten);
		ALBEDO *= 1.0 - hot;
		if (up_ > 0.014 && v_m.z > -0.79) {      // he himself is old bronze: bright where the wind has rubbed it, green where the rain runs, black in the folds
			float rubbed = smoothstep(0.48, 0.86, cav + 0.16 * (fine - 0.5));
			vec3 bronze = mix(vec3(0.014, 0.010, 0.009), mix(vec3(0.075, 0.046, 0.027), vec3(0.24, 0.150, 0.070), pow(rubbed, 3.0)), smoothstep(0.22, 0.80, cav));
			float drip = smoothstep(0.50, 0.68, sn_noise(vec2((v_m.x + v_m.z * 0.8) * 46.0, up_ * 5.5)) * 0.62 + sn_noise(vec2((v_m.x - v_m.z) * 14.0, up_ * 11.0)) * 0.38) * (1.0 - 0.75 * rubbed);
			bronze = mix(bronze, vec3(0.040, 0.100, 0.088) * (0.6 + 0.8 * fine), drip * 0.72);
			bronze = mix(bronze, mix(vec3(0.020, 0.018, 0.020), vec3(0.17, 0.155, 0.150), smoothstep(0.50, 0.90, cav)), in_helm * 0.85);      // his helmet is bare steel
			ALBEDO = mix(ALBEDO, bronze * (0.82 + 0.36 * mid), 0.88) * (1.0 - hot);
			ROUGHNESS = mix(0.68, 0.40, max(rubbed, in_helm * 0.8));
			// what runs from his beard lights him from the front
			vec3 hot_at = vec3(-0.05, clamp(up_, 0.10, 1.45), -mix(0.56, 0.10, smoothstep(0.55, 1.05, up_)) - 0.14) - v_m;
			float falls = length(hot_at);
			vec3 to_hot = normalize(mat3(MODEL_MATRIX) * hot_at);
			EMISSION += ALBEDO * vec3(1.0, 0.34, 0.075) * 9.0 * exp(-falls * 13.0) * smoothstep(-0.25, 0.9, dot(n, to_hot)) * molten;
		}
		if (up_ < 0.014 || (v_m.z < -0.79 && up_ < 0.10)) {      // the steps under his throne: every riser an arcade of small niches cut in great blocks, soot and old heat inside
			float wall_ = smoothstep(0.75, 0.45, abs(v_mn.y)) * smoothstep(-0.76, -0.73, up_);
			float along = abs(v_mn.z) > abs(v_mn.x) ? v_m.x : v_m.z;
			// every stone is cut for itself (tools/sculpt/statues.py `masonry`): its own shade is in COLOR.r, and where that is all but nothing one looks between them
			vec3 hewn = mix(vec3(0.050, 0.044, 0.043), vec3(0.185, 0.155, 0.132), smoothstep(0.25, 0.95, cav)) * (0.62 + 0.50 * mid + 0.30 * fine);
			hewn = mix(hewn, hewn * vec3(1.25, 0.92, 0.72), smoothstep(0.52, 0.70, broad));
			float pits = sn_noise(vec2(along, up_ + v_m.z * 0.7) * 95.0) * 0.55 + sn_noise(vec2(along, up_ - v_m.x * 0.7) * 41.0) * 0.45;
			hewn *= 0.55 + 0.90 * smoothstep(0.22, 0.66, pits);      // the marks of the pick, and where frost has got in
			hewn *= 1.0 - 0.60 * smoothstep(0.90, 1.0, cav) * wall_;      // their edges are as black as their faces: lit, they drew every block with a pen
			hewn *= 1.0 - 0.75 * smoothstep(0.42, 0.70, sn_noise(vec2(along * 7.0, up_ * 2.0 + 9.0)) * 0.6 + sn_noise(vec2(along * 23.0, up_ * 6.0)) * 0.4) * wall_;      // and soot has settled on them in great fans
			hewn *= 1.0 - 0.5 * smoothstep(0.50, 0.75, sn_noise(vec2(along * 26.0, up_ * 3.0))) * wall_;      // rain has run down them
			// the treads are trodden earth; the bank below is turf burnt brown, with stones washed out of it
			vec3 turf = mix(vec3(0.045, 0.040, 0.022), vec3(0.125, 0.115, 0.050), smoothstep(0.35, 0.65, sn_noise(v_w.xz * 0.11 + 3.0) * 0.6 + sn_noise(vec2(v_w.x * 1.1, v_w.z * 1.1 + v_w.y * 2.0)) * 0.4));
			turf *= 0.35 + 1.15 * smoothstep(0.25, 0.72, sn_noise(vec2((v_w.x + v_w.z) * 1.6, v_w.y * 0.8)) * 0.55 + sn_noise(v_w.xz * 3.7 + v_w.y) * 0.45);
			turf = mix(turf, vec3(0.19, 0.165, 0.145) * (0.5 + 0.7 * fine), smoothstep(0.64, 0.70, sn_noise(v_w.xz * 0.42 + 21.0) * 0.55 + sn_noise(v_w.xz * 1.3 + v_w.y) * 0.45));
			hewn = mix(hewn, mix(mix(vec3(0.050, 0.040, 0.032), vec3(0.115, 0.095, 0.078), mid) * (0.7 + 0.6 * fine), turf, smoothstep(-0.635, -0.665, up_)), 1.0 - wall_);
			hewn = mix(hewn, vec3(0.050, 0.062, 0.026) * (0.6 + 0.9 * fine), wall_ * 0.75 * smoothstep(0.52, 0.66, sn_noise(vec2(along * 6.0, up_ * 17.0)) * 0.55 + sn_noise(vec2(along * 31.0, up_ * 44.0)) * 0.30 + 0.10));      // moss hangs over the edges
			ALBEDO = mix(ALBEDO, hewn * mix(0.55, 1.0, cav), 0.9);
			METALLIC = 0.0;
			ROUGHNESS = 0.95;
			SPECULAR = 0.15;
			hewn_ = wall_ * smoothstep(0.08, 0.20, COLOR.r);
			hewn_high = pits * 0.9 + 0.8 * sn_noise(vec2(along, up_ + v_m.z * 0.7) * 17.0) - 0.6 * smoothstep(0.70, 0.40, cav);
			float deep_in = 1.0 - smoothstep(0.035, 0.07, COLOR.r);
			ALBEDO *= 1.0 - 0.9 * deep_in;
			float in_tier = fract((up_ + 0.095) / 0.105 + 4.0);      // (0 at its foot, 1 under the next one)
			float coals = sn_noise(vec2(along * 38.0 + 2.0 * sn_noise(vec2(along * 9.0, up_ * 20.0 - TIME * 0.20)), up_ * 30.0 - TIME * 0.30));
			hot = max(hot, deep_in * pow(1.0 - in_tier, 1.6) * (0.16 + 0.75 * coals * coals) * (0.45 + 0.75 * smoothstep(0.30, 0.70, sn_noise(vec2(along * 5.0 + 3.0, floor((up_ + 0.095) / 0.105) * 2.7)))));      // there is still fire under his throne
		}
		EMISSION += (mix(vec3(0.55, 0.045, 0.004), vec3(1.0, 0.42, 0.07), smoothstep(0.15, 0.7, hot)) * hot + vec3(1.0, 0.75, 0.35) * pow(hot, 4.0) * 0.6) * 2.6;
	}
	float seam = 0.0;
	if (embers > 0.0) {
		// Plates of crust with fire between them: wide seams low down and where it is hollow, dead ones elsewhere.
		vec3 q = v_o * vec3(0.42, 0.30, 0.42) + (vec3(mid, fine, broad) - 0.5) * 0.55;
		float a = abs(tri(q, w) - 0.5);
		float b = abs(tri(q * 2.3 + 11.0, w) - 0.5);
		float alive = smoothstep(0.40 + 0.10 * giant, 0.66 + 0.08 * giant, tri(v_o * 0.11 + 31.0, w) + (0.6 - cav) * 0.25);
		float wide = max(1.0 - smoothstep(0.0, 0.050, a), (1.0 - smoothstep(0.0, 0.045, b)) * 0.7);
		seam = wide * embers;
		float hot = pow(wide, 2.5) * alive * embers * (0.75 + 0.25 * sin(TIME * 0.7 + broad * 20.0));
		ALBEDO = mix(ALBEDO * mix(1.0, 0.75 + 0.6 * sn_noise(v_o.xy * 2.0 + v_o.z), embers), deep * 0.4, seam * 0.9);
		EMISSION += mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.46, 0.10), hot) * hot * 2.6;
	}

	float ledge = 0.0;
	if (cliff > 0.0) {
		float side = 1.0 - smoothstep(0.55, 0.85, abs(n.y));
		float bent = v_w.y + (broad - 0.5) * 2.6 + (mid - 0.5) * 0.9;
		float a = bent / 5.2;
		float each = sn_noise(vec2(floor(a) * 7.3, 2.0));
		float in_ = fract(a);
		float lip = smoothstep(0.80, 0.97, in_);                             // the bed above overhangs
		float under = 1.0 - smoothstep(0.0, 0.22 + 0.25 * each, in_);
		float thin = smoothstep(0.30, 0.70, sn_noise(vec2(bent * 1.7, (v_o.x + v_o.z) * 0.05)));
		float joint = 1.0 - smoothstep(0.0, 0.035, abs(sn_noise(vec2((v_o.x + v_o.z) * 0.16 + each * 9.0, floor(a) * 3.1)) - 0.5));      // upright cracks, bed by bed
		float quiet = smoothstep(0.40, 0.62, tri(v_o * 0.055 + 13.0, w));      // whole faces split off clean, with only a crack or two in them
		lip *= quiet; under *= quiet; thin = mix(0.5, thin, 0.35 + 0.65 * quiet); joint *= mix(0.45, 1.0, quiet);
		float split = 1.0 - smoothstep(0.0, 0.020, abs(tri(v_o * vec3(0.075, 0.035, 0.075) + 41.0 + mid * 0.05, w) - 0.5));
		ALBEDO *= 1.0 - 0.7 * split * side * cliff;
		ledge = (lip * 0.8 - under * 0.4 + thin * 0.35 - joint * 0.7 - split * 0.9) * side * cliff;
		ALBEDO *= 1.0 - joint * side * cliff * 0.55;
		ALBEDO *= mix(1.0, (0.62 + 0.75 * each) * (0.80 + 0.35 * thin) * (1.0 - under * 0.45), side * cliff);
		ALBEDO = mix(ALBEDO, dust * 0.9, lip * side * cliff * 0.35);
		float moss = smoothstep(0.52, 0.66, broad * 0.4 + mid * 0.4 + fine * 0.2 + n.y * 0.22 + lip * 0.12);
		ALBEDO = mix(ALBEDO, mix(vec3(0.05, 0.075, 0.075), vec3(0.16, 0.20, 0.15), fine), moss * 0.7 * cliff);
		// Small windows cut into the rock, in clusters; a few still have a lamp in them.
		float along = abs(n.x) > abs(n.z) ? v_o.z : v_o.x;
		vec2 cell = vec2(along / 4.6, v_w.y / 5.6);
		vec2 id = floor(cell);
		vec2 at_ = (fract(cell) - 0.5) * vec2(4.6, 5.6) - (vec2(sn_noise(id * 3.7), sn_noise(id * 5.1 + 9.0)) - 0.5) * vec2(3.0, 2.0);
		float home = step(0.60, sn_noise(id * 0.21 + 4.0)) * step(0.68, sn_noise(id * 7.7 + 2.0)) * smoothstep(0.92, 0.99, side);
		float arch = max(abs(at_.x) - 0.42, max(-at_.y - 0.8, length(vec2(at_.x, max(at_.y - 0.3, 0.0))) - 0.42));
		float open_ = (1.0 - smoothstep(0.0, 0.08, arch)) * home * cliff;
		float lit_ = step(0.52, sn_noise(id * 13.3 + 5.0));
		float frame = smoothstep(0.34, 0.26, arch) * (1.0 - smoothstep(0.08, 0.0, arch)) * home * cliff;
		ALBEDO = mix(ALBEDO, base * 1.25, frame * 0.8);
		EMISSION += vec3(1.0, 0.45, 0.14) * exp(-max(arch, 0.0) * 1.9) * home * cliff * lit_ * 0.16;      // its lamp warms the rock round it
		ALBEDO = mix(ALBEDO, vec3(0.012), open_);
		EMISSION += vec3(1.0, 0.52, 0.18) * open_ * lit_ * (0.35 + 0.65 * smoothstep(0.7, -0.7, at_.y)) * 1.0;
	}

	float h = ledge * 1.6 - joint_ * 1.1 + mid * 0.35 * see_mid * (1.0 - 0.75 * metal_ * knoll) - seam * 0.9 + (beds * 0.5) * (1.0 - metal_) + (fine * 0.16 + grit * 0.06) * near - crack * 0.5 * (1.0 - metal_);
	h += chisel * 0.28 * weathered * near;
	h += ridge * (0.9 + 1.5 * bark);
	h += hewn_high * hewn_ * 2.2;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * mix(0.22, 0.10, metal_) * (1.0 + weathered * 1.2) * (1.0 - d * 0.6) * max(near, hewn_ * 0.9), det));
	if (rock > 0.0) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * lean / max(length(MODEL_MATRIX[0].xyz), 0.001), 0.0)).xyz * 1.5 * (1.0 - d * 0.5));
	}
	if (cliff > 0.0) {
		// In the shade every ledge still turns toward the sky or away from it.
		vec3 turned = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		ALBEDO *= mix(1.0, 0.50 + 1.25 * smoothstep(-0.35, 0.90, dot(turned, vec3(-0.40, 0.80, 0.45))), cliff);
	}
	if (tears + cliff > 0.0) {
		// A crest that turns round within a pixel or two caught the low sun in a line of specks.
		float sharp = smoothstep(0.09, 0.32, length(fwidth(n)));
		NORMAL = normalize(mix(NORMAL, VIEW, sharp * 0.9 * clamp(tears + cliff, 0.0, 1.0)));
	}
	if (giant > 0.0) {
		vec3 k_ = normalize(key);
		vec3 turned = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		// Long splits with a worn lip, that run on over folds and limbs.
		float s1 = abs(tri(v_o * vec3(0.16, 0.085, 0.16) + 51.0 + (mid - 0.5) * 0.25, w) - 0.5);
		float s2 = abs(tri(v_o * vec3(0.42, 0.25, 0.42) + 77.0 + (mid - 0.5) * 0.3, w) - 0.5);
		float open_ = max(1.0 - smoothstep(0.0, 0.016 + px * 0.05, s1), (1.0 - smoothstep(0.0, 0.020 + px * 0.10, s2)) * 0.6 * see_mid) * smoothstep(0.38, 0.60, broad * 0.6 + cav * 0.4);
		ALBEDO *= 1.0 - mix(0.40, 0.72, tint) * open_ * (1.0 - 0.85 * sound) * (1.0 - step(0.95, COLOR.r) * knoll) * (1.0 - molten * step(v_m.y, 0.01));
		if (fevered > 0.0) {
			float blows = tri(v_o * 1.15 + 13.0, w);
			float soot = tri(v_o * vec3(0.30, 0.10, 0.30) + 29.0, w);
			ALBEDO *= mix(1.0, (0.45 + 1.05 * smoothstep(0.30, 0.70, blows)) * mix(0.35, 1.25, smoothstep(0.36, 0.62, soot)), fevered * see_mid);
			ROUGHNESS = clamp(ROUGHNESS + 0.35 * (blows - 0.4) * fevered, 0.25, 1.0);
			float near_ = exp(-abs(v_m.x + 0.05) * 2.6) * smoothstep(0.02, 0.10, v_m.y);
			EMISSION += vec3(1.0, 0.26, 0.045) * 2.2 * fevered * near_ * max(1.0 - smoothstep(0.0, 0.020 + px * 0.05, s1), 0.0) * smoothstep(0.34, 0.60, blows * 0.5 + soot * 0.5);
		}
		float broadly = smoothstep(-0.22, 0.58, dot(n, k_));
		float closely = smoothstep(-0.35, 0.80, dot(turned, k_));
		closely = mix(closely, 0.6, sanded * 0.5);
		float lit_ = broadly * 0.55 + closely * 0.45;
		ALBEDO *= mix(shade_tint, light_tint * (1.0 - 0.42 * step(0.95, COLOR.r) * knoll), lit_) * (1.0 - 0.35 * (1.0 - cav));
		if (face_at.w > 0.0) ALBEDO *= mix(mix(0.62, 1.0, smoothstep(0.45, 0.10, v_m.y)), 1.22, smoothstep(face_at.w * 1.15, face_at.w * 0.75, distance(v_m, face_at.xyz)));      // the mane a shade darker than the face in it
		if (face_in_light.w > 0.0) {
			vec3 off_ = (v_m - face_in_light.xyz) / face_in_light.w;
			ALBEDO *= mix(0.70, 1.45, exp(-dot(off_, off_)));
		}
		ALBEDO *= mix(0.18, 1.0, smoothstep(0.03, 0.30, cav));      // mouths, eye sockets and the clefts between locks go down into the dark
		AO *= mix(0.55, 1.0, lit_);
		SPECULAR *= mix(0.3, 1.0, lit_);
	}
	if (rim_light.r + rim_light.g > 0.0) {
		float edge_ = 1.0 - clamp(dot(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), VIEW), 0.0, 1.0);      // the great shape's edge, not every wart's
		float over = smoothstep(-0.25, 0.75, n.y);      // most along its upper edges
		vec3 side_ = normalize(key + vec3(0.0, 0.001, 0.0));
		float turned_ = smoothstep(0.05, 0.65, dot(n, side_));
		EMISSION += edge_light * hour * smoothstep(0.50, 0.92, edge_) * smoothstep(0.34, 0.12, fwidth(edge_)) * (1.0 - 0.93 * fevered * step(v_m.y, 0.01)) * (1.0 - 0.75 * fevered * smoothstep(0.62, 0.45, v_m.y)) * turned_ * mix(0.35, 1.0, cav);
		EMISSION += rim_light * hour * (1.3 * pow(edge_, 4.5) * (0.25 + 0.75 * over) + 0.04 * pow(edge_, 1.5));
	}
	if (haze.a > 0.0) {
		vec3 to_ = NODE_POSITION_WORLD - CAMERA_POSITION_WORLD;
		float size_ = length(MODEL_MATRIX[0].xyz);
		float back_ = dot(v_w - NODE_POSITION_WORLD, normalize(vec3(to_.x, 0.0, to_.z))) / size_;
		float foot_ = (v_w.y - NODE_POSITION_WORLD.y) / size_;
		float drift_ = sn_noise(vec2((v_w.x + v_w.z) / size_ * 2.2 + TIME * 0.02, foot_ * 5.0));
		float veil_ = haze.a * clamp(smoothstep(-0.45, 1.05, back_) * 0.75 + smoothstep(0.42, -0.05, foot_ + (drift_ - 0.5) * 0.24) * 0.55, 0.0, 1.0 - 0.45 * step(0.001, embers) * (1.0 - step(0.001, molten)));      // (the burning horse is black in front of its fire: in full haze its far leg was glass)
		ALBEDO *= 1.0 - veil_;
		SPECULAR *= 1.0 - veil_;
		EMISSION = EMISSION * (1.0 - veil_) + haze.rgb * veil_ * hour;
	}
}      // FIRST_PASS
}
