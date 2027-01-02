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
const NEXT := {"shoulder": "elbow", "elbow": "hand", "thigh": "knee", "knee": "ankle"}

## How thick each bone's flesh is on a base body, in the T-pose's own axes (x across,
## y up, z deep; arms run along x). Kept just inside the clothes, which
## CharacterLook.DIMS "girth" lets out by more. Limb lengths are fitted by _fit.
const GIRTH := {
	"male": {
		"spine": Vector3(0.9, 1, 0.8), "chest": Vector3(0.98, 1, 0.88), "upperChest": Vector3(1.02, 0.94, 0.82),
		"neck": Vector3(1.1, 1, 1.08), "Shoulder": Vector3(1, 0.62, 0.7), "UpperArm": Vector3(1, 0.95, 0.95), "LowerArm": Vector3(1, 0.92, 0.92),
		"UpperLeg": Vector3(1.0, 1, 0.95), "LowerLeg": Vector3(0.92, 1, 0.78),
		"Foot": Vector3(0.8, 0.85, 0.62), "Toes": Vector3(0.75, 0.6, 0.5),   # its own heeled shoe, kept inside the boot
	},
	"female": {
		"spine": Vector3(0.96, 1, 0.68), "chest": Vector3(0.98, 1, 0.71), "upperChest": Vector3(1.0, 1, 0.84), "Shoulder": Vector3(1, 0.85, 0.85),
		"UpperLeg": Vector3(1.0, 1, 0.95), "LowerLeg": Vector3(0.92, 1, 0.78), "Bust": Vector3(0.9, 0.9, 0.4),
	},
}
const MEN_HANDS := 1.0
## How far the body under the clothes is drawn in (metres), so it never shows through them.
const TUCK := 0.026
## How far below the neck joint the skin still shows, in metres.
const THROAT := 0.085
## The same for the scalp under a helm. Helms are cut round it (tailor.py, _round_skull), so only a little.
const SCALP_TUCK := {"male": 0.012, "female": 0.010}
## ...and the bare skull under it goes in deeper still, or it would stand out of the scalp and the helm.
const SKULL_UNDER := 0.01
## The skin behind the ears and jaw, under a helm.
const JAW_TUCK := 0.01
## A bald man's fringe ends this far above his brows, at the sides.
const BALD_LINE := 0.035

## VRoid accessories left off (Noah: "no bunny tail"), by material name.
const LEFT_OFF := ["RabbitTail"]
## Shared base bodies (Noah: a figure is fine, cleavage or a skin-tight look is
## not): the bust bones are made smaller along their own length (local Z, out
## from the chest) and a little narrower, and their sway chains are dropped, so
## the clothes over them keep a soft, modest shape.
const BUST_BONES := ["J_Sec_L_Bust1", "J_Sec_R_Bust1"]
const BUST_FLAT := Vector3(0.85, 1.0, 0.2)
## Lily's own model, dress and all, the same way (Noah: smaller on every woman).
## Not too flat: at 0.25 the bodice caved in (Noah, Dec 31).
const BUST_OWN := Vector3(0.95, 0.97, 0.66)
## The bones' roots go this far back into the chest too, in the model's metres
## (further under the clothes, or the underside shows through a gown).
const BUST_BACK := 0.024
const BUST_BACK_OWN := 0.003
const SELF := "res://scripts/characters/vrm_body.gd"
const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const LilyDress := preload("res://scripts/characters/lily_dress.gd")
const LILY := "res://models/lily/lily.vrm"

static var _cache := {}   # path -> [Node3D scene, {vrm bone name: skeleton bone name}, springs, colliders]
static var _parsed := {}  # path -> [GLTFState, Node3D] read off the main thread, not yet finished
static var _tasks := {}   # path -> WorkerThreadPool task id
static var _shaders := {} # render_mode + defines -> Shader

var look: CharacterLook
var own := true
var face: RefCounted         # VrmFace: blinking, lips, moods (null on a hair-only model)
var grip: RefCounted         # HandGrip: closes the fingers (null on a hair-only model)
var hair_only := false
var skirt: MeshInstance3D    # Lily's (lily_skirt.gd)
var on_head: Node3D          # hair made for another head: the body whose head it is moved onto (LilyDress)
var skel: Skeleton3D
var _pairs: Array = []      # [pivot Node3D, bone index, what turns the pivot's basis into the bone's, the bone above, whether that one is among these]
var _scale := 1.0
var _hips_rest := Vector3.ZERO
var _hips_pivot: Node3D
var _brow_y := 0.0   # model-space height of the brows (head bone + 9 cm)
var _head_z := 0.0


## Starts reading the file on a worker thread so the first Lily appears without a hitch.
static func warm(path: String) -> void:
	if not path.ends_with(".vrm") or _cache.has(path) or _tasks.has(path) or not FileAccess.file_exists(path):
		return
	_tasks[path] = WorkerThreadPool.add_task(Callable(load(SELF), "_parse").bind(path), false, "VRM " + path.get_file())
	if path == LILY:
		warm(LilyDress.HAIR_FILE)


static func _parse(path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var scene: Node3D = null
	if doc.append_from_file(path, state) == OK:
		for gm: GLTFMesh in state.get_meshes():   # the files bring no levels of detail: 30,000 triangles at any distance
			gm.mesh.generate_lods(60.0, 25.0, [])
		scene = doc.generate_scene(state) as Node3D
	_parsed[path] = [state, scene]


## The game closes. The bodies read from the files stand in no scene, so nobody else frees them: left over, they
## outlive the renderer they are drawn by, and the engine for finished games crashes on that every time.
static func let_go() -> void:
	for path: String in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[path])
	_tasks.clear()
	for got: Array in _parsed.values():
		if is_instance_valid(got[1]):
			(got[1] as Node).free()
	_parsed.clear()
	for got: Array in _cache.values():
		if not got.is_empty() and is_instance_valid(got[0]):
			(got[0] as Node).free()
	_cache.clear()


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
	if path == LILY:
		LilyDress.refit(scene, names)
	# The file's hair and bust tip joints come in as BoneAttachment3D nodes with
	# nothing on them (~60 per person). Each followed its bone every frame:
	# ~1 ms for the town. Nothing hangs on them, so they go.
	for ba: Node in scene.find_children("*", "BoneAttachment3D", true, false):
		if ba.find_children("*", "VisualInstance3D", true, false).is_empty():
			ba.get_parent().remove_child(ba)
			ba.free()
	# hair, skirt and ribbon chains (VRMC_springBone), simulated by Godot's SpringBoneSimulator3D
	var springs := []
	var sb: Dictionary = ext.get("VRMC_springBone", {})
	for sp: Dictionary in sb.get("springs", []):
		var joints: Array = sp.get("joints", [])
		if joints.size() < 2:
			continue
		var first: Dictionary = joints[0]
		var chain := []
		var root_name: String = node_name.call(int(first.get("node", -1)))
		if path == LILY and (root_name.contains("J_Sec_Hair") or root_name.contains("_Skirt")):
			continue      # her old pigtails and skirt: LilyDress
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
## Writes vertex colour red = 1 (and green, see below) on the body skin from the neck down, except the
## hands, using the rest pose (T-pose: hands lie far out along x).
static func _mark_suit(scene: Node3D, names: Dictionary) -> void:
	scene.set_meta("suit_marked", true)
	var sk := scene.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	var skel: Skeleton3D = sk[0]
	var neck := skel.find_bone(String(names.get("neck", "")))
	var hand := skel.find_bone(String(names.get("leftHand", "")))
	if neck < 0 or hand < 0:
		return
	var neck_y := skel.get_bone_global_rest(neck).origin.y + 0.015
	var head_o := skel.get_bone_global_rest(maxi(skel.find_bone(String(names.get("head", ""))), 0)).origin
	var wrist_x := absf(skel.get_bone_global_rest(hand).origin.x) - 0.01
	# where each finger bone starts and how long it is, for the plates of a gauntlet
	var joints := {}
	for vrm_bone: String in names:
		for k in 3:
			if vrm_bone.ends_with(["Proximal", "Intermediate", "Distal"][k]) and not vrm_bone.contains("Thumb"):
				var b := skel.find_bone(String(names[vrm_bone]))
				var kids := skel.get_bone_children(b)
				var long := absf(skel.get_bone_rest(kids[0]).origin.x) if not kids.is_empty() else 0.02
				joints[b] = [k, absf(skel.get_bone_global_rest(b).origin.x), maxf(long, 0.012)]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var am := mi.mesh as ArrayMesh
		if am == null or am.get_blend_shape_count() > 0:
			continue
		var body := -1
		for i in am.get_surface_count():
			var m := mi.get_active_material(i)
			if m and m.resource_name.contains("Body_00_SKIN"):
				body = i
		if body < 0:
			continue
		var out := ArrayMesh.new()
		for i in am.get_surface_count():
			var arr := am.surface_get_arrays(i)
			if i == body:
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var col := PackedColorArray()
				col.resize(v.size())
				for k in v.size():
					var on := v[k].y < neck_y and absf(v[k].x) < wrist_x
					# green: how much of TUCK applies (thin arms and shins take less)
					var far := smoothstep(wrist_x * 0.6, wrist_x * 0.8, absf(v[k].x))
					var low := smoothstep(neck_y * 0.3, neck_y * 0.12, v[k].y)
					# blue: the bare skull under the painted scalp, in unless the man is bald (skull_tuck)
					var nape := smoothstep(head_o.y - 0.02, head_o.y + 0.02, v[k].y) * smoothstep(head_o.z + 0.01, head_o.z - 0.03, v[k].z)
					# alpha: behind the ears and jaw, in only under a helm (helm_tuck; 1 = not at all)
					var jaw := smoothstep(head_o.y - 0.04, head_o.y, v[k].y) * smoothstep(head_o.z + 0.045, head_o.z + 0.015, v[k].z) * (1.0 - nape)
					# the throat stays skin down to the collarbones: suit colour in an open collar read as a torn black rag
					var throat := v[k].y > neck_y - THROAT and absf(v[k].x) < 0.085
					col[k] = Color(0.0 if throat else 1.0, 1.0 - maxf(far, low) * 0.7, 0) if on else Color(0, 0, nape, 1.0 - jaw)
				arr[Mesh.ARRAY_COLOR] = col
				arr[Mesh.ARRAY_TEX_UV2] = _mark_hands(arr, wrist_x, joints, skel, mi.skin)
			out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr, [], _lods_of(am, i), am.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			out.surface_set_material(i, am.surface_get_material(i))
		var overrides := []
		for i in am.get_surface_count():
			overrides.append(mi.get_surface_override_material(i))
		mi.mesh = out
		for i in overrides.size():
			mi.set_surface_override_material(i, overrides[i])


