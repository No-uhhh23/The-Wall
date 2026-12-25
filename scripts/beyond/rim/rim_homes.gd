class_name RimHomes
extends Node3D
## Where the creatures of the round land live: dens, nests, roosts and the
## marks they leave (tools/sculpt/homes.py, one sculpt per kind of home), set by
## hand on open ground, each with something to find. A pack that comes to live
## nearby settles at its own home (RimLife.settle asks home_near()).
##
## They cost nothing until you come: a home is read from the disk (on a thread)
## when you are within COMES of it and let go again past GOES.

const FILES := "res://models/homes/%s.res"
const COMES := 330.0
const GOES := 430.0
const SEEN := 300.0
const FINDS_AT := 85.0          # what lies there is put down when you are this near

## size: the sculpt is drawn this much larger, and everything below with it;
## tilt: how far it leans with the ground; solid: [middle, half size, turn] boxes, or [middle, radius, height] pillars;
## finds: PlaceFinds spots; halo as in the MobCatalog; mob: whose home it is; keep: how far round it nothing grows.
const KINDS := {
	"tusk_ring": {"mob": &"hoarback_mammoth", "size": 1.4, "keep": 8.0, "tilt": 0.6, "stand": 9.0,
		"finds": [[Vector3(-1.1, 0.24, 0.9), 150.0, "main", ["strongbox"]], [Vector3(0.9, 0.24, -1.1), 40.0, "small", ["bowl", "candlebox"]], [Vector3(-2.9, 0.1, -2.0), 0.0, "hidden", ["pack", "bedroll"]]],
		"solid": [[Vector3(0, 0.5, -0.4), Vector3(0.6, 0.7, 1.1), 0.0], [Vector3(0.0, 1, 2.45), 0.30, 3.0], [Vector3(-1.64, 1, 1.95), 0.30, 3.0], [Vector3(-2.5, 1, 0.44), 0.30, 3.0], [Vector3(-2.2, 1, -1.27), 0.30, 3.0], [Vector3(2.2, 1, -1.27), 0.30, 3.0], [Vector3(2.5, 1, 0.44), 0.30, 3.0], [Vector3(1.64, 1, 1.95), 0.30, 3.0]]},
	"lynx_den": {"mob": &"drift_lynx", "size": 1.25, "keep": 4.0, "tilt": 0.8, "stand": 5.0,
		"finds": [[Vector3(0.1, 0.18, 0.5), 180.0, "main", ["pack"]], [Vector3(-1.9, 0.18, -1.7), 20.0, "small", ["purse", "boots"]]],
		"solid": [[Vector3(-1.6, 0.9, 0.4), Vector3(0.75, 1.3, 1.3), 0.0], [Vector3(1.55, 0.8, 0.3), Vector3(0.75, 1.2, 1.3), 0.0], [Vector3(0, 1.0, 1.9), Vector3(1.6, 1.4, 0.7), 0.0], [Vector3(0, 2.05, 0.2), Vector3(1.9, 0.28, 1.5), 0.0]]},
	"owl_roost": {"mob": &"whiteout_owl", "size": 1.5, "keep": 3.0, "tilt": 0.0, "stand": 3.0, "halo": {"size": 0.35, "far": 130.0, "day": 0.0},
		"finds": [[Vector3(0.75, 0.12, -1.0), 160.0, "main", ["satchel", "purse"]], [Vector3(-1.1, 0.05, 0.8), 0.0, "hidden", ["scrolls", "skull"]]],
		"solid": [[Vector3(0, 2.4, 0), 0.38, 5.0]]},
	"skua_ledge": {"mob": &"storm_skua", "size": 1.55, "keep": 3.5, "tilt": 0.2, "stand": 4.0,
		"finds": [[Vector3(-0.9, 0.62, -1.35), 170.0, "main", ["jar"]], [Vector3(2.1, 0.05, -1.9), 60.0, "small", ["purse", "boots"]], [Vector3(0.2, 0.05, 2.1), 0.0, "hidden", ["strongbox"]]],
		"solid": [[Vector3(0, 1.2, 0.9), Vector3(0.95, 1.45, 0.7), 0.0], [Vector3(-1.25, 0.7, 0), Vector3(0.7, 1.0, 0.65), 0.0], [Vector3(1.2, 0.85, -0.1), Vector3(0.72, 1.15, 0.68), 0.0], [Vector3(0, 0.4, -0.75), Vector3(0.7, 0.72, 0.6), 0.0], [Vector3(-1.0, 0.1, -1.4), Vector3(0.5, 0.42, 0.45), 0.0], [Vector3(1.45, 0.2, -1.35), Vector3(0.45, 0.52, 0.42), 0.0]]},
	"false_beacon": {"mob": &"wreckback", "size": 1.4, "keep": 3.5, "tilt": 0.0, "stand": 6.0, "halo": {"size": 3.2, "far": 900.0, "day": 0.12},
		"finds": [[Vector3(1.55, 0.12, 1.75), 210.0, "main", ["strongbox"]], [Vector3(-1.2, 0.05, -1.2), 0.0, "small", ["bottles", "creel"]], [Vector3(-0.3, 0.05, 1.7), 0.0, "hidden", ["purse"]]],
		"solid": [[Vector3(0, 0.15, 0), 0.85, 0.7], [Vector3(0.0, 1.6, -0.06), 0.25, 3.0]]},
	"tide_heap": {"mob": &"wreckback", "size": 1.5, "keep": 4.0, "tilt": 1.0, "stand": 5.0,
		"finds": [[Vector3(0.75, 0.62, -0.5), 180.0, "main", []], [Vector3(-1.6, 0.6, 1.3), 30.0, "small", ["conch", "creel", "bottles"]], [Vector3(2.3, 0.2, 1.5), 0.0, "hidden", ["purse"]]],
		"solid": [[Vector3(0.75, 1.2, -2.1), Vector3(0.35, 1.4, 0.35), 0.0], [Vector3(-0.35, 0.5, 0.8), Vector3(0.12, 0.8, 1.6), 0.0], [Vector3(1.85, 0.5, 0.8), Vector3(0.12, 0.8, 1.6), 0.0], [Vector3(-1.2, 0.2, 0.6), 0.8, 0.9]]},
	"scarab_mound": {"mob": &"sunjar_scarab", "size": 1.6, "keep": 4.0, "tilt": 0.5, "stand": 5.0, "halo": {"size": 1.5, "far": 260.0, "day": 0.12},
		"finds": [[Vector3(-1.7, 0.2, -1.7), 200.0, "main", ["jar"]], [Vector3(1.9, 0.2, -1.6), 0.0, "small", ["ore", "jar"]], [Vector3(-0.4, 0.05, 2.2), 0.0, "hidden", ["skull", "ore"]]],
		"solid": [[Vector3(-0.35, 1.2, 0.7), 0.80, 3.2], [Vector3(0.95, 0.9, 0.35), 0.62, 2.2], [Vector3(-1.35, 0.6, 0.1), 0.55, 1.6], [Vector3(0.35, 0.4, -0.45), 0.45, 1.1]]},
	"cobra_nest": {"mob": &"veil_cobra", "size": 1.3, "keep": 3.5, "tilt": 0.6, "stand": 4.0,
		"finds": [[Vector3(-0.55, 0.18, -0.55), 190.0, "main", ["jar"]], [Vector3(1.0, 0.15, -1.3), 10.0, "small", ["boots", "purse"]]],
		"solid": [[Vector3(0.1, 0.7, 1.55), Vector3(1.05, 1.1, 0.45), 0.0], [Vector3(1.6, 0.3, 0.7), 0.55, 1.0], [Vector3(-1.6, 0.3, 0.7), 0.55, 1.0], [Vector3(1.7, 0.3, -0.5), 0.5, 0.9], [Vector3(-1.7, 0.3, -0.5), 0.5, 0.9]]},
	"quill_wallow": {"mob": &"thunderquill", "size": 1.35, "keep": 3.5, "tilt": 1.0, "stand": 8.0,
		"finds": [[Vector3(-0.8, 0.0, 0.7), 60.0, "main", ["pack"]], [Vector3(0.9, 0.0, -0.8), 0.0, "small", ["quiver"]], [Vector3(2.7, 0.15, 1.2), 0.0, "hidden", ["boots", "purse"]]],
		"solid": []},
	"horn_stone": {"mob": &"obsidian_rhino", "size": 1.5, "keep": 4.0, "tilt": 0.3, "stand": 9.0, "halo": {"size": 1.6, "far": 160.0, "day": 0.05},
		"finds": [[Vector3(-1.5, 0.05, -1.4), 160.0, "main", ["ore"]], [Vector3(0.9, 0.05, 1.8), 0.0, "hidden", ["strongbox", "ore"]]],
		"solid": [[Vector3(0, 1.2, 0.2), Vector3(1.3, 1.7, 0.95), 0.0], [Vector3(0.5, 2.9, 0.25), Vector3(0.8, 0.8, 0.7), 0.0]]},
	"crawler_cone": {"mob": &"vent_crawler", "size": 1.6, "keep": 4.0, "tilt": 0.3, "stand": 5.0, "halo": {"size": 2.4, "far": 320.0, "day": 0.25},
		"finds": [[Vector3(0.3, 0.05, -1.05), 170.0, "main", ["ore"]], [Vector3(-2.0, 0.05, 2.0), 0.0, "small", ["ore", "skull"]]],
		"solid": [[Vector3(0, 0.4, 0.35), 1.35, 1.0], [Vector3(0, 1.4, 0.35), 0.75, 2.0], [Vector3(1.45, 0.4, -0.55), 0.65, 1.2], [Vector3(-1.35, 0.3, -0.65), 0.5, 0.9]]},
	"mud_slide": {"mob": &"lakemaw", "size": 1.35, "keep": 4.0, "tilt": 1.0, "stand": 9.0,
		"finds": [[Vector3(-1.5, 0.12, 2.35), 200.0, "main", ["creel"]], [Vector3(1.7, 0.40, 1.7), 0.0, "small", ["boots", "purse"]], [Vector3(-2.4, 0.1, -1.5), 0.0, "hidden", ["bottles", "strongbox"]]],
		"solid": [[Vector3(-1.35, 0.6, -0.1), Vector3(0.55, 0.4, 1.3), 2.5]]},
	"otter_holt": {"mob": &"moon_otter", "size": 1.3, "keep": 3.5, "tilt": 1.0, "stand": 4.0,
		"finds": [[Vector3(-1.75, 0.10, -0.35), 215.0, "main", ["creel"]], [Vector3(1.55, 0.1, -1.2), 0.0, "small", ["conch"]], [Vector3(1.4, 0.4, 1.4), 0.0, "hidden", ["purse", "bottles"]]],
		"solid": [[Vector3(0.18, 1.2, 0.55), 0.62, 2.7], [Vector3(0, 0.4, 0.8), Vector3(1.5, 0.7, 0.8), 0.0]], "halo": {"size": 0.5, "far": 120.0, "day": 0.1}},
	"raider_camp": {"mob": &"sandscale_raider", "size": 1.2, "keep": 6.0, "tilt": 0.6, "stand": 4.0, "halo": {"size": 1.6, "far": 420.0, "day": 0.2},
		"finds": [[Vector3(1.9, 0.08, -0.9), 200.0, "main", []], [Vector3(-1.6, 0.08, 0.3), 30.0, "small", ["bottles", "sack"]], [Vector3(2.6, 0.05, 1.9), 0.0, "small", ["quiver", "boots"]], [Vector3(-2.7, 0.05, 1.6), 0.0, "hidden", ["purse"]]],
		"solid": [[Vector3(2.35, 0.4, -0.55), Vector3(0.45, 0.45, 0.35), 0.5], [Vector3(-2.55, 0.5, -0.9), 0.35, 1.0], [Vector3(0, 0.3, -0.9), 0.55, 0.7], [Vector3(2.75, 0.9, 1.2), 0.12, 1.8]]},
}

