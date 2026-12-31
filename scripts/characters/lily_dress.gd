extends RefCounted
## What the game changes on Lily's ready-made model (Noah, Dec 31: a mossy green cottage dress with something of
## the fairies, long straight blonde hair, no pigtails). Her file stays as it came: everything is done as it is read.
##   refit()  once, on the shared copy: the stiff short skirt, belt and pigtails go, bodice and sleeves are dyed
##   dress()  on each Lily: the moss skirt (lily_skirt.gd), the long hair and the daisy crown

const Skirt := preload("res://scripts/characters/lily_skirt.gd")
const HAIR_FILE := "res://models/people/hair_female_4.vrm"
const BLONDE := Color(0.98, 0.82, 0.50)
const LINEN := Color(0.93, 0.89, 0.78)       # the blouse under the bodice
## Materials whose cloth is not drawn any more: coat, skirt, petticoat, belt.
const GONE := ["N00_002_03_Tops_01_CLOTH_01", "N00_002_03_Tops_01_CLOTH_02", "N00_002_03_Tops_01_CLOTH_04", "N00_002_03_Tops_01_CLOTH_05", "RabbitTail"]
## The painted cloth that stays, dyed: what was blue, black and brown becomes this. Gold and white stay as they are.
const DYES := {
	"N00_007_01_Tops_01_CLOTH_01": [Color(0.55, 0.58, 0.34), Color(0.30, 0.36, 0.18), Color(0.44, 0.31, 0.2)],      # sleeves
	"N00_002_03_Tops_01_CLOTH_03": [Color(0.88, 0.84, 0.72), Color(0.60, 0.63, 0.40), Color(0.46, 0.50, 0.27)],     # bodice
	"N00_007_01_Tops_01_CLOTH_02": [Color(0.88, 0.84, 0.72), Color(0.88, 0.82, 0.68), Color(0.44, 0.31, 0.2)],      # inner cuffs, bow
}
## The scalp of the model the long hair was made for, and Lily's own: its middle and size.
const THEIR_SKULL := [Vector3(0, 1.1285, -0.031), 0.203]
const HER_SKULL := [Vector3(0, 1.305, -0.0295), 0.220]
## From here down (the height of the mouth) the hair is made this much longer.
const LONGER_FROM := 1.06
const LONGER := 1.85

static var _long := {}       # hair mesh -> the longer one
static var _crown_mesh: ArrayMesh


static func refit(scene: Node3D, names: Dictionary) -> void:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.name.contains("Hair"):
			for i in mi.get_surface_override_material_count():
				mi.set_surface_override_material(i, null)
			mi.get_parent().remove_child(mi)
			mi.free()
		elif mi.name.contains("Body"):
			_refit_body(mi)
	var dyed := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null:
				continue
			for part: String in DYES:
				if m.resource_name.contains(part) and not dyed.has(m):
					dyed[m] = true
					var sh := Shader.new()
					sh.code = m.shader.code.replace("#include", "#define VRM_DYE\n#include")
					m.shader = sh
					m.set_shader_parameter("shadow_fill", 0.42)
					m.set_shader_parameter("shadow_tint", Color(0.46, 0.48, 0.52))
					for k in 3:
						m.set_shader_parameter(["dye_blue", "dye_black", "dye_brown"][k], DYES[part][k])
			if m.resource_name.contains("Body_00_SKIN"):
				m.set_shader_parameter("suit", 1.0)
				m.set_shader_parameter("suit_color", LINEN)
			elif m.resource_name.contains("HairBack"):
				m.set_shader_parameter("recolor", Color(BLONDE, 0.92))
			elif m.resource_name.contains("FaceBrow"):
				m.set_shader_parameter("recolor", Color(BLONDE.r * 0.8, BLONDE.g * 0.72, BLONDE.b * 0.6, 0.6))


## Drops the old skirt's surfaces and marks the skin of trunk and thighs (vertex colour
## red), which is drawn as a linen blouse and bloomers.
static func _refit_body(mi: MeshInstance3D) -> void:
	var am := mi.mesh as ArrayMesh
	var out := ArrayMesh.new()
	var mats := []
	for i in am.get_surface_count():
		var m := mi.get_active_material(i)
		var what := m.resource_name if m else ""
		if GONE.any(func(w: String) -> bool: return what.contains(w)):
			continue
		var arr := am.surface_get_arrays(i)
		if what.contains("Body_00_SKIN"):
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var col := PackedColorArray()
			col.resize(v.size())
			for k in v.size():
				col[k] = Color(1.0 if v[k].y > 0.36 and v[k].y < 1.17 and absf(v[k].x) < 0.3 else 0.0, 0, 0)
			arr[Mesh.ARRAY_COLOR] = col
		out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr, [], VrmBodyScript()._lods_of(am, i), am.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mats.append(m)
	mi.mesh = out
	for i in mats.size():
		mi.set_surface_override_material(i, mats[i])


static func VrmBodyScript() -> GDScript:
	return load("res://scripts/characters/vrm_body.gd")


