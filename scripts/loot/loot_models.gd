class_name LootModels
extends RefCounted
## A 3D model for every piece of loot (LootCatalog), on the same painted metal,
## wood and leather as the weapons. The shapes are in loot_smith.gd and the
## files it builds on. Used for the 256 px icons (tests/loot_icons.gd) and for
## ingredients lying about in Lily's shop.
##
##   LootModels.build(id)                      -> Node3D, about 1 unit tall
##   LootModels.build_shape(shape, c1, c2, glow)
##
## An item is one mesh with a surface per finish: colours are vertex colours,
## so all loot shares a handful of materials. Shaping one takes a tenth of a
## second or so; the ones that stand in the world are baked into DIR by
## tests/loot_bake.gd, and shaped on the spot if the bake is missing.
##
## Style rules (art/STYLE_GUIDE.md): calm base colours, life from rim and
## specular; only magic glows (relics, crystals, enchanted trinkets).

const Smith := preload("res://scripts/loot/loot_smith.gd")
const DIR := "res://art/items/loot/"
## Models are made life-size, 15 to 22 cm; callers expect about a metre.
const SHOWN := 5.0

const _WARM_SKY := {"sky_color": Color(1.0, 0.98, 0.94), "horizon_color": Color(1.0, 0.96, 0.88), "ground_color": Color(0.4, 0.36, 0.36), "edge_glint": 0.0}
const FINISH := {
	"plain": {"surface_kind": 3, "specular_strength": 0.12, "specular_glossiness": 18.0, "rim_strength": 0.25, "paint_strength": 0.1},
	"gloss": {"surface_kind": 3, "specular_strength": 0.8, "specular_glossiness": 48.0, "specular_softness": 0.1, "rim_strength": 0.35, "paint_strength": 0.08},
	"fur": {"surface_kind": 3, "specular_strength": 0.04, "rim_strength": 0.45, "paint_strength": 0.14},
	"wood": {"surface_kind": 1, "specular_strength": 0.15, "specular_glossiness": 20.0, "rim_strength": 0.25, "grain_strength": 0.4},
	"metal": {"surface_kind": 0, "specular_strength": 1.4, "specular_glossiness": 80.0, "specular_softness": 0.04, "rim_strength": 0.5, "band_softness": 0.05, "shadow_fill": 0.3,
		"reflect_strength": 0.75, "brush_strength": 0.12},
	"hammered": {"surface_kind": 0, "specular_strength": 1.2, "specular_glossiness": 60.0, "specular_softness": 0.05, "rim_strength": 0.5, "band_softness": 0.05, "shadow_fill": 0.3,
		"reflect_strength": 0.7, "brush_strength": 0.08, "orn_kind": 4, "orn_scale": 95.0},
	"gem": {"surface_kind": 0, "specular_strength": 2.0, "specular_glossiness": 120.0, "specular_softness": 0.03, "rim_strength": 0.7, "band_softness": 0.03, "shadow_fill": 0.5,
		"reflect_strength": 0.9, "brush_strength": 0.0, "paint_strength": 0.03, "sky_color": Color(1.25, 1.25, 1.3), "horizon_color": Color(1.0, 1.0, 1.0), "ground_color": Color(0.55, 0.52, 0.6)},
}

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


## `open`: a flask as it is drunk from, without its cork, cloth or stopper.
static func build(id: StringName, open := false) -> Node3D:
	var key := String(id)
	if open and shape_name(id) in CORKED:
		key += OPEN
	if not _meshes.has(key):
		var baked := DIR + key + ".res"
		_meshes[key] = load(baked) if ResourceLoader.exists(baked) else shape_mesh(StringName(key))
	var n := _stand(_meshes[key])
	n.name = key
	return n


## build(), shaped on a worker the first time (20 to 40 ms for a treasure). Await it, then ask build().
static func ready_made(id: StringName) -> void:
	var key := String(id)
	if _meshes.has(key) or ResourceLoader.exists(DIR + key + ".res"):
		return
	var got := []
	await Pace.on_worker(func() -> void: got.append(shape_mesh(id)), "loot: shape")
	if not _meshes.has(key) and not got.is_empty():
		_meshes[key] = got[0]


static func build_shape(shape: String, c1s: String, c2s: String, glows: String = "") -> Node3D:
	return _stand(_forge("", shape, c1s, c2s, glows))


## A sculpted part of a treasure chest (loot_chests.gd), in metres, materials on.
const PARTS := ["chest_satchel", "chest_satchel_flap", "chest_roots", "chest_lid_moss", "chest_moss", "chest_hamper", "chest_hamper_lid", "chest_casket", "chest_casket_lid"]

static func part(id: String) -> MeshInstance3D:
	if not _meshes.has(id):
		var baked := DIR + id + ".res"
		_meshes[id] = load(baked) if ResourceLoader.exists(baked) else shape_part(id)
	var mi := MeshInstance3D.new()
	mi.name = id.to_pascal_case()
	mi.mesh = _meshes[id]
	for i in mi.mesh.get_surface_count():
		mi.set_surface_override_material(i, _part_mat(mi.mesh.surface_get_name(i)))
	return mi


