@tool
class_name ShaftGate
extends Node3D
## One ancient gate around a shaft mouth in the Wall. Built in code by
## OutpostBuilder._build_shaft (the trigger, labels and tunnel rock stay there).
##
## Every gate is older than the outpost: carved jambs, an arch of worn
## voussoirs, a frieze, a tympanum over the tunnel, two guardian statues,
## braziers, a flagstone forecourt with an inlaid medallion, and a crest
## sculpture on top. Each one is dressed for the region its shaft leads to
## (see STYLES): Verdant Vale gates are cream sandstone with vines and a sun
## tree, Frostpeak gates are blue stone under snow and icicles with a crown of
## ice, Ashen Reach gates are basalt with ember-lit cracks and a horned skull,
## and so on. Age shows everywhere: relief worn smooth in patches, faded paint
## in the recesses, cracks, moss, fallen blocks, a broken guardian here and
## there.
##
## Local frame: x along the Wall, y up, +z out of the Wall toward the forest.
## The mouth is x in [-w/2, w/2], y in [0, h]; the tunnel runs to -z.
## Geometry goes through TownMesh (one mesh, one body per gate). Surfaces
## whose key starts with "g_" get this region's materials after commit.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const Cobbles := preload("res://scripts/outpost/town/cobbles.gd")
const SHADER := preload("res://scenes/wall/materials/ancient_stone.gdshader")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const Block := preload("res://scripts/wall/carved_block.gd")

## Spawn (BeyondTravel.SPAWNS key) -> region style.
const SPAWN_REGION := {
	&"verdant_gate": "verdant", &"amber_meadow": "verdant", &"southmarch_fields": "verdant",
	&"deepwood_hollow": "deepwood", &"old_root_grove": "deepwood",
	&"frostpeak_ledge": "frost",
	&"mirefen_shallows": "mire", &"sunken_fen": "mire",
	&"sunscar_mesa": "sunscar", &"redrock_canyon": "sunscar",
	&"ashen_verge": "ashen", &"cinder_hollow": "ashen",
	&"shimmer_glade": "shimmer", &"glasswind_steppe": "shimmer",
	&"stonehorn_rise": "stonehorn", &"highcrag_pass": "stonehorn",
	&"everfall": "everfall", &"saltmirror": "saltmirror", &"nightfold": "nightfold", &"wreckers_shore": "shore",
}

## Region looks. motifs: panel motifs (see ancient_stone.gdshader), frieze:
## frieze motifs, medal: forecourt medallion motif.
## arch: round | pointed | corbel | lintel | pylon.
## head: hood | antlers | crown | sun | horned_helm | veil | ram.
## item: staff | spear | sword | lantern | orb | axe.
const STYLES := {
	"verdant": {
		"stone": Color(0.76, 0.7, 0.56), "groove": Color(0.33, 0.31, 0.24), "pigment": Color(0.75, 0.48, 0.2), "pigment_amt": 0.35,
		"moss": 0.75, "lichen": 0.35, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.5, "cracks": 0.35,
		"motifs": Vector3i(2, 0, 3), "frieze": Vector3i(8, 8, 11), "medal": 10,
		"glow": Color(0.72, 1.0, 0.45), "glow_energy": 1.6, "crack_glow": 0.0,
		"arch": "round", "head": "hood", "item": "staff",
		"fire": Color(1.0, 0.62, 0.3), "veil": Color(0.55, 0.95, 0.5), "title_color": Color(0.85, 1.0, 0.7),
	},
	"deepwood": {
		"stone": Color(0.44, 0.47, 0.4), "groove": Color(0.16, 0.19, 0.15), "pigment": Color(0.3, 0.55, 0.45), "pigment_amt": 0.25,
		"moss": 0.85, "lichen": 0.25, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.6, "cracks": 0.45, "moss_color": Color(0.25, 0.35, 0.17),
		"motifs": Vector3i(10, 2, 7), "frieze": Vector3i(8, 9, 8), "medal": 7,
		"glow": Color(0.35, 1.0, 0.75), "glow_energy": 2.2, "crack_glow": 0.0,
		"arch": "pointed", "head": "antlers", "item": "spear",
		"fire": Color(0.45, 1.0, 0.7), "veil": Color(0.3, 0.9, 0.65), "title_color": Color(0.6, 1.0, 0.85),
	},
	"frost": {
		"stone": Color(0.66, 0.71, 0.79), "groove": Color(0.18, 0.22, 0.32), "pigment": Color(0.25, 0.4, 0.75), "pigment_amt": 0.35,
		"moss": 0.05, "lichen": 0.25, "cover": 0.8, "cover_color": Color(0.93, 0.96, 1.0), "wear": 0.4, "cracks": 0.5,
		"motifs": Vector3i(6, 3, 0), "frieze": Vector3i(8, 11, 8), "medal": 6,
		"glow": Color(0.55, 0.85, 1.0), "glow_energy": 2.4, "crack_glow": 0.0,
		"arch": "corbel", "head": "crown", "item": "sword",
		"fire": Color(0.55, 0.8, 1.0), "veil": Color(0.6, 0.85, 1.0), "title_color": Color(0.8, 0.92, 1.0),
	},
	"mire": {
		"stone": Color(0.4, 0.44, 0.38), "groove": Color(0.13, 0.16, 0.12), "pigment": Color(0.55, 0.5, 0.2), "pigment_amt": 0.2,
		"moss": 0.8, "lichen": 0.4, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.65, "cracks": 0.5, "moss_color": Color(0.22, 0.3, 0.16),
		"motifs": Vector3i(5, 9, 7), "frieze": Vector3i(8, 9, 11), "medal": 0,
		"glow": Color(0.6, 1.0, 0.35), "glow_energy": 2.0, "crack_glow": 0.0,
		"arch": "round", "head": "hood", "item": "lantern",
		"fire": Color(0.6, 1.0, 0.4), "veil": Color(0.5, 0.85, 0.35), "title_color": Color(0.8, 1.0, 0.6),
	},
	"sunscar": {
		"stone": Color(0.82, 0.55, 0.38), "groove": Color(0.4, 0.22, 0.15), "pigment": Color(0.2, 0.38, 0.75), "pigment_amt": 0.6,
		"moss": 0.0, "lichen": 0.2, "cover": 0.55, "cover_color": Color(0.92, 0.76, 0.52), "wear": 0.55, "cracks": 0.45,
		"motifs": Vector3i(4, 3, 1), "frieze": Vector3i(8, 8, 9), "medal": 4,
		"glow": Color(1.0, 0.78, 0.35), "glow_energy": 1.8, "crack_glow": 0.0,
		"arch": "pylon", "head": "sun", "item": "spear",
		"fire": Color(1.0, 0.6, 0.25), "veil": Color(1.0, 0.7, 0.35), "title_color": Color(1.0, 0.86, 0.55),
	},
	"ashen": {
		"stone": Color(0.25, 0.23, 0.24), "groove": Color(0.08, 0.07, 0.07), "pigment": Color(0.6, 0.12, 0.08), "pigment_amt": 0.4,
		"moss": 0.0, "lichen": 0.1, "cover": 0.35, "cover_color": Color(0.55, 0.53, 0.52), "wear": 0.45, "cracks": 0.55,
		"motifs": Vector3i(7, 3, 1), "frieze": Vector3i(8, 9, 8), "medal": 7,
		"glow": Color(1.0, 0.42, 0.12), "glow_energy": 1.6, "crack_glow": 0.9,
		"arch": "pointed", "head": "horned_helm", "item": "sword",
		"fire": Color(1.0, 0.45, 0.15), "veil": Color(1.0, 0.4, 0.2), "title_color": Color(1.0, 0.7, 0.5),
	},
	"shimmer": {
		"stone": Color(0.66, 0.64, 0.71), "groove": Color(0.36, 0.33, 0.45), "pigment": Color(0.45, 0.3, 0.7), "pigment_amt": 0.35,
		"moss": 0.15, "lichen": 0.3, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.35, "cracks": 0.3,
		"motifs": Vector3i(6, 7, 0), "frieze": Vector3i(11, 8, 11), "medal": 7,
		"glow": Color(0.78, 0.55, 1.0), "glow_energy": 2.6, "crack_glow": 0.0,
		"arch": "round", "head": "veil", "item": "orb",
		"fire": Color(0.8, 0.6, 1.0), "veil": Color(0.75, 0.55, 1.0), "title_color": Color(0.9, 0.8, 1.0),
	},
	"stonehorn": {
		"stone": Color(0.6, 0.58, 0.55), "groove": Color(0.24, 0.23, 0.22), "pigment": Color(0.7, 0.25, 0.15), "pigment_amt": 0.3,
		"moss": 0.35, "lichen": 0.75, "cover": 0.2, "cover_color": Color(0.92, 0.94, 0.98), "wear": 0.55, "cracks": 0.5,
		"motifs": Vector3i(1, 0, 3), "frieze": Vector3i(8, 8, 1), "medal": 0,
		"glow": Color(1.0, 0.9, 0.6), "glow_energy": 1.6, "crack_glow": 0.0,
		"arch": "lintel", "head": "ram", "item": "axe",
		"fire": Color(1.0, 0.65, 0.3), "veil": Color(0.85, 0.75, 1.0), "title_color": Color(1.0, 0.9, 0.7),
	},
	# The four lands of the north.
	"everfall": {
		"stone": Color(0.6, 0.5, 0.39), "groove": Color(0.26, 0.17, 0.11), "pigment": Color(0.62, 0.24, 0.1), "pigment_amt": 0.3,
		"moss": 0.55, "lichen": 0.45, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.6, "cracks": 0.45, "moss_color": Color(0.42, 0.27, 0.1),
		"motifs": Vector3i(10, 2, 0), "frieze": Vector3i(8, 11, 8), "medal": 10,
		"glow": Color(1.0, 0.68, 0.3), "glow_energy": 1.4, "crack_glow": 0.0,
		"arch": "round", "head": "antlers", "item": "staff",
		"fire": Color(1.0, 0.6, 0.28), "veil": Color(1.0, 0.65, 0.35), "title_color": Color(1.0, 0.82, 0.6),
	},
	"saltmirror": {
		"stone": Color(0.72, 0.68, 0.66), "groove": Color(0.34, 0.29, 0.29), "pigment": Color(0.5, 0.32, 0.34), "pigment_amt": 0.2,
		"moss": 0.0, "lichen": 0.1, "cover": 0.6, "cover_color": Color(0.88, 0.85, 0.84), "wear": 0.65, "cracks": 0.55,
		"motifs": Vector3i(6, 4, 0), "frieze": Vector3i(11, 9, 11), "medal": 6,
		"glow": Color(1.0, 0.86, 0.82), "glow_energy": 1.4, "crack_glow": 0.0,
		"arch": "corbel", "head": "veil", "item": "orb",
		"fire": Color(1.0, 0.75, 0.55), "veil": Color(1.0, 0.85, 0.85), "title_color": Color(1.0, 0.92, 0.9),
	},
	"nightfold": {
		"stone": Color(0.27, 0.29, 0.36), "groove": Color(0.07, 0.08, 0.12), "pigment": Color(0.18, 0.3, 0.55), "pigment_amt": 0.3,
		"moss": 0.4, "lichen": 0.15, "cover": 0.0, "cover_color": Color(1, 1, 1), "wear": 0.5, "cracks": 0.5, "moss_color": Color(0.1, 0.2, 0.24),
		"motifs": Vector3i(7, 0, 5), "frieze": Vector3i(9, 8, 11), "medal": 7,
		"glow": Color(0.4, 0.75, 1.0), "glow_energy": 2.0, "crack_glow": 0.0,
		"arch": "pointed", "head": "veil", "item": "lantern",
		"fire": Color(0.45, 0.75, 1.0), "veil": Color(0.4, 0.65, 1.0), "title_color": Color(0.7, 0.85, 1.0),
	},
	"shore": {
		"stone": Color(0.3, 0.31, 0.32), "groove": Color(0.1, 0.11, 0.11), "pigment": Color(0.45, 0.4, 0.28), "pigment_amt": 0.2,
		"moss": 0.45, "lichen": 0.5, "cover": 0.15, "cover_color": Color(0.6, 0.62, 0.6), "wear": 0.7, "cracks": 0.55, "moss_color": Color(0.2, 0.26, 0.2),
		"motifs": Vector3i(5, 1, 9), "frieze": Vector3i(8, 8, 9), "medal": 0,
		"glow": Color(0.75, 0.95, 0.9), "glow_energy": 1.5, "crack_glow": 0.0,
		"arch": "lintel", "head": "hood", "item": "lantern",
		"fire": Color(1.0, 0.7, 0.4), "veil": Color(0.6, 0.85, 0.85), "title_color": Color(0.85, 0.97, 0.95),
	},
}