## [kind, x, z, turn in degrees].
const AT := [
	["tusk_ring", -3743, -372, 346], ["tusk_ring", -2953, -224, 52], ["tusk_ring", -4007, -516, 316],
	["lynx_den", -3379, -76, -28], ["lynx_den", -3853, -105, 123], ["lynx_den", -3122, 156, -143],
	["owl_roost", -3636, -1544, 320], ["owl_roost", -2592, -1909, 59], ["owl_roost", -4158, -1702, 327],
	["skua_ledge", -3702, -4344, 199], ["skua_ledge", -3571, -4571, 264], ["skua_ledge", -3461, -4346, 44],
	["false_beacon", 386, -6550, -155], ["false_beacon", -202, -6758, -174], ["false_beacon", -3199, -4724, 28],
	["tide_heap", 459, -6266, 110], ["tide_heap", -121, -6443, 35], ["tide_heap", -405, -6490, 171],
	["scarab_mound", 2251, -4124, 28], ["scarab_mound", 3028, -4778, 283], ["scarab_mound", 3297, -4301, 215],
	["cobra_nest", 2333, -4923, 119], ["cobra_nest", 2532, -4528, 212], ["cobra_nest", 2711, -4317, 280],
	["raider_camp", 3023, -4267, 251], ["raider_camp", 2641, -4860, 304], ["raider_camp", 2845, -4066, 210],
	["quill_wallow", 4180, -1556, 89], ["quill_wallow", 4145, -1286, 359], ["quill_wallow", 2554, -2532, 208],
	["horn_stone", 2867, 764, 217], ["horn_stone", 3871, 106, 62], ["horn_stone", 3195, 767, 154],
	["crawler_cone", 3388, -419, 164], ["crawler_cone", 2394, 2, 316], ["crawler_cone", 3541, 397, 296],
	["mud_slide", 2368, -1290, 48], ["mud_slide", 3294, -1446, 300], ["mud_slide", 2784, -1196, 336],
	["otter_holt", 2507, -3181, 5], ["otter_holt", -3403, -1328, 157], ["otter_holt", -3194, 753, -51],
]