## Chests stand in the world, not in a display case: worn leather and no ink line.
static func _part_mat(surface: String) -> Material:
	var key := "part:" + surface
	if surface == "rock":      # the land's own photographed stone
		if not _mats.has(key):
			_mats[key] = NatureMats.rock().duplicate()
			for e: Array in [["rock_tile", 1.7], ["one_rock", true], ["cap_amount", 0.55], ["damp_height", 0.25], ["instance_tint", 0.0], ["carved", 1.0], ["normal_strength", 0.55]]:
				(_mats[key] as ShaderMaterial).set_shader_parameter(e[0], e[1])
		BeyondTerrainTex.apply_to(_mats[key])
		return _mats[key]
	if not _mats.has(key):
		var m := mat(surface).duplicate() as ShaderMaterial
		m.next_pass = null
		if surface == "plain":
			for k: String in ["specular_strength", "reflect_strength"]:
				m.set_shader_parameter(k, 0.1)
		_mats[key] = m
	return _mats[key]


static func shape_part(id: String) -> ArrayMesh:
	return _forge(id, "", "#ffffff", "#ffffff", "")


## Shapes an item from its design, without looking for a baked copy.
const OPEN := "_open"
const CORKED := ["potion", "vial", "jar", "phoenix_tears"]

static func shape_name(id: StringName) -> String:
	if id == &"phoenix_tears":
		return "phoenix_tears"
	return Sip.TOWN[id][0] if Sip.TOWN.has(id) else LootCatalog.art_of(id, PlayerData.item(id))[0]


static func shape_mesh(id: StringName) -> ArrayMesh:
	var open := String(id).ends_with(OPEN)
	if open:
		id = StringName(String(id).trim_suffix(OPEN))
	var it := PlayerData.item(id) if not LootCatalog.has_item(id) else LootCatalog.get_item(id)
	var a: Array = Sip.TOWN[id] + [""] if Sip.TOWN.has(id) else LootCatalog.art_of(id, it)
	return _forge(String(id), a[0], a[1], a[2], a[3], Smith, open)


## Another bench than Smith's: loot_outfits.gd, for the pictures of harnesses and packs.
static func build_on(bench: Script, id: String) -> Node3D:
	return _stand(_forge(id, "", "#ffffff", "#ffffff", "", bench))


static func _forge(id: String, shape: String, c1s: String, c2s: String, glows: String, bench: Script = Smith, open := false) -> ArrayMesh:
	var smith: Object = bench.new()
	smith.setup(id, Color(c1s), Color(c2s), Color(glows) if glows != "" else Color.WHITE, glows != "")
	smith.open = open
	smith.make(shape)
	# One surface per finish; what gives light keeps its colour in its material.
	var by_finish := {}
	for key: String in smith.bufs:
		var buf: ItemMeshes.Buf = smith.bufs[key]
		if buf.is_empty():
			continue
		var part := key.split("|")
		var name := key if part[1] in ["glow", "lit"] else part[1]
		if not by_finish.has(name):
			by_finish[name] = ItemMeshes.Buf.new()
		var all: ItemMeshes.Buf = by_finish[name]
		var tint := _lifted(Color(part[0])).srgb_to_linear()
		all.v.append_array(buf.v)
		all.n.append_array(buf.n)
		all.uv.append_array(buf.uv)
		for c in buf.c:
			all.c.append(Color(minf(c.r * tint.r, 1.0), minf(c.g * tint.g, 1.0), minf(c.b * tint.b, 1.0)))
	var mesh := ArrayMesh.new()
	for name: String in by_finish:
		by_finish[name].commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, name)
	return mesh


## Near-black turns into a hole in this light: dark colours come up a little.
static func _lifted(c: Color) -> Color:
	if c.v > 0.1:   # what is meant to be a hole stays one
		c.v += 0.4 * (1.0 - c.v) * (1.0 - c.v)
	return c


static func _stand(mesh: ArrayMesh) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = mesh
	mi.scale = Vector3.ONE * SHOWN
	for i in mesh.get_surface_count():
		mi.set_surface_override_material(i, mat(mesh.surface_get_name(i)))
	root.add_child(mi)
	return root


## The material for a surface: one of FINISH, or "<colour>|glow" or "<colour>|lit".
static func mat(surface: String) -> Material:
	if _mats.has(surface):
		return _mats[surface]
	var m := ShaderMaterial.new()
	m.shader = ItemMaterials.GEAR_SHADER
	var opts: Dictionary
	if surface.contains("|"):
		var c := Color(surface.get_slice("|", 0))
		if surface.ends_with("|lit"):
			opts = _WARM_SKY.merged(FINISH.gem, true).merged({"emission_color": c, "emission_energy": 0.3}, true)
		else:
			opts = {"surface_kind": 3, "base_color": Color(0.5, 0.5, 0.5), "emission_color": c, "emission_energy": 0.62, "rim_color": c, "rim_strength": 0.4, "paint_strength": 0.0}
	else:
		opts = _WARM_SKY.merged(FINISH.get(surface, FINISH.plain), true)
		opts["base_color"] = Color.WHITE
	for k: String in opts:
		m.set_shader_parameter(k, opts[k])
	if not surface.ends_with("|glow") and surface != "fur":
		m.next_pass = ArtStyle.outline(1.2)
	_mats[surface] = m
	return m


## Bounds of a model tree in its own space.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		for c in (e[0] as Node).get_children():
			if not c is Node3D:
				continue
			var cx: Transform3D = (e[1] as Transform3D) * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var bb := cx * (c as MeshInstance3D).mesh.get_aabb()
				box = bb if first else box.merge(bb)
				first = false
			stack.append([c, cx])
	return box
