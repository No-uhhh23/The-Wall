class_name CloakBuilder
extends RefCounted
## Builds each class's starter cloak and hangs it on the character's chest.
## Everything a cloak owns (hood, collar, pauldrons, flowers, particles)
## lives under one "Cloak" node, so hiding that node removes the whole
## outfit when armour replaces it.
##
##   shadow  Veil of the Hollow  hooded shroud, hem dissolves into smoke and embers
##   life    Bloomcloak          shingled leaves, leaf ruff, blossoms, falling petals
##   metal   Aegis Mantle        silver plate cape, standing collar, pauldrons, gold trim
##   water   Tidecloak           falling-water sheet, rolling wave collar, drips
##   dragon  Wingmantle          wing membranes on bone ribs, horn pauldrons, embers

const SHEETS := {
	"shadow": {"length": 1.32, "flare_x": 0.15, "flare_z": 0.36, "folds": 8.0, "fold_amp": 0.035, "span": 2.45},
	"life": {"length": 0.95, "flare_x": 0.1, "flare_z": 0.22, "folds": 6.0, "fold_amp": 0.02, "span": 2.3},
	"metal": {"length": 1.08, "flare_x": 0.07, "flare_z": 0.2, "folds": 5.0, "fold_amp": 0.012, "span": 2.2},
	"water": {"length": 1.2, "flare_x": 0.12, "flare_z": 0.3, "folds": 9.0, "fold_amp": 0.03, "span": 2.4},
	"dragon": {"length": 1.12, "flare_x": 0.18, "flare_z": 0.32, "folds": 0.0, "fold_amp": 0.035, "span": 2.35},
}

const DRAGON_RIBS := 7

static var _mesh_cache: Dictionary = {}


static func build(look: CharacterLook, class_id: String, sex: String) -> Node3D:
	var chest := look.get_slot("chest")
	var d: Dictionary = CharacterLook.DIMS[sex]
	var sh: Vector3 = d.shoulder
	var top_y := sh.y + 0.05
	var cloak := Node3D.new()
	cloak.name = "Cloak"
	chest.add_child(cloak)

	var p: Dictionary = SHEETS[class_id].duplicate()
	p["top_y"] = top_y
	p["top_rx"] = sh.x + 0.075
	p["top_rz"] = 0.15
	if class_id == "dragon":
		var span: float = p.span
		p["folds"] = PI * (DRAGON_RIBS - 1) / (2.0 * span)
		p["fold_phase"] = span * p["folds"]
		p["fold_abs"] = true
	var key := "%s/%s" % [sex, class_id]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.cloak_sheet(p)
	var sheet_params := {}
	match class_id:
		"metal":
			sheet_params = {"stiffness": 2.5, "flutter": 0.5}
		"dragon":
			sheet_params = {"stiffness": 1.4, "ribs": float(DRAGON_RIBS)}
		"shadow":
			sheet_params = {"flutter": 1.4}
	var mat := CharacterMaterials.cloak(class_id, sheet_params)
	look.register_cloak_material(mat)
	_mesh(cloak, "Sheet", _mesh_cache[key], mat)

	var hem_y: float = top_y - p.length
	match class_id:
		"shadow":
			_shadow_extras(look, cloak, d, top_y, hem_y)
		"life":
			_life_extras(cloak, d, top_y, hem_y)
		"metal":
			_metal_extras(cloak, d, top_y, sex)
		"water":
			_water_extras(cloak, d, top_y, hem_y)
		"dragon":
			_dragon_extras(cloak, d, top_y, hem_y)
	return cloak


static func _shadow_extras(look: CharacterLook, cloak: Node3D, d: Dictionary, top_y: float, hem_y: float) -> void:
	# A deep hood that rises from the cloak and peaks behind the head.
	var head_c: float = d.neck_y + (d.neck as Array)[0] + (d.head as Vector4).w
	var hr: float = (d.head as Vector4).y
	var ctrl := [
		Vector4(head_c + hr + 0.07, 0.015, 0.015, 0.1),
		Vector4(head_c + hr + 0.04, 0.085, 0.1, 0.05),
		Vector4(head_c + hr * 0.45, 0.135, 0.155, 0.02),
		Vector4(head_c - hr * 0.2, 0.145, 0.165, 0.01),
		Vector4(head_c - hr * 0.9, 0.15, 0.16, 0.005),
		Vector4(top_y + 0.02, 0.2, 0.165, 0.0),
		Vector4(top_y - 0.06, 0.27, 0.17, 0.01),
	]
	var key := "hood_%s" % head_c
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.lathe(CharacterMeshes.smooth_rings(ctrl, 4), 28,
				Transform3D.IDENTITY, -2.3, 2.3, false)
	var hood_mat := CharacterMaterials.cloak("shadow", {"dissolve": 0.0, "stiffness": 6.0, "flutter": 0.3})
	look.register_cloak_material(hood_mat)
	_mesh(cloak, "Hood", _mesh_cache[key], hood_mat)
	_particles(cloak, "VoidEmbers", Color(0.7, 0.45, 1.0), 3.0, hem_y + 0.25, 0.3, 0.25,
			28, 1.8, Vector3(0, 0.6, 0.15), 0.25, 0.012)


