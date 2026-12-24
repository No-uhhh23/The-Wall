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
	"tide_heap": {"mob": &"wreckback", "size": 1.5, "keep": 4.0, "tilt": 0.8, "stand": 5.0,
		"finds": [[Vector3(0.75, 0.62, -0.5), 180.0, "main", []], [Vector3(-1.6, 0.6, 1.3), 30.0, "small", ["conch", "creel", "bottles"]], [Vector3(2.3, 0.2, 1.5), 0.0, "hidden", ["purse"]]],
		"solid": [[Vector3(0.75, 1.2, -2.1), Vector3(0.35, 1.4, 0.35), 0.0], [Vector3(-0.35, 0.5, 0.8), Vector3(0.12, 0.8, 1.6), 0.0], [Vector3(1.85, 0.5, 0.8), Vector3(0.12, 0.8, 1.6), 0.0], [Vector3(-1.2, 0.2, 0.6), 0.8, 0.9]]},
	"scarab_mound": {"mob": &"sunjar_scarab", "size": 1.6, "keep": 4.0, "tilt": 0.5, "stand": 5.0, "halo": {"size": 1.5, "far": 260.0, "day": 0.12},
		"finds": [[Vector3(-1.7, 0.2, -1.7), 200.0, "main", ["jar"]], [Vector3(1.9, 0.2, -1.6), 0.0, "small", ["ore", "jar"]], [Vector3(-0.4, 0.05, 2.2), 0.0, "hidden", ["skull", "ore"]]],
		"solid": [[Vector3(-0.35, 1.2, 0.7), 0.80, 3.2], [Vector3(0.95, 0.9, 0.35), 0.62, 2.2], [Vector3(-1.35, 0.6, 0.1), 0.55, 1.6], [Vector3(0.35, 0.4, -0.45), 0.45, 1.1]]},
	"cobra_nest": {"mob": &"veil_cobra", "size": 1.3, "keep": 3.5, "tilt": 0.6, "stand": 4.0,
		"finds": [[Vector3(-0.55, 0.18, -0.55), 190.0, "main", ["jar"]], [Vector3(1.0, 0.15, -1.3), 10.0, "small", ["boots", "purse"]]],
		"solid": [[Vector3(0.1, 0.7, 1.55), Vector3(1.05, 1.1, 0.45), 0.0], [Vector3(1.6, 0.3, 0.7), 0.55, 1.0], [Vector3(-1.6, 0.3, 0.7), 0.55, 1.0], [Vector3(1.7, 0.3, -0.5), 0.5, 0.9], [Vector3(-1.7, 0.3, -0.5), 0.5, 0.9]]},
	"quill_wallow": {"mob": &"thunderquill", "size": 1.35, "keep": 3.5, "tilt": 0.8, "stand": 8.0,
		"finds": [[Vector3(-0.8, 0.0, 0.7), 60.0, "main", ["pack"]], [Vector3(0.9, 0.0, -0.8), 0.0, "small", ["quiver"]], [Vector3(2.7, 0.15, 1.2), 0.0, "hidden", ["boots", "purse"]]],
		"solid": []},
	"horn_stone": {"mob": &"obsidian_rhino", "size": 1.5, "keep": 4.0, "tilt": 0.3, "stand": 9.0, "halo": {"size": 1.6, "far": 160.0, "day": 0.05},
		"finds": [[Vector3(-1.5, 0.05, -1.4), 160.0, "main", ["ore"]], [Vector3(0.9, 0.05, 1.8), 0.0, "hidden", ["strongbox", "ore"]]],
		"solid": [[Vector3(0, 1.2, 0.2), Vector3(1.3, 1.7, 0.95), 0.0], [Vector3(0.5, 2.9, 0.25), Vector3(0.8, 0.8, 0.7), 0.0]]},
	"crawler_cone": {"mob": &"vent_crawler", "size": 1.6, "keep": 4.0, "tilt": 0.3, "stand": 5.0, "halo": {"size": 2.4, "far": 320.0, "day": 0.25},
		"finds": [[Vector3(0.3, 0.05, -1.05), 170.0, "main", ["ore"]], [Vector3(-2.0, 0.05, 2.0), 0.0, "small", ["ore", "skull"]]],
		"solid": [[Vector3(0, 0.4, 0.35), 1.35, 1.0], [Vector3(0, 1.4, 0.35), 0.75, 2.0], [Vector3(1.45, 0.4, -0.55), 0.65, 1.2], [Vector3(-1.35, 0.3, -0.65), 0.5, 0.9]]},
	"mud_slide": {"mob": &"lakemaw", "size": 1.35, "keep": 4.0, "tilt": 0.7, "stand": 9.0,
		"finds": [[Vector3(-1.35, 0.78, 0.35), 230.0, "main", ["creel"]], [Vector3(1.7, 0.7, 1.7), 0.0, "small", ["boots", "purse"]], [Vector3(-2.1, 0.1, 2.6), 0.0, "hidden", ["bottles", "strongbox"]]],
		"solid": [[Vector3(-1.35, 0.6, -0.1), Vector3(0.55, 0.4, 1.3), 2.5]]},
	"otter_holt": {"mob": &"moon_otter", "size": 1.3, "keep": 3.5, "tilt": 0.4, "stand": 4.0,
		"finds": [[Vector3(-1.75, 0.10, -0.35), 215.0, "main", ["creel"]], [Vector3(1.55, 0.1, -1.2), 0.0, "small", ["conch"]], [Vector3(1.4, 0.4, 1.4), 0.0, "hidden", ["purse", "bottles"]]],
		"solid": [[Vector3(0.18, 1.2, 0.55), 0.62, 2.7], [Vector3(0, 0.4, 0.8), Vector3(1.5, 0.7, 0.8), 0.0]], "halo": {"size": 0.5, "far": 120.0, "day": 0.1}},
	"raider_camp": {"mob": &"sandscale_raider", "size": 1.2, "keep": 6.0, "tilt": 0.6, "stand": 4.0, "halo": {"size": 1.6, "far": 420.0, "day": 0.2},
		"finds": [[Vector3(1.9, 0.08, -0.9), 200.0, "main", []], [Vector3(-1.6, 0.08, 0.3), 30.0, "small", ["bottles", "sack"]], [Vector3(2.6, 0.05, 1.9), 0.0, "small", ["quiver", "boots"]], [Vector3(-2.7, 0.05, 1.6), 0.0, "hidden", ["purse"]]],
		"solid": [[Vector3(2.35, 0.4, -0.55), Vector3(0.45, 0.45, 0.35), 0.5], [Vector3(-2.55, 0.5, -0.9), 0.35, 1.0], [Vector3(0, 0.3, -0.9), 0.55, 0.7], [Vector3(2.75, 0.9, 1.2), 0.12, 1.8]]},
}

