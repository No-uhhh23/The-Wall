extends Node3D
## A ready-made humanoid model (a VRM file, which is glTF) worn in place of a
## CharacterLook's sculpted body. CharacterLook still builds and animates its
## pivots (walk, run, combat poses); every frame this copies how far each pivot
## has turned from its rest onto the matching VRM bone, so the model moves with
## all the existing animation. The sculpted body, head and class clothes are
## hidden. Used for Lily (ClassCatalog "apothecary", key "vrm").
##
## The file is read at runtime with GLTFDocument (no editor plugin needed),
## started on a worker thread by warm() (Journey calls it at boot) and cached,
## so a second Lily costs only a duplicate. Surfaces get the game's toon light
## (vrm_toon.gdshaderinc) plus VRoid's ink line; hair and skirt chains from
## VRMC_springBone run on Godot's SpringBoneSimulator3D. Armour is never drawn
## on her (ArmorBuilder); LEFT_OFF hides unwanted VRoid accessories.

const MAP := {
	"hips": "hips", "spine": "spine", "chest": "chest", "neck": "neck", "head": "head",
	"shoulder_l": "leftUpperArm", "elbow_l": "leftLowerArm", "hand_l": "leftHand",
	"shoulder_r": "rightUpperArm", "elbow_r": "rightLowerArm", "hand_r": "rightHand",
	"thigh_l": "leftUpperLeg", "knee_l": "leftLowerLeg", "ankle_l": "leftFoot",
	"thigh_r": "rightUpperLeg", "knee_r": "rightLowerLeg", "ankle_r": "rightFoot",
}
## VRM arms are modelled straight out (T-pose); our pivots rest with the arms
## hanging. These VRM bones get turned down before the pivots' motion is added.
const ARMS := ["leftUpperArm", "rightUpperArm"]
const ARM_OUT := 0.36   # radians from straight down

## VRoid accessories left off (Noah: "no bunny tail"), by material name.
const LEFT_OFF := ["RabbitTail"]
const SELF := "res://scripts/characters/vrm_body.gd"

static var _cache := {}   # path -> [Node3D scene, {vrm bone name: skeleton bone name}, springs, colliders]
static var _parsed := {}  # path -> [GLTFState, Node3D] read off the main thread, not yet finished
static var _tasks := {}   # path -> WorkerThreadPool task id
static var _shaders := {} # render_mode + defines -> Shader

var look: CharacterLook
var skel: Skeleton3D
var _pairs: Array = []      # [pivot Node3D, bone index, rest global Basis (arms down) in skeleton space]
var _scale := 1.0
var _hips_rest := Vector3.ZERO
var _hips_pivot: Node3D


## Starts reading the file on a worker thread so the first Lily appears without a hitch.
static func warm(path: String) -> void:
	if path == "" or _cache.has(path) or _tasks.has(path) or not FileAccess.file_exists(path):
		return
	_tasks[path] = WorkerThreadPool.add_task(Callable(load(SELF), "_parse").bind(path), false, "VRM " + path.get_file())


static func _parse(path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var scene: Node3D = null
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) == OK:
		scene = doc.generate_scene(state) as Node3D
	_parsed[path] = [state, scene]