static var _mat_cache := {}

var region := "verdant"
var gate_seed := 0
var mouth_width := 8.0
var mouth_height := 12.0
var tunnel_depth := 18.0
## Height of the top of the gate (its cornice). Set by build().
var top_y := 20.0
## Its place beyond the Wall (BeyondTravel.SPAWNS key): then the gate itself is a model hewn into the crag there
## (BeyondArch._hew), and only its forecourt, its fires and what has grown about it are made here.
var hewn := &""
var front: PackedFloat32Array     # how far out the face stands (models/gates/gates.json), for what grows on it
var great: Array[Vector3] = []      # the great keepers beside a hewn arch: where (x), how far they reach to each side, how high
var own_cover := Color.WHITE     # what blows about there, and lies on ledges
var own_rock: Material            # and the land's own rock, for what stands in the forecourt
var own_stone := Color.BLACK      # the land's rock there: what is made here is cut from it too

var _st: Dictionary
var _rng := RandomNumberGenerator.new()
var _tm := TownMesh.new()
var _spin: Array = []    # [Node3D, axis, speed]
var _bob: Array = []     # [Node3D, base y, phase]
var _flames: Array = []  # OmniLight3D
## The carved blocks stand twice: sculpted ones for close by, plain boxes
## (_far_tm) for further off. _process swaps them.
const SCULPT_RANGE := 34.0
const PANELS := {"g_carved": Vector2(1.5, 2.1), "g_ashlar": Vector2(1.9, 0.9), "g_frieze": Vector2(3.6, 1.3)}
var _far_tm := TownMesh.new()
var _blocks: Array = []      # [xf, size, mat, taper]
var _near_node: Node3D
var _far_node: MeshInstance3D
var _look := 0.0
var _t := 0.0


## One of a region's stone materials ("g_carved", "g_ashlar", "g_frieze",
## "g_rough"...), shared with the gates. Used by CarvedDoorway.
static func region_material(p_region: String, kind: String) -> Material:
	var g := ShaftGate.new()
	g.region = p_region if STYLES.has(p_region) else "verdant"
	g._st = STYLES[g.region]
	var m := g._mat(kind)
	g.free()
	return m


static func region_for_spawn(spawn: StringName) -> String:
	return SPAWN_REGION.get(spawn, "verdant")


var _left: Array[Callable] = []      # what the drawing left for the main thread: nodes, shapes, materials


## Runs `piece` on the main thread: now if this is it, or once the drawing is done.
func _by_main(piece: Callable) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		piece.call()
	else:
		_left.append(piece)


## How high the top of the gate will be, known before it is built.
func top_of(p_region: String) -> float:
	_st = STYLES[p_region if STYLES.has(p_region) else "verdant"]
	return _arch_top(mouth_width * 0.5, _spring()) + 4.2


func build(p_region: String, p_seed: int) -> void:
	region = p_region if STYLES.has(p_region) else "verdant"
	gate_seed = p_seed
	_st = STYLES[region]
	if hewn != &"":
		_st = _st.duplicate()
		_st.stone = own_stone
		_st.cover_color = own_cover
		_st.groove = own_stone.darkened(0.62)
		_st.pigment_amt = 0.0
	_rng.seed = p_seed * 7919 + 17
	var hw := mouth_width * 0.5
	var spring := _spring()
	var crown := _arch_top(hw, spring)
	top_y = top_of(region)
	var court := _court_args()
	await Pace.on_worker(func() -> void: Cobbles.court.callv(court), "gate: court stones")   # nothing else is using Cobbles now
	# All of it is only numbers until it is committed, so it is drawn beside the
	# game (a guardian alone held a frame for 30 ms).
	await Pace.on_worker(func() -> void:
		_forecourt(hw)
		if hewn != &"":
			_tm.add_shape(_box_shape(Vector3(hw * 2.0 + 2.0, 2.0, tunnel_depth + 1.0)), Transform3D(Basis(), Vector3(0, -0.96, -tunnel_depth * 0.5 + 0.3)))      # solid underfoot, however the land lies below
			for side: float in [-1.0, 1.0]:
				_brazier(side)
			_rubble(hw)
			_extras(hw, spring, crown)
			return
		_jambs(hw, spring)
		_facade(hw, spring, crown)
		_arch(hw, spring)
		_tympanum(hw, spring)
		_tunnel(hw)
		for side: float in [-1.0, 1.0]:
			var broken := _rng.randf() < 0.28
			_guardian(side, broken)
			_brazier(side)
		_rubble(hw)
		_extras(hw, spring, crown), "gate: drawn")
	if not is_inside_tree():
		return
	for piece in _left:
		piece.call()
		await Pace.rest("gate: piece")
		if not is_inside_tree():
			return
	_left.clear()
	var mi := _tm.commit(self, "Stone")
	if mi:
		_apply_mats(mi)
		mi.set_instance_shader_parameter("gate_seed", float(p_seed % 97) * 1.7)
	_far_node = _far_tm.commit(self, "StoneFar")
	if _far_node:
		_apply_mats(_far_node)
		_far_node.set_instance_shader_parameter("gate_seed", float(p_seed % 97) * 1.7)
	await _sculpt()
	set_process(not _spin.is_empty() or not _bob.is_empty() or not _flames.is_empty())


## One block of cut stone (size, turn and place in the current frame).
func _stone(c: Vector3, size: Vector3, mat: String, rot_deg := Vector3.ZERO, collide := true, taper := 0.0) -> void:
	var xf := _tm.xf * Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c)
	_blocks.append([xf, size, mat, taper])
	if taper == 0.0:
		_far_tm.xf = xf
		_far_tm.box(Vector3.ZERO, size, mat, Vector3.ZERO, false)
	if collide:
		_tm.add_shape(_box_shape(size), Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c))