## [kind, x, z, turn in degrees].
const AT := [
	["tusk_ring", -3743, -372, 346], ["tusk_ring", -2756, -189, 232], ["tusk_ring", -4007, -516, 316],
	["lynx_den", -3379, -76, -28], ["lynx_den", -3853, -105, 123], ["lynx_den", -3122, 156, -143],
	["owl_roost", -3636, -1544, 320], ["owl_roost", -2592, -1909, 59], ["owl_roost", -4200, -1660, 327],
	["skua_ledge", -3615, -4362, 199], ["skua_ledge", -3463, -4645, 264], ["skua_ledge", -3346, -4406, 44],
	["false_beacon", 386, -6550, -155], ["false_beacon", -202, -6758, -174], ["false_beacon", -3199, -4724, 28],
	["tide_heap", 459, -6266, 110], ["tide_heap", -121, -6443, 35], ["tide_heap", -405, -6490, 171],
	["scarab_mound", 2251, -4124, 28], ["scarab_mound", 3028, -4778, 283], ["scarab_mound", 3297, -4301, 215],
	["cobra_nest", 2333, -4923, 119], ["cobra_nest", 2532, -4528, 212], ["cobra_nest", 2711, -4317, 280],
	["raider_camp", 3023, -4267, 251], ["raider_camp", 2641, -4860, 304], ["raider_camp", 2845, -4066, 210],
	["quill_wallow", 4180, -1556, 89], ["quill_wallow", 4145, -1286, 359], ["quill_wallow", 2554, -2532, 208],
	["horn_stone", 2867, 764, 217], ["horn_stone", 3871, 106, 62], ["horn_stone", 3195, 767, 154],
	["crawler_cone", 3388, -419, 164], ["crawler_cone", 2394, 2, 316], ["crawler_cone", 3541, 397, 296],
	["mud_slide", 2436, -1228, 43], ["mud_slide", 3416, -1348, 178], ["mud_slide", 2684, -1122, 137],
	["otter_holt", 2507, -3181, 5], ["otter_holt", -3403, -1328, 157], ["otter_holt", -3194, 753, -51],
]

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
varying vec3 v_land;
"
const RAGGED := "
	if (land_size.x > 0.0 && (v_code < 15.5 || v_code > 127.5) && length(VERTEX) < 120.0) {
		float over = v_land.y - texture(land_height, (v_land.xz - land_from + 4.0) / land_size).r;
		float edge = sn_noise(v_land.xz * 1.7) * 0.5 + sn_noise(v_land.xz * 6.3 + 9.0) * 0.3 + sn_noise(v_land.xz * 21.0) * 0.2;
		if (over < edge * 0.22) { discard; }
	}