## Where the skuas sit: the nests of tools/sculpt/homes.py skua_ledge, the best one first.
const LEDGES := [Vector3(0, 2.72, 0.75), Vector3(1.2, 2.12, 0.05), Vector3(-1.2, 1.82, -0.1), Vector3(0.05, 1.22, -0.85)]

## What burns or shines there: hot in the middle, its own colour toward the edge.
const EMBER := "
shader_type spatial;
render_mode unshaded;
uniform vec3 light : source_color;
void fragment() {
	float into = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.3);
	ALBEDO = mix(light * light * 0.75, light * 1.5 + 0.12, into);
}"

## Added to the creatures' hide shader: earth, sand and snow run out raggedly into the land they lie on.
const RAGGED_HEAD := "
uniform sampler2D land_height : filter_linear, repeat_disable;
uniform vec2 land_from = vec2(0.0);
uniform vec2 land_size = vec2(0.0);
uniform bool drape = false;
uniform bool pebbles = false;
varying vec3 v_land;
// The ground as it is drawn: two flat triangles between four samples, not the bilinear surface.
float drawn_ground(vec2 xz) {
	vec2 at = (xz - land_from) / land_size * vec2(textureSize(land_height, 0));
	ivec2 i = ivec2(floor(at));
	vec2 f = fract(at);
	float b = texelFetch(land_height, i + ivec2(1, 0), 0).r;
	float c = texelFetch(land_height, i + ivec2(0, 1), 0).r;
	if (f.x + f.y < 1.0) {
		float a = texelFetch(land_height, i, 0).r;
		return a + (b - a) * f.x + (c - a) * f.y;
	}
	float d = texelFetch(land_height, i + ivec2(1, 1), 0).r;
	return d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);
}
"
## A home that lies in the land follows it, bump by bump: every point keeps its own height over the ground there.
const DRAPE := "
	if (drape && land_size.x > 0.0) {
		vec3 lie = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float grown = length(MODEL_MATRIX[1].xyz);
		float up = drawn_ground(lie.xz) + VERTEX.y * grown - lie.y;
		VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.0, up, 0.0) / (grown * grown);
	}