func _sculpt() -> void:
	_near_node = Node3D.new()
	_near_node.name = "Sculpted"
	_near_node.visible = false
	add_child(_near_node)
	# every block carved at once, spread over the cores, while the screen plays
	var blocks := _blocks.duplicate()
	var got: Array = []
	for i in blocks.size():
		got.append([])
	var carve := func(i: int) -> void:
		var b: Array = blocks[i]
		var step := 0.065 if (b[0] as Transform3D).origin.y < 7.5 else 0.13
		(got[i] as Array).append(Block.mesh(b[1], step, PANELS.get(b[2], Vector2.ZERO), b[3]))
	await Pace.on_worker(func() -> void:
		WorkerThreadPool.wait_for_group_task_completion(
				WorkerThreadPool.add_group_task(Pace.primed(carve, blocks.size(), "gate: sculpted blocks"), blocks.size(), Pace.crew(), true, "gate: sculpted blocks")), "gate: sculpted blocks")
	if not is_inside_tree():
		return
	_near_node.add_child(_shade(blocks))
	for i in blocks.size():
		var b: Array = blocks[i]
		var at: Transform3D = b[0]
		var mi := MeshInstance3D.new()
		mi.mesh = got[i][0]
		mi.transform = at
		mi.material_override = _mat(b[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # (_shade() does)
		mi.set_instance_shader_parameter("sculpted", 1.0)
		mi.set_instance_shader_parameter("gate_seed", float((gate_seed * 7 + i * 13) % 97) * 1.7)
		_near_node.add_child(mi)
		await Pace.rest("gate: sculpted block in")
		if not is_instance_valid(_near_node):
			return


## What casts the carved blocks' shadow: plain boxes, all in one piece, turned inside out. So only the sides
## away from the sun cast, and a sign cut into the sunny side does not lie in the shadow of the uncut box.
## The carving itself, drawn again for each distance of the sun's shadow, was a million triangles at a gate.
func _shade(blocks: Array) -> MeshInstance3D:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for b: Array in blocks:
		var at: Transform3D = b[0]
		var h: Vector3 = (b[1] as Vector3) * 0.5
		var lost: float = b[3]      # as Block.mesh has it: how much narrower at the top, and on which side
		var first := v.size()
		for k in 8:
			var p := Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)
			if k & 2 and lost != 0.0:
				p.x = (p.x + h.x * signf(lost)) * (1.0 - absf(lost)) - h.x * signf(lost)
			v.append(at * p)
		for side: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			for c: int in [0, 2, 1, 0, 3, 2]:
				idx.append(first + int(side[c]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var mi := MeshInstance3D.new()
	mi.name = "Shade"
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return mi


## A mesh of its own in the gate's stone (heads, boulders).
func _piece(m: Mesh, at: Transform3D, mat := "g_rough") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = _tm.xf * at
	mi.visibility_range_end = 140.0
	_by_main(func() -> void:
		mi.material_override = _mat(mat)
		add_child(mi))


const STILL_RANGE := 260.0      # past this nobody sees its stones turn or its flames flicker
var _still := false


func _process(delta: float) -> void:
	_t += delta
	_look -= delta
	if _look <= 0.0 and _near_node:
		_look = 0.25
		var cam := get_viewport().get_camera_3d()
		var near := cam != null and cam.global_position.distance_to(global_position) < SCULPT_RANGE * maxf(1.0, global_basis.x.length())
		_near_node.visible = near
		if _far_node:
			_far_node.visible = not near
		_still = cam != null and cam.global_position.distance_to(global_position) > STILL_RANGE
	if _still:
		return
	for s in _spin:
		(s[0] as Node3D).rotate_object_local(s[1], float(s[2]) * delta)
	for b in _bob:
		var n: Node3D = b[0]
		n.position.y = float(b[1]) + sin(_t * 0.7 + float(b[2])) * 0.35
	for i in _flames.size():
		var l: OmniLight3D = _flames[i]
		l.light_energy = 2.2 + sin(_t * 9.0 + i * 1.7) * 0.25 + sin(_t * 23.0 + i) * 0.15


# ---------------------------------------------------------------- materials

func _mat(kind: String) -> Material:
	if own_rock != null and kind in ["g_rough", "g_carved", "g_floor", "g_ashlar", "g_frieze", "g_boulder"]:
		return own_rock
	var key := region + String(hewn) + ":" + kind
	if _mat_cache.has(key):
		return _mat_cache[key]
	var st: Dictionary = _st
	var m: Material
	match kind:
		"g_boulder":      # broken rock about its foot: photographed, in the gate's own colour
			var rm: ShaderMaterial = preload("res://scripts/outpost/outpost_rock.gd").look("boulder").duplicate()
			rm.set_shader_parameter("own_color", st.stone)
			rm.set_shader_parameter("own_grey", 1.0)
			rm.set_shader_parameter("cap_amount", st.moss)
			m = rm
		"g_carved", "g_ashlar", "g_frieze", "g_rough", "g_medal", "g_court_medal", "g_inner", "g_floor", "g_tymp":
			var sm := ShaderMaterial.new()
			sm.shader = SHADER
			sm.set_shader_parameter("base_color", st.stone)
			sm.set_shader_parameter("groove_color", st.groove)
			sm.set_shader_parameter("pigment_color", st.pigment)
			sm.set_shader_parameter("pigment_amount", st.pigment_amt)
			sm.set_shader_parameter("moss_amount", st.moss)
			sm.set_shader_parameter("moss_color", st.get("moss_color", Color(0.33, 0.44, 0.2)))
			sm.set_shader_parameter("lichen_amount", st.lichen)
			sm.set_shader_parameter("cover_amount", st.cover)
			sm.set_shader_parameter("cover_color", st.cover_color)
			sm.set_shader_parameter("wear", st.wear)
			sm.set_shader_parameter("crack_amount", st.cracks)
			sm.set_shader_parameter("glow_color", st.glow)
			sm.set_shader_parameter("glow_energy", st.glow_energy)
			sm.set_shader_parameter("crack_glow", st.crack_glow * (0.6 if kind == "g_rough" else 1.0))
			sm.set_shader_parameter("motifs", st.motifs)
			match kind:
				"g_carved":
					sm.set_shader_parameter("style", 1)
					sm.set_shader_parameter("panel_size", Vector2(1.5, 2.1))
					sm.set_shader_parameter("border", 0.13)
					sm.set_shader_parameter("glow_energy", st.glow_energy * 0.5)
				"g_ashlar":
					sm.set_shader_parameter("style", 0)
					sm.set_shader_parameter("block_size", Vector2(1.9, 0.9))
					sm.set_shader_parameter("glow_energy", st.glow_energy * 0.4)
				"g_frieze", "g_tymp":
					sm.set_shader_parameter("style", 2)
					sm.set_shader_parameter("motifs", st.frieze)
					sm.set_shader_parameter("panel_size", Vector2(1.2, 1.3) if kind == "g_frieze" else Vector2(1.6, 1.9))
					sm.set_shader_parameter("border", 0.12)
				"g_rough":
					sm.set_shader_parameter("style", 3)
					sm.set_shader_parameter("glow_energy", 0.0)
					sm.set_shader_parameter("moss_amount", (st.moss as float) * 0.6)
				"g_medal":
					sm.set_shader_parameter("style", 4)
					sm.set_shader_parameter("motifs", Vector3i(st.medal, st.medal, st.medal))
					sm.set_shader_parameter("panel_size", Vector2(1.0, 1.0))
					sm.set_shader_parameter("glow_energy", st.glow_energy * 1.4)
					sm.set_shader_parameter("medal_size", 1.5)
				"g_court_medal":
					sm.set_shader_parameter("style", 4)
					# The frost gates' cut crystal reads as a blank slab this large: a frozen sun lies here instead.
					var sign_of: int = 4 if st.medal == 6 else st.medal
					sm.set_shader_parameter("motifs", Vector3i(sign_of, sign_of, sign_of))
					sm.set_shader_parameter("panel_size", Vector2(1.0, 1.0))
					sm.set_shader_parameter("glow_energy", st.glow_energy * 0.7)
					sm.set_shader_parameter("medal_size", 4.9)
					# Trodden dark, and swept: it lies under the first view of a land and must not outshine it.
					sm.set_shader_parameter("base_color", (st.stone as Color).darkened(0.30))
					sm.set_shader_parameter("cover_amount", (st.cover as float) * 0.3)
					sm.set_shader_parameter("lichen_amount", 0.0)
				"g_inner":
					sm.set_shader_parameter("style", 1)
					sm.set_shader_parameter("motifs", Vector3i(3, 3, (st.motifs as Vector3i).x))
					sm.set_shader_parameter("panel_size", Vector2(1.7, 2.3))
					sm.set_shader_parameter("border", 0.14)
					sm.set_shader_parameter("plain_panels", 0.45)
					sm.set_shader_parameter("glow_energy", st.glow_energy * 0.7)
					sm.set_shader_parameter("moss_amount", (st.moss as float) * 0.5)
					sm.set_shader_parameter("cover_amount", 0.0)
					sm.set_shader_parameter("streak_amount", 0.1)
				"g_floor":
					sm.set_shader_parameter("style", 0)
					sm.set_shader_parameter("block_size", Vector2(1.3, 1.0))
					sm.set_shader_parameter("moss_amount", minf((st.moss as float) + 0.25, 1.0))
					sm.set_shader_parameter("cover_amount", (st.cover as float) * 0.6)
					sm.set_shader_parameter("streak_amount", 0.0)
					sm.set_shader_parameter("relief", 0.7)
					sm.set_shader_parameter("glow_energy", 0.0)
					sm.set_shader_parameter("crack_glow", 0.0)
			m = sm
		"g_glow":
			m = ArtStyle.glow(st.glow, 3.0)
		"g_fire":
			m = ArtStyle.glow(st.fire, 4.5)
		"g_flame":
			m = preload("res://scripts/outpost/town/town_mats.gd").flame_material(st.fire)
		"g_ember":
			m = ArtStyle.glow((st.fire as Color).darkened(0.35), 2.0)
		"g_veil":
			var v := ArtStyle.glow(st.veil, 2.6)
			m = v
		"g_ice":
			m = ArtStyle.toon(Color(0.7, 0.86, 1.0), {"emission_color": Color(0.5, 0.75, 1.0), "emission_energy": 0.35,
				"specular_strength": 1.2, "specular_glossiness": 96.0, "rim_color": Color(0.8, 0.95, 1.0), "rim_strength": 0.9})
		"g_obsidian":
			m = ArtStyle.toon(Color(0.08, 0.07, 0.1), {"specular_strength": 1.4, "specular_glossiness": 120.0, "rim_color": Color(1.0, 0.5, 0.25), "rim_strength": 0.7})
		"g_crystal_violet", "g_crystal_ice":
			m = CrystalCluster.material(kind.trim_prefix("g_crystal_"))
		"g_crystal_obsidian":
			m = CrystalCluster.material("obsidian", 0.35)
		"g_crystal":
			m = ArtStyle.toon(st.glow.lightened(0.3), {"emission_color": st.glow, "emission_energy": 1.2,
				"specular_strength": 1.0, "specular_glossiness": 96.0, "rim_color": st.glow, "rim_strength": 1.0})
		"g_bronze":
			m = ArtStyle.toon(Color(0.36, 0.55, 0.45), {"specular_strength": 0.6, "specular_glossiness": 40.0})
		"g_gold":
			m = ArtStyle.toon(Color(0.86, 0.66, 0.3), {"specular_strength": 1.2, "specular_glossiness": 64.0, "rim_strength": 0.6})
		"g_sand":
			m = ArtStyle.toon((st.cover_color as Color).darkened(0.05), {"paint_strength": 0.25, "paint_scale": 1.5})
		"g_ash":
			m = ArtStyle.toon(Color(0.36, 0.34, 0.34), {"paint_strength": 0.25, "paint_scale": 1.5})
		"g_snow":
			m = ArtStyle.toon(Color(0.93, 0.95, 1.0), {"paint_strength": 0.12, "paint_scale": 1.5})
		"g_moss":
			m = ArtStyle.toon(Color(0.32, 0.46, 0.22), {"paint_strength": 0.3, "paint_scale": 2.0, "translucency": 0.4})
		"g_mossdark":
			m = ArtStyle.toon(Color(0.24, 0.3, 0.18), {"paint_strength": 0.3, "paint_scale": 2.0})
		"g_root":
			m = ArtStyle.toon(Color(0.33, 0.25, 0.18), {"paint_strength": 0.28, "paint_scale": 1.4})
		"g_reed":
			m = ArtStyle.toon(Color(0.55, 0.55, 0.3), {"paint_strength": 0.25, "paint_scale": 2.0})
		"g_leaf":
			m = ArtStyle.toon(Color(0.36, 0.55, 0.24) if hewn == &"" else Color(0.28, 0.38, 0.16), {"paint_strength": 0.3, "paint_scale": 2.0, "translucency": 0.5 if hewn == &"" else 0.15})
		"g_leaf2":
			m = ArtStyle.toon(Color(0.22, 0.4, 0.17) if hewn == &"" else Color(0.18, 0.27, 0.11), {"paint_strength": 0.3, "paint_scale": 2.0, "translucency": 0.5 if hewn == &"" else 0.15})
		"g_bloom":
			m = ArtStyle.toon(Color(0.95, 0.62, 0.7), {"paint_strength": 0.2})
		"g_bloom2":
			m = ArtStyle.toon(Color(1.0, 0.88, 0.45), {"paint_strength": 0.2})
		"g_water":
			m = TownMats.get_mat("water")
		"g_dark":
			m = ArtStyle.toon(Color(0.03, 0.03, 0.04), {"rim_strength": 0.0})
		_:
			m = TownMats.get_mat(kind)
	_mat_cache[key] = m
	return m


func _apply_mats(mi: MeshInstance3D) -> void:
	var am := mi.mesh as ArrayMesh
	for i in am.get_surface_count():
		var n := am.surface_get_name(i)
		if n.begins_with("g_"):
			am.surface_set_material(i, _mat(n))


# ---------------------------------------------------------------- layout

func _spring() -> float:
	match _st.arch:
		"lintel", "pylon":
			return mouth_height
		"corbel":
			return 9.5
		_:
			return 10.0


func _arch_top(hw: float, spring: float) -> float:
	match _st.arch:
		"round":
			return spring + hw + 1.3
		"pointed":
			return spring + hw * 1.45 + 1.3
		"corbel":
			return spring + 4.2 + 1.3
		_:
			return spring + 2.4


## Intrados (inner curve) of the arch, left spring to right spring.
func _intrados(hw: float, spring: float) -> Array:
	var pts: Array = []
	match _st.arch:
		"round":
			for i in 17:
				var a := PI - PI * i / 16.0
				pts.append(Vector2(cos(a) * hw, spring + sin(a) * hw))
		"pointed":
			var r := hw * 1.551         # its tip is 1.45 half widths up, as _arch_top() says
			var cx := r - hw
			var a_end := PI - acos(cx / r)   # where the left arc meets the middle
			for i in 9:
				var a := lerpf(PI, a_end, i / 8.0)
				pts.append(Vector2(cx + cos(a) * r, spring + sin(a) * r))
			for i in range(7, -1, -1):
				var p: Vector2 = pts[i]
				pts.append(Vector2(-p.x, p.y))
		"corbel":
			var steps := 4
			var x := -hw
			var y := spring
			pts.append(Vector2(x, y))
			for k in steps:
				y += 1.05
				pts.append(Vector2(x, y))
				x += hw / (steps + 0.6)
				pts.append(Vector2(x, y))
			for i in range(pts.size() - 1, -1, -1):
				var p: Vector2 = pts[i]
				if p.x < -0.01:
					pts.append(Vector2(-p.x, p.y))
		_:
			pts = [Vector2(-hw, spring), Vector2(hw, spring)]
	return pts


func _forecourt(hw: float) -> void:
	var tm := _tm
	# Flagstone apron, a half disc reaching out into the forest, slightly
	# ragged at the rim where the forest floor takes it back.
	var r := 11.0
	var n := 28
	var cz := 1.6
	var prev := Vector3.ZERO
	for i in n + 1:
		var a := PI * i / float(n)
		var rr := r * (0.9 + 0.12 * sin(a * 7.0 + gate_seed) + _rng.randf_range(-0.05, 0.05))
		var p := Vector3(cos(a) * rr * 1.15, 0.06, cz + sin(a) * rr * 0.75)
		if i > 0:
			tm.tri(Vector3(0, 0.06, cz), prev, p, "g_rough", [], [Vector3.UP, Vector3.UP, Vector3.UP])
		prev = p
	# What you stand on: where the land falls away under the stones, the court
	# is a low mound with sloping sides you can walk up, not a picture to sink
	# into. (Buried wherever the ground is level with it.)
	_mound(r * 1.15, r * 0.75, cz)
	# strip between the apron and the Wall
	tm.quad(Vector3(-r * 1.15, 0.06, cz), Vector3(r * 1.15, 0.06, cz), Vector3(r * 1.15, 0.06, 0.2), Vector3(-r * 1.15, 0.06, 0.2), "g_rough", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	_by_main(_lay_stones.bind(r * 1.15 * 1.04, r * 0.75 * 1.04, cz))
	# Inlaid medallion: the region's sign, worn by every boot that went through.
	_disc(Vector3(0, 0.15, cz + 3.2), Vector3.UP, 2.45, "g_court_medal", 40)
	# a kerb of cut stones around it
	_kerb(Vector3(0, 0, cz + 3.2))
	# Two worn steps up into the mouth (shallow: 6 cm each, walkable).
	if hewn == &"":
		tm.box(Vector3(0, 0.08, 0.9), Vector3(mouth_width + 1.0, 0.18, 1.4), "g_floor", Vector3.ZERO, false)


## The kerb round the medallion: wedge-cut blocks, no two worn alike.
func _kerb(c: Vector3) -> void:
	var m := Masonry.new(gate_seed * 13 + 5)
	m.ring(0.0, 0.185, 2.4, 2.86, 21, 0.03, 0.0, 0.035, 0.02, 0.012)
	_by_main(_set_kerb.bind(m, c))


func _set_kerb(m: Masonry, c: Vector3) -> void:
	var mat := Masonry.stone()
	mat.set_shader_parameter("stone_a", _st.stone)
	mat.set_shader_parameter("stone_b", (_st.stone as Color).lerp(_st.groove, 0.35))
	mat.set_shader_parameter("moss_color", _st.get("moss_color", Color(0.33, 0.44, 0.2)))
	mat.set_shader_parameter("moss", (_st.moss as float) * 0.6)
	var mi := m.commit(self, "Kerb", mat, false)
	mi.position = c
	mi.visibility_range_end = 90.0


func _court_args() -> Array:
	return [11.0 * 1.15 * 1.04, 11.0 * 0.75 * 1.04, 2.85, 3.2, (mouth_width + 1.0) * 0.5, 1.6]


## The court's paving: separate stones, worn and uneven, set in the rough bed.
func _lay_stones(rx: float, rz: float, cz: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Court"
	mi.mesh = Cobbles.court.callv(_court_args())
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/court_stones.gdshader")
	for k: String in ["face_relief", "face_paint"]:
		m.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % k))
	m.set_shader_parameter("stone", (_st.stone as Color).darkened(0.2 if hewn == &"" else 0.48))
	m.set_shader_parameter("joint", _st.groove)
	m.set_shader_parameter("moss_color", _st.get("moss_color", Color(0.33, 0.44, 0.2)))
	m.set_shader_parameter("moss", _st.moss)
	m.set_shader_parameter("cover_color", _st.cover_color)
	m.set_shader_parameter("cover", _st.cover)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	add_child(mi)


const MOUND_DROP := 2.6      # how far down the sides reach
const MOUND_OUT := 4.6       # and how far out

func _mound(rx: float, rz: float, cz: float) -> void:
	var top := PackedVector3Array()
	var foot := PackedVector3Array()
	var n := 24
	for i in n + 1:
		var a := PI * i / float(n)
		top.append(Vector3(cos(a) * rx * 0.98, 0.1, cz + sin(a) * rz * 0.98))
		foot.append(Vector3(cos(a) * (rx + MOUND_OUT), 0.1 - MOUND_DROP, cz + sin(a) * (rz + MOUND_OUT)))
	for i in n:
		_tm.quad(top[i], top[i + 1], foot[i + 1], foot[i], "g_rough")
	var pts := PackedVector3Array()
	pts.append_array(top)
	pts.append_array(foot)
	for x: float in [-1.0, 1.0]:
		pts.append(Vector3(x * rx, 0.1, -0.4))
		pts.append(Vector3(x * rx, -MOUND_DROP, -0.4))
	_tm.add_shape(TownMesh.hull_shape(pts), Transform3D.IDENTITY)


func _disc(c: Vector3, nrm: Vector3, radius: float, mat: String, sides: int) -> void:
	# Fan with UVs centred on the disc (medallion style in the shader).
	var b := Basis.looking_at(-nrm, Vector3.FORWARD if absf(nrm.y) > 0.9 else Vector3.UP)
	var u := b.x
	var v := b.y
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := c + (u * cos(a0) + v * sin(a0)) * radius
		var p1 := c + (u * cos(a1) + v * sin(a1)) * radius
		_tm.tri(c, p0, p1, mat, [Vector2.ZERO, Vector2(cos(a0), sin(a0)) * radius / (radius * 2.0), Vector2(cos(a1), sin(a1)) * radius / (radius * 2.0)], [nrm, nrm, nrm])


func _ring(c: Vector3, r0: float, r1: float, mat: String, sides: int) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_tm.quad(c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1, mat, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])


func _jambs(hw: float, spring: float) -> void:
	var tm := _tm
	var taper := 0.35 if _st.arch == "pylon" else 0.0
	for sx: float in [-1.0, 1.0]:
		var x0 := sx * (hw + 1.0)
		# base plinth (collides)
		_stone(Vector3(x0, 0.6, 1.3), Vector3(2.6, 1.2, 2.8), "g_ashlar")
		_stone(Vector3(x0, 1.3, 1.25), Vector3(2.3, 0.2, 2.6), "g_ashlar", Vector3.ZERO, false)
		# shaft of the jamb, carved all over
		var h := spring - 1.4 - 0.8
		if taper > 0.0:
			_tapered_box(Vector3(x0, 1.4, 1.2), Vector2(1.9, 2.2), Vector2(1.9 - taper, 2.2), h, "g_carved", sx)
			_stone(Vector3(x0, 1.4 + h / 2, 1.2), Vector3(1.9, h, 2.2), "g_carved", Vector3.ZERO, false, sx * taper / 1.9)
		else:
			_stone(Vector3(x0, 1.4 + h / 2, 1.2), Vector3(1.9, h, 2.2), "g_carved", Vector3.ZERO, false)
		tm.add_shape(_box_shape(Vector3(1.9, h, 2.2)), Transform3D(Basis(), Vector3(x0, 1.4 + h / 2, 1.2)))
		# glowing glyph inlay strip on the inner face
		tm.box(Vector3(sx * (hw + 0.04), 1.4 + h / 2, 1.6), Vector3(0.08, h - 0.6, 0.5), "g_inner", Vector3.ZERO, false)
		# capital: stepped blocks
		_stone(Vector3(x0, spring - 0.6, 1.25), Vector3(2.3, 0.4, 2.5), "g_ashlar", Vector3.ZERO, false)
		_stone(Vector3(x0, spring - 0.2, 1.3), Vector3(2.6, 0.4, 2.7), "g_frieze", Vector3.ZERO, false)


func _tapered_box(base: Vector3, bottom: Vector2, top: Vector2, h: float, mat: String, sx: float) -> void:
	# Leans inward toward the mouth (pylon gates): outer face slants.
	var b0 := bottom * 0.5
	var t0 := top * 0.5
	var shift := sx * (b0.x - t0.x)
	var c := [
		base + Vector3(-b0.x, 0, -b0.y), base + Vector3(b0.x, 0, -b0.y), base + Vector3(b0.x, 0, b0.y), base + Vector3(-b0.x, 0, b0.y),
		base + Vector3(-t0.x - shift, h, -t0.y), base + Vector3(t0.x - shift, h, -t0.y), base + Vector3(t0.x - shift, h, t0.y), base + Vector3(-t0.x - shift, h, t0.y),
	]
	_far_tm.quad(c[3], c[2], c[6], c[7], mat)   # front
	_far_tm.quad(c[1], c[0], c[4], c[5], mat)   # back
	_far_tm.quad(c[0], c[3], c[7], c[4], mat)   # left
	_far_tm.quad(c[2], c[1], c[5], c[6], mat)   # right
	_far_tm.quad(c[7], c[6], c[5], c[4], mat)   # top


func _box_shape(size: Vector3) -> Variant:
	return TownMesh.box_shape(size)


func _facade(hw: float, spring: float, crown: float) -> void:
	var tm := _tm
	var fw := hw + 4.4          # half width of the facade
	var zf := 0.45               # facade front
	var ft := crown + 0.2        # top of the plain wall, frieze above
	# Side walls of the facade, ashlar.
	for sx: float in [-1.0, 1.0]:
		var xa := sx * (hw + 2.3)
		var xb := sx * fw
		var cx := (xa + xb) * 0.5
		tm.box(Vector3(cx, ft / 2, zf / 2 + 0.05), Vector3(absf(xb - xa), ft, zf), "g_ashlar", Vector3.ZERO, false)
		# and on behind the jamb, or a slit stays open beside it
		tm.box(Vector3(sx * (hw + 1.175), spring / 2, zf / 2 + 0.05), Vector3(2.25, spring, zf), "g_ashlar", Vector3.ZERO, false)
		# rough rock-cut return where the facade meets the Wall
		tm.box(Vector3(sx * (fw + 0.8), ft * 0.45, 0.3), Vector3(1.8, ft * 0.9, 0.9), "g_rough", Vector3(0, 0, sx * 3.0), false)
	# Spandrels: from the arch extrados up to the frieze.
	var ex := _extrados(hw, spring)
	for i in ex.size() - 1:
		var a: Vector2 = ex[i]
		var b: Vector2 = ex[i + 1]
		tm.quad(Vector3(a.x, a.y, zf + 0.05), Vector3(b.x, b.y, zf + 0.05), Vector3(b.x, ft, zf + 0.05), Vector3(a.x, ft, zf + 0.05), "g_ashlar",
			[], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# fill beside the arch above the capitals
	for sx: float in [-1.0, 1.0]:
		var e: Vector2 = ex[0] if sx < 0 else ex[ex.size() - 1]
		var x_in := e.x
		var x_out := sx * (hw + 2.3)
		if absf(x_out) > absf(x_in):
			tm.quad(Vector3(x_in, spring, zf + 0.05), Vector3(x_out, spring, zf + 0.05), Vector3(x_out, ft, zf + 0.05), Vector3(x_in, ft, zf + 0.05), "g_ashlar",
				[], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# rock from the facade back into the hill, or one looks down behind it from the top
	tm.box(Vector3(0, ft + 0.5, -1.0), Vector3(fw * 2, 1.4, 2.8), "g_rough", Vector3.ZERO, false)
	# Frieze band and cornice across the top.
	_stone(Vector3(0, ft + 0.75, 0.75), Vector3(fw * 2 + 0.6, 1.5, 1.2), "g_frieze", Vector3.ZERO, false)
	_stone(Vector3(0, ft + 1.65, 0.95), Vector3(fw * 2 + 1.2, 0.3, 1.7), "g_ashlar", Vector3.ZERO, false)
	_stone(Vector3(0, ft + 2.0, 0.8), Vector3(fw * 2 + 0.8, 0.4, 1.4), "g_carved", Vector3.ZERO, false)
	top_y = ft + 2.2
	# pilasters at the outer edges
	for sx: float in [-1.0, 1.0]:
		_stone(Vector3(sx * (fw - 0.5), ft / 2, zf + 0.35), Vector3(1.0, ft, 0.6), "g_carved", Vector3.ZERO, false)


func _extrados(hw: float, spring: float) -> Array:
	var ins := _intrados(hw, spring)
	var out: Array = []
	if _st.arch in ["lintel", "pylon"]:
		return [Vector2(-hw - 2.3, spring + 2.4), Vector2(hw + 2.3, spring + 2.4)]
	var ring := 1.3
	for i in ins.size():
		var p: Vector2 = ins[i]
		var c := Vector2(0, spring)
		var d := (p - c)
		if d.length() < 0.01:
			d = Vector2.UP
		out.append(p + d.normalized() * ring)
	return out


func _arch(hw: float, spring: float) -> void:
	var tm := _tm
	var z0 := 0.3
	var z1 := 2.1
	if _st.arch in ["lintel", "pylon"]:
		# One colossal lintel stone, carved, with a cracked keystone face.
		var lw := mouth_width + 4.8
		_stone(Vector3(0, spring + 1.2, 1.25), Vector3(lw, 2.4, 2.3), "g_frieze")
		if _st.arch == "pylon":
			# cavetto cornice over the lintel
			_stone(Vector3(0, spring + 2.6, 1.5), Vector3(lw + 0.8, 0.5, 2.8), "g_ashlar", Vector3.ZERO, false)
		# a crack right through it, and a wedge of stone that dropped out
		tm.box(Vector3(1.6, spring + 0.15, 2.35), Vector3(0.9, 0.5, 0.25), "g_rough", Vector3(0, 0, 14), false)
		return
	var ins := _intrados(hw, spring)
	var ex := _extrados(hw, spring)
	var n := ins.size()
	var key_i := n / 2
	for i in n - 1:
		var a: Vector2 = ins[i]
		var b: Vector2 = ins[i + 1]
		var c: Vector2 = ex[i + 1]
		var d: Vector2 = ex[i]
		# small joint gap between voussoirs, and the odd one slipped a little
		var slip := 0.0
		if _rng.randf() < 0.12:
			slip = _rng.randf_range(-0.12, -0.04)
		var mid := (a + b + c + d) * 0.25
		var shrink := 0.035
		a = a.lerp(mid, shrink)
		b = b.lerp(mid, shrink)
		c = c.lerp(mid, shrink)
		d = d.lerp(mid, shrink)
		a.y += slip
		b.y += slip
		c.y += slip
		d.y += slip
		var key := i == key_i - 1 or i == key_i
		var zf := z1 + (0.35 if key else 0.0)
		var mat := "g_frieze" if i % 2 == 0 else "g_carved"
		var inner := (a + b - c - d).normalized()
		var under := Vector3(inner.x, inner.y, 0)
		var along := Vector3(b.x + c.x - a.x - d.x, b.y + c.y - a.y - d.y, 0).normalized()
		# front
		tm.quad(Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(c.x, c.y, zf), Vector3(d.x, d.y, zf), mat,
			[], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		# soffit (underside)
		tm.quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, zf), Vector3(a.x, a.y, zf), "g_inner",
			[], [under, under, under, under])
		# top
		tm.quad(Vector3(d.x, d.y, zf), Vector3(c.x, c.y, zf), Vector3(c.x, c.y, z0), Vector3(d.x, d.y, z0), "g_ashlar",
			[], [-under, -under, -under, -under])
		# sides (joints)
		tm.quad(Vector3(a.x, a.y, z0), Vector3(a.x, a.y, zf), Vector3(d.x, d.y, zf), Vector3(d.x, d.y, z0), "g_ashlar",
			[], [-along, -along, -along, -along])
		tm.quad(Vector3(b.x, b.y, zf), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0), Vector3(c.x, c.y, zf), "g_ashlar",
			[], [along, along, along, along])
	# Keystone: a carved mask or the region's sign, standing proud.
	var top: Vector2 = ex[key_i]
	_disc(Vector3(0, top.y - 0.55, z1 + 0.42), Vector3.BACK, 0.75, "g_medal", 18)


func _tympanum(hw: float, spring: float) -> void:
	# Carved panel filling the arch above the tunnel (the tunnel is a plain
	# box mouth_height tall; the arch rises above it).
	var ins := _intrados(hw, spring)
	var z := 0.35
	var h := mouth_height
	for i in ins.size() - 1:
		var a: Vector2 = ins[i]
		var b: Vector2 = ins[i + 1]
		if a.y <= h and b.y <= h:
			continue
		var ya := maxf(a.y, h)
		var yb := maxf(b.y, h)
		_tm.quad(Vector3(a.x, h, z), Vector3(b.x, h, z), Vector3(b.x, yb, z), Vector3(a.x, ya, z), "g_tymp",
			[], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# a carved lintel ledge at the tunnel's top edge
	if not _st.arch in ["lintel", "pylon"]:
		_tm.box(Vector3(0, h - 0.15, 0.6), Vector3(mouth_width, 0.3, 0.6), "g_carved", Vector3.ZERO, false)


func _tunnel(hw: float) -> void:
	var tm := _tm
	var d := tunnel_depth
	var h := mouth_height
	# Carved lining on both walls and the ceiling, glyphs glowing faintly,
	# ribs every few metres, worn flagstones underfoot.
	for sx: float in [-1.0, 1.0]:
		tm.quad(Vector3(sx * (hw - 0.02), 0, 0.3), Vector3(sx * (hw - 0.02), 0, -d), Vector3(sx * (hw - 0.02), h, -d), Vector3(sx * (hw - 0.02), h, 0.3), "g_inner",
			[], [Vector3(-sx, 0, 0), Vector3(-sx, 0, 0), Vector3(-sx, 0, 0), Vector3(-sx, 0, 0)])
	tm.quad(Vector3(-hw, h - 0.02, 0.3), Vector3(hw, h - 0.02, 0.3), Vector3(hw, h - 0.02, -d), Vector3(-hw, h - 0.02, -d), "g_ashlar",
		[], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	tm.quad(Vector3(-hw, 0.04, 0.3), Vector3(hw, 0.04, 0.3), Vector3(hw, 0.04, -d), Vector3(-hw, 0.04, -d), "g_floor",
		[], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	# Solid underfoot, however the land lies below.
	_tm.add_shape(_box_shape(Vector3(hw * 2.0 + 1.0, 2.0, d + 1.0)), Transform3D(Basis(), Vector3(0, -0.96, -d * 0.5 + 0.3)))
	var z := -2.5
	while z > -d + 2.0:
		for sx: float in [-1.0, 1.0]:
			tm.box(Vector3(sx * (hw - 0.2), h / 2, z), Vector3(0.4, h, 0.7), "g_carved", Vector3.ZERO, false)
		tm.box(Vector3(0, h - 0.25, z), Vector3(mouth_width, 0.5, 0.7), "g_frieze", Vector3.ZERO, false)
		z -= 3.6
	# The veil at the far end, in the colour of the land beyond.
	tm.quad(Vector3(-hw, 0, -d + 0.25), Vector3(hw, 0, -d + 0.25), Vector3(hw, h, -d + 0.25), Vector3(-hw, h, -d + 0.25), "g_veil",
		[], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	K_light(Vector3(0, h * 0.45, -d + 3.0), _st.veil, 3.2, 16.0)
	K_light(Vector3(0, h * 0.6, -6.0), _st.glow, 1.2, 9.0)


func K_light(pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	_by_main(add_child.bind(l))
	return l


# ---------------------------------------------------------------- guardians

func _guardian(side: float, broken: bool) -> void:
	var tm := _tm
	var gx := side * (mouth_width * 0.5 + 6.2)
	var gz := 3.6
	var yaw := -side * 14.0
	tm.push_at(Vector3(gx, 0, gz), yaw)
	# plinth, carved, with a step
	_stone(Vector3(0, 0.35, 0), Vector3(3.4, 0.7, 3.2), "g_ashlar")
	_stone(Vector3(0, 1.25, 0), Vector3(2.8, 1.1, 2.6), "g_carved")
	_stone(Vector3(0, 1.9, 0), Vector3(3.1, 0.2, 2.9), "g_ashlar", Vector3.ZERO, false)
	var y0 := 2.0
	var s := 1.25   # statue scale: ~8.5 m tall
	tm.push_at(Vector3(0, y0, 0), 0.0)
	_piece(Block.robe(), Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	# belt
	tm.push(Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.8)), Vector3.ZERO))
	tm.lathe(Vector3(0, 3.3 * s, 0), [Vector2(0.84 * s, 0), Vector2(0.86 * s, 0.22), Vector2(0, 0.22)], 14, "g_frieze")
	tm.pop()
	var sh_y := 4.85 * s
	var head_y := sh_y + 0.75
	var head_c := Vector3(0, head_y, 0.08)
	var item: String = _st.item
	# arms: both hands meet in front over the hilt / hold the item
	var hand_l := Vector3(-0.2, 3.95 * s, 0.95 * s)
	var hand_r := Vector3(0.2, 3.95 * s, 0.95 * s)
	if item in ["staff", "spear", "axe"]:
		hand_r = Vector3(0.95 * s, 3.7 * s, 0.75 * s)
		hand_l = Vector3(-0.35, 4.05 * s, 0.8 * s)
	elif item == "lantern":
		hand_r = Vector3(0.75 * s, 4.1 * s, 0.95 * s)
		hand_l = Vector3(-0.35, 3.9 * s, 0.8 * s)
	elif item == "orb":
		hand_l = Vector3(-0.32, 4.15 * s, 0.95 * s)
		hand_r = Vector3(0.32, 4.15 * s, 0.95 * s)
	var arms := [[Vector3(-1.0 * s, sh_y - 0.2, 0.0), hand_l], [Vector3(1.0 * s, sh_y - 0.2, 0.0), hand_r]]
	var arm_lost := broken and _rng.randf() < 0.6
	for ai in 2:
		if arm_lost and ai == 1:
			# stump at the shoulder
			tm.blob(arms[ai][0] + Vector3(0.1, -0.2, 0.1), Vector3(0.42, 0.45, 0.42), "g_rough", 7, 4)
			continue
		var sh: Vector3 = arms[ai][0]
		var hd: Vector3 = arms[ai][1]
		var elbow := Vector3(sh.x * 1.05, lerpf(sh.y, hd.y, 0.6) - 0.35, 0.45 * s)
		tm.tube([sh, elbow, hd], [0.42 * s * 0.8, 0.32 * s * 0.8, 0.22 * s * 0.8], "g_rough", 16)
		tm.blob(sh, Vector3(0.5, 0.45, 0.5) * s, "g_rough", 18, 11)
		tm.blob(hd, Vector3(0.22, 0.2, 0.22) * s, "g_rough", 14, 9)
	# the held thing
	match item:
		"sword":
			var tip := Vector3(0, 0.25, 1.0 * s)
			tm.box(tip + Vector3(0, 1.9 * s, 0), Vector3(0.36, 3.6 * s, 0.1), "g_ashlar", Vector3.ZERO, false)
			tm.box(Vector3(0, 3.75 * s, 1.0 * s), Vector3(1.6 * s, 0.22, 0.26), "g_frieze", Vector3.ZERO, false)
			tm.blob(Vector3(0, 4.25 * s, 0.98 * s), Vector3(0.2, 0.2, 0.2) * s, "g_carved", 7, 4)
		"staff":
			tm.cyl(Vector3(hand_r.x, 0.1, hand_r.z), 0.12 * s, 6.6 * s, "g_rough", 7, 0.1 * s)
			tm.blob(Vector3(hand_r.x, 6.75 * s, hand_r.z), Vector3(0.42, 0.5, 0.42) * s, "g_carved", 8, 5)
			for k in 5:
				var a := TAU * k / 5.0
				tm.blob(Vector3(hand_r.x + cos(a) * 0.45 * s, 6.85 * s + sin(a * 2.0) * 0.1, hand_r.z + sin(a) * 0.45 * s), Vector3(0.28, 0.08, 0.16) * s, "g_leaf", 6, 3)
		"spear":
			tm.cyl(Vector3(hand_r.x, 0.1, hand_r.z), 0.1 * s, 6.9 * s, "g_rough", 7, 0.09 * s)
			tm.push_at(Vector3(hand_r.x, 6.9 * s + 0.1, hand_r.z), 0.0)
			tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.22 * s, 0.25 * s), Vector2(0.28 * s, 0.6 * s), Vector2(0, 1.5 * s)], 4, "g_ashlar")
			tm.pop()
		"axe":
			tm.cyl(Vector3(hand_r.x, 0.1, hand_r.z), 0.11 * s, 5.6 * s, "g_rough", 7, 0.1 * s)
			tm.push_at(Vector3(hand_r.x, 5.2 * s, hand_r.z), 0.0)
			tm.box(Vector3(0.0, 0.0, 0.55 * s), Vector3(0.12, 1.4 * s, 0.9 * s), "g_ashlar", Vector3(0, 0, 0), false)
			tm.box(Vector3(0.0, 0.0, -0.35 * s), Vector3(0.12, 0.7 * s, 0.5 * s), "g_ashlar", Vector3(0, 0, 0), false)
			tm.pop()
		"lantern":
			var lp := hand_r + Vector3(0, -0.9, 0.25)
			tm.cyl(lp + Vector3(0, 0.5, 0), 0.03, 0.4, "iron", 5)
			tm.cyl(lp + Vector3(0, -0.35, 0), 0.32, 0.12, "g_ashlar", 6)
			tm.cyl(lp + Vector3(0, -0.23, 0), 0.24, 0.62, "g_glow", 6)
			tm.cyl(lp + Vector3(0, 0.39, 0), 0.34, 0.12, "g_ashlar", 6, 0.12)
			K_light_world(tm.xf * (lp + Vector3(0, 0.1, 0.3)), _st.glow, 1.6, 8.0)
		"orb":
			var op := (hand_l + hand_r) * 0.5 + Vector3(0, 0.38, 0.12)
			tm.blob(op, Vector3(0.42, 0.42, 0.42) * s, "g_glow", 10, 6)
			K_light_world(tm.xf * (op + Vector3(0, 0, 0.6)), _st.glow, 1.8, 9.0)
	# head
	if broken and not arm_lost:
		# head fallen off, lying at the foot of the plinth
		tm.blob(Vector3(0, sh_y + 0.18, 0.05), Vector3(0.36, 0.2, 0.32) * s, "g_rough", 7, 4)
		tm.pop()
		tm.push_at(Vector3(side * 1.6, 0.0, 2.7), _rng.randf_range(0, 360), Vector3(70, 0, 20))
		_head(Vector3(0, 0.0, 0), s * 0.95, false)
		_solid_ball(0.8 * s, tm.xf, tm._last_key)
		tm.pop()
		tm.add_shape(_cyl_shape(1.3 * s, 5.2 * s), Transform3D(Basis(), Vector3(0, y0 + 2.6 * s, 0)))
		tm.pop()
		return
	_head(head_c, s, true)
	tm.pop()   # robe frame
	tm.add_shape(_cyl_shape(1.3 * s, 6.8 * s), Transform3D(Basis(), Vector3(0, y0 + 3.4 * s, 0)))
	tm.pop()


func _solid_ball(radius: float, at: Transform3D, sounds: String) -> void:
	_by_main(func() -> void:
		var ball := SphereShape3D.new()
		ball.radius = radius
		_tm._shapes.append([ball, at, sounds]))


func _cyl_shape(r: float, h: float) -> Variant:
	return TownMesh.cyl_shape(r, h)


func K_light_world(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	K_light(pos, color, energy, reach)


func _head(c: Vector3, s: float, eyes: bool) -> void:
	var tm := _tm
	var head: String = _st.head
	_piece(Block.head(), Transform3D(Basis.from_scale(Vector3.ONE * s), c))
	var eye_glow := head in ["antlers", "horned_helm", "veil", "hood"]
	if eyes and eye_glow:
		for ex: float in [-1.0, 1.0]:
			tm.blob(c + Vector3(ex * 0.16 * s, 0.03 * s, 0.43 * s), Vector3(0.07, 0.04, 0.03) * s, "g_glow", 6, 3)
	match head:
		"hood", "veil":
			var pr := [Vector2(0.62, -0.75), Vector2(0.7, -0.2), Vector2(0.66, 0.3), Vector2(0.5, 0.7), Vector2(0.18, 0.98), Vector2(0, 1.02)]
			var prof := []
			for p: Vector2 in pr:
				prof.append(p * s)
			tm.push(Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.0)), c + Vector3(0, 0, -0.12 * s)))
			# open in front: lathe 3/4 of the way round
			tm.lathe(Vector3.ZERO, prof, 12, "g_rough", Vector3(0, 0, -0.3 * s), false, 1.0, PI * 0.5 + 0.55)
			tm.pop()
			if head == "veil":
				tm.box(c + Vector3(0, -0.28 * s, 0.5 * s), Vector3(0.66 * s, 0.4 * s, 0.05), "g_carved", Vector3(8, 0, 0), false)
		"crown":
			tm.lathe(c + Vector3(0, 0.38 * s, 0), [Vector2(0.5 * s, 0), Vector2(0.52 * s, 0.32 * s), Vector2(0.47 * s, 0.32 * s), Vector2(0.45 * s, 0.05)], 12, "g_frieze")
			for k in 8:
				var a := TAU * k / 8.0
				var p := c + Vector3(cos(a) * 0.5 * s, 0.7 * s, sin(a) * 0.5 * s)
				tm.lathe(p, [Vector2(0.1 * s, 0), Vector2(0, (0.5 if k % 2 == 0 else 0.3) * s)], 4, "g_ice")
			# beard
			tm.lathe(c + Vector3(0, -0.95 * s, 0.25 * s), [Vector2(0, 0), Vector2(0.3 * s, 0.6 * s), Vector2(0.36 * s, 0.75 * s), Vector2(0, 0.8 * s)], 8, "g_rough")
		"antlers":
			# long stag skull face
			tm.blob(c + Vector3(0, -0.25 * s, 0.35 * s), Vector3(0.22, 0.3, 0.38) * s, "g_rough", 7, 4)
			for sx: float in [-1.0, 1.0]:
				var base := c + Vector3(sx * 0.3 * s, 0.4 * s, 0)
				var mid := base + Vector3(sx * 0.6 * s, 0.9 * s, -0.1 * s)
				var tip := mid + Vector3(sx * 0.7 * s, 1.0 * s, 0.1 * s)
				tm.tube([base, mid, tip], [0.11 * s, 0.08 * s, 0.03 * s], "g_root", 6)
				for k in 3:
					var t := 0.3 + k * 0.25
					var p := mid.lerp(tip, t) if k > 0 else base.lerp(mid, 0.6)
					tm.tube([p, p + Vector3(sx * 0.15 * s, 0.6 * s, 0.25 * s)], [0.06 * s, 0.02 * s], "g_root", 5)
		"horned_helm":
			tm.lathe(c + Vector3(0, -0.1 * s, 0), [Vector2(0.55 * s, 0), Vector2(0.56 * s, 0.4 * s), Vector2(0.4 * s, 0.75 * s), Vector2(0, 0.85 * s)], 12, "g_carved")
			for sx: float in [-1.0, 1.0]:
				var base := c + Vector3(sx * 0.45 * s, 0.3 * s, 0)
				tm.tube([base, base + Vector3(sx * 0.6 * s, 0.25 * s, 0.1 * s), base + Vector3(sx * 0.9 * s, 0.85 * s, 0.25 * s), base + Vector3(sx * 0.75 * s, 1.35 * s, 0.4 * s)],
					[0.18 * s, 0.14 * s, 0.08 * s, 0.02 * s], "g_obsidian", 7)
			# visor slit glows
			tm.box(c + Vector3(0, 0.05 * s, 0.5 * s), Vector3(0.5 * s, 0.05 * s, 0.05), "g_glow", Vector3.ZERO, false)
		"sun":
			# headdress: a disc behind the head, rays, and a cloth falling to the shoulders
			_disc_tm(c + Vector3(0, 0.45 * s, -0.42 * s), 1.0 * s, "g_medal")
			for k in 12:
				var a := PI * k / 11.0
				var d := Vector3(cos(a), sin(a) * 0.9 + 0.1, 0)
				tm.box(c + Vector3(0, 0.45 * s, -0.48 * s) + d * 1.25 * s, Vector3(0.12 * s, 0.6 * s, 0.08), "g_gold",
					Vector3(0, 0, rad_to_deg(a) - 90.0), false)
			tm.box(c + Vector3(0, -0.2 * s, -0.12 * s), Vector3(1.05 * s, 1.0 * s, 0.6 * s), "g_carved", Vector3(-6, 0, 0), false)
		"ram":
			tm.lathe(c + Vector3(0, -0.05 * s, 0), [Vector2(0.54 * s, 0), Vector2(0.55 * s, 0.35 * s), Vector2(0.38 * s, 0.7 * s), Vector2(0, 0.78 * s)], 12, "g_carved")
			for sx: float in [-1.0, 1.0]:
				_spiral_horn(c + Vector3(sx * 0.45 * s, 0.35 * s, -0.05 * s), sx, 0.75 * s, "g_ashlar")
			tm.lathe(c + Vector3(0, -0.95 * s, 0.25 * s), [Vector2(0, 0), Vector2(0.32 * s, 0.55 * s), Vector2(0.36 * s, 0.75 * s), Vector2(0, 0.8 * s)], 8, "g_rough")