## UV2 of the body skin, for painted gloves (gloved): x = 1 on the hands, y = 1 to 4
## along the backs of the three finger bones (0 = palm side, thumb, back of the hand).
static func _mark_hands(arr: Array, wrist_x: float, joints: Dictionary, sk: Skeleton3D, skin: Skin) -> PackedVector2Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / maxi(v.size(), 1)
	var out := PackedVector2Array()
	out.resize(v.size())
	for i in v.size():
		if absf(v[i].x) < wrist_x or absf(v[i].x) < 0.3:
			continue
		out[i].x = 1.0
		var top := i * per
		for k in per:
			if weights[i * per + k] > weights[top]:
				top = i * per + k
		var b := bones[top]
		if skin:
			b = skin.get_bind_bone(b) if skin.get_bind_name(b) == &"" else sk.find_bone(skin.get_bind_name(b))
		if joints.has(b) and nor[i].y > 0.05:
			var j: Array = joints[b]
			out[i].y = 1.0 + float(j[0]) + clampf((absf(v[i].x) - float(j[1])) / float(j[2]), 0.0, 0.98)
	return out


## A surface's levels of detail, in the shape add_surface_from_arrays takes them.
static func _lods_of(mesh: ArrayMesh, surface: int) -> Dictionary:
	var out := {}
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	for l: Dictionary in data.get("lods", []):
		var bytes: PackedByteArray = l.index_data
		if int(data.vertex_count) > 65536:
			out[l.edge_length] = bytes.to_int32_array()
			continue
		var idx := PackedInt32Array()
		idx.resize(bytes.size() / 2)
		for k in idx.size():
			idx[k] = bytes.decode_u16(k * 2)
		out[l.edge_length] = idx
	return out


## The base models' limbs are not as long as ours (a man's thigh is 8 cm short),
## so a stride used to pull the body's legs out of the trousers ("double legs").
## Each limb's flesh is stretched to our bone lengths and thickened by GIRTH here,
## in the shared copy's skin binds: no cost per person or per frame. _setup then
## moves the joints to match (_limbs).
static func _fit(scene: Node3D, names: Dictionary, the_look: CharacterLook) -> void:
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var girth: Dictionary = GIRTH.get(the_look.sex, {})
	var ratio := _limbs(sk, names, the_look)
	var by_bone := {}
	for vrm_bone: String in names:
		var i := sk.find_bone(String(names[vrm_bone]))
		if i < 0:
			continue
		var side_less := vrm_bone.trim_prefix("left").trim_prefix("right")
		var g: Vector3 = girth.get(vrm_bone, girth.get(side_less, Vector3.ONE))
		var long: float = ratio.get(vrm_bone, 1.0)
		if side_less.ends_with("Arm"):
			g.x *= long
		elif side_less in ["UpperLeg", "LowerLeg", "Foot", "Toes"]:
			g.y *= long
		if g != Vector3.ONE:
			var turn := sk.get_bone_global_rest(i).basis.orthonormalized()
			by_bone[sk.get_bone_name(i)] = Transform3D(turn.inverse() * Basis.from_scale(g) * turn, Vector3.ZERO)
	if girth.has("Bust"):
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).contains("Bust"):
				var turn := sk.get_bone_global_rest(i).basis.orthonormalized()
				by_bone[sk.get_bone_name(i)] = Transform3D(turn.inverse() * Basis.from_scale(girth["Bust"]) * turn, Vector3.ZERO)
	var done := {}
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		if not done.has(mi.skin):
			var skin := mi.skin.duplicate() as Skin
			for i in skin.get_bind_count():
				var bone := String(skin.get_bind_name(i))
				if bone == "" and skin.get_bind_bone(i) >= 0:
					bone = sk.get_bone_name(skin.get_bind_bone(i))
				if by_bone.has(bone):
					skin.set_bind_pose(i, (by_bone[bone] as Transform3D) * skin.get_bind_pose(i))
			done[mi.skin] = skin
		mi.skin = done[mi.skin]


## Moves the arm and leg joints of `sk` onto our pivots (poses, not rests) and
## returns how much longer than the file's own each limb became, by VRM bone name.
static func _limbs(sk: Skeleton3D, names: Dictionary, the_look: CharacterLook) -> Dictionary:
	var bone := func(vrm_bone: String) -> int: return sk.find_bone(String(names.get(vrm_bone, "")))
	var ours := func(piv: String) -> Vector3: return (the_look._xf[the_look._bones[piv]] as Transform3D).origin
	var head_i: int = bone.call("head")
	var out := {}
	if head_i < 0:
		return out
	var size: float = (ours.call("head") as Vector3).y / maxf(sk.get_bone_global_rest(head_i).origin.y, 0.01)
	for s: String in ["left", "right"]:
		var o := "_l" if s == "left" else "_r"
		# roots of the limbs: put the joint where ours is (the model faces the other way)
		for root: Array in [["UpperArm", "shoulder"], ["UpperLeg", "thigh"]]:
			var i: int = bone.call(s + root[0])
			if i < 0:
				continue
			var at: Vector3 = ours.call(root[1] + o) / size
			at = Vector3(-at.x, at.y, -at.z)
			sk.set_bone_pose_position(i, sk.get_bone_global_rest(sk.get_bone_parent(i)).affine_inverse() * at)
		for seg: Array in [["UpperArm", "LowerArm", "shoulder", "elbow"], ["LowerArm", "Hand", "elbow", "hand"],
				["UpperLeg", "LowerLeg", "thigh", "knee"], ["LowerLeg", "Foot", "knee", "ankle"]]:
			var i: int = bone.call(s + seg[1])
			if i < 0:
				continue
			var theirs := sk.get_bone_rest(i).origin
			var want: float = (ours.call(seg[2] + o) as Vector3).distance_to(ours.call(seg[3] + o)) / size
			out[s + seg[0]] = want / maxf(theirs.length(), 0.001)
			sk.set_bone_pose_position(i, theirs * float(out[s + seg[0]]))
		# the ankle now sits lower or higher: the foot is pressed to reach the ground still
		var foot: int = bone.call(s + "Foot")
		if foot >= 0:
			var press: float = (ours.call("ankle" + o) as Vector3).y / size / maxf(sk.get_bone_global_rest(foot).origin.y, 0.001)
			out[s + "Foot"] = press
			var toes: int = bone.call(s + "Toes")
			if toes >= 0:
				out[s + "Toes"] = press
				var turn := sk.get_bone_global_rest(foot).basis.orthonormalized()
				sk.set_bone_pose_position(toes, turn.inverse() * Basis.from_scale(Vector3(1, press, 1)) * turn * sk.get_bone_rest(toes).origin)
	return out


