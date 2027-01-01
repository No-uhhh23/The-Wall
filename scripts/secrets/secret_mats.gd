class_name SecretMats
extends RefCounted
## Surfaces for the hidden places: cave rock in each region's colours, earth
## and a few glows. Everything else falls back to BeyondMats, then TownMats,
## so every castle and town key works here too.

const SURFACE := preload("res://scenes/outpost/materials/town_surface.gdshader")
const P := BeyondMats.P

## key -> [pattern, base colour, gap colour, tile size (m), extra opts]
const SURFACES := {
	"cave_rock": [P.PLAIN, Color(0.5, 0.47, 0.43), Color(0, 0, 0), Vector2.ONE, {"grime": 0.2, "paint_strength": 0.32, "paint_scale": 0.14}],
	"cave_moss": [P.PLAIN, Color(0.38, 0.44, 0.31), Color(0, 0, 0), Vector2.ONE, {"grime": 0.3, "paint_strength": 0.34, "paint_scale": 0.16}],
	"cave_mire": [P.PLAIN, Color(0.35, 0.37, 0.28), Color(0, 0, 0), Vector2.ONE, {"grime": 0.45, "paint_strength": 0.3, "paint_scale": 0.16}],
	"cave_dark": [P.PLAIN, Color(0.25, 0.23, 0.24), Color(0, 0, 0), Vector2.ONE, {"grime": 0.2, "paint_strength": 0.3, "paint_scale": 0.14}],
	"cave_cliff": [P.PLAIN, Color(0.6, 0.47, 0.35), Color(0, 0, 0), Vector2.ONE, {"grime": 0.2, "paint_strength": 0.32, "paint_scale": 0.13}],
	"mound_vale": [P.PLAIN, Color(0.17, 0.32, 0.05), Color(0, 0, 0), Vector2.ONE, {"grime": 0.1, "paint_strength": 0.3, "paint_scale": 0.2}],
	"mound_deep": [P.PLAIN, Color(0.09, 0.2, 0.05), Color(0, 0, 0), Vector2.ONE, {"grime": 0.15, "paint_strength": 0.3, "paint_scale": 0.2}],
	"mound_mire": [P.PLAIN, Color(0.16, 0.2, 0.09), Color(0, 0, 0), Vector2.ONE, {"grime": 0.3, "paint_strength": 0.3, "paint_scale": 0.2}],
	"mound_high": [P.PLAIN, Color(0.24, 0.29, 0.11), Color(0, 0, 0), Vector2.ONE, {"grime": 0.15, "paint_strength": 0.3, "paint_scale": 0.2}],
	"earth": [P.PLAIN, Color(0.4, 0.3, 0.21), Color(0, 0, 0), Vector2.ONE, {"grime": 0.3, "paint_strength": 0.25, "paint_scale": 0.3}],
	"brazier_iron": [P.PLAIN, Color(0.13, 0.115, 0.1), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 0.5, "reflectivity": 0.06, "roughness": 0.6, "grime": 0.5, "paint_strength": 0.4, "paint_scale": 0.3}],
	"horn": [P.PLASTER, Color(0.2, 0.165, 0.13), Color(0.1, 0.08, 0.06), Vector2(0.35, 0.35), {"patch_amount": 0.0, "grime": 0.35, "roughness": 0.55}],
	"bronze": [P.PLAIN, Color(0.62, 0.42, 0.22), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 0.8, "reflectivity": 0.25, "roughness": 0.35, "grime": 0.15}],
	"carved": [P.MASONRY, Color(0.62, 0.58, 0.52), Color(0.34, 0.31, 0.28), Vector2(0.5, 0.5), {"grime": 0.3, "gap_width": 0.05}],
	"carved_dark": [P.MASONRY, Color(0.32, 0.3, 0.31), Color(0.14, 0.13, 0.14), Vector2(0.5, 0.5), {"grime": 0.2, "gap_width": 0.05}],
}

const GLOWS := {
	"sigil_gold": [Color(1.0, 0.78, 0.35), 3.0],
	"moon": [Color(0.7, 0.82, 1.0), 2.6],
	"moon_dim": [Color(0.3, 0.34, 0.42), 0.25],
	"ember_dim": [Color(0.35, 0.16, 0.08), 0.4],
	"rune_dim": [Color(0.22, 0.26, 0.3), 0.3],
	"motes": [Color(0.75, 1.0, 0.85), 2.0],
}

static var _cache := {}
## The beyond terrain's material (Secrets sets it); hills over hidden places use it.
static var land: Material