func _disc_tm(c: Vector3, r: float, mat: String) -> void:
	# A carved disc facing +z in the current frame, with a thick rim.
	# lathe is around Y: rotate it so its axis points along +z
	_tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -0.1)))
	_tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(r, 0), Vector2(r * 1.04, 0.1), Vector2(r, 0.2), Vector2(0, 0.2)], 20, "g_ashlar", Vector3.ZERO, false)
	_tm.pop()
	_disc(c + Vector3(0, 0, 0.12), Vector3.BACK, r * 0.95, mat, 20)


func _spiral_horn(base: Vector3, sx: float, size: float, mat: String) -> void:
	var pts := []
	var radii := []
	var n := 30
	for i in n:
		var t := float(i) / (n - 1)
		var a := t * TAU * 1.15
		var r := size * (1.0 - t * 0.6)
		pts.append(base + Vector3(sx * (sin(a) * r + t * size * 0.4), -cos(a) * r + size * 0.6, -t * size * 0.2 + (1.0 - cos(a)) * 0.05))
		radii.append(lerpf(0.26, 0.05, t) * size * 1.6)
	_tm.tube(pts, radii, mat, 14)


# ---------------------------------------------------------------- props

func _brazier(side: float) -> void:
	var tm := _tm
	var p := Vector3(side * (mouth_width * 0.5 + (2.4 if hewn == &"" else 2.3)), 0, 5.4 if hewn == &"" else 4.2)      # (not before the keepers)
	tm.lathe(p, [Vector2(0.66, 0.0), Vector2(0.68, 0.1), Vector2(0.64, 0.17), Vector2(0.52, 0.2), Vector2(0.5, 0.33), Vector2(0.42, 0.4)], 24, "g_rough")
	tm.lathe(p + Vector3(0, 0.38, 0), [Vector2(0.36, 0), Vector2(0.28, 0.5), Vector2(0.27, 0.8), Vector2(0.32, 1.22)], 24, "g_carved", Vector3.ZERO, false)
	tm.lathe(p + Vector3(0, 0.38, 0), [Vector2(0.32, 1.2), Vector2(0.4, 1.24), Vector2(0.41, 1.3), Vector2(0.35, 1.34), Vector2(0.52, 1.42), Vector2(0.7, 1.58), Vector2(0.79, 1.76),
		Vector2(0.83, 1.8), Vector2(0.83, 1.87), Vector2(0.78, 1.91), Vector2(0.72, 1.87), Vector2(0.6, 1.68), Vector2(0, 1.6)], 28, "g_rough", Vector3.ZERO, false)
	# a bed of coals
	for k in 11:
		var a := k * 2.4
		var cr := 0.14 * sqrt(float(k)) + 0.03
		tm.blob(p + Vector3(cos(a) * cr, 2.06 + 0.07 * sin(k * 1.7), sin(a) * cr), Vector3(0.13, 0.1, 0.12) * (0.8 + 0.4 * fposmod(k * 0.37, 1.0)), "g_ember" if k % 3 else "g_obsidian", 7, 4)
	tm.add_shape(_cyl_shape(0.6, 2.2), Transform3D(Basis(), p + Vector3(0, 1.1, 0)))
	# flames: tongues of fire licking up out of the bowl, and embers
	tm.flame(p + Vector3(0, 2.06, 0), 1.75, 2.1, "g_flame")
	var l := K_light(p + Vector3(0, 2.8, 0.3), _st.fire, 2.2, 13.0)
	_flames.append(l)