## A hairstyle file keeps only its hair: face and body meshes (and with them
## their textures) are dropped from the shared copy.
static func _keep_hair(scene: Node3D) -> void:
	scene.set_meta("hair_only", true)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not mi.name.contains("Hair"):
			mi.get_parent().remove_child(mi)
			mi.free()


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
		if String(spec.get("name", "")).contains("FaceMouth"):      # darker inside than the skin round it, or an open mouth doesn't show from a few steps off
			m.set_shader_parameter("tint", std.albedo_color * Color(0.56, 0.46, 0.47))
		m.set_shader_parameter("uv_scale", Vector2(std.uv1_scale.x, std.uv1_scale.y))
		m.set_shader_parameter("uv_offset", Vector2(std.uv1_offset.x, std.uv1_offset.y))
		m.set_shader_parameter("cutoff", float(spec.get("alphaCutoff", 0.5)))
		# anime faces stay in light; everything else takes the usual bands
		var face := String(spec.get("name", "")).contains("_FACE") or String(spec.get("name", "")).contains("_EYE") \
				or String(spec.get("name", "")).contains("Face_00_SKIN")
		m.set_shader_parameter("band_offset", 0.9 if face else 0.1)
		m.set_shader_parameter("face", 1.0 if face else 0.0)
		if face or String(spec.get("name", "")).contains("_SKIN"):   # skin keeps some light in the shade: at sunset faces went dark red-brown
			m.set_shader_parameter("shadow_fill", 0.42)
			m.set_shader_parameter("shadow_tint", Color(0.62, 0.62, 0.78))
		m.set_shader_parameter("cast_shadow_softness", 0.4)   # the edge of a shadow stays soft instead of breaking into dots
		m.set_shader_parameter("rim_strength", 0.0 if face else 0.15)
		m.render_priority = clampi(int(mt.get("renderQueueOffsetNumber", 0)), -9, 9)
		if ArtStyle.INK_LINES and String(mt.get("outlineWidthMode", "none")) != "none" and mode != "BLEND":
			var ink := ShaderMaterial.new()
			ink.shader = preload("res://scenes/characters/materials/vrm_outline.gdshader")
			var oc: Array = mt.get("outlineColorFactor", [0.06, 0.01, 0.015])
			ink.set_shader_parameter("ink", Color(oc[0], oc[1], oc[2]))
			ink.set_shader_parameter("width", float(mt.get("outlineWidthFactor", 0.0005)) * 3.0)
			m.next_pass = ink
		m.resource_name = String(spec.get("name", ""))
		made[std] = m
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var was := mi.get_active_material(s)
			if made.has(was):
				mi.set_surface_override_material(s, made[was])


## Puts the model from `path` on `the_look`. Returns null if the file is missing.
## `own` = the model brings its own outfit (Lily): everything sculpted on the
## look is hidden and armour is never drawn. Otherwise it is a shared base body
## (CharacterLook.BASE_VRM): only the sculpted body and head give way, and the
## class clothes, cloak and armour are worn over it.
## `hair_only` = a hair model worn beside a base body (named VrmHair).
static func wear(the_look: CharacterLook, path: String, own := true, hair_only := false) -> Node3D:
	var b := copy(the_look, path, own, hair_only)
	if b:
		b.put_on()
	return b


## The model for this person, not yet on them: put_on() does that. Two steps, so
## CharacterLook.build_in_steps can take a frame for each.
static func copy(the_look: CharacterLook, path: String, own := true, hair_only := false) -> Node3D:
	var got: Array = load(SELF)._load(path)
	if got.is_empty():
		return null
	var b = load("res://scripts/characters/vrm_body.gd").new()
	b.name = "VrmHair" if hair_only else "VrmBody"
	b.hair_only = hair_only
	b.set_meta("look_part", true)
	b.look = the_look
	b.own = own
	b._lily = path == LILY
	if hair_only and not (got[0] as Node3D).has_meta("hair_only"):
		_keep_hair(got[0])
	if not own and not hair_only and not (got[0] as Node3D).has_meta("suit_marked"):
		_mark_suit(got[0], got[1])
		_fit(got[0], got[1], the_look)
	var model := (got[0] as Node3D).duplicate()
	b.add_child(model)
	b._parts = [model, got[1], got[2], got[3]]
	return b


var _parts := []
var _lily := false


func put_on() -> void:
	look.add_child(self)
	_setup.callv(_parts)
	_parts = []


## The skull (face skin and painted scalp, no hair) round the head pivot at rest,
## in metres before the head's own scale; the model's face looks along +Z.
var head_box := AABB()
static var _head_boxes := {}   # mesh -> AABB


static func _measure_head(model: Node3D, sk: Skeleton3D, head_i: int) -> AABB:
	var at := sk.get_bone_global_rest(head_i).origin
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		if not _head_boxes.has(mi.mesh):
			var b := AABB()
			var found := false
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m == null or not (m.resource_name.contains("Face_00_SKIN") or m.resource_name.contains("HairBack")):
					continue
				for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					b = b.expand(v - at) if found else AABB(v - at, Vector3.ZERO)
					found = true
			_head_boxes[mi.mesh] = b
		var got: AABB = _head_boxes[mi.mesh]
		if got.size != Vector3.ZERO:
			box = got if first else box.merge(got)
			first = false
	return box


func _setup(model: Node3D, names: Dictionary, got_springs: Array, got_colliders: Array) -> void:
	process_priority = 80   # after PeopleSkeleton (70) has copied this frame's pivots
	skel = model.find_children("*", "Skeleton3D", true, false)[0] if not model.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if skel == null:
		push_warning("VrmBody: no skeleton")
		return
	rotation.y = PI   # VRM faces +Z, our people face -Z
	FarFolk.get_ready(_lineless(CharacterMaterials.finery(), 3))
	var bones: Dictionary = look._bones
	# size the model so its head sits where the sculpted head would
	var head_i := skel.find_bone(String(names.get("head", "")))
	var hips_i := skel.find_bone(String(names.get("hips", "")))
	if head_i >= 0:
		_brow_y = skel.get_bone_global_rest(head_i).origin.y + 0.09
		_head_z = skel.get_bone_global_rest(head_i).origin.z
		_head_i = head_i
		var ours: Vector3 = (look._xf[bones["head"]] as Transform3D).origin
		var theirs := skel.get_bone_global_rest(head_i).origin
		_scale = ours.y / maxf(theirs.y, 0.01)
		scale = Vector3.ONE * _scale
		if not hair_only:
			head_box = _measure_head(model, skel, head_i)
			head_box = AABB(head_box.position * _scale, head_box.size * _scale)
			if look._d.has("head_tall") and head_box.size.y > 0.05:
				(bones["head"] as Node3D).scale = Vector3.ONE * float(look._d.head_tall) / head_box.size.y
		if not own or look._d.has("head_tall"):
			skel.set_bone_pose_scale(head_i, (bones["head"] as Node3D).scale)
	var hang := {}                       # an arm's hang turn carries down to the elbow and hand
	for piv: String in MAP:
		var bi := skel.find_bone(String(names.get(MAP[piv], "")))
		if bi < 0 or not bones.has(piv):
			continue
		var rest := skel.get_bone_global_rest(bi).basis.orthonormalized()
		if not own:
			# a base body's limbs rest exactly as ours do (its own legs slope back a
			# little), so sleeves, trousers and armour sit on them in every pose
			var from: String = piv.replace("hand", "elbow")
			var joint: String = from.left(-2)
			if NEXT.has(joint):
				var to: String = NEXT[joint] + from.right(2)
				var a := skel.find_bone(String(names.get(MAP[from], "")))
				var b := skel.find_bone(String(names.get(MAP[to], "")))
				var ours: Vector3 = (look._xf[bones[to]] as Transform3D).origin - (look._xf[bones[from]] as Transform3D).origin
				var dir := (skel.get_bone_global_rest(b).origin - skel.get_bone_global_rest(a).origin).normalized()
				rest = Basis(Quaternion(dir, Vector3(-ours.x, ours.y, -ours.z).normalized())) * rest
		elif MAP[piv] in ARMS:
			# turn the T-pose arm to hang down and out, clear of a full skirt
			var kids := skel.get_bone_children(bi)
			if not kids.is_empty():
				var dir := (skel.get_bone_global_rest(kids[0]).origin - skel.get_bone_global_rest(bi).origin).normalized()
				rest = Basis(Quaternion(dir, Vector3(signf(dir.x) * sin(ARM_OUT), -cos(ARM_OUT), 0.0))) * rest
		var above := skel.get_bone_parent(bi)
		if own and MAP[piv] in ARMS:
			hang[bi] = rest * skel.get_bone_global_rest(bi).basis.orthonormalized().inverse()
		elif hang.has(above):
			rest = hang[above] * rest
			hang[bi] = hang[above]
		var was := (look._xf[bones[piv]] as Transform3D).basis.orthonormalized()
		_pairs.append([bones[piv], bi, was.inverse() * FLIP * rest, above, _pairs.any(func(e: Array) -> bool: return e[1] == above)])
	if not own and not hair_only:
		_limbs(skel, names, look)
		if look.sex == "male":
			for h: String in ["leftHand", "rightHand"]:
				skel.set_bone_pose_scale(skel.find_bone(String(names.get(h, ""))), Vector3.ONE * MEN_HANDS)
	if not hair_only:
		grip = preload("res://scripts/characters/anim/hand_grip.gd").new(skel, names, _scale)
	if hips_i >= 0:
		_hips_rest = skel.get_bone_rest(hips_i).origin
	_hips_pivot = bones.get("hips")
	if not hair_only:
		for bn: String in BUST_BONES:
			var bb := skel.find_bone(bn)
			if bb >= 0:
				skel.set_bone_pose_scale(bb, BUST_OWN if own else BUST_FLAT)
				skel.set_bone_pose_position(bb, skel.get_bone_rest(bb).origin - Vector3(0, 0, BUST_BACK_OWN if own else BUST_BACK))
		got_springs = got_springs.filter(func(sp: Dictionary) -> bool: return not String(sp.chain[0]).contains("Bust"))
	if not got_springs.is_empty():
		_add_springs(got_springs, got_colliders)
	for mi: MeshInstance3D in model_meshes():
		if mi.name.contains("Hair"):
			mi.lod_bias = HAIR_BIAS
	if not hair_only:
		face = VrmFace.on(model, look.get_parent() as Node3D)
		if face:
			_split_face(face.mesh)
	if hair_only:
		pass
	elif own:
		# the sculpted body, head, hair, starter clothes and cloak give way to the model
		# (everything visible on the look right now; weapons put on later stay)
		for g in look.find_children("*", "GeometryInstance3D", true, false):
			if not is_ancestor_of(g):
				(g as GeometryInstance3D).visible = false
	else:
		for g: GeometryInstance3D in look._parts:
			g.visible = false
		# the men's starter "head" garb is sculpted hair (with the class crest on
		# it), which would sit as a cap on the model's own hair
		if look.sex == "male" and look._garb.has("head"):
			var cap: Node3D = look._garb["head"]
			look._garb.erase("head")
			cap.queue_free()
	_apply()
	if own and names.has("hips") and _lily:
		LilyDress.dress(self, names)