static func dress(body: Node3D, names: Dictionary) -> void:
	body.skirt = Skirt.on(body.skel, names)
	var hair: Node3D = VrmBodyScript().wear(body.look, HAIR_FILE, false, true)
	if hair:
		for mi: MeshInstance3D in hair.model_meshes():
			mi.mesh = _longer(mi.mesh)
		hair._tint(BLONDE, Color.WHITE, Color.WHITE, "")
		hair.on_head = body
		hair.scale = Vector3.ONE * body._scale * HER_SKULL[1] / THEIR_SKULL[1]
		hair.sit_on_head()
	var head := BoneAttachment3D.new()
	head.name = "Crown"
	body.skel.add_child(head)
	head.bone_name = body.skel.get_bone_name(body._head_i)
	var crown := MeshInstance3D.new()
	crown.mesh = _crown()
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.visibility_range_end = 40.0
	head.add_child(crown)
	crown.transform = body.skel.get_bone_global_rest(body._head_i).affine_inverse()


static func _longer(mesh: Mesh) -> Mesh:
	if _long.has(mesh):
		return _long[mesh]
	var am := mesh as ArrayMesh
	var out := ArrayMesh.new()
	for i in am.get_surface_count():
		var arr := am.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for k in v.size():
			if v[k].y < LONGER_FROM:
				v[k].y = LONGER_FROM - (LONGER_FROM - v[k].y) * LONGER
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr, [], VrmBodyScript()._lods_of(am, i), am.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(i, am.surface_get_material(i))
	_long[mesh] = out
	return out


## A circlet of leaves and daisies round the top of her hair, in the model's own space.
static func _crown() -> ArrayMesh:
	if _crown_mesh:
		return _crown_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mid := Vector3(0, 1.372, -0.028)
	var tilt := Basis(Vector3.RIGHT, -0.20)          # higher over the brow, lower behind
	var seat := func(a: float, off: float) -> Transform3D:
		var dir := Vector3(sin(a), 0, cos(a))
		var p := Vector3(dir.x * (0.099 + off), 0, dir.z * (0.112 + off))
		var n := (dir + Vector3.UP * 0.55).normalized()
		var side := Vector3.UP.cross(n).normalized()
		return Transform3D(tilt * Basis(side, n.cross(side), n), mid + tilt * p)
	var greens := [Color(0.36, 0.45, 0.2), Color(0.47, 0.55, 0.28), Color(0.58, 0.64, 0.36)]
	for k in 46:
		var a := TAU * k / 46.0 + rng.randf_range(-0.05, 0.05)
		var t: Transform3D = seat.call(a, rng.randf_range(-0.003, 0.003))
		var turn := (0.35 if k % 2 else -0.35) + rng.randf_range(-0.35, 0.35) + (PI if k % 3 == 0 else 0.0)
		_leaf(st, t * Transform3D(Basis(Vector3.BACK, turn) * Basis(Vector3.UP, -0.25), Vector3.ZERO), rng.randf_range(0.022, 0.031), 0.0062, greens[k % 3])
	for k in 13:
		var a := TAU * k / 13.0 + 0.12 * sin(k * 2.4)
		var t: Transform3D = seat.call(a, 0.005)
		var r: float = [0.0165, 0.012, 0.0145][k % 3]
		for q in 9:
			var turn := Transform3D(Basis(Vector3.BACK, TAU * q / 9.0 + k) * Basis(Vector3.UP, -0.22), Vector3.ZERO)
			_leaf(st, t * turn, r, r * 0.21, Color(0.98, 0.96, 0.9) if q % 2 else Color(0.93, 0.9, 0.84))
		for q in 7:
			var c := t * Vector3(0, 0, r * 0.28)
			for e: Vector3 in [c, t * (Vector3(cos(TAU * q / 7), sin(TAU * q / 7), 0.1) * r * 0.32), t * (Vector3(cos(TAU * (q + 1) / 7), sin(TAU * (q + 1) / 7), 0.1) * r * 0.32)]:
				st.set_color(Color(0.93, 0.7, 0.24))
				st.set_normal(((e - c) * 20.0 + t.basis.z).normalized())
				st.add_vertex(e)
	_crown_mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scenes/characters/materials/lily_crown.gdshader")
	m.set_shader_parameter("shadow_fill", 0.45)
	m.set_shader_parameter("shadow_tint", Color(0.6, 0.58, 0.56))
	_crown_mesh.surface_set_material(0, m)
	return _crown_mesh


## A leaf or petal along x, folded a little down its middle.
static func _leaf(st: SurfaceTool, t: Transform3D, long: float, half: float, col: Color) -> void:
	var rib := [Vector3.ZERO, Vector3(long * 0.5, 0, 0.0), Vector3(long, 0, 0)]
	for s in [-1.0, 1.0]:
		var edge := [Vector3(long * 0.22, s * half * 0.75, half * 0.35), Vector3(long * 0.62, s * half, half * 0.4)]
		for tri: Array in [[rib[0], edge[0], rib[1]], [edge[0], edge[1], rib[1]], [rib[1], edge[1], rib[2]]]:
			for p: Vector3 in tri:
				st.set_color(col.darkened(0.22 * (1.0 - p.x / long)))
				st.set_normal((t.basis * Vector3(0, -s * 0.35, 1)).normalized())
				st.add_vertex(t * p)