func _rubble(hw: float) -> void:
	var tm := _tm
	# Fallen blocks and chips around the gate: it has stood here a long time.
	for k in _rng.randi_range(5, 9):
		var sx := -1.0 if _rng.randf() < 0.5 else 1.0
		var x := sx * _rng.randf_range(hw + 2.5, hw + 12.5)
		var z := _rng.randf_range(1.0, 7.5)
		var sz := _rng.randf_range(0.3, 0.9)
		if _rng.randf() < 0.35 and hewn == &"":
			_stone(Vector3(x, sz * 0.4, z), Vector3(sz * 2.0, sz * 0.9, sz * 1.2), "g_ashlar",
				Vector3(_rng.randf_range(-12, 12), _rng.randf_range(0, 360), _rng.randf_range(-20, 20)), sz > 0.5)
		else:
			var rock := Block.boulder(gate_seed + k)
			var at := Transform3D(Basis(Vector3.UP, k * 2.1 + gate_seed).scaled(Vector3(sz, sz * 0.75, sz * 0.9)), Vector3(x, sz * 0.25, z))
			_piece(rock, at, "g_boulder")
			if sz > 0.45:
				_by_main(func() -> void: _tm.add_shape(Block.hull(rock, at), Transform3D.IDENTITY))
	if hewn != &"":
		return
	# one great block of the cornice lying in the leaves
	var sx2 := -1.0 if gate_seed % 2 == 0 else 1.0
	_stone(Vector3(sx2 * (hw + 9.5), 0.55, 8.6), Vector3(2.6, 1.1, 1.4), "g_frieze", Vector3(4, sx2 * 28.0, -6))