static func _load(path: String) -> Array:
	if _cache.has(path):
		return _cache[path]
	if _tasks.has(path):
		WorkerThreadPool.wait_for_task_completion(_tasks[path])
		_tasks.erase(path)
	if not _parsed.has(path):
		_parse(path)
	var got: Array = _parsed[path]
	_parsed.erase(path)
	var state: GLTFState = got[0]
	var scene: Node3D = got[1]
	if scene == null:
		push_warning("VrmBody: could not read %s" % path)
		_cache[path] = []
		return []
	var ext: Dictionary = state.json.get("extensions", {})
	var nodes := state.get_nodes()
	var node_name := func(idx: int) -> String:
		return String(nodes[idx].resource_name) if idx >= 0 and idx < nodes.size() else ""
	var names := {}
	var human: Dictionary = ext.get("VRMC_vrm", {}).get("humanoid", {}).get("humanBones", {})
	for vrm_bone: String in human:
		names[vrm_bone] = node_name.call(int(human[vrm_bone].get("node", -1)))
	_toon_materials(scene, state)
	# hair, skirt and ribbon chains (VRMC_springBone), simulated by Godot's SpringBoneSimulator3D
	var springs := []
	var sb: Dictionary = ext.get("VRMC_springBone", {})
	for sp: Dictionary in sb.get("springs", []):
		var joints: Array = sp.get("joints", [])
		if joints.size() < 2:
			continue
		var first: Dictionary = joints[0]
		var chain := []
		for jt: Dictionary in joints:
			chain.append(node_name.call(int(jt.get("node", -1))))
		var tip_node: Dictionary = state.json.get("nodes", [])[int(joints[-1].get("node", 0))]
		var tip_t: Array = tip_node.get("translation", [0, 0, 0])
		springs.append({"chain": chain, "tip": Vector3(tip_t[0], tip_t[1], tip_t[2]).length(),
			"radius": float(first.get("hitRadius", 0.02)), "stiffness": float(first.get("stiffness", 1.0)),
			"drag": float(first.get("dragForce", 0.4)), "gravity": float(first.get("gravityPower", 0.0)),
			"dir": first.get("gravityDir", [0, -1, 0])})
	var colliders := []
	for c: Dictionary in sb.get("colliders", []):
		var shape: Dictionary = c.get("shape", {})
		var sph: Dictionary = shape.get("sphere", shape.get("capsule", {}))
		if sph.is_empty():
			continue
		var off: Array = sph.get("offset", [0, 0, 0])
		colliders.append({"bone": node_name.call(int(c.get("node", -1))), "radius": float(sph.get("radius", 0.05)),
			"offset": Vector3(off[0], off[1], off[2])})
	_cache[path] = [scene, names, springs, colliders]
	return _cache[path]


## Swaps the plain glTF materials for the game's toon light (keeping each
## surface's texture, cut-out or see-through mode and draw order), with an ink
## line where the VRoid file asks for one.
static func _gone() -> ShaderMaterial:
	if not _shaders.has("gone"):
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid fragment() { discard; }\n"
		_shaders["gone"] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders["gone"]
	return m


static func _toon_materials(scene: Node3D, state: GLTFState) -> void:
	var specs: Array = state.json.get("materials", [])
	var mats := state.get_materials()
	var made := {}
	for i in mini(specs.size(), mats.size()):
		var spec: Dictionary = specs[i]
		var std := mats[i] as BaseMaterial3D
		if std == null:
			continue
		if LEFT_OFF.any(func(w: String) -> bool: return String(spec.get("name", "")).contains(w)):
			made[std] = _gone()
			continue
		var mt: Dictionary = spec.get("extensions", {}).get("VRMC_materials_mtoon", {})
		var mode := String(spec.get("alphaMode", "OPAQUE"))
		var key := "cull_disabled" if bool(spec.get("doubleSided", false)) else "cull_back"
		var defines := ""
		if mode == "MASK":
			defines = "#define VRM_MASK\n"
		elif mode == "BLEND":
			defines = "#define VRM_BLEND\n"
			key += ", depth_draw_never"
		if not _shaders.has(key + defines):
			var sh := Shader.new()
			sh.code = "shader_type spatial;\nrender_mode %s;\n%s#include \"res://scenes/characters/materials/vrm_toon.gdshaderinc\"\n" % [key, defines]
			_shaders[key + defines] = sh
		var m := ShaderMaterial.new()
		m.shader = _shaders[key + defines]
		m.set_shader_parameter("tex", std.albedo_texture)
		m.set_shader_parameter("tint", std.albedo_color * Color(0.78, 0.78, 0.78))   # anime textures are pale; flat toon light would wash them out
		m.set_shader_parameter("uv_scale", Vector2(std.uv1_scale.x, std.uv1_scale.y))
		m.set_shader_parameter("uv_offset", Vector2(std.uv1_offset.x, std.uv1_offset.y))
		m.set_shader_parameter("cutoff", float(spec.get("alphaCutoff", 0.5)))
		# anime faces stay in light; everything else takes the usual bands
		var face := String(spec.get("name", "")).contains("_FACE") or String(spec.get("name", "")).contains("_EYE") \
				or String(spec.get("name", "")).contains("Face_00_SKIN")
		m.set_shader_parameter("band_offset", 0.9 if face else 0.1)
		m.set_shader_parameter("rim_strength", 0.0 if face else 0.15)
		m.render_priority = clampi(int(mt.get("renderQueueOffsetNumber", 0)), -9, 9)
		if String(mt.get("outlineWidthMode", "none")) != "none" and mode != "BLEND":
			var ink := ShaderMaterial.new()
			ink.shader = preload("res://scenes/characters/materials/vrm_outline.gdshader")
			var oc: Array = mt.get("outlineColorFactor", [0.06, 0.01, 0.015])
			ink.set_shader_parameter("ink", Color(oc[0], oc[1], oc[2]))
			ink.set_shader_parameter("width", float(mt.get("outlineWidthFactor", 0.0005)) * 3.0)
			m.next_pass = ink
		made[std] = m
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var was := mi.get_active_material(s)
			if made.has(was):
				mi.set_surface_override_material(s, made[was])