## One SpringBoneSimulator3D setting per VRoid chain (hair, skirt, ribbons),
## with the file's own stiffness, drag and gravity, kept off the body by its
## collider spheres.
func _add_springs(springs: Array, colliders: Array) -> void:
	if springs.is_empty():
		return
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Springs"
	skel.add_child(sim)
	_springs = sim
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


## Somebody in a skirt sits down (or gets up again): the skirt is laid along the
## thighs instead of being pushed up in front of them by the leg colliders.
const LAP := {"SkirtFront": 1.22, "SkirtSide": 0.8, "SkirtBack": -0.6}

func lap(on: bool) -> void:
	if skel == null or skirt:      # Lily's falls over her knees by itself
		return
	for b in skel.get_bone_count():
		var bone := skel.get_bone_name(b)
		var up := skel.get_bone_parent(b)
		if up < 0 or not bone.contains("0_"):      # only where a strip hangs from the waist
			continue
		for part: String in LAP:
			if bone.contains(part):
				var rest := skel.get_bone_rest(b).basis.get_rotation_quaternion()
				if on:
					var hang := skel.get_bone_global_rest(up).basis.get_rotation_quaternion()
					rest = hang.inverse() * Quaternion(Vector3.RIGHT, LAP[part]) * hang * rest
				skel.set_bone_pose_rotation(b, rest)


## Variety on a shared base body, all from one number: height, hair colour,
## eye colour and skin tone (multiplied over the model's own light textures),
## with a faint wash of the class's colour on the skin. Only the tinted
## materials are copied; meshes and textures stay shared.
## Hair dyes (VrmBody recolours the texture: shading kept). Natural first, then
## the bright ones the land beyond is known for; NATURAL_SHARE of people keep to the first part.
const HAIR := [Color(0.08, 0.07, 0.08), Color(0.2, 0.13, 0.09), Color(0.36, 0.22, 0.13), Color(0.55, 0.33, 0.18),
	Color(0.62, 0.22, 0.1), Color(0.85, 0.42, 0.18), Color(0.92, 0.72, 0.4), Color(1.0, 0.9, 0.62), Color(0.95, 0.93, 0.85),
	Color(0.55, 0.5, 0.45), Color(0.28, 0.2, 0.22),
	# bright
	Color(0.2, 0.55, 0.62), Color(0.62, 0.5, 0.9), Color(0.95, 0.5, 0.68), Color(0.2, 0.3, 0.75), Color(0.25, 0.55, 0.3),
	Color(0.75, 0.12, 0.16), Color(0.72, 0.85, 0.95), Color(0.98, 0.78, 0.86)]
const NATURAL := 11
const NATURAL_SHARE := 0.72
const EYES := [Color(0.45, 0.65, 1.0), Color(0.45, 0.8, 0.5), Color(0.62, 0.42, 0.27), Color(0.68, 0.72, 0.78),
	Color(0.95, 0.7, 0.3), Color(0.7, 0.55, 0.95)]
const SKIN := [Color(1.0, 1.0, 1.0), Color(0.98, 0.91, 0.84), Color(0.92, 0.8, 0.68), Color(0.78, 0.6, 0.47),
	Color(0.58, 0.42, 0.32)]
## No person's skin is drawn darker than this deep tan (Noah, Dec 22). The one
## place that decides it: lists and saves keep their darker tones, limit_skin()
## lifts them as they are put on.
const DEEPEST_SKIN := Color(0.85, 0.675, 0.53)


static func limit_skin(c: Color) -> Color:
	return DEEPEST_SKIN if c.get_luminance() < DEEPEST_SKIN.get_luminance() else c


## Hairstyles for base bodies: "" = the base model's own hair; other entries are
## VRoid exports of the same base with other hair, of which only the hair is kept.
const HAIR_STYLES := {
	"female": ["", "res://models/people/hair_female_2.vrm", "res://models/people/hair_female_3.vrm",
		"res://models/people/hair_female_4.vrm", "res://models/people/hair_female_5.vrm"],
	# men: the .res ones are grown by tools/sculpt/men_hair.gd (the first seven) or cut from
	# the VRoid hair by tools/sculpt/men_hair_warp.gd (the rest) and sit on the head
	# pivot (_wear_hair): no skeleton, no springs, so they are also the cheap ones
	"male": ["", "res://models/people/hair_male_2.vrm", "res://models/people/hair_male_3.vrm",
		"res://models/people/hair_male_4.vrm", "res://models/people/hair_men_swept.res",
		"res://models/people/hair_men_undercut.res", "res://models/people/hair_men_topknot.res",
		"res://models/people/hair_men_mane.res", "res://models/people/hair_men_crest.res",
		"res://models/people/hair_men_tail.res", "res://models/people/hair_men_spikes.res",
		"res://models/people/hair_men_parted.res", "res://models/people/hair_men_low_tail.res",
		"res://models/people/hair_men_high_tail.res", "res://models/people/hair_men_windswept.res", "res://models/people/hair_men_ruffled.res"],
}
## Names for menus, in the same order.
const HAIR_NAMES := {
	"female": ["Bob", "High ponytail", "Ponytail", "Long", "Parted ponytail"],
	"male": ["Tousled", "Long fringe", "Layered", "Cropped", "Swept back", "Undercut", "Topknot", "Mane", "Crest", "Tied back", "Spiked", "Parted", "Tail", "High tail", "Windswept", "Ruffled"],
}
## The men's cuts townsfolk mostly wear.
const SOFT_HAIR := [0, 2, 3, 11, 12, 13, 14, 15, 11, 14, 15]
## Styles worn over clipped sides.
const SHAVED := ["hair_men_undercut", "hair_men_topknot", "hair_men_crest"]
## Beards (men), grown by the same tool. "" = clean shaven or stubble.
const BEARDS := ["", "res://models/people/beard_short.res", "res://models/people/beard_full.res",
	"res://models/people/beard_long.res", "res://models/people/beard_goatee.res"]
const BEARD_NAMES := ["None", "Short", "Full", "Long", "Goatee"]
const MALE_HAIR_PUFF := 0.01
const SUIT := {"shadow": Color(0.06, 0.05, 0.09), "life": Color(0.13, 0.21, 0.1), "metal": Color(0.2, 0.21, 0.25),
	"water": Color(0.06, 0.17, 0.22), "dragon": Color(0.24, 0.08, 0.05)}
const CLASS_SKIN := {"shadow": Color(0.95, 0.94, 1.0), "life": Color(0.93, 1.0, 0.9), "metal": Color(0.97, 0.97, 0.98),
	"water": Color(0.93, 0.98, 1.03), "dragon": Color(1.0, 0.95, 0.9)}

var _grey := 0.0
var _lines := 0.0
const BEARD_SHADE := "res://models/people/beard_shade.res"
var _stubble := 0.0
var _cheeks := false      # the beard runs up the cheeks: the skin under it is shaded too
var _bald := false
var _bald_mats: Array = []
var _style := 0           # index into HAIR_STYLES, -1 = bald
var _beard := 0           # index into BEARDS
var _head_i := -1
var _stubble_col := Color(0.25, 0.2, 0.17)