"

static var _mats := {}
static var _hide: Shader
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
	for part: String in ["hide", "hair"]:
		var m: ShaderMaterial = _material(part, Color.WHITE)
		m.set_shader_parameter("land_height", on.rim.height_map)
		m.set_shader_parameter("land_from", on.rim.origin)
		m.set_shader_parameter("land_size", Vector2(on.rim.width, on.rim.rows) * BeyondRim.SPACING)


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
				PlaceFinds.fill(n, spots(h[0]), {"tier": 3 if h[0] == "raider_camp" else 2, "gently": true})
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


## Everything near `p`, at once (pictures and tests).
func stand_all(p: Vector3) -> void:
	for i in AT.size():
		if not _here.has(i) and Vector2(p.x, p.z).distance_to(Vector2(AT[i][1], AT[i][2])) < COMES:
			_here[i] = _stand(AT[i], load(FILES % AT[i][0]))


func _stand(h: Array, mesh: ArrayMesh) -> Node3D:
	var gen := land.gen
	var n := piece(h[0], mesh)
	var lie := gen.normal_at(h[1], h[2]).lerp(Vector3.UP, 1.0 - float(KINDS[h[0]].tilt)).normalized()
	n.basis = Basis(Quaternion(Vector3.UP, lie)) * Basis(Vector3.UP, deg_to_rad(float(h[3])))
	n.position = Vector3(h[1], gen.height_at(h[1], h[2]), h[2])
	add_child(n)
	return n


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
		mi.set_surface_override_material(i, _material(mesh.surface_get_name(i), light))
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


static func _material(part: String, light: Color) -> Material:
	var key := part + (light.to_html() if part == "glow" else "")
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial
	match part:
		"glow":
			m = ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = EMBER
			m.set_shader_parameter("light", light)
		"crystal":
			m = ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "emission_color": Color(0.4, 0.35, 0.6), "emission_energy": 0.10, "specular_strength": 1.3, "specular_glossiness": 90.0, "rim_strength": 0.4})
		"wing":
			m = ArtStyle.creature_cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "flutter": 0.0, "trim_width": 0.0, "inner_color": Color(0.9, 0.9, 0.94), "darkest": 0.07, "translucency": 0.5})
		_:
			m = ShaderMaterial.new()
			if _hide == null:
				_hide = Shader.new()
				_hide.code = MobBody.HIDE.code.replace("void vertex() {", RAGGED_HEAD + "void vertex() {\n	v_land = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;").replace("void fragment() {", "void fragment() {" + RAGGED)
				# a creature must be seen at night; a heap of earth must not shine
				for line in _hide.code.split("\n"):
					if "emit += moon_fill(" in line or "exp(-9.0 * max(dot(COLOR.rgb" in line:
						_hide.code = _hide.code.replace(line, "")
			m.shader = _hide
			for p: Array in [["base_color", Color.WHITE], ["rim_strength", 0.15], ["shadow_fill", 0.45], ["specular_strength", 0.4], ["specular_glossiness", 28.0], ["paint_strength", 0.12], ["fineness", 0.45], ["detail_end", 40.0], ["sheen", Color(0, 0, 0, 1)]]:
				m.set_shader_parameter(p[0], p[1])
	_mats[key] = m
	return m