## Puts the model from `path` on `the_look`. Returns null if the file is missing.
static func wear(the_look: CharacterLook, path: String) -> Node3D:
	var got: Array = load(SELF)._load(path)
	if got.is_empty():
		return null
	var b = load("res://scripts/characters/vrm_body.gd").new()
	b.name = "VrmBody"
	b.set_meta("look_part", true)
	b.look = the_look
	var model := (got[0] as Node3D).duplicate()
	b.add_child(model)
	the_look.add_child(b)
	b._setup(model, got[1], got[2], got[3])
	return b


func _setup(model: Node3D, names: Dictionary, got_springs: Array, got_colliders: Array) -> void:
	process_priority = 80   # after PeopleSkeleton (70) has copied this frame's pivots
	skel = model.find_children("*", "Skeleton3D", true, false)[0] if not model.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if skel == null:
		push_warning("VrmBody: no skeleton")
		return
	rotation.y = PI   # VRM faces +Z, our people face -Z
	var bones: Dictionary = look._bones
	# size the model so its head sits where the sculpted head would
	var head_i := skel.find_bone(String(names.get("head", "")))
	var hips_i := skel.find_bone(String(names.get("hips", "")))
	if head_i >= 0:
		var ours: Vector3 = (look._xf[bones["head"]] as Transform3D).origin
		var theirs := skel.get_bone_global_rest(head_i).origin
		_scale = ours.y / maxf(theirs.y, 0.01)
		scale = Vector3.ONE * _scale
	for piv: String in MAP:
		var bi := skel.find_bone(String(names.get(MAP[piv], "")))
		if bi < 0 or not bones.has(piv):
			continue
		var rest := skel.get_bone_global_rest(bi).basis.orthonormalized()
		if MAP[piv] in ARMS:
			# turn the T-pose arm to hang down and out, clear of a full skirt
			var kids := skel.get_bone_children(bi)
			if not kids.is_empty():
				var dir := (skel.get_bone_global_rest(kids[0]).origin - skel.get_bone_global_rest(bi).origin).normalized()
				var want := Vector3(signf(dir.x) * sin(ARM_OUT), -cos(ARM_OUT), 0.0)
				rest = Basis(Quaternion(dir, want)) * rest
		_pairs.append([bones[piv], bi, rest, MAP[piv] in ARMS])
	if hips_i >= 0:
		_hips_rest = skel.get_bone_rest(hips_i).origin
	_hips_pivot = bones.get("hips")
	if not got_springs.is_empty():
		_add_springs(got_springs, got_colliders)
	# the sculpted body, head, hair, starter clothes and cloak give way to the model
	# (everything visible on the look right now; weapons and armour put on later stay)
	for g in look.find_children("*", "GeometryInstance3D", true, false):
		if not is_ancestor_of(g):
			(g as GeometryInstance3D).visible = false
	_apply()