## Draws this person and returns what is left to do about it, piece by piece
## (hair, beard, colours): CharacterLook calls them in order.
func vary(seed: int, class_id: String) -> Array[Callable]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	look.scale = Vector3.ONE * rng.randf_range(0.95, 1.04) * float(look._d.get("size", 1.0))
	var hair: Color = HAIR[rng.randi() % NATURAL] if rng.randf() < NATURAL_SHARE else HAIR[NATURAL + rng.randi() % (HAIR.size() - NATURAL)]
	var eyes: Color = EYES[rng.randi() % EYES.size()]
	var skin: Color = SKIN[rng.randi() % SKIN.size()] * CLASS_SKIN.get(class_id, Color.WHITE)
	var style: int = rng.randi() % HAIR_STYLES.get(look.sex, [""]).size()
	var styles: Array = HAIR_STYLES.get(look.sex, [""])
	var more := RandomNumberGenerator.new()   # its own draw, so the rest of the person stays the same
	more.seed = seed + 7919
	if look.sex == "male":
		# mostly the soft layered cuts; 1 hides the eyes, 8 and 10 are blades of hair: only by choice
		style = SOFT_HAIR[more.randi() % SOFT_HAIR.size()] if more.randf() < 0.8 else [4, 5, 6, 7, 9][more.randi() % 5]
	if look.features.has("hair_style"):
		style = clampi(int(look.features.hair_style), 0, styles.size() - 1)
	var path: String = styles[style]
	# what a person chose for themselves (CharacterLook.features) beats the draw
	var want: Dictionary = look.features
	path = want.get("hair_cut", path)      # a cut from the other list, or one of their own
	hair = want.get("hair_color", hair)
	eyes = want.get("eye_color", eyes)
	if want.has("skin"):
		skin = want.skin if want.skin is Color else SKIN[clampi(int(want.skin), 0, SKIN.size() - 1)]   # as picked: no class wash
	skin = limit_skin(skin)
	if want.has("height"):
		look.scale = Vector3.ONE * float(want.height) * float(look._d.get("size", 1.0))
	# age (CharacterLook.age, years): silver hair, lines, a stoop (CharacterLook), some old men bald, past 75 all
	var years: float = look.age
	_grey = smoothstep(42.0, 74.0, years) * rng.randf_range(0.85, 1.0)
	_lines = smoothstep(38.0, 78.0, years) * float(want.get("lines", 1.0))      # some faces show it more
	if face and _lines > 0.6:
		var heavy := minf(_lines, 1.4) * float(want.get("lids", 1.0))
		face.settle({"Fcl_EYE_Close": 0.20 * heavy, "Fcl_ALL_Sorrow": 0.12 * heavy})
	_stubble = 0.0
	_cheeks = false
	if look.sex == "male" and (rng.randf() < 0.45 or years >= 50.0):
		_stubble = rng.randf_range(0.5, 0.9)
		_stubble_col = hair.lerp(Color(0.85, 0.85, 0.86), _grey) * 0.85
	if years > 0.0:
		look.scale *= 1.0 - smoothstep(55.0, 85.0, years) * 0.035
	look.tall = look.scale.y
	var bald := look.sex == "male" and years >= 52.0 and (years >= 75.0 or rng.randf() < 0.12) and not want.has("hair_style")
	var beard := 0
	if look.sex == "male":
		if more.randf() < 0.38 + smoothstep(30.0, 60.0, years) * 0.4:
			beard = more.randi_range(1, BEARDS.size() - 1)
			if beard == 3 and years < 45.0 and more.randf() < 0.6:
				beard = 2   # the long ones are mostly for greybeards
		if want.has("beard"):
			beard = clampi(int(want.beard), 0, BEARDS.size() - 1)
			_stubble = 0.0
	_bald = bald
	_style = -1 if bald else style
	_beard = beard
	if bald:
		path = ""
		for mi: MeshInstance3D in model_meshes():
			if mi.name.contains("Hair"):
				mi.visible = false
	var grown := path.ends_with(".res") and ResourceLoader.exists(path)
	var shaved := grown and path.get_file().get_basename() in SHAVED
	return [
		func() -> void:
			if grown:
				_hide_own_hair()
				_wear_hair("Hair", path, hair)
			elif not path.ends_with(".res") and path != "" and FileAccess.file_exists(path):
				var other := wear(look, path, false, true)
				if other:
					_hide_own_hair()
					other._grey = _grey
					other._tint(hair, eyes, skin, class_id),
		func() -> void:
			if beard > 0 and ResourceLoader.exists(BEARDS[beard]):
				_cheeks = beard < 4      # a goatee leaves them bare
				_stubble = maxf(_stubble, 0.85)   # the skin shows dark between the locks
				_stubble_col = hair.lerp(Color(0.85, 0.85, 0.86), _grey) * 0.8
				_wear_hair("Beard", BEARDS[beard], Color(hair.r * 0.86, hair.g * 0.84, hair.b * 0.84)),
		func() -> void:
			_tint(hair, eyes, skin, class_id)
			if shaved:   # skin shows through the clipped sides
				for mi: MeshInstance3D in model_meshes():
					for i in mi.get_surface_override_material_count():
						var m := mi.get_surface_override_material(i) as ShaderMaterial
						if m and m.resource_name.contains("HairBack"):
							var c := hair.lerp(Color(0.95, 0.78, 0.68) * skin, 0.34) * 0.66
							m.set_shader_parameter("recolor", Color(c.r, c.g, c.b, 0.97))
			_dyed = true
			hatted(look._covered.has("head"))]


func _hide_own_hair() -> void:
	for mi: MeshInstance3D in model_meshes():
		if mi.name.contains("Hair"):
			mi.visible = false


## Puts a grown hairstyle or beard (a plain mesh, in the model's space less its
## head bone) on the head pivot, in the base model's own hair material, dyed.
func _wear_hair(what: String, path: String, dye: Color) -> void:
	var from: ShaderMaterial = null
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and m.resource_name.contains("Hair_00_HAIR"):
				from = m
	if from == null:
		return
	var mat := from.duplicate() as ShaderMaterial
	mat.set_shader_parameter("recolor", Color(dye.r, dye.g, dye.b, 0.92))
	mat.set_shader_parameter("grey", _grey)
	mat.set_shader_parameter("tint", (from.get_shader_parameter("tint") as Color) * Color(0.86, 0.86, 0.86))
	if ArtStyle.INK_LINES and what == "Hair":   # an ink line in the hair's own dark, so each lock reads
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://scenes/characters/materials/vrm_outline.gdshader")
		var dark := dye.lerp(Color(0.6, 0.6, 0.62), _grey)
		ink.set_shader_parameter("ink", Color(dark.r * 0.3, dark.g * 0.27, dark.b * 0.3))
		ink.set_shader_parameter("width", 0.0011)
		mat.next_pass = ink
	else:
		mat.next_pass = null
	var g := MeshInstance3D.new()
	g.name = what
	g.mesh = load(path)
	g.lod_bias = 1.5
	g.material_override = mat
	if what == "Beard":
		if face:
			face.beard = mat
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # lost in the head's own
		g.visibility_range_end = 45.0   # stubble alone from further off
	if what == "Hair":
		_grown = g
	_on_skull(g, what == "Beard")


## Hangs grown hair or a beard on the model's own head bone. The look's head pivot
## lies a little off that bone: worn there, they would sit back in the face and
## slide over it whenever the head turns.
func _on_skull(g: MeshInstance3D, beard: bool) -> void:
	if head_box.size.y < 0.05 or _head_i < 0:
		(look._bones["head"] as Node3D).add_child(g)
		g.transform = _hair_fit(1.0)
		return
	if _skull == null:
		_skull = BoneAttachment3D.new()
		_skull.name = "Skull"
		add_child(_skull)
		_skull.set_use_external_skeleton(true)
		_skull.set_external_skeleton(_skull.get_path_to(skel))
		_skull.bone_name = skel.get_bone_name(_head_i)
	_skull.add_child(g)
	var bone := skel.get_bone_global_rest(_head_i)
	var box := AABB(head_box.position / _scale, head_box.size / _scale)
	var grow := box.size / HAIR_HEAD.size
	var fit := Transform3D(Basis.from_scale(grow), box.get_center() - HAIR_HEAD.get_center() * grow)
	if look.sex == "female" and not beard:      # a woman's brow is rounder: the cut sits further forward, or it leaves a tall forehead
		fit = Transform3D(Basis.IDENTITY, box.get_center()) * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -box.get_center()) * fit
	g.transform = bone.affine_inverse() * Transform3D(Basis.IDENTITY, bone.origin + (BEARD_ROOT if beard else HAIR_ROOT)) * fit


## Hair grown for HAIR_HEAD, stretched to the head of the model it is worn on.
func _hair_fit(room: float) -> Transform3D:
	if head_box.size.y < 0.05:
		return Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * _scale), Vector3.ZERO)
	var grow := head_box.size / HAIR_HEAD.size * room
	return Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * Transform3D(Basis.from_scale(grow), head_box.get_center() - HAIR_HEAD.get_center() * grow)


## Shade over the brow and eyes, as a deep hood throws it.
func hood_shade(amount: float) -> void:
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and (m.resource_name.contains("Face_00_SKIN") or m.resource_name.contains("FaceBrow")):
				m.set_shader_parameter("hood_shade", amount)
				m.set_shader_parameter("hood_y", _brow_y - 0.012)