"
## Kind 9: a dull thing; with v_face.y over 0, a coat of wet mud that ends raggedly.
const RAGGED := "
	if (land_size.x > 0.0 && (v_code < 15.5 || (v_code > 127.5 && v_code < 143.5)) && length(VERTEX) < 120.0) {
		float over = v_land.y - drawn_ground(v_land.xz);
		float edge = sn_noise(v_land.xz * 1.7) * 0.5 + sn_noise(v_land.xz * 6.3 + 9.0) * 0.3 + sn_noise(v_land.xz * 21.0) * 0.2;
		if (over < edge * 0.22) { discard; }
	}
	bool coat = v_code > 143.5 && v_face.y > 0.0;
	float stone_in = -1.0;       // which stone of the shore this is, coming through the mud
	vec2 stone_off = vec2(0.0);
	if (coat && pebbles) {
		vec2 at = v_land.xz * 3.1;
		float best = 9.0;
		for (int i = 0; i < 9; i++) {
			vec2 cell = floor(at) + vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
			float own = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
			float size = 0.34 + 0.22 * fract(own * 7.3);
			vec2 off = (at - cell - 0.5 - 0.3 * vec2(sin(own * 40.0), cos(own * 57.0))) * mat2(vec2(cos(own * 6.3), sin(own * 6.3)), vec2(-sin(own * 6.3), cos(own * 6.3))) * vec2(1.0, 1.35) / size;
			float far = length(off);
			if (far < min(best, 1.0) && own > v_face.y * v_face.y * 1.1 && v_face.y > 0.05 + 0.30 * fract(own * 13.7)) { best = far; stone_in = own; stone_off = (at - cell - 0.5) / size; }
		}
	}
	if (coat && stone_in < 0.0 && v_face.y < (pebbles ? 0.14 : 0.12) + (pebbles ? 0.24 : 0.5) * sn_noise(v_land.xz * 5.1 + 3.0) + (pebbles ? 0.16 : 0.3) * sn_noise(v_land.xz * 19.0) + (pebbles ? 0.55 * (sn_noise(v_land.xz * 63.0) - 0.35) : 0.0)) { discard; }
	if (coat && pebbles && IN_SHADOW_PASS) { discard; }