static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: Material
	if key == "cave_cliff":
		m = ClimbScenery.rock_material(false)   # the very rock it is cut into
	elif key.begins_with("toadstool_"):
		m = SecretShapes.material("toadstool", key.trim_prefix("toadstool_"))
	elif key == "crystal_obsidian":
		m = SecretBuilder.CrystalCluster.material("obsidian", 0.35)
	elif key == "cave_wall":
		m = SecretShapes.material("wall")
	elif key == "nature_rock":
		m = NatureMats.rock()
	elif key == "wall_rock":
		m = preload("res://scripts/wall/carved_block.gd").mossy_rock()
	elif key == "bone":      # what lies here has lain here a long time
		m = BeyondMats.get_mat("old_bone")
	elif SURFACES.has(key):
		var d: Array = SURFACES[key]
		var sm := ShaderMaterial.new()
		sm.shader = SURFACE
		sm.set_shader_parameter("pattern", d[0])
		sm.set_shader_parameter("base_color", d[1])
		sm.set_shader_parameter("gap_color", d[2])
		sm.set_shader_parameter("tile_size", d[3])
		for k in (d[4] as Dictionary):
			sm.set_shader_parameter(k, d[4][k])
		TownMats.carve(sm, d)
		m = sm
	elif GLOWS.has(key):
		var g: Array = GLOWS[key]
		m = ArtStyle.glow(g[0], g[1])
	else:
		m = BeyondMats.get_mat(key)
		var sm := m as ShaderMaterial
		if sm and (key.begins_with("stone_") or key.begins_with("floor_")) and sm.get_shader_parameter("base_color") is Color:
			m = _underground(sm)
	_cache[key] = m
	return m


## Worked stone that has lain in the damp and the dark: the castles' pale
## blocks stood out white against cave rock.
static func _underground(clean: ShaderMaterial) -> ShaderMaterial:
	var m := clean.duplicate() as ShaderMaterial
	for k: String in ["base_color", "gap_color"]:
		var c: Variant = m.get_shader_parameter(k)
		if c is Color:
			m.set_shader_parameter(k, Color(c.r * 0.52, c.g * 0.5, c.b * 0.46))
	m.set_shader_parameter("grime", maxf(float(m.get_shader_parameter("grime") if m.get_shader_parameter("grime") != null else 0.0), 0.55))
	m.set_shader_parameter("edge_wear", 0.25)
	return m


## Turns a TownMesh into one MeshInstance3D (+ one StaticBody3D for its
## shapes) under `parent`, resolving keys here first.
## commit() with the arrays packed on a worker and the shapes added a few a frame.
## Await it, and look whether `parent` is still there afterwards.
static func commit_beside(tm: TownMesh, parent: Node, node_name: String) -> void:
	if not tm._surfaces.is_empty():
		var mats := {}
		for key: String in tm._surfaces:
			mats[key] = get_mat(key)
		if TownMesh._shade == null:
			TownMesh._shade = StandardMaterial3D.new()
		var mi := MeshInstance3D.new()
		mi.name = node_name
		await Pace.on_worker(func() -> void:
			var am := ArrayMesh.new()
			for key: String in tm._surfaces:
				var s: Dictionary = tm._surfaces[key]
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = s.v
				arr[Mesh.ARRAY_NORMAL] = s.n
				arr[Mesh.ARRAY_TEX_UV] = s.uv
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				am.surface_set_material(am.get_surface_count() - 1, mats[key])
				am.surface_set_name(am.get_surface_count() - 1, key)
			mi.mesh = am
			if tm.one_shadow:
				TownMesh.cast_as_one(mi, tm._surfaces), "secret: stone surfaces")
		if not is_instance_valid(parent):
			mi.free()
			return
		parent.add_child(mi)
		FarLater.add(mi, FarLater.of_town(tm._surfaces, tm._surfaces.keys()))
		tm._surfaces.clear()
		await Pace.rest("secret: stone placed")
		if not is_instance_valid(parent):
			return
	if not tm._shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		parent.add_child(body)
		var n := 0
		for sh in tm._shapes:
			var cs := CollisionShape3D.new()
			cs.shape = TownMesh.real_shape(sh[0])
			cs.transform = sh[1]
			TownMesh.Underfoot.tag(cs, sh[2])
			body.add_child(cs)
			n += 1
			if n % 8 == 0:
				await Pace.rest("secret: stone shapes")
				if not is_instance_valid(parent):
					return
		tm._shapes.clear()
	tm.commit_rugs(parent)


const FarLater := preload("res://scripts/beyond/far_later.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")


static func commit(tm: TownMesh, parent: Node, node_name: String, cast_shadows: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	if not tm._surfaces.is_empty():
		var am := ArrayMesh.new()
		for key in tm._surfaces:
			var s: Dictionary = tm._surfaces[key]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = s.v
			arr[Mesh.ARRAY_NORMAL] = s.n
			arr[Mesh.ARRAY_TEX_UV] = s.uv
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, get_mat(key))
			am.surface_set_name(am.get_surface_count() - 1, key)
		mi = MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif tm.one_shadow:
			TownMesh.cast_as_one(mi, tm._surfaces)
		parent.add_child(mi)
	if not tm._shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		for sh in tm._shapes:
			var cs := CollisionShape3D.new()
			cs.shape = TownMesh.real_shape(sh[0])
			cs.transform = sh[1]
			TownMesh.Underfoot.tag(cs, sh[2])
			body.add_child(cs)
		parent.add_child(body)
	tm.commit_rugs(parent)
	tm._surfaces.clear()
	tm._shapes.clear()
	return mi