func _fix(mi: MeshInstance3D) -> void:
	if mi:
		_apply_mats(mi)


## Where the face stands at x, y of a hewn gate, in this node's own measure; far back where there is only the way in.
func _face(x: float, y: float) -> float:
	const S := 1.25      # BeyondArch.GATE_SCALE
	var fx := clampf(x * S + 16.0, 0.0, 31.999)
	var fy := clampf(y * S, 0.0, 23.999)
	var i := int(fy) * 33 + int(fx)
	var a := front[i]; var b := front[i + 1]; var c := front[i + 33]; var d := front[i + 34]
	if minf(minf(a, b), minf(c, d)) < -8.0:
		return -8.0
	return lerpf(lerpf(a, b, fx - int(fx)), lerpf(c, d, fx - int(fx)), fy - int(fy)) / S


## Whether a leaf there would lie on the engraved name (the ring over the arch, as the shader measures it).
func _over_name(x: float, y: float) -> bool:
	const CUT := 1.25 / 2.15      # to the measure of the cave gate's carving
	var on := Vector2(x, y) * CUT
	return on.y > 2.6 and (on - Vector2(0.0, 3.7)).length() < 4.45 or _over_keeper(x, y)


## Or hide one of the great keepers beside the arch.
func _over_keeper(x: float, y: float) -> bool:
	for k in great:
		if absf(x - k.x) < k.y and y < k.z:
			return true
	return false