"
## The stones that come through: wet, dark, round, with mud up their sides.
const STONES := "
	if (coat && pebbles) { c *= 0.58; }
	if (stone_in >= 0.0) {
		float round_ = min(dot(stone_off, stone_off), 1.0);
		vec3 dry = mix(vec3(0.17, 0.165, 0.16), vec3(0.23, 0.18, 0.13), fract(stone_in * 23.0)) * (0.30 + 0.38 * fract(stone_in * 5.1));
		c = mix(dry, c, smoothstep(0.45, 1.0, round_ + 0.5 * v_face.y - 0.2) * 0.75) * (1.0 - 0.45 * smoothstep(0.7, 1.0, round_));
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(stone_off.x, 0.0, stone_off.y, 0.0)).xyz * 0.32);
		v_gloss = 0.9;
	}
"

## The mud lies on the shore however the land folds under it: it is drawn a hand's breadth nearer to you.
const OVER := "
	if (pebbles && UV2.y > 0.0) {
		VERTEX += transpose(mat3(MODEL_MATRIX)) * normalize(CAMERA_POSITION_WORLD - v_land) * 0.3 / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	}
"
## Round the mud the shore is wet: darkest where the mud ends, dry again a few steps out. It only darkens
## what lies there already.
const WET := "shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 77;      // the mud, the boat and the bones are wet enough
varying vec2 on;
varying vec3 at_land;
float grain(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + 1.0, vec2(127.1, 311.7)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
void vertex() {
	on = UV;
	at_land = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += normalize(CAMERA_POSITION_WORLD - at_land) * 0.3;
}
void fragment() {
	float way = 0.33 + 0.38 * sin(on.y * 0.62 + 2.6) * smoothstep(-1.5, 2.0, on.y);
	float off = abs(on.x - way) + (grain(at_land.xz * 0.9) - 0.5) * 1.5 + (grain(at_land.xz * 4.0) - 0.5) * 0.7 + (grain(at_land.xz * 17.0) - 0.5) * 0.3;
	float wet = smoothstep(4.4, 2.0, off) * smoothstep(-4.2, -2.0, on.y) * smoothstep(11.0, 8.0, on.y);
	ALBEDO = mix(vec3(1.0), vec3(0.30, 0.255, 0.205), wet);
}
"

static var _wet_mat: ShaderMaterial
static var _mats := {}
static var _hide: Shader
static var _rim: BeyondRim
var land: BeyondRimLand
var _here := {}                 # index in AT -> the home that stands there
var _due := 0.0


## For whoever plants things: [middle, radius].
static func taken() -> Array:
	return AT.map(func(h: Array) -> Array: return [Vector2(h[1], h[2]), float(KINDS[h[0]].keep) * float(KINDS[h[0]].size)])


## The nearest home of that creature: [kind, x, z, turn], or [].
static func home_near(mob: StringName, xz: Vector2, far: float) -> Array:
	var best := []
	for h: Array in AT:
		var d := xz.distance_to(Vector2(h[1], h[2]))
		if KINDS[h[0]].mob == mob and d < far:
			far = d
			best = h
	return best


func setup(on: BeyondRimLand) -> void:
	land = on
	_rim = on.rim
	for m: ShaderMaterial in _mats.values():
		_on_land(m)


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0 or land == null or not is_instance_valid(land.viewer):
		return
	_due = 0.6
	var p := land.viewer.global_position
	for i in AT.size():
		var h: Array = AT[i]
		var d := Vector2(p.x, p.z).distance_to(Vector2(h[1], h[2]))
		if _here.has(i):
			var n: Node3D = _here[i]
			if d > GOES:
				n.queue_free()
				_here.erase(i)
			elif d < FINDS_AT and not n.has_meta("finds_made"):
				PlaceFinds.fill(n, _on_ground(n, spots(h[0])) if n.has_node("Ground") else spots(h[0]), {"tier": 3 if h[0] == "raider_camp" else 2, "gently": true})
		elif d < COMES:
			var path := FILES % h[0]
			if ResourceLoader.has_cached(path) or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
				var mesh: ArrayMesh = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED else load(path)
				_here[i] = _stand(h, mesh)
				return                       # one at a time
			elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_request(path)


static func spots(kind: String) -> Array:
	var k: Dictionary = KINDS[kind]
	return k.finds.map(func(f: Array) -> Array: return [(f[0] as Vector3) * float(k.size)] + f.slice(1))


## Where the home follows the land's bumps, so does what lies in it.
func _on_ground(n: Node3D, some: Array) -> Array:
	return some.map(func(f: Array) -> Array: return [_lie(n, f[0])] + f.slice(1))


## The height of the ground as it is drawn: two flat triangles between four samples.
func _drawn(x: float, z: float) -> float:
	var rim := land.gen.rim
	var at := (Vector2(x, z) - rim.origin) / BeyondRim.SPACING
	var i := at.floor()
	var f := at - i
	var h := func(dx: int, dz: int) -> float:
		return rim.heights[(int(i.y) + dz) * rim.width + int(i.x) + dx]
	if f.x + f.y < 1.0:
		return h.call(0, 0) * (1.0 - f.x - f.y) + h.call(1, 0) * f.x + h.call(0, 1) * f.y
	return h.call(1, 1) * (f.x + f.y - 1.0) + h.call(0, 1) * (1.0 - f.x) + h.call(1, 0) * (1.0 - f.y)


func _lie(n: Node3D, at: Vector3) -> Vector3:
	var p := n.transform * at
	p.y = _drawn(p.x, p.z) + at.y
	return n.transform.affine_inverse() * p


## Everything near `p`, at once (pictures and tests).
func stand_all(p: Vector3) -> void:
	for i in AT.size():
		if not _here.has(i) and Vector2(p.x, p.z).distance_to(Vector2(AT[i][1], AT[i][2])) < COMES:
			_here[i] = _stand(AT[i], load(FILES % AT[i][0]))


## How one of `AT` stands in the land.
static func where(gen: BeyondWorldGen, h: Array) -> Transform3D:
	var lie := gen.normal_at(h[1], h[2]).lerp(Vector3.UP, 1.0 - float(KINDS[h[0]].tilt)).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, lie)) * Basis(Vector3.UP, deg_to_rad(float(h[3]))), Vector3(h[1], gen.height_at(h[1], h[2]), h[2]))