## The hair that shows at the front of an open hood: a close cut in the person's
## own colour, hung on the hood (so it goes when the hood does).
func hairline(hood: Node3D, close := 0.97, locks := HOOD_HAIR) -> void:
	if _bald:
		return
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and m.resource_name.contains("Hair_00_HAIR"):
				var g := MeshInstance3D.new()
				g.name = "Hairline"
				g.mesh = load(locks)
				g.material_override = m.duplicate()
				(g.material_override as ShaderMaterial).set_shader_parameter("puff", 0.0)
				if locks == HOOD_HAIR or m.next_pass == null:
					(g.material_override as ShaderMaterial).next_pass = null
				else:
					(g.material_override as ShaderMaterial).next_pass = m.next_pass.duplicate()
					((g.material_override as ShaderMaterial).next_pass as ShaderMaterial).set_shader_parameter("puff", 0.0)
					((g.material_override as ShaderMaterial).next_pass as ShaderMaterial).set_shader_parameter("ink", Color(0.05, 0.045, 0.06))
					(g.material_override as ShaderMaterial).set_shader_parameter("hood_shade", 0.5)      # dark up under the cloth
					(g.material_override as ShaderMaterial).set_shader_parameter("hood_y", 0.135)
				hood.add_child(g)
				# pressed forward, so its back stays inside the hood
				var front := Transform3D(Basis.from_scale(Vector3(1, 1, 0.84)), Vector3(0, 0, -0.016)) if locks == HOOD_HAIR else Transform3D.IDENTITY
				g.transform = hood.transform.affine_inverse() * front * _hair_fit(close)
				return


const HOOD_HAIR := "res://models/people/hair_men_undercut.res"


## The skull tools/sculpt/men_hair.gd grew its hair and beards on (base_male.vrm, model units).
const HAIR_HEAD := AABB(Vector3(-0.08684, -0.05964, -0.10598), Vector3(0.17368, 0.25517, 0.21847))
## From the head bone to the point each was grown from. The beard grew off this very
## face; the hairstyles were judged by eye a little further back and lower.
const BEARD_ROOT := Vector3(0, 0.0091, 0.0290)
const HAIR_ROOT := Vector3(0, 0.0010, 0.0211)
var _skull: BoneAttachment3D
var _grown: MeshInstance3D
var _dyed := false   # vary() has given this body its own copies of the hair materials


## Under a masked helm every kind of hair is put away. In an open one (CharacterLook.open_faced) and under a
## crown the person's own hair stays, drawn in to the skull the head pieces are cut round (press_in, vrm_bald.gdshaderinc).
## Under a wide hat (CharacterLook.hat_brim > 0) the hair stays and ends inside the crown.
func hatted(on: bool) -> void:
	apart()
	_ink(true)
	var beside := look.get_node_or_null("VrmHair") as Node3D
	var brim: float = look.hat_brim if on and _dyed else 0.0
	_hat_mats.clear()
	_brim(self, model_meshes(), brim)
	if beside:
		beside._ink(true)
		beside._hat_mats.clear()
		beside._brim(self, beside.model_meshes(), brim)
	if _grown:
		for m: ShaderMaterial in [_grown.material_override, _grown.material_override.next_pass]:
			if m:
				m.set_shader_parameter("hat_y", HAIR_HEAD.position.y + HAIR_HEAD.size.y * brim if brim > 0.0 else 0.0)
	on = on and brim <= 0.0
	var crown: float = look.crown_band if _dyed and not on else 0.0
	var pressed := _dyed and (crown > 0.0 or (on and look.open_faced))
	_press(self, model_meshes(), pressed, crown)
	if beside:
		beside._press(self, beside.model_meshes(), pressed, crown)
	if _grown:
		var bone := skel.get_bone_global_rest(_head_i)
		var to := _grown.transform.affine_inverse() * bone.affine_inverse() * Transform3D(Basis.IDENTITY, bone.origin)
		for m: ShaderMaterial in [_grown.material_override, _grown.material_override.next_pass]:
			if m:
				_press_mat(m, self, to, pressed, crown)
	var away := on and not look.open_faced
	if _grown:
		_grown.visible = not away
	if beside:
		beside.visible = not away
	for mi: MeshInstance3D in model_meshes():
		if mi.name.contains("Hair"):
			mi.visible = not away and _grown == null and beside == null and not _bald
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and m.resource_name.contains("HairBack") and _dyed:
				for part: ShaderMaterial in [m, m.next_pass]:
					if part:
						part.set_shader_parameter("tuck", SCALP_TUCK[look.sex] / _scale if on or brim > 0.0 else 0.0)
			if m and m.resource_name.contains("Body_00_SKIN") and _dyed:
				var bare := 0.0 if _bald else TUCK
				for part: ShaderMaterial in [m, m.next_pass]:
					if part:
						part.set_shader_parameter("skull_tuck", (SCALP_TUCK[look.sex] + SKULL_UNDER if on or brim > 0.0 else bare) / _scale)
						part.set_shader_parameter("helm_tuck", JAW_TUCK / _scale if on else 0.0)


## Draws this model's hair in to the skull of `of`, all of it or (crown > 0) only from the band up.
func _press(of: Node3D, meshes: Array, on: bool, crown: float) -> void:
	if _head_i < 0 or skel == null:
		return
	var to := Transform3D(Basis.IDENTITY, skel.get_bone_global_rest(_head_i).origin)
	for mi: MeshInstance3D in meshes:
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null or not m.resource_name.contains("Hair_00_HAIR"):
				continue
			if on and m.next_pass and not m.next_pass.has_meta("hat"):
				m.next_pass = m.next_pass.duplicate()
				m.next_pass.set_meta("hat", true)
			for part: ShaderMaterial in [m, m.next_pass]:
				if part and (on or part.get_shader_parameter("press_c") != null):
					_press_mat(part, of, to, on, crown)
					if on:
						_hat_mats.append(part)


## to: from metres round the head bone, less the model's scale, into the hair mesh's own space.
func _press_mat(m: ShaderMaterial, of: Node3D, to: Transform3D, on: bool, crown: float) -> void:
	var box := AABB(of.head_box.position / of._scale, of.head_box.size / of._scale)
	var c := to * box.get_center()
	var r := (to.basis.get_scale() * box.size * 0.5)
	m.set_shader_parameter("press_c", Vector4(c.x, c.y, c.z, 1.0 if on else 0.0))
	m.set_shader_parameter("press_r", Vector4(r.x, r.y, r.z, CROWN_ROOM if crown > 0.0 else 0.03))
	m.set_shader_parameter("press_y", (to * (box.position + Vector3(0, box.size.y * crown, 0))).y if crown > 0.0 else -100.0)
	m.set_shader_parameter("press_end", (to * box.position).y if crown <= 0.0 else -100.0)


## How far the hair stands off the skull above a crown's band, as a share of the skull's size.
const CROWN_ROOM := 0.2
var _hat_mats: Array = []   # hair under a hat: the cut line follows the head


## Cuts this model's hair off at `brim`, a share of `of`'s skull height (0 = whole again).
func _brim(of: Node3D, meshes: Array, brim: float) -> void:
	if _head_i < 0 or skel == null:
		return
	var y: float = skel.get_bone_global_rest(_head_i).origin.y + of.head_box.position.y + of.head_box.size.y * brim if brim > 0.0 else 0.0
	for mi: MeshInstance3D in meshes:
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null or not m.resource_name.contains("Hair_00_HAIR"):
				continue
			if brim > 0.0 and m.next_pass and not m.next_pass.has_meta("hat"):
				m.next_pass = m.next_pass.duplicate()
				m.next_pass.set_meta("hat", true)
			for part: ShaderMaterial in [m, m.next_pass]:
				if part and (brim > 0.0 or part.get_shader_parameter("hat_y") != null):
					part.set_shader_parameter("hat_y", y)
					part.set_shader_parameter("hat_z", skel.get_bone_global_rest(_head_i).origin.z)
					if brim > 0.0:
						_hat_mats.append(part)


## Every mesh of this model (not of a hair model worn beside it).
func model_meshes() -> Array:
	return get_child(0).find_children("*", "MeshInstance3D", true, false)


func _tint(hair: Color, eyes: Color, skin: Color, class_id: String) -> void:
	_ink(true)
	var copies := {}
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m == null:
				continue
			var tint := Color.WHITE
			var brow := m.resource_name.contains("FaceBrow")
			if m.resource_name.contains("_HAIR"):
				tint = hair   # used as a dye below, not a multiply
			elif m.resource_name.contains("EyeIris"):
				tint = eyes
			elif m.resource_name.contains("_SKIN"):
				tint = skin
			elif not brow:
				continue
			if not copies.has(m):
				var c := m.duplicate() as ShaderMaterial
				if brow:
					c.set_shader_parameter("recolor", Color(hair.r, hair.g, hair.b, 0.75))
				elif tint == hair:
					c.set_shader_parameter("recolor", Color(hair.r, hair.g, hair.b, 0.92))
				else:
					c.set_shader_parameter("tint", (m.get_shader_parameter("tint") as Color) * tint)
				if tint == hair and look.sex == "male":
					# VRoid's men's hair lies flat on the skull: give it some body
					c.set_shader_parameter("puff", MALE_HAIR_PUFF)
					c.set_shader_parameter("puff_from_y", _brow_y)
					if c.next_pass:
						c.next_pass = c.next_pass.duplicate()
						(c.next_pass as ShaderMaterial).set_shader_parameter("puff", MALE_HAIR_PUFF)
						(c.next_pass as ShaderMaterial).set_shader_parameter("puff_from_y", _brow_y)
				if tint == hair or brow:
					c.set_shader_parameter("grey", _grey)
				if _bald and tint == hair:
					c.set_shader_parameter("bald_y", _brow_y + BALD_LINE)
					c.set_shader_parameter("bald_z", _head_z)
					_bald_mats.append(c)
					if c.next_pass:
						c.next_pass = c.next_pass.duplicate()
						(c.next_pass as ShaderMaterial).set_shader_parameter("bald_y", _brow_y + BALD_LINE)
						(c.next_pass as ShaderMaterial).set_shader_parameter("bald_z", _head_z)
						_bald_mats.append(c.next_pass)
				if m.resource_name.contains("Face_00_SKIN"):
					c.set_shader_parameter("age_lines", _lines)
					c.set_shader_parameter("stubble", _stubble)
					c.set_shader_parameter("stubble_color", _stubble_col)
					if _cheeks:
						c.set_shader_parameter("beard_shade", load(BEARD_SHADE))
				if m.resource_name.contains("Body_00_SKIN"):
					c.set_shader_parameter("suit", 1.0)
					c.set_shader_parameter("suit_color", SUIT.get(class_id, SUIT["shadow"]))
					c.set_shader_parameter("tuck", TUCK / _scale)
					c.set_shader_parameter("skull_tuck", 0.0 if _bald else TUCK / _scale)
					if c.next_pass:
						c.next_pass = c.next_pass.duplicate()
						(c.next_pass as ShaderMaterial).set_shader_parameter("tuck", TUCK / _scale)
						(c.next_pass as ShaderMaterial).set_shader_parameter("skull_tuck", 0.0 if _bald else TUCK / _scale)
				copies[m] = c
			mi.set_surface_override_material(i, copies[m])
	gloved()