static func _life_extras(cloak: Node3D, d: Dictionary, top_y: float, hem_y: float) -> void:
	# A ruff of leaves around the collar, two layers, open at the front.
	var greens := [Color(0.24, 0.52, 0.12), Color(0.36, 0.62, 0.16), Color(0.18, 0.42, 0.12)]
	for layer in 2:
		var count := 11
		var r := 0.15 + layer * 0.05
		for i in count:
			var ang := lerpf(-2.4, 2.4, float(i) / (count - 1)) + layer * 0.2
			var leaf := MeshInstance3D.new()
			leaf.name = "CollarLeaf"
			leaf.mesh = _leaf_quad(Vector2(0.1, 0.19) * (1.0 + layer * 0.2))
			leaf.material_override = CharacterMaterials.leaf(greens[(i + layer) % 3], Color(0.72, 0.84, 0.3))
			leaf.position = Vector3(sin(ang) * r, top_y + 0.07 - layer * 0.05, cos(ang) * r * 0.85)
			leaf.rotation = Vector3(-0.75 - layer * 0.2, ang, 0.0)
			cloak.add_child(leaf)
	# Blossoms on both shoulders and one at the back of the collar.
	var sh: Vector3 = d.shoulder
	for pos in [Vector3(sh.x + 0.03, top_y + 0.02, -0.02), Vector3(-sh.x - 0.03, top_y + 0.02, -0.02),
			Vector3(0.0, top_y + 0.06, 0.17)]:
		_flower(cloak, pos)
	_particles(cloak, "Petals", Color(1.0, 0.62, 0.75), 1.2, hem_y + 0.4, 0.3, 0.2,
			6, 3.5, Vector3(0, -0.35, 0.1), 0.5, 0.016)


static func _flower(parent: Node3D, pos: Vector3) -> void:
	var flower := Node3D.new()
	flower.name = "Blossom"
	flower.position = pos
	parent.add_child(flower)
	var petal_mat := CharacterMaterials.toon("bloom_petal", Color(0.95, 0.6, 0.72),
			{"translucency": 0.8, "translucency_color": Color(1.0, 0.7, 0.8), "rim_strength": 0.5})
	var center_mat := CharacterMaterials.glow(Color(1.0, 0.85, 0.35), 1.6)
	for i in 5:
		var a := TAU * i / 5.0
		var petal := MeshInstance3D.new()
		petal.mesh = _unit_sphere()
		petal.material_override = petal_mat
		petal.position = Vector3(cos(a) * 0.028, 0.0, sin(a) * 0.028)
		petal.rotation = Vector3(0, -a, 0)
		petal.scale = Vector3(0.06, 0.015, 0.035)
		flower.add_child(petal)
	var center := MeshInstance3D.new()
	center.mesh = _unit_sphere()
	center.material_override = center_mat
	center.scale = Vector3(0.025, 0.02, 0.025)
	center.position.y = 0.006
	flower.add_child(center)
	flower.rotation = Vector3(-0.4, 0, 0.2)


