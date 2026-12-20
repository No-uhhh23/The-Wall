extends Node3D
## A ready-made humanoid model (a VRM file, which is glTF) worn in place of a
## CharacterLook's sculpted body. CharacterLook still builds and animates its
## pivots (walk, run, combat poses); every frame this copies how far each pivot
## has turned from its rest onto the matching VRM bone, so the model moves with
## all the existing animation. The sculpted body, head and class clothes are
## hidden. Used for Lily (ClassCatalog "apothecary", key "vrm").
##
## The file is read at runtime with GLTFDocument (no editor plugin needed) and
## cached, so a second Lily costs only a duplicate.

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

static var _cache := {}   # path -> [Node3D scene, {vrm bone name: skeleton bone name}]

var look: CharacterLook
var skel: Skeleton3D
var _pairs: Array = []      # [pivot Node3D, bone index, rest global Basis (arms down) in skeleton space]
var _scale := 1.0
var _hips_rest := Vector3.ZERO
var _hips_pivot: Node3D


static func _load(path: String) -> Array:
	if _cache.has(path):
		return _cache[path]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		push_warning("VrmBody: could not read %s" % path)
		_cache[path] = []
		return []
	var scene := doc.generate_scene(state) as Node3D
	var names := {}
	var human: Dictionary = state.json.get("extensions", {}).get("VRMC_vrm", {}).get("humanoid", {}).get("humanBones", {})
	var nodes := state.get_nodes()
	for vrm_bone: String in human:
		var idx := int(human[vrm_bone].get("node", -1))
		if idx >= 0 and idx < nodes.size():
			names[vrm_bone] = nodes[idx].resource_name
	_cache[path] = [scene, names]
	return _cache[path]


## Puts the model from `path` on `the_look`. Returns null if the file is missing.
static func wear(the_look: CharacterLook, path: String) -> Node3D:
	var got := _load(path)
	if got.is_empty():
		return null
	var b = load("res://scripts/characters/vrm_body.gd").new()
	b.name = "VrmBody"
	b.set_meta("look_part", true)
	b.look = the_look
	var model := (got[0] as Node3D).duplicate()
	b.add_child(model)
	the_look.add_child(b)
	b._setup(model, got[1])
	return b


func _setup(model: Node3D, names: Dictionary) -> void:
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
			# turn the T-pose arm to hang down, about the body's forward axis
			var kids := skel.get_bone_children(bi)
			if not kids.is_empty():
				var dir := (skel.get_bone_global_rest(kids[0]).origin - skel.get_bone_global_rest(bi).origin).normalized()
				var down := Quaternion(dir, Vector3.DOWN)
				rest = Basis(down) * rest
		_pairs.append([bones[piv], bi, rest, MAP[piv] in ARMS])
	if hips_i >= 0:
		_hips_rest = skel.get_bone_rest(hips_i).origin
	_hips_pivot = bones.get("hips")
	# the sculpted body, head, hair, starter clothes and cloak give way to the model
	# (everything visible on the look right now; weapons and armour put on later stay)
	for g in look.find_children("*", "GeometryInstance3D", true, false):
		if not is_ancestor_of(g):
			(g as GeometryInstance3D).visible = false
	_apply()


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
		var p_rest := skel.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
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
		p_rest = p_rest   # (kept for clarity when debugging)
