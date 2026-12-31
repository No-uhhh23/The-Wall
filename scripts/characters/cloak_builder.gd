class_name CloakBuilder
extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## The class starter cloak: one sheet hanging from the back of the shoulders,
## in the class's own living material. Everything a cloak owns (particles
## included) lives under one "Cloak" node, so hiding that node removes it when
## armour replaces it. Collars, pauldrons, hair and hoods belong to the starter
## clothes (tools/sculpt/armory.py, garb_*), not here.
##
##   shadow  Veil of the Hollow  hem dissolves into smoke and embers
##   life    Bloomcloak          shingled leaves, falling petals
##   metal   Aegis Mantle        silver feather-plate cape
##   water   Tidecloak           falling-water sheet, drips
##   dragon  Wingmantle          wing membranes on bone ribs, embers
##   apothecary Herbwife's Shawl  short linen shawl, embroidered sprigs

const SHEETS := {
	"apothecary": {"length": 0.62, "flare_x": 0.05, "flare_z": 0.2, "folds": 5.0, "fold_amp": 0.014, "span": 1.3},
	"shadow": {"length": 1.22, "flare_x": 0.09, "flare_z": 0.34, "folds": 8.0, "fold_amp": 0.026, "span": 1.5},
	"life": {"length": 0.9, "flare_x": 0.06, "flare_z": 0.24, "folds": 6.0, "fold_amp": 0.018, "span": 1.4},
	"metal": {"length": 1.02, "flare_x": 0.04, "flare_z": 0.28, "folds": 5.0, "fold_amp": 0.012, "span": 1.35},
	"water": {"length": 1.12, "flare_x": 0.07, "flare_z": 0.3, "folds": 9.0, "fold_amp": 0.022, "span": 1.45},
	# not a class: Vesper; flat on the shoulders, the hood lies over it
	"vesper": {"length": 1.36, "flare_x": 0.15, "flare_z": 0.32, "folds": 9.0, "fold_amp": 0.026, "span": 1.72, "wide": 0.02, "rise": -0.04, "neck": 0.75},
	"dragon": {"length": 1.08, "flare_x": 0.16, "flare_z": 0.3, "folds": 0.0, "fold_amp": 0.03, "span": 1.6},
}

const DRAGON_RIBS := 7

static var _mesh_cache: Dictionary = {}


## How the sheet of this class is cut for this sex (CharacterMeshes.cloak_sheet).
static func _cut(class_id: String, sex: String) -> Dictionary:
	var sh: Vector3 = CharacterLook.DIMS[sex].shoulder
	var p: Dictionary = SHEETS[class_id].duplicate()
	p["top_y"] = sh.y + 0.02
	p["top_rx"] = sh.x + 0.005 + float(p.get("wide", 0.0))
	p["top_rz"] = 0.125 + float(p.get("wide", 0.0)) * 0.5
	if class_id == "dragon":
		var span: float = p.span
		p["folds"] = PI * (DRAGON_RIBS - 1) / (2.0 * span)
		p["fold_phase"] = span * p["folds"]
		p["fold_abs"] = true
	return p


## Cuts the sheet on another thread, so the first one to wear it doesn't stop
## the picture. Returns when it is there.
static func warm(class_id: String, sex: String) -> void:
	var key := "%s/%s" % [sex, class_id]
	if _mesh_cache.has(key):
		return
	var p := _cut(class_id, sex)
	var got := [null]
	var id := PaceJobs.add_task(func() -> void: got[0] = CharacterMeshes.cloak_sheet(p), false, "cloak " + key)
	while not PaceJobs.task_done(id):
		await (Engine.get_main_loop() as SceneTree).process_frame
	PaceJobs.task_wait(id)
	if not _mesh_cache.has(key):
		_mesh_cache[key] = got[0]


static func build(look: CharacterLook, class_id: String, sex: String) -> Node3D:
	var chest := look.get_slot("chest")
	var cloak := Node3D.new()
	cloak.name = "Cloak"
	chest.add_child(cloak)

	var p := _cut(class_id, sex)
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
		"vesper":
			sheet_params = {"stiffness": 1.6, "flutter": 0.6, "size": Vector2(p.span * (p.top_rx + p.flare_x + p.top_rz + p.flare_z), p.length)}
	sheet_params["cloth_length"] = p.length
	var mat := CharacterMaterials.cloak(class_id, sheet_params)
	_mesh(cloak, "Sheet", _mesh_cache[key], mat).extra_cull_margin = 0.6

	var hem_y: float = p.top_y - p.length
	match class_id:
		"shadow":
			_particles(cloak, "VoidEmbers", Color(0.7, 0.45, 1.0), 3.0, hem_y + 0.25, 0.24, 0.2,
					28, 1.8, Vector3(0, 0.6, 0.15), 0.25, 0.01)
		"life":
			_particles(cloak, "Petals", Color(1.0, 0.62, 0.75), 1.2, hem_y + 0.4, 0.24, 0.18,
					6, 3.5, Vector3(0, -0.35, 0.1), 0.5, 0.014)
		"water":
			_particles(cloak, "Drips", Color(0.55, 0.88, 1.0), 1.6, hem_y + 0.12, 0.26, 0.2,
					16, 0.7, Vector3(0, -2.0, 0.0), 0.1, 0.009, Vector3(0, -6.0, 0))
		"dragon":
			_particles(cloak, "Embers", Color(1.0, 0.5, 0.15), 3.0, hem_y + 0.3, 0.3, 0.2,
					14, 1.6, Vector3(0, 0.8, 0.2), 0.3, 0.009)
	return cloak


static func _mesh(parent: Node3D, mesh_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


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