## One SpringBoneSimulator3D setting per VRoid chain (hair, skirt, ribbons),
## with the file's own stiffness, drag and gravity, kept off the body by its
## collider spheres.
func _add_springs(springs: Array, colliders: Array) -> void:
	if springs.is_empty():
		return
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Springs"
	skel.add_child(sim)
	var n := 0
	sim.setting_count = springs.size()
	for sp: Dictionary in springs:
		# the file's last joint is often a bare tip point, not a bone: end on the
		# last real bone and stretch past it by the tip's length
		var chain: Array = sp.chain.filter(func(b: String) -> bool: return skel.find_bone(b) >= 0)
		if chain.size() < 1 or LEFT_OFF.any(func(w: String) -> bool: return String(chain[0]).contains(w)):
			continue
		sim.set_root_bone_name(n, chain[0])
		sim.set_end_bone_name(n, chain[-1])
		if chain.size() < sp.chain.size():
			sim.set_extend_end_bone(n, true)
			sim.set_end_bone_direction(n, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
			sim.set_end_bone_length(n, maxf(sp.tip, 0.01))
		sim.set_radius(n, sp.radius)
		sim.set_stiffness(n, sp.stiffness)
		sim.set_drag(n, sp.drag)
		sim.set_gravity(n, sp.gravity)
		# simulated in the model's own space, as the file asks: her own movements
		# swing hair and skirt, but running doesn't stream them out flat behind her
		sim.set_center_from(n, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(n, sim.get_path_to(self))
		var d: Array = sp.dir
		sim.set_gravity_direction(n, Vector3(d[0], d[1], d[2]))
		sim.set_enable_all_child_collisions(n, true)
		n += 1
	sim.setting_count = n
	for c: Dictionary in colliders:
		if skel.find_bone(c.bone) < 0:
			continue
		var col := SpringBoneCollisionSphere3D.new()
		sim.add_child(col)
		col.bone_name = c.bone
		col.radius = c.radius
		col.position_offset = c.offset


func _process(_delta: float) -> void:
	if skel and (look.anim_frame or not look.animate):
		_apply()


## Each mapped bone: target global rotation = (pivot's turn from its rest,
## brought into the model's space) * the bone's own rest (arms hanging).
func _apply() -> void:
	var flip := Basis(Vector3.UP, PI)   # look space -> model space (rotation only)
	var inv_look := look.global_transform.affine_inverse()
	var arm_fix := {}                    # an arm's hang turn carries down to the elbow and hand
	for e: Array in _pairs:
		var piv: Node3D = e[0]
		var bi: int = e[1]
		var rest_g: Basis = e[2]
		var now := (inv_look * piv.global_transform).basis.orthonormalized()
		var was := (look._xf[piv] as Transform3D).basis.orthonormalized()
		var turn := flip.inverse() * (now * was.inverse()) * flip
		var parent := skel.get_bone_parent(bi)
		var parent_g := skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		if not e[3] and arm_fix.has(parent):
			rest_g = arm_fix[parent] * rest_g
		var target := turn * rest_g
		if e[3]:
			arm_fix[bi] = rest_g * skel.get_bone_global_rest(bi).basis.orthonormalized().inverse()
		elif arm_fix.has(parent):
			arm_fix[bi] = arm_fix[parent]
		skel.set_bone_pose_rotation(bi, (parent_g.inverse() * target).get_rotation_quaternion())
		if piv == _hips_pivot:
			var moved := (inv_look * piv.global_transform).origin - (look._xf[piv] as Transform3D).origin
			skel.set_bone_pose_position(bi, _hips_rest + flip.inverse() * moved / _scale)