func _stand(h: Array, mesh: ArrayMesh) -> Node3D:
	var gen := land.gen
	var n := piece(h[0], mesh)
	n.transform = where(gen, h)
	add_child(n, true)          # two dens in sight: LynxDen and LynxDen2
	if mesh.has_meta("land"):
		var turn := Basis(Vector3.UP, deg_to_rad(float(h[3])))
		var g := _ground(mesh.get_meta("land"), Transform3D(turn.scaled(Vector3.ONE * float(KINDS[h[0]].size)), n.position))
		g.top_level = true
		n.add_child(g)
		for s: Node3D in n.get_node("Solid").get_children():
			s.position = _lie(n, s.position)
	if h[0] == "mud_slide":
		n.add_child(_wet(n, float(KINDS[h[0]].size)))
	return n


func _wet(n: Node3D, size: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 22
	const NZ := 34
	for j in NZ:
		for i in NX:
			var on := Vector2(lerpf(-5.2, 5.2, i / (NX - 1.0)), lerpf(-4.4, 11.0, j / (NZ - 1.0)))      # as homes.py counts: z grows toward the water
			var p := n.transform * Vector3(on.x * size, 0.0, -on.y * size)
			st.set_uv(on)
			st.add_vertex(Vector3(p.x, _drawn(p.x, p.z) + 0.04, p.z) - n.position)
	for j in NZ - 1:
		for i in NX - 1:
			var k := j * NX + i
			for c: int in [k, k + 1, k + NX, k + 1, k + NX + 1, k + NX]:
				st.add_index(c)
	if _wet_mat == null:
		_wet_mat = ShaderMaterial.new()
		_wet_mat.shader = Shader.new()
		_wet_mat.shader.code = WET
	var mi := MeshInstance3D.new()
	mi.name = "Wet"
	mi.mesh = st.commit()
	mi.material_override = _wet_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	mi.top_level = true
	mi.position = n.position
	return mi


## One home, standing by itself (tests/home_shots.gd uses it too).
static func piece(kind: String, mesh: ArrayMesh) -> Node3D:
	var k: Dictionary = KINDS[kind]
	var shape: Dictionary = mesh.get_meta("shape")
	var n := Node3D.new()
	n.name = kind.to_pascal_case()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = Vector3.ONE * float(k.size)
	mi.lod_bias = 0.6
	mi.visibility_range_end = SEEN
	mi.visibility_range_end_margin = 20.0
	var light := Color.html(String(shape.get("light", "ffb450")))
	for i in mesh.get_surface_count():
		mi.set_surface_override_material(i, _material(mesh.surface_get_name(i), light, mesh.has_meta("land"), kind == "mud_slide"))
	if mesh.has_meta("land"):
		mi.extra_cull_margin = 3.0
	n.add_child(mi)
	if k.has("halo") and shape.has("halo"):
		MobHalo.lamp(n, Vector3(shape.halo[1], shape.halo[2], shape.halo[3]) * float(k.size), light, k.halo)
	var body := StaticBody3D.new()
	body.name = "Solid"
	for s: Array in k.solid:
		var cs := CollisionShape3D.new()
		cs.position = (s[0] as Vector3) * float(k.size)
		if s[1] is Vector3:
			var box := BoxShape3D.new()
			box.size = (s[1] as Vector3) * 2.0 * float(k.size)
			cs.shape = box
			cs.rotation.y = s[2]
		else:
			var post := CylinderShape3D.new()
			post.radius = float(s[1]) * float(k.size)
			post.height = float(s[2]) * float(k.size)
			cs.shape = post
		body.add_child(cs)
	n.add_child(body)
	return n


static func _draped(code: String) -> String:
	return code.replace("void vertex() {", RAGGED_HEAD + "void vertex() {" + DRAPE)


## Leaves a mark where it is drawn, so that what is laid over the shore later stays off it.
static func _marked(code: String) -> String:
	var at := code.find(";", code.find("render_mode")) + 1
	return code.insert(at, "\nstencil_mode write, 77;")


static func _material(part: String, light: Color, lies := false, stony := false) -> Material:
	var key := part + (light.to_html() if part == "glow" else "") + ("~" if lies else "") + ("^" if stony else "")
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial
	match part:
		"glow":
			m = ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = _draped(EMBER) if lies else EMBER
			m.set_shader_parameter("light", light)
		"crystal":
			m = ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "emission_color": Color(0.4, 0.35, 0.6), "emission_energy": 0.10, "specular_strength": 1.3, "specular_glossiness": 90.0, "rim_strength": 0.4})
		"wing":
			m = ArtStyle.creature_cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "flutter": 0.0, "trim_width": 0.0, "inner_color": Color(0.9, 0.9, 0.94), "darkest": 0.07, "translucency": 0.5})
		_:
			m = ShaderMaterial.new()
			if _hide == null:
				_hide = Shader.new()
				_hide.code = _draped(MobBody.HIDE.code).replace("v_obj = CUSTOM0", "v_land = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n" + OVER + "	v_obj = CUSTOM0") \
						.replace("void fragment() {", "void fragment() {" + RAGGED) \
						.replace("float kind = floor(v_code / 16.0);", "float kind = floor(v_code / 16.0); if (kind > 8.5) { kind = coat ? 8.0 : 0.0; }") \
						.replace("{ s = scales(q); depth = 0.008; }", "{ s = scales(v_face.y > 0.9 ? q * 2.1 : q); depth = 0.008; if (v_face.y > 0.9 && s.x > 0.45 && sn_noise(v_obj.xz * 7.0 + v_obj.y * 5.0) > 0.68) { discard; } }") \
						.replace("v_tight = kind", "if (coat) { v_gloss = 1.3; }\n	v_tight = kind") \
						.replace("vec3 emit = emission", STONES + "	vec3 emit = emission") \
						.replace("float mask = (v_code - kind * 16.0) / 15.0;", "float mask = v_code > 143.5 ? 0.0 : (v_code - kind * 16.0) / 15.0;")
				# a creature must be seen at night; a heap of earth must not shine
				for line in _hide.code.split("\n"):
					if "emit += moon_fill(" in line or "exp(-9.0 * max(dot(COLOR.rgb" in line:
						_hide.code = _hide.code.replace(line, "")
			m.shader = _hide
			if stony:
				m.shader = Shader.new()
				m.shader.code = _marked(_hide.code)
			for p: Array in [["base_color", Color.WHITE], ["rim_strength", 0.15], ["shadow_fill", 0.45], ["specular_strength", 0.4], ["specular_glossiness", 28.0], ["paint_strength", 0.12], ["fineness", 0.45], ["detail_end", 40.0], ["sheen", Color(0, 0, 0, 1)]]:
				m.set_shader_parameter(p[0], p[1])
	if lies:
		if not "bool drape" in m.shader.code:
			var sh := Shader.new()
			sh.code = _draped(m.shader.code)
			m.shader = sh
		m.set_shader_parameter("drape", true)
		m.set_shader_parameter("pebbles", stony)
	_on_land(m)
	_mats[key] = m
	return m