## One ivy vine hanging from `top`: a thin stem that wanders down the facade,
## with cupped, lobed leaves on alternate sides and a few side shoots.
func _ivy(top: Vector3, length: float, seed_k: int) -> void:
	var pts := []
	var radii := []
	var n := maxi(6, int(length / 0.45))
	var drift := _rng.randf_range(-0.3, 0.3)
	for i in n + 1:
		var t := float(i) / n
		var at := top + Vector3(sin(t * 4.0 + seed_k) * 0.3 + drift * t, -t * length, 0.12 + t * 0.12)
		if hewn != &"":
			at.z = _face(at.x, at.y) + 0.14
			if at.z < -7.0 or at.y < 0.1 or _over_name(at.x, at.y):      # over the edge of the way in, or at the ground
				break
			if i > 0 and at.z < (pts[-1] as Vector3).z:      # it hangs clear of what lies further back
				at.z = lerpf((pts[-1] as Vector3).z, at.z, 0.35)
		pts.append(at)
		radii.append(lerpf(0.035, 0.012, t))
	if pts.size() < 3:
		return
	n = pts.size() - 1
	radii.resize(pts.size())
	top = pts[0]
	_tm.tube(pts, radii, "g_root", 4)
	var leaf_mats := ["g_leaf", "g_leaf2"]
	# a thick clump where the vine spills over the cornice
	for q in 14:
		var lp := top + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.7, 0.15), _rng.randf_range(0.05, 0.3))
		var d := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 0.3), _rng.randf_range(0.2, 0.6)).normalized()
		_leaf(lp, d, Vector3(_rng.randf_range(-0.3, 0.3), 0.4, 1.0).normalized(), _rng.randf_range(0.26, 0.42), leaf_mats[_rng.randi() % 2], true)
	for i in range(1, n + 1):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var steps := 5
		for j in steps:
			var p := a.lerp(b, (j + 0.5) / steps)
			var side := 1.0 if (i * steps + j) % 2 == 0 else -1.0
			var t := p.distance_to(top) / length
			var sz := _rng.randf_range(0.22, 0.4) * lerpf(1.2, 0.75, t)
			var dir := Vector3(side * _rng.randf_range(0.5, 1.0), _rng.randf_range(-0.9, 0.2), _rng.randf_range(0.1, 0.5)).normalized()
			var out := Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.1, 0.6), 1.0).normalized()
			_leaf(p, dir, out, sz, leaf_mats[_rng.randi() % 2], true)
		# a short side shoot now and then, with its own leaves
		if _rng.randf() < 0.25:
			var sd := Vector3(_rng.randf_range(-1.0, 1.0), -0.4, 0.15).normalized()
			var e: Vector3 = b + sd * _rng.randf_range(0.4, 0.8)
			_tm.tube([b, b.lerp(e, 0.5) + Vector3(0, 0.05, 0.03), e], [0.014, 0.01, 0.006], "g_root", 3)
			for q in 3:
				var lp: Vector3 = b.lerp(e, (q + 1) / 3.0)
				_leaf(lp, (sd + Vector3(0, -0.6, 0.3)).normalized(), Vector3(0, 0.3, 1).normalized(), _rng.randf_range(0.12, 0.2), leaf_mats[_rng.randi() % 2], true)
		if region == "verdant" and _rng.randf() < 0.18:
			_flower(b + Vector3(0, 0, 0.08), "g_bloom" if _rng.randf() < 0.5 else "g_bloom2", _rng.randf_range(0.06, 0.1))


## A leaf: `dir` runs from stalk to tip, `out` is the face's front. Ivy leaves
## get two side lobes; all leaves are cupped along the midrib and two-sided.
func _leaf(base: Vector3, dir: Vector3, out: Vector3, size: float, mat: String, lobed: bool) -> void:
	var w := dir.cross(out).normalized()
	var o := w.cross(dir).normalized()
	if o.dot(out) < 0.0:
		o = -o
	var L := size
	var cup := o * L * 0.12
	var outline: Array = []  # from the base round the right side to the tip and back down the left
	var shape := [[0.0, 0.0], [0.15, 0.32], [0.38, 0.5], [0.5, 0.3], [0.68, 0.36], [1.0, 0.0]] if lobed \
		else [[0.0, 0.0], [0.25, 0.3], [0.6, 0.28], [1.0, 0.0]]
	for sx: float in [1.0, -1.0]:
		var seq := shape if sx > 0.0 else shape.duplicate()
		if sx < 0.0:
			seq.reverse()
		for pr in seq:
			if sx < 0.0 and (pr[0] == 0.0 or pr[0] == 1.0):
				continue
			outline.append(base + dir * L * pr[0] + w * L * pr[1] * sx * 0.9 + cup * pr[1] * 2.0)
	var mid := base + dir * L * 0.45 - cup * 0.4
	for i in outline.size():
		var a: Vector3 = outline[i]
		var b: Vector3 = outline[(i + 1) % outline.size()]
		var na := (o + (a - mid).normalized() * 0.35).normalized()
		var nb := (o + (b - mid).normalized() * 0.35).normalized()
		_tm.tri(mid, a, b, mat, [], [o, na, nb])
		_tm.tri(mid, b, a, mat, [], [-o, -nb, -na])


## A small five-petal flower facing out of the wall.
func _flower(at: Vector3, mat: String, r: float) -> void:
	var off := _rng.randf() * TAU
	for k in 5:
		var a := off + TAU * k / 5.0
		var d := Vector3(cos(a), sin(a), 0.35).normalized()
		_leaf(at, d, Vector3(0, 0, 1), r, mat, false)
	_tm.blob(at + Vector3(0, 0, 0.02), Vector3(r, r, r) * 0.22, "g_bloom2", 5, 3)


## Hanging moss: a few tangled clumps of thin tapered strands, each strand
## two crossed ribbons so it has body from every side.
func _moss_drape(top: Vector3, length: float) -> void:
	for c in _rng.randi_range(3, 5):
		var at := top + Vector3(_rng.randf_range(-0.5, 0.5), -_rng.randf_range(0.0, length * 0.3), _rng.randf_range(0.1, 0.25))
		for s in _rng.randi_range(5, 9):
			var root := at + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.05, 0.1))
			var ln := length * _rng.randf_range(0.35, 1.0)
			var segs := 5
			var prev := root
			var bend := Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(0.0, 0.15))
			for i in segs:
				var t0 := float(i) / segs
				var t1 := float(i + 1) / segs
				var nxt := root + Vector3(0, -ln * t1, 0) + bend * t1 * t1 + Vector3(sin(t1 * 7.0 + s) * 0.05, 0, 0)
				var w0 := lerpf(0.07, 0.008, t0)
				var w1 := lerpf(0.07, 0.008, t1)
				for k in 2:
					var ax := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
					var n := ax.cross(Vector3.DOWN)
					_tm.quad(prev - ax * w0, prev + ax * w0, nxt + ax * w1, nxt - ax * w1, "g_mossdark", [], [n, n, n, n])
					_tm.quad(prev + ax * w0, prev - ax * w0, nxt - ax * w1, nxt + ax * w1, "g_mossdark", [], [-n, -n, -n, -n])
				prev = nxt