## The hands take the colour of the gloves worn on them (CharacterLook.glove_mesh; the
## sculpted part is only the cuff and the plate on the back, tools/sculpt/trim_gloves.gd).
func gloved() -> void:
	apart()
	if own or hair_only or skel == null:
		return
	var mesh: Mesh = look.glove_mesh()
	var glove: Color = mesh.get_meta(&"glove", Color(0, 0, 0, 0)) if mesh else Color(0, 0, 0, 0)
	var plates: Color = mesh.get_meta(&"plates", Color(0, 0, 0, 0)) if mesh else Color(0, 0, 0, 0)
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and m.resource_name.contains("Body_00_SKIN"):
				m.set_shader_parameter("glove", glove)
				m.set_shader_parameter("finger_plates", plates)


var _since := 0.0           # since the last pose


## Hair made for another model: moved so that its skull is where this head's is.
func sit_on_head() -> void:
	if not is_instance_valid(on_head) or _head_i < 0:
		return
	global_position += on_head.skull_at(LilyDress.HER_SKULL[0]) - skull_at(LilyDress.THEIR_SKULL[0])


## Where a point of the head at rest (model space) is now, in the world.
func skull_at(p: Vector3) -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(_head_i) * (skel.get_bone_global_rest(_head_i).affine_inverse() * p))


func _process(delta: float) -> void:
	_far_check -= 1
	if _far_check <= 0:
		_far_check = 14 + get_instance_id() % 7
		_far_lod()
	if _springs:
		_spring_lod(delta)
	if face:
		_face_lod(delta)
	_since += delta
	if skel and (look.anim_frame or not look.animate):
		_apply()
		if skirt:
			skirt.steed = look.steed if is_instance_valid(look.steed) and look.astride() else null
			skirt.step(_since)
		if on_head:
			sit_on_head()
		_since = 0.0
		if (_bald or not _hat_mats.is_empty()) and _head_i >= 0:
			var xf := Projection(skel.get_bone_global_rest(_head_i) * skel.get_bone_global_pose(_head_i).affine_inverse())
			for m: ShaderMaterial in _bald_mats + _hat_mats:
				m.set_shader_parameter("bald_xf", xf)


## What cannot be seen from afar is not drawn: the ink line is 1.5 mm wide (a
## seventh of a pixel at INK_FAR on a 1080p screen), and past FACE_FAR the face is
## three surfaces without shapes instead of eight or nine with them.
const INK_FAR := 12.0
const FACE_FAR := 26.0
const HAIR_BIAS := 3.0      # thin locks lose a fringe if they are simplified as readily as the rest
const FACE_KEPT := ["Face_00_SKIN", "EyeWhite", "EyeIris"]
static var _plain_faces := {}   # face mesh -> [far mesh, its surfaces' places in the face, shadow mesh]
var _far_check := 0
var _face_far: MeshInstance3D
var _face_shade: MeshInstance3D
var _inked := {}                # material -> its ink, while that is off


func _far_lod() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not is_visible_in_tree():
		return
	var d := cam.global_position.distance_to(look.global_position + Vector3(0, 1.5, 0)) * tan(deg_to_rad(cam.fov * 0.5)) / 0.7
	_ink(d < INK_FAR + (1.0 if _inked.is_empty() else 0.0))
	if not hair_only and look._is_local != 1:
		var stage := 0
		for at: float in STAGES:
			if d > at - (2.0 if _stage > stage else 0.0):
				stage += 1
		if stage != _stage:
			_dress_for(stage)
		elif stage > 0 and not _far_shown:
			_as_one()
	if _face_far == null or face == null:
		return
	var far := d > FACE_FAR - (1.0 if _face_far.visible else 0.0)
	if far != _face_far.visible:
		var kept: Array = _plain_faces[face.mesh.mesh][1]
		for i in kept.size():
			_face_far.set_surface_override_material(i, face.mesh.get_active_material(kept[i]))
		_face_far.visible = far
		face.mesh.visible = not far


## Clothes at a distance. 1: one mesh for the whole person (far_folk.gd) throws the
## shadow instead of every piece. 2: jewels in the hair go, or they poke through the
## hair's simpler shapes. 3: past 30 m the thin line round them has faded to nothing, yet
## was still drawn. 4: past 60 m the thicker lines have faded too. 5: no shadow.
const STAGES := [10.0, 20.0, 31.0, 61.0, 130.0]
const SHADOW_KEPT := ["Garb_chest", "Armor_chest", "Skull", "VrmBody", "VrmHair", "Cloak"]
const HID := -2
## From this stage on that one mesh is all there is to see.
const ONE_FROM := 3
const FarFolk := preload("res://scripts/characters/far_folk.gd")
## [what throws the shadow, what is seen]: while it is being put together (far_folk.gd), then the mesh, and
## the pieces it stands in for.
var _far_job: Array[Dictionary] = [{}, {}]
var _far_one: Array[MeshInstance3D] = [null, null]
var _far_instead: Array = [[], []]
var _far_shown := false         # all of it that this distance asks for is in place
var _far_cast: Array = []       # [piece, its shadow setting] while only the shadow is left to it
var _stage := 0
var _undressed: Array = []      # [mesh, surface (-1: the override), its own material, the plain one, its shadow setting]


func _dress_for(stage: int) -> void:
	_far_lift()
	for e: Array in _undressed:
		if not is_instance_valid(e[0]):
			continue
		var g: MeshInstance3D = e[0]
		if e[2] == null:
			if e[1] == HID:
				g.visible = true
			g.cast_shadow = e[4]
		elif e[1] < 0 and g.material_override == e[3]:
			g.material_override = e[2]
		elif e[1] >= 0 and g.get_surface_override_material(e[1]) == e[3]:
			g.set_surface_override_material(e[1], e[2])
	_undressed.clear()
	_stage = stage
	if stage == 0:
		apart()
		return
	if stage == 1:
		_as_one()
		return
	for g: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if (g == _face_shade and stage > 2) or (g.visible and g.name == "Garb" and g.get_parent().name == "Garb_head" and not look._covered.has("head")):
			_undressed.append([g, HID, null, null, g.cast_shadow])
			g.visible = false
		elif g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and stage > 2 and (stage > 4 or not _shadow_kept(g)):
			_undressed.append([g, -1, null, null, g.cast_shadow])
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if stage < 3 or is_ancestor_of(g) or g.mesh == null:
			continue                 # the body's own ink: _ink()
		if g.material_override:
			var plain := _lineless(g.material_override, stage)
			if plain:
				_undressed.append([g, -1, g.material_override, plain, 0])
				g.material_override = plain
			continue
		for i in g.get_surface_override_material_count():
			var m := g.get_surface_override_material(i)
			var plain := _lineless(m, stage) if m else null
			if plain:
				_undressed.append([g, i, m, plain, 0])
				g.set_surface_override_material(i, plain)
	_as_one()


## Far enough: one mesh throws the shadow, and further off one is all there is to see (far_folk.gd). They are
## put together on another core over the next looks. They wait unseen until the graphics card is ready for
## their kind (FarFolk.get_ready).
func _as_one() -> void:
	if own or hair_only or not _dyed:
		return
	var shade := _stage < STAGES.size()
	var whole := _stage >= ONE_FROM
	for k in 2:
		if not (shade if k == 0 else whole) or _far_one[k]:
			continue
		if _far_job[k].is_empty():
			_far_job[k] = FarFolk.begin(self, k == 0)
			return
		_far_one[k] = FarFolk.done(_far_job[k], self)
		if _far_one[k] == null:
			return
		_far_one[k].visible = false
		_far_instead[k] = _far_job[k].instead
		_far_job[k] = {}
	if not FarFolk.may_be_seen():
		return
	_far_shown = true
	if whole:
		_far_one[1].visible = true
		for g in _far_instead[1]:
			if is_instance_valid(g):
				g.layers = 0
	if shade:
		_far_one[0].visible = true
		for g in _far_instead[0]:
			if not is_instance_valid(g) or whole:
				continue
			if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				g.layers = 0
			else:
				_far_cast.append([g, g.cast_shadow])
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Whether this piece throws a shadow when somebody stands near.
func casts(g: GeometryInstance3D) -> bool:
	for e: Array in _undressed:
		if is_same(e[0], g) and e[2] == null:
			return e[4] == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## The pieces are seen and throw their shadows themselves again.