static func _on_land(m: ShaderMaterial) -> void:
	if _rim and "land_height" in m.shader.code:
		m.set_shader_parameter("land_height", _rim.height_map)
		m.set_shader_parameter("land_from", _rim.origin)
		m.set_shader_parameter("land_size", Vector2(_rim.width, _rim.rows) * BeyondRim.SPACING)


## The ground a home brings along (thrown up earth, sand it was built on) as a piece of the land itself:
## same material, same photos running through it, each corner at its own height over the land there.
func _ground(raw: Array, at: Transform3D) -> MeshInstance3D:
	var gen := land.gen
	var a := raw.duplicate()
	var verts: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var norms: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var cols := PackedColorArray()
	var g: Color = BeyondRim.colours(gen.rim.biome_at(at.origin.x, at.origin.z), at.origin.y, gen._n_detail.get_noise_2d(at.origin.x, at.origin.z))[0]
	var col := g.srgb_to_linear()
	col.b = 1.0 if gen.rim.inside_by(at.origin.x, at.origin.z) < 3.0 else 0.0      # as BeyondRimLand.arrays paints it
	col.a = minf(g.r, minf(g.g, g.b)) * 0.5
	var size := at.basis.get_scale().y
	for i in verts.size():
		var p := at * verts[i]
		var lie := gen.normal_at(p.x, p.z)
		verts[i] = Vector3(p.x, _drawn(p.x, p.z) + verts[i].y * size, p.z) - at.origin
		norms[i] = (Basis(Quaternion(Vector3.UP, lie)) * (Basis(at.basis.get_rotation_quaternion()) * norms[i])).lerp(lie, 0.6).normalized()      # steep banks would show the land's bare rock
		cols.append(col)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = BeyondTerrain._mesh(a)
	mi.material_override = land.material
	mi.visibility_range_end = SEEN
	mi.visibility_range_end_margin = 20.0
	mi.position = at.origin
	return mi