static func _metal_extras(cloak: Node3D, d: Dictionary, top_y: float, sex: String) -> void:
	var still := {"stiffness": 60.0, "flutter": 0.0, "chevron": 0.0}
	# High standing collar, open at the front, flaring outward at the top.
	var collar_rings := [
		Vector4(top_y + 0.2, 0.16, 0.15, 0.03),
		Vector4(top_y + 0.13, 0.125, 0.12, 0.02),
		Vector4(top_y + 0.05, 0.12, 0.115, 0.01),
		Vector4(top_y - 0.01, 0.15, 0.13, 0.0),
	]
	var key := "collar_%s" % sex
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.lathe(CharacterMeshes.smooth_rings(collar_rings, 3), 24,
				Transform3D.IDENTITY, -2.25, 2.25, false)
	var collar_mat := CharacterMaterials.cloak("metal", still.merged({"rows": 2.0, "cols": 10.0}))
	_mesh(cloak, "Collar", _mesh_cache[key], collar_mat)
	# Rounded pauldrons over each shoulder.
	var pkey := "pauldron_%s" % sex
	if not _mesh_cache.has(pkey):
		_mesh_cache[pkey] = CharacterMeshes.lathe(CharacterMeshes.ellipsoid_rings(0.0, 0.11, 0.075, 0.105, 10), 20)
	var p_mat := CharacterMaterials.cloak("metal", still.merged({"rows": 3.0, "cols": 8.0}))
	var sh: Vector3 = d.shoulder
	for side in [-1.0, 1.0]:
		var pd := _mesh(cloak, "Pauldron", _mesh_cache[pkey], p_mat)
		pd.position = Vector3((sh.x + 0.02) * side, top_y - 0.03, 0.0)
		pd.rotation = Vector3(0, 0, -0.45 * side)


static func _water_extras(cloak: Node3D, d: Dictionary, top_y: float, hem_y: float) -> void:
	# A rolling wave of water around the shoulders.
	var torus := TorusMesh.new()
	torus.inner_radius = 0.13
	torus.outer_radius = 0.23
	torus.rings = 32
	torus.ring_segments = 12
	var mat := CharacterMaterials.cloak("water", {"use_hem": 0.0, "stiffness": 60.0, "flutter": 0.0, "fall_speed": 0.5})
	var wave := _mesh(cloak, "WaveCollar", torus, mat)
	wave.position = Vector3(0, top_y + 0.02, 0.015)
	wave.scale = Vector3(1.1, 0.55, 1.0)
	_particles(cloak, "Drips", Color(0.55, 0.88, 1.0), 1.6, hem_y + 0.12, 0.35, 0.3,
			16, 0.7, Vector3(0, -2.0, 0.0), 0.1, 0.011, Vector3(0, -6.0, 0))


static func _dragon_extras(cloak: Node3D, d: Dictionary, top_y: float, hem_y: float) -> void:
	var horn_mat := CharacterMaterials.toon("dragon_horn", Color(0.2, 0.12, 0.1),
			{"specular_strength": 1.0, "specular_glossiness": 60.0, "rim_strength": 0.5, "outline": true})
	var key := "spike"
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.lathe(CharacterMeshes.limb_rings(0.15, 0.03, 0.004), 12)
	var sh: Vector3 = d.shoulder
	for side in [-1.0, 1.0]:
		for i in 3:
			var spike := _mesh(cloak, "HornSpike", _mesh_cache[key], horn_mat)
			spike.position = Vector3((sh.x + 0.02) * side, top_y - 0.01, -0.03 + i * 0.055)
			spike.rotation = Vector3(PI + 0.35 + 0.25 * i, 0, 0.55 * side)
			spike.scale = Vector3.ONE * (1.0 - 0.18 * i)
	_particles(cloak, "Embers", Color(1.0, 0.5, 0.15), 3.0, hem_y + 0.3, 0.35, 0.25,
			14, 1.6, Vector3(0, 0.8, 0.2), 0.3, 0.01)


static func _mesh(parent: Node3D, mesh_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _leaf_quad(size: Vector2) -> QuadMesh:
	var key := "leaf_%s" % size
	if not _mesh_cache.has(key):
		var q := QuadMesh.new()
		q.size = size
		q.center_offset = Vector3(0, -size.y * 0.5, 0)
		_mesh_cache[key] = q
	return _mesh_cache[key]


static func _unit_sphere() -> SphereMesh:
	if not _mesh_cache.has("unit_sphere"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 6
		_mesh_cache["unit_sphere"] = s
	return _mesh_cache["unit_sphere"]


## Little glowing bits shed by the cloak. They are left behind in the world
## (not local), so they trail when the character moves.
static func _particles(parent: Node3D, pname: String, color: Color, energy: float, y: float,
		half_w: float, half_d: float, amount: int, lifetime: float, velocity: Vector3,
		spread_v: float, size: float, gravity := Vector3.ZERO) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = pname
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.position = Vector3(0, y, 0.12)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(half_w, 0.08, half_d)
	p.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = velocity.length() * (1.0 - spread_v)
	p.initial_velocity_max = velocity.length() * (1.0 + spread_v)
	p.gravity = gravity
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.2))
	curve.add_point(Vector2(0.15, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	p.mesh = mesh
	p.material_override = CharacterMaterials.particle(pname, color, energy)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p