func _far_lift() -> void:
	for e: Array in _far_cast:
		if is_instance_valid(e[0]):
			e[0].cast_shadow = e[1]
	_far_cast.clear()
	for k in 2:
		for g in _far_instead[k]:
			if is_instance_valid(g):
				g.layers = 1
		if is_instance_valid(_far_one[k]):
			_far_one[k].visible = false
	_far_shown = false


## Every piece by itself again: somebody comes near, or has changed clothes (the next look from afar
## puts them together anew).
func apart() -> void:
	_far_lift()
	for k in 2:
		if not _far_job[k].is_empty():
			FarFolk.drop(_far_job[k])
			_far_job[k] = {}
		if is_instance_valid(_far_one[k]):
			look._hanging.erase(_far_one[k])
			_far_one[k].queue_free()
		_far_one[k] = null
		_far_instead[k] = []


func _shadow_kept(g: Node) -> bool:
	while g and g != look:
		if String(g.name) in SHADOW_KEPT:
			return true
		g = g.get_parent()
	return false


## The same material without its ink line, if that line has faded out by now.
static func _lineless(m: Material, stage: int) -> Material:
	var line := m.next_pass as ShaderMaterial
	if line == null or line.shader == null:
		return null
	var thin := line.shader.resource_path.ends_with("finery_outline.gdshader")
	if not thin and (stage < 4 or not line.shader.resource_path.ends_with("/outline.gdshader")):
		return null
	if not m.has_meta("lineless"):
		var plain := m.duplicate() as Material
		plain.next_pass = null
		m.set_meta("lineless", plain)
	return m.get_meta("lineless")


func _ink(on: bool) -> void:
	if on:
		for m: ShaderMaterial in _inked:
			m.next_pass = _inked[m]
		_inked.clear()
		return
	if not _inked.is_empty() or not (_dyed or hair_only):   # undyed materials are shared with everyone else
		return
	var mats := [_grown.material_override] if _grown else []
	for mi: MeshInstance3D in model_meshes():
		for i in mi.get_surface_override_material_count():
			mats.append(mi.get_surface_override_material(i))
	for m: ShaderMaterial in mats:
		if m and m.next_pass:
			_inked[m] = m.next_pass
			m.next_pass = null


## The face's far version and its shadow, one plain skin surface: the lids,
## mouth and lashes used to be drawn into every shadow map as well.
func _split_face(near: MeshInstance3D) -> void:
	var mesh := near.mesh as ArrayMesh
	if not _plain_faces.has(mesh):
		var far := ArrayMesh.new()
		var shade := ArrayMesh.new()
		var kept := []
		for want: String in FACE_KEPT:
			for i in mesh.get_surface_count():
				var m := near.get_active_material(i)
				if m and m.resource_name.contains(want):
					var arr := mesh.surface_get_arrays(i)
					var flags := mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
					far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], _lods_of(mesh, i), flags)
					kept.append(i)
					if shade.get_surface_count() == 0:
						shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], _lods_of(mesh, i), flags)
						shade.surface_set_material(0, m)
		_plain_faces[mesh] = [far, kept, shade]
	if (_plain_faces[mesh][1] as Array).is_empty():
		return
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for what: String in ["FaceFar", "FaceShade"]:
		var mi := MeshInstance3D.new()
		mi.name = what
		mi.mesh = _plain_faces[mesh][0 if what == "FaceFar" else 2]
		mi.skin = near.skin
		add_child(mi)
		mi.global_transform = near.global_transform
		mi.skeleton = mi.get_path_to(skel)
		if what == "FaceFar":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			_face_far = mi
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_face_shade = mi


## Hair and skirt physics is the dearest thing a person has (about 0.14 ms each
## on the CPU, every frame). It only runs for people close enough to see it
## swing: on screen and within SPRING_NEAR metres (CharacterLook's every-frame
## band), and always for the local player. Further away the strands hang at
## rest. It fades in and out over SPRING_FADE seconds, and restarts from rest so
## nothing whips when it wakes.
const SPRING_NEAR := 20.0
const SPRING_FADE := 0.35
var _springs: SpringBoneSimulator3D
var _spring_on := true
var _spring_check := 0


## Hair of a body that lies still (CharacterLook.lain): it stays the way it fell, and nothing works on it any more.
var _hair_lies := {}           # bone -> its turn


func _let_hair_lie() -> void:
	if _springs == null or not look.lain or not _hair_lies.is_empty():
		return
	for i in _springs.setting_count:
		for j in _springs.get_joint_count(i):
			var bone := _springs.get_joint_bone(i, j)
			if bone >= 0:
				_hair_lies[bone] = skel.get_bone_pose_rotation(bone)
	_hold_hair.call_deferred()


func _hold_hair() -> void:
	_springs.active = false
	for bone: int in _hair_lies:
		skel.set_bone_pose_rotation(bone, _hair_lies[bone])


func _spring_lod(delta: float) -> void:
	if look.lain and _springs.active and _springs.influence >= 1.0:
		if not _springs.modification_processed.is_connected(_let_hair_lie):
			_springs.modification_processed.connect(_let_hair_lie, CONNECT_ONE_SHOT)
		return
	if not _hair_lies.is_empty():
		if look.lain:
			return
		for bone: int in _hair_lies:
			skel.reset_bone_pose(bone)
		_hair_lies.clear()
	_spring_check -= 1
	if _spring_check <= 0:
		_spring_check = 10 + get_instance_id() % 5
		_spring_on = _spring_wanted()
	var w := _springs.influence
	if _spring_on:
		if not _springs.active:
			_springs.reset()
			_springs.active = true
			w = 0.0
		w = minf(w + delta / SPRING_FADE, 1.0)
	elif _springs.active:
		w = maxf(w - delta / SPRING_FADE, 0.0)
		if w <= 0.0:
			_springs.active = false
	_springs.influence = w


var _face_near := false
var _face_check := 0


## Faces only move for people close enough to read.
func _face_lod(delta: float) -> void:
	_face_check -= 1
	if _face_check <= 0:
		_face_check = 12 + get_instance_id() % 7
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var at := look.global_position + Vector3(0, 1.5, 0)
		var near := VrmFace.NEAR_TALKING if face.talking() else VrmFace.NEAR
		var was := _face_near
		_face_near = cam != null and look.is_visible_in_tree() \
				and cam.global_position.distance_squared_to(at) < near * near \
				and (face.shut or cam.is_position_in_frustum(at))      # who sleeps lies down: the head isn't up there
		if was and not _face_near:
			face.hush()
	if _face_near:
		face.tick(delta)


func _spring_wanted() -> bool:
	if look._is_local == 1 or not is_inside_tree():
		return true
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var at := look.global_position + Vector3(0, 1.2, 0)
	if cam.global_position.distance_squared_to(at) > SPRING_NEAR * SPRING_NEAR:
		return false
	return cam.is_position_in_frustum(at) or cam.global_position.distance_squared_to(at) < 9.0


## Look space <-> model space: half a turn.
const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))


## Each mapped bone: target global rotation = (pivot's turn from its rest,
## brought into the model's space) * the bone's own rest (arms hanging).
## The model's bone that follows a pivot, or -1.
func bone_of(slot: String) -> int:
	var piv: Node3D = look.get_slot(slot)
	for e: Array in _pairs:
		if e[0] == piv:
			return e[1]
	return -1


func _apply() -> void:
	var inv_look := look.global_transform.affine_inverse()
	var turned := {}                     # bone -> its basis in the model's space
	for e: Array in _pairs:
		var piv: Node3D = e[0]
		var bi: int = e[1]
		var here := inv_look * piv.global_transform
		var target := FLIP * here.basis.orthonormalized() * (e[2] as Basis)
		var above: int = e[3]
		var over: Basis = turned[above] if e[4] else (skel.get_bone_global_pose(above).basis.orthonormalized() if above >= 0 else Basis.IDENTITY)
		turned[bi] = target
		skel.set_bone_pose_rotation(bi, (over.transposed() * target).get_rotation_quaternion())
		if piv == _hips_pivot:
			var stood: Transform3D = look._xf[piv]
			# The body's hips and those of the clothes stand at different heights: what lies between them turns with the hips
			var apart := _hips_rest - FLIP * stood.origin / _scale
			skel.set_bone_pose_position(bi, FLIP * here.origin / _scale + FLIP * (here.basis.orthonormalized() * stood.basis.orthonormalized().inverse()) * FLIP.inverse() * apart)