func _extras(hw: float, spring: float, crown: float) -> void:
	var tm := _tm
	var fw := hw + 4.4
	match region:
		"verdant", "mire", "deepwood":
			# Ivy (verdant, deepwood) or hanging moss (mire) down the facade:
			# a thin wandering stem with real leaves, not tubes and blobs.
			var tufts := [_rng.randf_range(-12.0, -8.5), _rng.randf_range(8.5, 12.0), _rng.randf_range(-9.0, 9.0), _rng.randf_range(-13.0, 13.0)]      # it hangs in curtains, with bare rock between
			for k in (_rng.randi_range(9, 14) if hewn == &"" else 26):
				var x := _rng.randf_range(-fw, fw)
				if absf(x) < hw + 0.6:
					continue
				var top := Vector3(x, top_y - _rng.randf_range(0.0, 1.0), 1.5)
				var length := _rng.randf_range(3.0, 9.0)
				if hewn != &"":      # from the ledges over and beside the arch, never over its name
					x = tufts[k % 4] + _rng.randfn(0.0, 1.1)
					var least := 12.2 - absf(x) * 0.1 if absf(x) < hw + 3.4 else 5.0
					top = Vector3(x, least + _rng.randf_range(0.0, 5.0) + 2.0 * sin(float(k % 4) * 2.0), 0.0)
					if absf(x) < hw + 3.4:
						length = clampf(top.y - least + 0.6, 1.5, length)
					top.z = _face(x, top.y) + 0.2
				if hewn != &"" and _over_name(x, top.y - (1.6 if region == "mire" else 0.0)):
					continue
				if region == "mire":
					_moss_drape(top, length * 0.6 if hewn == &"" else 1.6)
				else:
					_ivy(top, length, k)
			if region == "deepwood":
				# Great roots pour over the gate and grip the ground.
				for sx: float in [-1.0, 1.0]:
					for r in 2:
						var a := Vector3(sx * _rng.randf_range(1.0, 5.0), top_y + 1.0, 0.4)
						var b := Vector3(sx * (fw + 0.5 + r), top_y - 4.0, 1.8)
						var c := Vector3(sx * (fw + 1.5 + r * 1.5), 2.5, 2.4 + r)
						var d := Vector3(sx * (fw + 2.5 + r * 2.0), -0.2, 4.0 + r * 1.5)
						if hewn != &"":      # down over the face beside the keepers
							var way := []
							var x0 := sx * (hw + (6.9 if _over_keeper(sx * 9.5, 2.0) else 3.6) + r * (1.5 if _over_keeper(sx * 9.5, 2.0) else 2.2) + _rng.randf_range(-0.4, 0.4))
							way.append(Vector3(x0 - sx * 0.6, 18.0, _face(x0, 17.0) - 2.2))
							for h: float in [16.0, 13.0, 9.5, 6.0, 3.0, -0.3]:
								var x1 := x0 + sx * (16.5 - h) * 0.12 + _rng.randf_range(-0.5, 0.5)
								way.append(Vector3(x1, h, maxf(_face(x1, h), -1.5) + 0.1 + (1.2 if h < 0.0 else 0.0)))
							_root(way, r + int(sx) * 3 + gate_seed)
							continue
						_root([a, a.lerp(b, 0.5) + Vector3(0, 0.6, 0.6), b, c, d], r + int(sx) * 3 + gate_seed)
				for k in 10:
					var p := Vector3(_rng.randf_range(-fw - 3, fw + 3), 0, _rng.randf_range(1.5, 8.0))
					if absf(p.x) < hw + 1.5:
						continue
					TownProps.mushroom(tm, p, _rng.randf_range(0.2, 0.42), _rng, true)
			if region == "mire":
				# reeds and a still black pool on each side
				for sx: float in [-1.0, 1.0]:
					var pc := Vector3(sx * (hw + 9.0), 0.05, 7.5)
					_pool(pc, 2.6)
					for k in 16:
						var a := _rng.randf() * TAU
						var p := pc + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.2, 3.4)
						var h := _rng.randf_range(0.9, 1.8)
						tm.tube([p, p + Vector3(_rng.randf_range(-0.2, 0.2), h, _rng.randf_range(-0.2, 0.2))], [0.03, 0.01], "g_reed", 4)
						if _rng.randf() < 0.3:
							tm.blob(p + Vector3(0, h * 0.85, 0), Vector3(0.05, 0.16, 0.05), "g_root", 5, 3)
		"frost":
			# icicles under the arch and the cornice, snow drifts, ice crystals
			var ex := _extrados(hw, spring)
			for k in (26 if hewn == &"" else 0):
				var x := _rng.randf_range(-fw, fw)
				var y := top_y - 0.2
				var z := 1.6
				if absf(x) < hw and _rng.randf() < 0.6:
					y = _intrados_y(x, hw, spring) - 0.02
					z = 1.6
				var l := _rng.randf_range(0.4, 1.6)
				tm.lathe(Vector3(x, y - l, z), [Vector2(0, 0), Vector2(0.12, l * 0.8), Vector2(0.14, l)], 5, "g_ice")
			for sx: float in [-1.0, 1.0]:
				if hewn == &"":
					tm.blob(Vector3(sx * (hw + 3.6), 0.0, 3.0), Vector3(2.2, 0.55, 1.6), "g_snow", 8, 4)
				if hewn == &"":
					tm.blob(Vector3(sx * (hw + 9.5), 0.0, 6.2), Vector3(1.8, 0.45, 1.4), "g_snow", 8, 4)
				for k in 5:
					var p := Vector3(sx * (hw + _rng.randf_range(2.4, 4.5)), 0.0, _rng.randf_range(0.8, 2.0))
					tm.push_at(p, _rng.randf_range(0, 360), Vector3(_rng.randf_range(-25, 25), 0, _rng.randf_range(-25, 25)))
					CrystalCluster.into_town_mesh(tm, Vector3.ZERO, Vector3.UP, 0.22, 1.6, "ice", gate_seed * 97 + k + 50, "g_crystal_ice")
					tm.pop()
		"sunscar":
			# sand drifted against the gate, a broken obelisk half buried
			for sx: float in [-1.0, 1.0]:
				if hewn == &"":
					tm.blob(Vector3(sx * (hw + 3.0), -0.1, 2.4), Vector3(3.0, 0.75, 2.0), "g_sand", 9, 4)
			if hewn != &"":
				return
			var ox := (-1.0 if gate_seed % 2 == 1 else 1.0) * (hw + 12.0)
			tm.push_at(Vector3(ox, 0.0, 7.0), 30.0, Vector3(0, 0, 24))
			_stone(Vector3(0, 2.2, 0), Vector3(1.0, 4.4, 1.0), "g_carved", Vector3.ZERO, false)
			tm.lathe(Vector3(0, 4.4, 0), [Vector2(0.7, 0), Vector2(0, 0.8)], 4, "g_gold", Vector3.ZERO, false, 1.0, PI * 0.25)
			tm.pop()
			tm.blob(Vector3(ox, -0.1, 7.0), Vector3(1.8, 0.6, 1.5), "g_sand", 8, 4)
		"ashen":
			# black glass shards and drifts of ash
			for sx: float in [-1.0, 1.0]:
				if hewn == &"":
					tm.blob(Vector3(sx * (hw + 3.2), -0.05, 2.6), Vector3(2.4, 0.35, 1.6), "g_ash", 8, 4)
				for k in (6 if hewn == &"" else 0):
					var p := Vector3(sx * (hw + _rng.randf_range(2.5, 11.0)), 0.0, _rng.randf_range(1.0, 8.0))
					tm.push_at(p, _rng.randf_range(0, 360), Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30)))
					var h := _rng.randf_range(0.6, 2.2)
					CrystalCluster.into_town_mesh(tm, Vector3.ZERO, Vector3.UP, 0.2 * h, h, "obsidian", gate_seed * 89 + k + int(sx) * 20, "g_crystal_obsidian")
					tm.pop()
		"shimmer":
			# crystals growing out of the stones, glowing
			for k in 14:
				var sx := -1.0 if k % 2 == 0 else 1.0
				var p := Vector3(sx * _rng.randf_range(hw + 1.8, fw + 3.5), _rng.randf_range(0.0, 0.2), _rng.randf_range(0.8, 6.0))
				if _rng.randf() < 0.3 and hewn == &"":
					p = Vector3(sx * _rng.randf_range(hw + 1.0, fw), _rng.randf_range(4.0, top_y - 1.0), 1.2)
				tm.push_at(p, _rng.randf_range(0, 360), Vector3(_rng.randf_range(-35, 35), 0, _rng.randf_range(-35, 35)))
				var h := _rng.randf_range(0.6, 2.4)
				CrystalCluster.into_town_mesh(tm, Vector3.ZERO, Vector3.UP, 0.22 * h, h, "violet", gate_seed * 97 + k, "g_crystal_violet")
				tm.pop()
			# two stones that float, bobbing, beside the gate
			for sx: float in ([-1.0, 1.0] if hewn == &"" else []):
				var piv := Node3D.new()
				piv.position = Vector3(sx * (hw + 7.0), 4.5 + _rng.randf() * 2.0, 5.0)
				var fm := TownMesh.new()
				fm.box(Vector3.ZERO, Vector3(1.4, 0.9, 1.1), "g_carved", Vector3(8, 20, 5), false)
				fm.lathe(Vector3(0, -1.4, 0), [Vector2(0, 0), Vector2(0.55, 0.95), Vector2(0, 0.95)], 5, "g_rough")
				_by_main(func() -> void:
					add_child(piv)
					_fix(fm.commit(piv, "Floater")))
				_bob.append([piv, piv.position.y, sx * 2.0 + gate_seed])
				_spin.append([piv, Vector3.UP, 0.15 * sx])
		"stonehorn":
			# standing stones flanking the approach, lichen-crusted
			for sx: float in [-1.0, 1.0]:
				for k in 2:
					var p := Vector3(sx * (hw + 7.5 + k * 3.0), 0.0, 8.0 + k * 2.5)
					var h := _rng.randf_range(3.0, 4.8)
					if hewn != &"":      # raised as they were found: rough, leaning, broader at the foot
						var rock := Block.boulder(gate_seed + 31 + k * 3 + int(sx))
						var at := Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.5, 0.5), sx * _rng.randf_range(0.0, 0.14))) * Basis.from_scale(Vector3(1.0, h * 0.85, 0.70)), p + Vector3(0, h * 0.14, 0))
						_piece(_drawn_out(rock, at), Transform3D.IDENTITY, "g_rough")
						_by_main(func() -> void: tm.add_shape(Block.hull(rock, at), Transform3D.IDENTITY))
						continue
					_stone(p + Vector3(0, h * 0.5 - 0.3, 0), Vector3(1.1, h, 0.8), "g_carved", Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-20, 20), sx * _rng.randf_range(0, 8)))


## The mesh as `at` stretches it, its normals with it: the land's shader takes them as they come, and would see a stretched
## stone's sides as tops.
func _drawn_out(m: Mesh, at: Transform3D) -> Mesh:
	var out := ArrayMesh.new()
	var turn := at.basis.inverse().transposed()
	for i in m.get_surface_count():
		var arrays := m.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for q in v.size():
			v[q] = at * v[q]
			nn[q] = (turn * nn[q]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nn
		arrays[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## A great root poured over the stones: gnarled, winding, splitting at its foot.
func _root(way: Array, seed_k: int) -> void:
	var bag := preload("res://scripts/wall/wall_relics.gd").Bag.new(seed_k)
	var curve := Curve3D.new()
	for i in way.size():
		var lean: Vector3 = ((way[mini(i + 1, way.size() - 1)] as Vector3) - (way[maxi(i - 1, 0)] as Vector3)) * 0.2
		curve.add_point(way[i], -lean, lean)
	var n := 46
	var pts := PackedVector3Array()
	for i in n:
		var f := float(i) / (n - 1)
		var w := Vector3(bag.noise.get_noise_1d(f * 3.0), bag.noise.get_noise_1d(f * 3.0 + 40.0) * 0.5, bag.noise.get_noise_1d(f * 3.0 + 80.0) * 0.6)
		pts.append(curve.sample_baked(curve.get_baked_length() * f) + w * 0.8 * sin(f * PI))
	if hewn != &"":      # it lies along the cliff, over every ledge, half sunk where it starts
		var laid := pts.duplicate()
		for i in n:
			var z := 0.0
			for q in range(-1, 2):
				z += maxf(_face(pts[i].x, maxf(pts[i].y + q * 0.5, 0.0)), -1.5) / 3.0
			laid[i].z = z + 0.10 - 1.4 * smoothstep(0.14, 0.0, float(i) / (n - 1))
		for i in n:
			pts[i].z = (laid[maxi(i - 1, 0)].z + laid[i].z * 2.0 + laid[mini(i + 1, n - 1)].z) * 0.25
	var form := func(t: float, a: float) -> Vector3:
		var r := lerpf(0.72, 0.30, t) if hewn == &"" else lerpf(0.50, 0.20, t)
		# strands twisted together, with knots
		r *= 0.86 + 0.20 * absf(sin(a * 2.0 + t * 9.0)) + bag.ring(a, t * 7.0, 1.1) * 0.22
		r *= 1.0 + 0.25 * exp(-pow((fposmod(t * 4.0 + seed_k * 0.3, 1.0) - 0.5) * 5.0, 2.0)) * maxf(sin(a + t * 20.0), 0.0)
		return Vector3(r, r, 0.0)
	var white := func(_t: float, _a: float) -> Color: return Color.WHITE
	bag.sweep(pts, 18, form, white)
	for k in 4:      # side roots
		var q := 12 + k * 8
		var dir := (pts[q + 1] - pts[q]).normalized()
		var off := dir.cross(Vector3.BACK).normalized() * (1.0 if k % 2 else -1.0)
		var p0 := pts[q]
		var side := PackedVector3Array([p0, p0 + dir * 0.6 + off * 0.5, p0 + dir * 1.5 + off * 0.8 - Vector3(0, 0.2, 0.1), p0 + dir * 2.6 + off * 0.7 - Vector3(0, 0.7, 0.3)])
		if hewn != &"":
			for i in range(1, 4):
				side[i].z = maxf(_face(side[i].x, maxf(side[i].y, 0.0)), -1.5) + 0.06 - (0.15 if i == 3 else 0.0)
		bag.limb(side, [0.26, 0.2, 0.13, 0.03], 9, 0.2)
	var mi := MeshInstance3D.new()
	mi.mesh = bag.commit(true)
	mi.visibility_range_end = 220.0
	_by_main(func() -> void:
		mi.material_override = NatureMats.bark("oak")
		add_child(mi))


func _intrados_y(x: float, hw: float, spring: float) -> float:
	var pts := _intrados(hw, spring)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if (x >= a.x and x <= b.x) or (x <= a.x and x >= b.x):
			var t := 0.0 if absf(b.x - a.x) < 0.001 else (x - a.x) / (b.x - a.x)
			return lerpf(a.y, b.y, t)
	return spring


func _pool(c: Vector3, r: float) -> void:
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r0 := r * (0.85 + 0.2 * sin(a0 * 3.0 + gate_seed))
		var r1 := r * (0.85 + 0.2 * sin(a1 * 3.0 + gate_seed))
		_tm.tri(c, c + Vector3(cos(a0) * r0, 0, sin(a0) * r0), c + Vector3(cos(a1) * r1, 0, sin(a1) * r1), "g_water", [], [Vector3.UP, Vector3.UP, Vector3.UP])
	for k in 5:
		var a := _rng.randf() * TAU
		var p := c + Vector3(cos(a), 0.02, sin(a)) * _rng.randf_range(0.3, r * 0.7)
		_tm.cyl(p, 0.35, 0.02, "g_leaf", 8)
