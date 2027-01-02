class_name CharacterLook
extends Node3D
## The visible body of a character: a slim sculpted figure (male or female)
## shared by all five classes, in the class's own material, hair, starter
## clothes and cloak.
##
## Put it under an Adventurer (or anything with a `velocity`) and it animates
## itself: idle breathing, walk and run cycles, a jump pose, and a cloak that
## streams back with speed. It never moves the parent, it only follows it.
##
## Weapons hang on get_slot("back" / "hand_l" / "hand_r" / "hip"); clothes and
## armour go on with slot_holder() + wear() (see ArmorBuilder), and
## set_covered() takes the class's own clothes off under them.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const ClothDriver := preload("res://scripts/characters/anim/cloth_driver.gd")
const RunGait := preload("res://scripts/characters/anim/run_gait.gd")
signal rebuilt

@export_enum("shadow", "life", "metal", "water", "dragon", "apothecary") var class_id: String = "shadow":
	set(value):
		class_id = value
		_queue_rebuild()
## Years. Older people go grey, lined and stooped (VrmBody.vary, _animate). 0 = unknown, young.
var age := 0.0
## Only Lily (the player who chose her, the select screen, her shop) may wear the Apothecary look.
var is_lily := false
@export_enum("male", "female") var sex: String = "male":
	set(value):
		sex = value
		_queue_rebuild()
@export var show_cloak: bool = true:
	set(value):
		show_cloak = value
		if _cloak:
			_cloak.visible = value
## Turn off for statues or a frozen preview.
@export var animate: bool = true
## Speeds used to blend walk and run. Match Adventurer.walk_speed/sprint_speed.
@export var walk_speed: float = 5.0
@export var run_speed: float = 9.0
## Riding (scripts/mounts/): the body is drawn this much higher, on the saddle,
## and while `seated` the legs straddle the mount instead of walking.
var seat_height: float = 0.0
## How tall this person is, 1 = as modelled (VrmBody.vary: build, age, the chosen height).
var tall := 1.0
var _duck := 0.0         # how far the head is down for a low door, in metres
var _duck_to := 0.0
var _duck_msec := 0
var seated: bool = false
var steed: MountRig                # the animal they sit on, or have just left: their clothes lie on it
var rides: RiderMotion             # how its stride goes through their body (set by Mount)
## Lean of the rider with the mount (radians, + leans back): wall climbs, dives.
var seat_pitch: float = 0.0
var seat_roll: float = 0.0
var seat_shift := Vector3.ZERO     # where a big animal's back has carried the saddle
var vault: MountVault              # on the way into a saddle or out of it
var holds_reins := ""              # the hands ("l", "r", "lr") closed on the reins, set by MountReins

## Body proportions, in metres. The bodies themselves are sculpted
## (tools/sculpt/human.py, whose DIMS must carry the same joints); the girths
## here are for things that fit loosely round them.
##
## Build: "size" scales the whole person. "head_tall" is THE head size: chin to
## crown in metres (before "size"), whatever model is worn; VrmBody measures the
## model's own head and scales it to this, with hair, beard and helm. "girth" thickens whatever bends with a pivot (x across,
## y along, z deep), written into the skin binds so it costs nothing per frame.
## The men's shoulders sit wider here than in the sculpt (0.166): the binds carry
## the sculpt's joints, so sleeves and arms simply move out with the pivots.
const DIMS := {
	"male": {
		"hip_y": 1.03, "spine_y": 0.05, "chest_y": 0.176,
		"size": 1.1, "head_tall": 0.268,
		"girth": {
			"hips": Vector3(0.95, 1, 0.98), "spine": Vector3(0.95, 0.926, 0.98), "chest": Vector3(1.07, 0.95, 1.0), "neck": Vector3(0.98, 1, 0.98),
			"shoulder_l": Vector3(0.93, 1, 0.95), "shoulder_r": Vector3(0.93, 1, 0.95),
			"elbow_l": Vector3(0.96, 1, 0.96), "elbow_r": Vector3(0.96, 1, 0.96),
			"hand_l": Vector3(1.0, 1.0, 1.0), "hand_r": Vector3(1.0, 1.0, 1.0),
			"thigh_l": Vector3(1.0, 1.033, 1.02), "thigh_r": Vector3(1.0, 1.033, 1.02),
			"knee_l": Vector3(1.0, 1.034, 1.0), "knee_r": Vector3(1.0, 1.034, 1.0),
		},
		"shoulder": Vector3(0.171, 0.156, 0.0), "neck_y": 0.223,
		"neck": [0.08, 0.045, 0.042], "head": Vector4(0.105, 0.075, 0.112, 0.095),
		"upper_arm": [0.285, 0.046, 0.036], "forearm": [0.255, 0.038, 0.025],
		"hand": Vector3(0.036, 0.07, 0.03),
		"leg_x": 0.08, "thigh": [0.465, 0.075, 0.045], "shin": [0.455, 0.048, 0.03],
		"foot": Vector3(0.037, 0.035, 0.105),
	},
	"female": {
		"girth": {"hips": Vector3(1, 1, 1.05), "spine": Vector3(1.05, 1, 1.2), "chest": Vector3(1.04, 1, 1.16)},   # room for the base model's figure
		"hip_y": 0.98, "spine_y": 0.05, "chest_y": 0.18,
		"shoulder": Vector3(0.142, 0.165, 0.0), "neck_y": 0.222,
		"neck": [0.075, 0.04, 0.037], "head": Vector4(0.1, 0.072, 0.107, 0.09),
		"upper_arm": [0.268, 0.04, 0.031], "forearm": [0.242, 0.033, 0.021],
		"hand": Vector3(0.032, 0.066, 0.027),
		"leg_x": 0.084, "thigh": [0.44, 0.077, 0.044], "shin": [0.43, 0.047, 0.028],
		"foot": Vector3(0.035, 0.033, 0.1),
	},
}
## Meshes, skins and clothes: res://models/people/<name>_<part>_<sex>.res
const PEOPLE := "res://models/people/"
## Classes with a face of their own (tools/sculpt/people.py): the features are
## painted by the skin shader, so there is no second surface for the eyes.
const OWN_HEADS := {"apothecary": "head_lily"}
## The sculpted heads (head_*.res) the helms were cut for, round the head pivot.
const SCULPT_HEAD := AABB(Vector3(-0.085, -0.049, -0.1), Vector3(0.17, 0.254, 0.191))
## Shared base bodies (Noah's VRoid models, read once, shared by everyone of that sex).
const BASE_VRM := {"female": "res://models/people/base_female.vrm", "male": "res://models/people/base_male.vrm"}   # a missing file = the sculpted body
## More base bodies for the same sex: townsfolk draw one from BASE_VRM and these.
## Add a path here to bring a model in (HANDOFF.md, "Adding a male model").
const BASE_MORE := {"female": [], "male": []}
## Picks this person's height, hair, eyes and skin on a base body; -1 = from the owner's name.
var variant := -1
## A person's own choices, over the draw from `variant` (VrmBody.vary); leave a key
## out to keep the draw. "hair_style": index into VrmBody.HAIR_STYLES[sex],
## "hair_color": Color, "eye_color": Color, "skin": index into VrmBody.SKIN or a
## Color, "beard": index into VrmBody.BEARDS (men), "height": 1.0 = usual. Set before adding, or call rebuild().
## Lily ignores them.
var features: Dictionary = {}
var garb := ""                       # see set_garb()
var garb_dye := Color(1, 1, 1, 0)
const GARB_SLOTS := ["head", "chest", "hands", "legs", "feet"]

static var _mesh_cache: Dictionary = {}
static var _skins: Dictionary = {}      # sex -> Skin

var _dirty := false
var _built := false
var _parts: Array[MeshInstance3D] = []
var _skel: Skeleton3D
var _follow: Array[Node3D] = []      # the pivot each skeleton bone copies
var _garb: Dictionary = {}           # slot -> Node3D, the class's own clothes
var _covered: Dictionary = {}        # slot -> true while armour is worn there
var _hanging: Array[GeometryInstance3D] = []   # clothes that swing (ClothDriver)
var _bones: Dictionary = {}   # name -> Node3D pivot
var _xf: Dictionary = {}      # Node3D -> rest Transform3D in body space
var _cloak: Node3D
var _d: Dictionary

# Animation state
var _phase := 0.0
var _speed := 0.0
var _air := 0.0
var _land := 0.0
var _was_on_floor := true
var _t := 0.0


var cloak_cut := ""          # another cloak than the class's (CloakBuilder.SHEETS)
var in_steps := false        # set before adding: nothing is built until build_in_steps()
var _pieces: Array[Callable] = []   # what is left to build, in order


func _ready() -> void:
	_t = randf() * 10.0
	if not in_steps:
		rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _dirty:
		return
	_dirty = true
	rebuild.call_deferred()


## Tears down and rebuilds the whole look from class_id and sex.
func rebuild() -> void:
	Pace.mark("")
	_plan()
	while not _pieces.is_empty():
		(_pieces.pop_front() as Callable).call()


## The same, one piece a frame, for somebody who appears while the game is being
## played: all at once stops the picture. Keep them out of sight and their
## processing off until `rebuilt` (RivalSpawner does).
func build_in_steps() -> void:
	_plan()
	while is_inside_tree() and not _pieces.is_empty():
		var t := Time.get_ticks_usec()
		(_pieces.pop_front() as Callable).call()
		longest_step = maxf(longest_step, (Time.get_ticks_usec() - t) / 1000.0)
		Pace.mark("person: a piece")
		await get_tree().process_frame


var longest_step := 0.0      # ms, of the last build_in_steps (tests/rival_cost.gd)


func _plan() -> void:
	_dirty = false
	_pieces.clear()
	_pieces.append(_clear_away)
	_pieces.append(_build_body)
	for slot: String in GARB_SLOTS:
		_pieces.append(_build_garb.bind(slot))
	_pieces.append(func() -> void:
		_cloak = CloakBuilder.build(self, cloak_cut if cloak_cut != "" else class_id, sex)
		_cloak.visible = show_cloak
		tall = 1.0)
	_pieces.append(_plan_model)
	_pieces.append(func() -> void:
		_built = true
		Pace.mark("person: body")
		rebuilt.emit()
		Pace.mark("person: rebuilt"))


func _clear_away() -> void:
	for c in get_children():
		if c.has_meta("look_part"):
			remove_child(c)
			c.queue_free()
	_parts.clear()
	_bones.clear()
	_xf.clear()
	_cloak = null
	_garb.clear()
	_hanging.clear()
	if not ClassCatalog.is_valid(class_id):
		class_id = "shadow"
	if class_id == "apothecary" and not is_lily:
		class_id = ClassCatalog.NPC_IDS[absi(String(get_parent().name if get_parent() else name).hash()) % ClassCatalog.NPC_IDS.size()]   # Lily's look is hers alone
	_d = DIMS.get(sex, DIMS["male"])


## A ready-made model rides on the pivots: the class's own (Lily, who wears her
## own outfit) or the shared base body for this sex, under class clothes.
func _plan_model() -> void:
	var models: GDScript = load("res://scripts/characters/vrm_body.gd")
	var vrm: String = ClassCatalog.get_info(class_id).get("vrm", "")
	var own := vrm != ""
	if not own:
		vrm = base_body()
	if vrm == "" or not FileAccess.file_exists(vrm):
		return
	var made := [null]
	var next: Array[Callable] = [
		func() -> void: made[0] = models.copy(self, vrm, own),
		func() -> void:
			if made[0]:
				made[0].put_on(),
		func() -> void:
			if made[0] and not own:
				var more: Array[Callable] = made[0].vary(variant if variant >= 0 else absi(String(get_parent().name if get_parent() else name).hash()), class_id)
				_pieces = more + _pieces]
	_pieces = next + _pieces


## The base body this person wears. "body" in features picks one by number
## (0 = BASE_VRM); somebody with chosen features but no "body" gets the first.
func base_body() -> String:
	var all: Array = [BASE_VRM.get(sex, "")] + BASE_MORE.get(sex, [])
	var n := 0
	if features.has("body"):
		n = clampi(int(features.body), 0, all.size() - 1)
	elif features.is_empty() and all.size() > 1:
		n = absi(("body%d" % (variant if variant >= 0 else String(get_parent().name if get_parent() else name).hash())).hash()) % all.size()
	return all[n]


func get_slot(slot_name: String) -> Node3D:
	return _bones.get(slot_name)


## The fingers of the ready-made body (HandGrip), or null on the sculpted one.
func hand_grip() -> RefCounted:
	var b := get_node_or_null("VrmBody")
	return b.grip if b else null


## Which hands have no weapon or shield in them: [left, right].
func free_hands() -> Array:
	var eq := get_parent().get_node_or_null("Equipment") if get_parent() else null
	if eq == null or not eq.has_method("is_drawn") or not eq.is_drawn():
		return [true, true]
	return [eq.get_weapon_node("off_hand") == null, eq.get_weapon_node("main_hand") == null]


## The middle of a closed fist, from the hand's pivot.
func fist(side: String) -> Vector3:
	var g := hand_grip()
	return preload("res://scripts/characters/anim/hand_grip.gd").seat(side, 0.007, float(g.get("knuckle")) if g else 0.075)


func set_cloak_visible(value: bool) -> void:
	show_cloak = value


func get_cloak() -> Node3D:
	return _cloak


# --- building --------------------------------------------------------------
#
# The pivots (_bones) are what everything poses and hangs things on. One skinned
# mesh follows them through a Skeleton3D of the same shape: PeopleSkeleton copies
# the pivots over after all the posing is done. The head is a plain mesh on its
# pivot, so it can be hidden in first person.

func _build_body() -> void:
	var d := _d
	var root := Node3D.new()
	root.name = "Rig"
	root.set_meta("look_part", true)
	add_child(root)
	_xf[root] = Transform3D.IDENTITY

	var hips := _bone("hips", root, Vector3(0, d.hip_y, 0))
	var spine := _bone("spine", hips, Vector3(0, d.spine_y, 0))
	var chest := _bone("chest", spine, Vector3(0, d.chest_y, 0))
	_bones["back"] = chest
	var neck := _bone("neck", chest, Vector3(0, d.neck_y, 0))
	var head := _bone("head", neck, Vector3(0, d.neck[0], 0))
	if d.has("head_tall"):
		head.scale = Vector3.ONE * float(d.head_tall) / SCULPT_HEAD.size.y   # a VRM body sets its own (VrmBody._setup)
	for side in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var sh: Vector3 = d.shoulder
		var shoulder := _bone("shoulder_" + s, chest, Vector3(sh.x * side, sh.y, 0), Vector3(0, 0, 0.09 * side))
		var elbow := _bone("elbow_" + s, shoulder, Vector3(0, -d.upper_arm[0], 0))
		_bone("hand_" + s, elbow, Vector3(0, -d.forearm[0], 0))
		var hip := _bone("thigh_" + s, hips, Vector3(d.leg_x * side, -0.04, 0))
		var knee := _bone("knee_" + s, hip, Vector3(0, -d.thigh[0], 0))
		_bones["foot_" + s] = _bone("ankle_" + s, knee, Vector3(0, -d.shin[0], 0))
	_bones["hip"] = hips

	var mesh: Mesh = load(PEOPLE + "body_%s.res" % sex)
	_build_skeleton(root, mesh)
	var skin := CharacterMaterials.body(class_id)
	var body := wear(mesh, _skel)
	body.name = "Body"
	body.material_override = skin
	_parts.append(body)
	var face := MeshInstance3D.new()
	face.name = "Head"
	if OWN_HEADS.has(class_id) and sex == "female":
		face.mesh = load(PEOPLE + "%s.res" % OWN_HEADS[class_id])
		head.scale = Vector3.ONE * 1.07   # a touch larger, as drawn heroines have; her hair and hats follow
		face.set_surface_override_material(0, CharacterMaterials.face(class_id))
	else:
		face.mesh = load(PEOPLE + "head_%s.res" % sex)
		face.set_surface_override_material(0, skin)
		face.set_surface_override_material(1, CharacterMaterials.eyes(class_id))
	head.add_child(face)
	_parts.append(face)


func _bone(bone_name: String, parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = bone_name.to_pascal_case()
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	_xf[n] = (_xf[parent] as Transform3D) * n.transform
	_bones[bone_name] = n
	return n


## The skeleton has the pivots' own parents, so a bone's pose is simply its
## pivot's transform. The sculpt holds its arms out: the binds say by how much.
func _build_skeleton(root: Node3D, mesh: Mesh) -> void:
	_skel = PeopleSkeleton.new()
	_skel.name = "Skeleton"
	_follow.clear()
	var pivots: Array = mesh.get_meta("pivots")
	var arms_out := 0.0
	var at := {}
	for e: Array in pivots:
		at[e[0]] = Vector3(e[2][0], e[2][1], e[2][2])
	var reach: Vector3 = at["elbow_r"] - at["shoulder_r"]
	arms_out = atan2(reach.x, -reach.y)
	var skin := Skin.new()
	var girth: Dictionary = _d.get("girth", {})
	for e: Array in pivots:
		var i := _skel.add_bone(e[0])
		if e[1] != "":
			_skel.set_bone_parent(i, _skel.find_bone(e[1]))
		_follow.append(_bones[e[0]])
		var turn := 0.0
		for arm in ["shoulder_", "elbow_", "hand_"]:
			if (e[0] as String).begins_with(arm):
				turn = arms_out if (e[0] as String).ends_with("_r") else -arms_out
		var thick := Transform3D(Basis.from_scale(girth.get(e[0], Vector3.ONE)), Vector3.ZERO)
		skin.add_bind(i, thick * Transform3D(Basis(Vector3.BACK, turn), at[e[0]]).affine_inverse())
	if not _skins.has(sex):
		_skins[sex] = skin
	(_skel as PeopleSkeleton).look = self
	(_skel as PeopleSkeleton).follow = _follow
	root.add_child(_skel)
	(_skel as PeopleSkeleton).copy()


## Puts a mesh from models/people on this body. Head pieces hang on the head
## pivot; everything else bends with the skeleton. `under` keeps it together
## with other nodes (a slot's holder).
func wear(mesh: Mesh, under: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	under.add_child(mi)
	if under == _skel or under.get_parent() == _skel:
		mi.skin = _skins[sex]
		mi.skeleton = NodePath("..") if under == _skel else NodePath("../..")
	return mi


## A holder for one slot's clothes, in the right place for its meshes.
func slot_holder(slot: String) -> Node3D:
	var n := Node3D.new()
	(_bones["head"] if slot == "head" else _skel).add_child(n)
	return n


## Clothes whose mesh has loose parts swing with the body and the wind.
func add_hanging(g: GeometryInstance3D) -> void:
	_hanging.append(g)
	g.extra_cull_margin = 0.6


## Other clothes in place of the class's own: "folk_smith", "folk_vest",
## "folk_gown", "folk_coat" (armory.py), the wool in them dyed. "" = the class's.
func set_garb(outfit: String, wool := Color(1, 1, 1, 0)) -> void:
	garb = outfit
	garb_dye = wool
	if not _built:
		return
	for slot: String in _garb:
		var old: Node3D = _garb[slot]
		for g in old.get_children():
			_hanging.erase(g)
		old.queue_free()
	_garb.clear()
	for slot: String in GARB_SLOTS:
		_build_garb(slot)
	if has_node("VrmBody"):
		get_node("VrmBody").gloved()


## What each class wears before it owns anything (tools/sculpt/armory.py, garb_*).
func _build_garb(slot: String) -> void:
	var path := PEOPLE + "garb_%s_%s_%s.res" % [class_id, slot, sex]
	if garb != "":
		path = PEOPLE + "%s_%s_%s.res" % [garb, slot, sex]
		if slot in ["legs", "feet"]:      # everybody's trousers and work boots
			path = PEOPLE + "folk_%s_%s.res" % [slot, sex]
	if not ResourceLoader.exists(path) or (slot == "head" and has_node("VrmBody")):
		return      # a ready-made body has its own hair
	var holder := slot_holder(slot)
	holder.name = "Garb_" + slot
	var mi := wear(load(path), holder)
	mi.name = "Garb"
	mi.material_override = CharacterMaterials.bare_hands(class_id) if slot == "hands" and OWN_HEADS.has(class_id) else CharacterMaterials.finery()
	if garb == "" and class_id == "apothecary" and slot != "hands":
		mi.material_override = CharacterMaterials.finery_plain()
	if garb != "":
		mi.set_instance_shader_parameter(&"dye", garb_dye)
		if slot == "chest" and (features.get("garb", []) as Array).size() > 2:
			mi.material_override = CharacterMaterials.finery_second(features.garb[2])
	if slot in ["chest", "head"]:
		add_hanging(mi)
	_garb[slot] = holder
	holder.visible = not _covered.has(slot)


## What is worn on the hands right now (its metas "glove" and "plates" colour the
## fingers, VrmBody.gloved); null = bare hands.
func glove_mesh() -> Mesh:
	if _covered.has("hands"):
		return _armor_gloves
	var g: Node3D = _garb.get("hands")
	return (g.get_child(0) as MeshInstance3D).mesh if g and g.get_child_count() > 0 else null


var _armor_gloves: Mesh      # set by ArmorBuilder


var crown_band := 0.0      # worn crown: how far up the skull its band sits (ArmorBuilder.CROWNS); 0 = none
var open_faced := false   # worn helm or hood shows the hair at the brow (ArmorBuilder.OPEN_FACED)
var hat_brim := 0.0   # worn hat: how far up the skull its brim sits (ArmorBuilder.HATS); 0 = no hat


## Equipment tells which slots have armour on them; the class's own clothes
## there come off.
func set_covered(slot: String, on: bool) -> void:
	if on:
		_covered[slot] = true
	else:
		_covered.erase(slot)
	if _garb.has(slot):
		(_garb[slot] as Node3D).visible = not on and not (slot == "head" and crown_band > 0.0)      # one crown at a time
	if slot == "head" and has_node("VrmBody"):
		get_node("VrmBody").hatted(on)
	elif slot == "hands" and has_node("VrmBody"):
		get_node("VrmBody").gloved()
	elif has_node("VrmBody"):
		get_node("VrmBody").apart()


## Wearing a gown as wide as a bell (Lily's): what hangs at the hip lies on it,
## and hands rest beside it, not in it.
func full_skirt() -> bool:
	return (class_id == "apothecary" or garb == "folk_gown") and not _covered.has("chest")


# --- animation -------------------------------------------------------------
#
# Locomotion is computed fresh every frame from the parent's motion and written
# to every bone (nothing reads last frame's rotations back), then the
# PoseDriver child layers combat poses, reactions and grips on top.
#
# Gait: the stride cadence is derived from ground speed and stride length, so
# planted feet travel backwards at exactly the body's speed (no skating). The
# hips sink by however much the lower leg falls short of the ground, which
# gives the walk its rise-at-mid-stance and the run its compression for free.

## Per-class bearing at rest: spine/chest/head lean (radians), shoulder spread,
## breathing rate and how much the body sways.
const BEARING := {
	"shadow": {"spine": -0.07, "chest": -0.04, "head": 0.1, "spread": 0.02, "breath": 1.6, "sway": 1.2},
	"life": {"spine": 0.0, "chest": 0.01, "head": -0.02, "spread": 0.0, "breath": 1.9, "sway": 1.5},
	"metal": {"spine": 0.03, "chest": 0.05, "head": -0.04, "spread": 0.05, "breath": 1.5, "sway": 0.5},
	"water": {"spine": -0.01, "chest": 0.0, "head": 0.0, "spread": 0.01, "breath": 1.7, "sway": 1.8},
	"dragon": {"spine": -0.04, "chest": 0.04, "head": 0.07, "spread": 0.06, "breath": 1.3, "sway": 0.8},
	"apothecary": {"spine": 0.0, "chest": 0.02, "head": -0.01, "spread": 0.0, "breath": 1.8, "sway": 1.0},
}
const BONES := ["hips", "spine", "chest", "neck", "head", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r",
		"hand_l", "hand_r", "thigh_l", "thigh_r", "knee_l", "knee_r", "ankle_l", "ankle_r"]

var _driver: PoseDriver
var _vy := 0.0             # vertical speed last frame (for landing impact)
var _yaw := 0.0
var _yaw_rate := 0.0
var _accel := 0.0          # forward acceleration, smoothed
var _prev_fwd_speed := 0.0
var turn_speed := 0.0      # of a turn on the spot, radians a second (TurnTo)
var turn_steps := false    # far enough round that the feet must step
var _turn_left := 0.0      # how much of it is left: the head is there already
var _turn_tick := -9
var _turn_head := 0.0
var _turn_step := 0.0
var _hip_yaw := 0.0        # lower body turned toward the travel direction
var _backward := 0.0       # 0..1 backpedalling
var _run := 0.0
var _shift := 0.0          # idle weight shift: -1 left leg, +1 right leg
var _shift_goal := 0.0
var _shift_t := 3.0
var _look_yaw := 0.0
var _look_goal := 0.0
var _look_t := 2.0
var _takeoff := 0.0
var _drop_avg := 0.0
var _drop_s := 0.0
var _off_floor := 0.0      # seconds since the feet left the ground


func get_driver() -> PoseDriver:
	if _driver == null or not is_instance_valid(_driver):
		_driver = PoseDriver.new()
		_driver.name = "PoseDriver"
		add_child(_driver)
	return _driver


func _enter_tree() -> void:
	get_driver()
	if get_node_or_null("ClothDriver") == null:
		var cloth := ClothDriver.new()
		cloth.name = "ClothDriver"
		add_child(cloth)


# Bodies move in physics ticks (60 a second). On a faster screen that shows
# as a stutter, so the look is drawn between the last two ticks instead.
var _tick_prev := Transform3D.IDENTITY
var _tick_cur := Transform3D.IDENTITY
var _ticks := 0


## This much of a turn on the spot is left (TurnTo says so every tick of it).
func turning(left: float) -> void:
	_turn_left = left
	_turn_tick = Engine.get_physics_frames()


func is_turning() -> bool:
	return Engine.get_physics_frames() - _turn_tick < 3


func _physics_process(_delta: float) -> void:
	var p := get_parent() as CharacterBody3D
	if p == null:
		return
	_watch += 1
	# Resting: looked after every tick, so a quick turn of the head meets nobody asleep.
	if resting or _watch % 5 == 0:
		var who := p as Adventurer
		if who and who._is_npc:
			_unseen = _unseen + 1 if who.is_calm() and not could_be_seen() else 0
			rest(_unseen > 1)
	if resting:
		return
	var t := p.global_transform
	# A teleport (travel, respawn) snaps instead of streaking across the map.
	_tick_prev = t if _ticks == 0 or t.origin.distance_to(_tick_cur.origin) > 4.0 else _tick_cur
	_tick_cur = t
	_ticks += 1


func _follow_smoothly() -> void:
	var p := get_parent() as CharacterBody3D
	if p == null or _ticks < 2:
		return
	var now := p.global_transform
	if not now.is_equal_approx(_tick_cur):
		# Moved outside a physics tick (placed by code): show it there.
		_tick_prev = now
		_tick_cur = now
	var seat := Vector4(tall, seat_height, seat_pitch, seat_roll)
	if vault == null and _tick_prev == _tick_cur and transform == _put and seat == _put_seat and seat_shift == _put_shift:
		return      # standing still, and already there
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	transform = now.affine_inverse() * _tick_prev.interpolate_with(_tick_cur, f) * Transform3D(Basis.from_scale(Vector3.ONE * tall), Vector3.ZERO)
	position.y += seat_height
	if seat_shift != Vector3.ZERO:
		position += transform.basis.orthonormalized() * seat_shift
	if seat_pitch != 0.0 or seat_roll != 0.0:
		# Lean about the hips, so the rider stays on the saddle.
		var piv := Vector3(0, float(_d.get("hip_y", 0.95)), 0)
		var B := transform.basis
		var R := Basis.from_euler(Vector3(seat_pitch, 0.0, seat_roll))
		transform = Transform3D(B * R, transform.origin + B * piv - B * R * piv)
	_put_seat = seat
	_put_shift = seat_shift
	_put = transform if _tick_prev == _tick_cur else Transform3D()
	if vault:
		global_transform = vault.place(global_transform)
		_put = Transform3D()


## Placed somewhere else in this very tick, and nothing to be drawn in between.
func placed() -> void:
	_tick_cur = (get_parent() as Node3D).global_transform
	_tick_prev = _tick_cur


## Feet on the ground after a drop (0..1): the knees give.
func lands(how_hard: float) -> void:
	_land = maxf(_land, how_hard)
	if _driver:
		_driver.land(how_hard * 9.0)


## In the saddle, as far as legs and clothes go.
func astride() -> bool:
	if vault:
		return vault.astride()
	return seated


## What the camera follows: the feet, without the lean of a vault.
func footing() -> Vector3:
	return vault.root if vault else global_position


## How much higher than on foot the saddle lifts the camera.
func saddle_lift() -> float:
	if vault:
		return maxf(vault.root.y - (get_parent() as Node3D).global_position.y, 0.0) * vault.seated()
	return seat_height if seated else 0.0


var _put := Transform3D()         # where _follow_smoothly left somebody who stands still
var _put_seat := Vector4.ZERO
var _put_shift := Vector3.ZERO


## Animation level of detail. Every townsperson's body is posed in script
## each frame, which was most of the outpost's frame time. Bodies far from
## the camera or off screen are posed every few frames instead (with the
## time they missed, so they keep the same pace); the local player and anyone
## close and on screen still update every frame. Position stays smooth
## every frame either way (_follow_smoothly). PoseDriver follows anim_frame.
var anim_frame := true
## A dead body that has come to rest: posed once a second, in case somebody undresses it (PoseDriver).
var lain := false:
	set(v):
		if lain and not v:
			_anim_wait = 0
		lain = v
var _anim_wait := 0
var _anim_acc := 0.0
var _anim_every := 1
var _is_local := -1
var _offscreen := false


## Out of the picture and not near, nobody sees a body move: it rests whole, with
## its clothes, hair, face and what it carries (_physics_process looks after
## this, and wakes it before it can come into view). Legs and mind go on.
const REST_FROM := 8.0
var resting := false
var _unseen := 0               # looks in a row that found nobody could see them
var _catch_up := false         # just woken: straight into the pose of the moment
## Photo mode stops the world and lets the camera loose: nobody may be caught asleep.
static var all_awake := false
var _watch := randi() % 5


var _taken_out: Array = []


## Nobody resting is in the picture, and neither is their shadow (could_be_seen): the renderer needn't
## know of them. It bent and shaded them for the sun's wide outer rings all the same. Said to the renderer
## only, so what a node is set to (a hidden hat, somebody gone indoors) stays as it is.
func _take_out(on: bool) -> void:
	if on:
		_taken_out = (get_parent().find_children("*", "GeometryInstance3D", true, false))
	for g: Variant in _taken_out:
		if is_instance_valid(g):
			RenderingServer.instance_set_visible(g.get_instance(), not on and g.is_visible_in_tree())
	if not on:
		_taken_out.clear()


func rest(on: bool) -> void:
	if on == resting:
		return
	resting = on
	var with: Array[Node] = [self]
	with.append_array(find_children("*", "PeopleSkeleton", true, false))
	for child in ["VrmBody", "VrmHair", "ClothDriver", "PoseDriver", "../Combatant", "../Equipment"]:
		var n := get_node_or_null(child)
		if n:
			with.append(n)
	for n in with:
		n.set_process(not on)
	_take_out(on)
	if on:
		anim_frame = false
		_offscreen = true
		for sim: Node in find_children("*", "SpringBoneSimulator3D", true, false):
			(sim as SpringBoneSimulator3D).active = false
		return
	_anim_wait = 0
	_anim_acc = 0.0
	_ticks = 0
	_catch_up = true
	anim_frame = true         # whoever moves their hands (TownWork) does so before the pose is made
	_yaw = global_rotation.y
	if _driver:
		_driver._skipped = 0.0
		_driver.at_once = true
	var worn := get_node_or_null("VrmBody")
	if worn:
		worn._far_check = 0
	if get_parent() is Adventurer:
		get_parent()._lod = 1
	var cloth := get_node_or_null("ClothDriver")
	if cloth:
		cloth.settle()


## Whether this body, or the shadow it throws, could be in the picture: with a
## good margin, as people in the picture are asked only a few times a second.
func could_be_seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or all_awake:
		return true
	var into := cam.global_transform.affine_inverse()
	var at := into * (get_parent() as Node3D).global_position
	if at.length_squared() < REST_FROM * REST_FROM:
		return true
	var size := get_viewport().get_visible_rect().size
	var high := tan(deg_to_rad(cam.fov) * 0.5) * 1.25
	var wide := high * size.x / maxf(size.y, 1.0)
	if at.z < 0.0 and absf(at.x) < -at.z * wide + 6.0 and absf(at.y) < -at.z * high + 6.0:
		return true
	if WorldTime.shade == Vector3.ZERO:
		return false
	# The shadow lies on a line from the feet; is any stretch of it inside all five sides?
	var way := into.basis * (WorldTime.shade * SHADE_HEIGHT).limit_length(SHADE_FAR)
	var from := 0.0
	var to := 1.0
	for side: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0, -wide), Vector3(-1, 0, -wide), Vector3(0, 1, -high), Vector3(0, -1, -high)]:
		var here := at.dot(side) + (0.0 if side.x == 0.0 and side.y == 0.0 else 6.0)
		var change := way.dot(side)
		if here < 0.0 and change <= 0.0 or here < 0.0 and here + change < 0.0:
			return false
		if here < 0.0:
			from = maxf(from, -here / change)
		elif here + change < 0.0:
			to = minf(to, -here / change)
	return from <= to


const SHADE_HEIGHT := 3.5      # a tall person with a hat, on a step above the street
const SHADE_FAR := 40.0


func _anim_interval() -> int:
	if _is_local < 0:
		var p := get_parent()
		_is_local = 1 if p and p.has_node("PlayerController") else 0
	_offscreen = false
	if _is_local == 1 or not is_inside_tree():
		return 1
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1
	var at := global_position + Vector3(0, 1.0, 0)
	var d2 := cam.global_position.distance_squared_to(at)
	var who := get_parent() as Adventurer
	if who:
		who.size_name(sqrt(d2))
	if lain:
		return 60
	if d2 < 36.0:
		return 1
	_offscreen = not cam.is_position_in_frustum(at)
	if _offscreen:
		return 3 if d2 < 900.0 else 8
	# Breathing and looking about, no more: seen from 6 m that is slower than somebody
	# walking at 15 m. Hands at quiet work are from 9 m on; a hammer is not.
	var calm := _speed < 0.1 and who != null and who.is_calm() and (_driver == null or _driver._seq == "")
	var works := calm and who.has_meta(&"planted")
	if works:
		calm = false
	if d2 < 400.0:
		if works and (_driver == null or _driver._rate < 10.0):
			return 2 if d2 > 81.0 else 1
		return 1 if d2 < 225.0 and not calm else 2
	if d2 < 1600.0:
		return 3 if calm else 2
	if d2 < 4900.0:
		return 3
	return 6


func _process(delta: float) -> void:
	if vault:
		vault.step(delta)
	_anim_acc += delta
	_anim_wait -= 1
	if _anim_wait > 0:
		anim_frame = false
		if not _offscreen:   # off screen nobody sees the in-between smoothing
			_follow_smoothly()
		return
	_follow_smoothly()
	_anim_every = _anim_interval()
	# Spread throttled bodies over different frames instead of all at once.
	_anim_wait = _anim_every if _anim_every == 1 else _anim_every + (get_instance_id() % 2)
	anim_frame = true
	delta = _anim_acc
	_anim_acc = 0.0
	if not _built or not animate:
		return
	delta = 0.25 if _catch_up else minf(delta, 0.05 * _anim_every)
	_catch_up = false
	_t += delta
	var p := get_parent()
	var vel := Vector3.ZERO
	var on_floor := true
	if p is CharacterBody3D:
		vel = (p as CharacterBody3D).velocity
		on_floor = (p as CharacterBody3D).is_on_floor() or p.has_meta(&"planted")   # planted: seated or at work, moved by nothing
	elif p and "velocity" in p:
		vel = p.velocity
	# Brief losses of floor contact (bumps, steps, slope edges) are not a jump:
	# only count as airborne after a moment, or straight away when rising.
	if on_floor:
		_off_floor = 0.0
	else:
		_off_floor += delta
		if _off_floor < 0.15 and vel.y < 1.0:
			on_floor = true
			vel.y = 0.0
	var stepping := p is Adventurer and (p as Adventurer).is_stepping()
	if stepping:      # one foot up on the ledge, the other pushing off
		if _step <= 0.0:
			_step_foot = -1.0 if sin(_phase) > 0.0 else 1.0
			_step_high = smoothstep(0.45, 0.9, (p as Adventurer).step_left())
		_step_up = (p as Adventurer).step_left() / tall
		on_floor = true
		vel.y = 0.0
		if Vector2(vel.x, vel.z).length() < 1.3:
			vel = -global_basis.z.normalized() * 1.3
	_step = move_toward(_step, 1.0 if stepping else 0.0, delta * (7.0 if stepping else 4.0))
	_climb = move_toward(_climb, 1.0 if p is Adventurer and (p as Adventurer).is_scrambling() else 0.0, delta * 3.0)
	var in_water: bool = p != null and "swimming" in p and p.swimming
	if in_water:   # _pose_swim does the moving, no fall pose
		on_floor = true
		vel.y = 0.0
	var mounting := vault != null and vault.up
	if seated or vault:   # the mount does the walking, or the steps are only drawn
		vel = vault.vel if mounting else Vector3.ZERO
		on_floor = true
	var in_saddle := seated and not (mounting and vault.on_foot())
	var basis := global_basis.orthonormalized()
	var lv := basis.inverse() * Vector3(vel.x, 0.0, vel.z)   # x right, -z forward

	# Smoothed drivers -------------------------------------------------------
	var hs := Vector2(vel.x, vel.z).length()
	_speed = lerpf(_speed, hs, 1.0 - exp(-10.0 * delta))
	var yaw := global_rotation.y
	var dyaw := wrapf(yaw - _yaw, -PI, PI) / maxf(delta, 0.001)
	_yaw = yaw
	_yaw_rate = lerpf(_yaw_rate, clampf(dyaw, -8.0, 8.0), 1.0 - exp(-6.0 * delta))
	var fwd_speed := -lv.z
	_accel = lerpf(_accel, clampf((fwd_speed - _prev_fwd_speed) / maxf(delta, 0.001), -30.0, 30.0), 1.0 - exp(-5.0 * delta))
	_prev_fwd_speed = fwd_speed

	_air = lerpf(_air, 0.0 if on_floor else 1.0, 1.0 - exp(-12.0 * delta))
	if on_floor and not _was_on_floor:
		var impact := -_vy
		_land = clampf((impact - 1.5) / 10.0, 0.15, 1.0)
		if _driver:
			_driver.land(impact)
	if not on_floor and _was_on_floor and vel.y > 0.5:
		_takeoff = 1.0
	_was_on_floor = on_floor
	_vy = vel.y
	_land = move_toward(_land, 0.0, delta * 2.6)
	_takeoff = move_toward(_takeoff, 0.0, delta * 5.0)

	var g := 1.0 - _air
	var moving := clampf(_speed / 0.6, 0.0, 1.0) * g
	# Anything past a brisk walk is a jog: nobody walks at 5 m/s.
	_run = lerpf(_run, smoothstep(2.4, 3.8, hs), 1.0 - exp(-4.0 * delta))
	var r := _run

	# Travel direction relative to facing: the hips turn toward it (up to ~50
	# degrees) and the chest turns back, so strafing and backpedalling step
	# the right way instead of moonwalking.
	var travel := atan2(lv.x, -lv.z) if hs > 0.3 else 0.0
	var back_goal := 1.0 if absf(travel) > 1.95 and hs > 0.3 else 0.0
	_backward = lerpf(_backward, back_goal, 1.0 - exp(-8.0 * delta))
	var leg_dir := travel
	if back_goal > 0.5:
		leg_dir = wrapf(travel - PI, -PI, PI)
	var hip_goal := -clampf(leg_dir, -0.9, 0.9) * 0.85 * moving
	_hip_yaw = lerp_angle(_hip_yaw, hip_goal, 1.0 - exp(-9.0 * delta))

	# Stride: amplitude grows with speed. Cadence is a human one (steps per
	# second): ~2 walking, ~2.9 jogging, ~3.2 sprinting. A walk takes the
	# no-skate cadence when that is slower (planted feet move at ground
	# speed); a run covers the rest of each stride in the air, like people do.
	var leg_len: float = (_d.thigh[0] as float) + (_d.shin[0] as float)
	var amp := clampf(0.2 + 0.062 * _speed, 0.0, 0.78) * (1.0 - 0.25 * _backward)
	var step_len := maxf(2.0 * leg_len * sin(amp), 0.15)
	var human_steps := lerpf(1.55 + 0.25 * _speed, 2.5 + 0.075 * _speed, r)
	human_steps = clampf(human_steps, 1.5, 3.3)
	var steps := lerpf(minf(_speed / step_len, human_steps), human_steps, r)
	steps *= 1.0 - 0.15 * _backward   # backpedalling is shorter and slower
	var cadence := PI * steps * clampf(_speed / 0.4, 0.0, 1.0)   # radians of phase per second
	var dir_sign := -1.0 if _backward > 0.5 else 1.0
	_phase = fmod(_phase + delta * cadence * dir_sign * g, TAU * 64.0)
	amp *= moving

	# Turning on the spot (TurnTo): the head goes first, and on a wide turn the feet step.
	var turns := is_turning()
	_turn_head = move_toward(_turn_head, lerpf(_turn_head, clampf(_turn_left, -1.0, 1.0) if turns else 0.0, 1.0 - exp(-12.0 * delta)), 4.4 * delta)
	_turn_step = move_toward(_turn_step, clampf(absf(turn_speed) * 0.4, 0.0, 1.0) if turns and turn_steps else 0.0, delta * 9.0)
	_phase += delta * PI * 2.6 * _turn_step * (1.0 - moving)
	var tread := 0.44 * _turn_step * (1.0 - moving)

	# Idle life: breathing, weight shifting, looking around.
	var bear: Dictionary = BEARING.get(class_id, BEARING["shadow"])
	if age > 50.0:
		bear = bear.duplicate()
		var stoop := float(features.get("stoop", smoothstep(50.0, 85.0, age)))
		# forward is minus: the back bends, the head comes up to look ahead
		bear.spine = float(bear.spine) - stoop * 0.14
		bear.chest = float(bear.chest) - stoop * 0.08
		bear.head = float(bear.head) + stoop * 0.12
		bear.sway = float(bear.sway) * (1.0 - stoop * 0.5)
	var breathe := sin(_t * float(bear.breath))
	var still := 1.0 - clampf(_speed / 1.2, 0.0, 1.0)
	still *= g
	_shift_t -= delta
	if _shift_t <= 0.0:
		_shift_t = randf_range(3.5, 7.5)
		_shift_goal = [-1.0, 1.0, 0.0, -0.6, 0.6].pick_random()
	_shift = lerpf(_shift, _shift_goal * still, 1.0 - exp(-1.6 * delta))
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(2.0, 5.0)
		_look_goal = randf_range(-0.45, 0.45) if randf() < 0.6 else 0.0
	_look_yaw = lerpf(_look_yaw, _look_goal * still, 1.0 - exp(-2.5 * delta))
	var sway := float(bear.sway)

	# Legs ----------------------------------------------------------------------
	_duck = lerpf(_duck, _duck_to if Time.get_ticks_msec() < _duck_msec and not seated else 0.0, 1.0 - exp(-9.0 * delta))
	var low := _duck / tall * 0.5 if _duck > 0.004 else 0.0      # half of it from the knees, half from the back
	var bent := acos(1.0 - low / leg_len)
	var bow := acos(1.0 - low / 0.5)
	var legs := {}
	var deficit := 9.0
	var bare := 9.0          # the same without crouching, landing and the like
	# Running (RunGait), coming in over the walk. `hard`: 0 a jog, 1 a sprint.
	var runs := r * smoothstep(0.8, 2.4, _speed) * moving
	var hard := smoothstep(4.0, 8.5, _speed)
	var skirt := full_skirt()
	var knees := 0.0 if skirt else hard      # in a long skirt nobody throws their knees up
	var ground_pass := clampf(_speed * RunGait.down(knees) * 2.0 / maxf(steps, 0.5) / (leg_len * tall), 0.3, 0.75 if skirt else 1.12)
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ph := _phase + (0.0 if side < 0 else PI)
		var sn := sin(ph)
		var cs := cos(ph)
		var swing := maxf(0.0, cos(ph - 0.35))      # leg travelling forward
		var stance := maxf(0.0, -cs)                 # leg carrying weight
		var thigh := amp * sn
		var knee := -swing * amp * 1.25 - stance * amp * 0.12
		# Feet stay flat while planted, push off at the end, lift the toe in swing.
		var toe_off := maxf(0.0, -sn) * maxf(0.0, cs + 0.6) * amp * 0.9
		var ankle := -(thigh + knee) * (0.85 * stance + 0.4 * (1.0 - stance)) - toe_off + swing * amp * 0.25
		if runs > 0.0:
			var got: Vector3 = RunGait.leg(fposmod((ph - RunGait.TOUCH) / TAU, 1.0), knees, ground_pass, _d.thigh[0], _d.shin[0])
			if skirt and got.x > 0.5:
				got.x = 0.5 + (got.x - 0.5) * 0.3
			thigh = lerpf(thigh, got.x, runs)
			knee = lerpf(knee, got.y, runs)
			ankle = lerpf(ankle, clampf(got.z - got.x - got.y, -0.95, 0.5), runs)
		bare = minf(bare, leg_len - _d.thigh[0] * cos(thigh) - _d.shin[0] * cos(thigh + knee))

		# Idle stance: one leg takes the weight, the other relaxes.
		var relaxed := maxf(0.0, _shift * -side)   # 1 when this leg is the free one
		thigh += still * (0.02 + relaxed * 0.06)
		knee += still * -(0.05 + relaxed * 0.16)
		var splay := still * side * (0.025 + relaxed * 0.015)

		# In the air: lead knee tucks and the trail leg hangs back while rising,
		# both legs reach down for the ground while falling.
		var rising := clampf(_vy / 5.0, 0.0, 1.0)
		var falling := clampf(-_vy / 7.0, 0.0, 1.0)
		var lead := 1.0 if side < 0 else 0.0
		var air_thigh := lerpf(lerpf(-0.2, 0.95, lead), lerpf(0.05, 0.4, lead), falling)
		var air_knee := lerpf(lerpf(-0.55, -1.35, lead), lerpf(-0.25, -0.55, lead), falling)
		thigh = lerpf(thigh, air_thigh, _air)
		knee = lerpf(knee, air_knee, _air)
		ankle = lerpf(ankle, lerpf(-0.35, 0.15, falling), _air)
		thigh += tread * swing
		knee -= tread * swing * 2.0
		ankle += tread * swing
		if _step > 0.0:
			var w := smoothstep(0.0, 1.0, _step)
			var up := clampf(_step_up / 0.55, 0.0, 1.0) if side == _step_foot else 0.0
			thigh = lerpf(thigh, lerpf(0.05, 1.75, up) if side == _step_foot else -0.12, w)
			knee = lerpf(knee, lerpf(-0.12, -1.85, up) if side == _step_foot else -0.18, w)
			ankle = lerpf(ankle, 0.1 * up if side == _step_foot else -0.3, w)
		thigh += _climb * 0.45
		knee -= _climb * 0.5
		# Landing: both knees absorb.
		thigh += _land * 0.55
		knee -= _land * 1.0
		ankle += _land * 0.35
		thigh += bent
		knee -= bent * 2.0
		ankle += bent

		legs["thigh_" + s] = Vector3(thigh, 0, splay)
		legs["knee_" + s] = Vector3(knee, 0, 0)
		legs["ankle_" + s] = Vector3(ankle, 0, -splay * 0.5)
		# How far above the ground this foot is with straight hips.
		var l1: float = _d.thigh[0]
		var l2: float = _d.shin[0]
		var short := (l1 + l2) - (l1 * cos(thigh) + l2 * cos(thigh + knee))
		deficit = minf(deficit, short)

	if in_saddle:
		# Astride: thighs forward and apart over the barrel, shins down the flanks.
		for side: float in [-1.0, 1.0]:
			var s := "l" if side < 0 else "r"
			legs["thigh_" + s] = Vector3(1.2, 0, side * 0.42)
			legs["knee_" + s] = Vector3(-1.35, 0, 0)
			legs["ankle_" + s] = Vector3(0.3, 0, 0)
		if rides:
			rides.pose_legs(legs, _d, tall)
		deficit = 0.0
		bare = 0.0
		runs = 0.0

	# Hips and torso ----------------------------------------------------------------
	var hips: Node3D = _bones["hips"]
	var upright := g * (1.0 - _step)
	var drop := deficit * upright
	# Round off the bob: a softer rise and fall around the running average
	# (people level their head with their knees), and no corners.
	_drop_avg = lerpf(_drop_avg, drop, 1.0 - exp(-2.0 * delta))
	drop = _drop_avg + (drop - _drop_avg) * 0.9
	if runs > 0.0:      # a runner's hips have a curve of their own, and the legs reach the ground from it
		drop = lerpf(drop, (RunGait.drop(fposmod((_phase - RunGait.TOUCH) / TAU, 1.0), knees) * leg_len + maxf(deficit - bare, 0.0)) * upright, runs)
	_drop_s = lerpf(_drop_s, drop, 1.0 - exp(-lerpf(40.0, 90.0, runs) * delta))
	for k in legs:
		_pose_bone(k, legs[k])
	drop = _drop_s + still * 0.01 * absf(_shift)
	hips.position = Vector3(_shift * 0.028 * still, _d.hip_y - drop + breathe * 0.003 * still, 0)
	var pelvis_roll := sin(_phase) * 0.06 * amp
	var bank := clampf(_yaw_rate * _speed * 0.022, -0.32, 0.32) * g
	var stride_yaw := -sin(_phase) * lerpf(0.22, 0.34, runs) * amp
	hips.rotation = Vector3(0, _hip_yaw + stride_yaw, pelvis_roll + bank * 0.6 + _shift * 0.045 * still)
	var lean := -0.04 * moving - lerpf(0.24, 0.35, hard) * runs - clampf(_accel * 0.012, -0.15, 0.2) * g
	lean += float(bear.spine) * (1.0 - r)
	lean += _air * (0.06 - clampf(-_vy / 8.0, 0.0, 1.0) * 0.12) - _land * 0.35 + _takeoff * 0.15
	lean -= bow + _climb * 0.5
	lean -= _step * (0.12 + 0.3 * _step_high) * clampf(_step_up / 0.4, 0.0, 1.0)
	var sway_z := sin(_t * 0.7) * 0.012 * sway * still
	_pose_bone("spine", Vector3(lean, -_hip_yaw * 0.6 + sin(_phase) * 0.1 * amp, sway_z + bank * 0.3 - _shift * 0.03 * still))
	var chest_twist := -_hip_yaw * 0.35 + sin(_phase) * lerpf(0.18, 0.44, runs) * amp + _turn_head * 0.2
	_pose_bone("chest", Vector3(breathe * 0.014 + float(bear.chest), chest_twist, 0))
	_pose_bone("neck", Vector3.ZERO)
	var head_pitch := -lean * lerpf(0.55, 0.8, runs) + float(bear.head) + sin(_t * 0.6) * 0.025 * still + _land * 0.25
	_pose_bone("head", Vector3(head_pitch, _look_yaw * (1.0 - absf(_turn_head)) + _turn_head * 0.96 - chest_twist * lerpf(0.8, 0.9, runs) - sin(_phase) * 0.06 * amp, -bank * 0.4))

	# Arms ---------------------------------------------------------------------------
	var arm_ph := _phase - 0.3   # arms trail the legs a touch
	# Carrying a drawn weapon: that arm swings less, elbow bent, held a little out.
	var armed := 0.0
	var eq := p.get_node_or_null("Equipment") if p else null
	if eq and eq.has_method("is_drawn") and eq.is_drawn() and eq.has_method("get_weapon_node") and eq.get_weapon_node("main_hand"):
		armed = 1.0
	var arm_amp := amp * 0.55
	var spread := float(bear.spread) + (0.2 if skirt else 0.0)
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ph := arm_ph + (PI if side < 0 else 0.0)   # opposite to the same-side leg
		var sn := sin(ph)
		var fwd := maxf(0.0, sn)
		var sx := sn * arm_amp + breathe * 0.02 * still
		var sz := (0.09 + spread + 0.04 * moving + 0.08 * r) * side
		var ex := 0.12 + 0.22 * moving + fwd * arm_amp * 0.5
		var sy := 0.0
		if runs > 0.0:      # elbows bent and driven back, hands up in front of the chest in turn
			var a: Vector4 = RunGait.arm(sn, hard)
			sx = lerpf(sx, a.x, runs)
			sy = a.y * side * runs
			sz = lerpf(sz, (a.z + spread) * side, runs)
			ex = lerpf(ex, a.w, runs)
		# In the air: arms rise and open for balance.
		var rising := clampf(_vy / 5.0, 0.0, 1.0)
		sx = lerpf(sx, 0.15 + rising * 0.35 - 0.2 * lead_arm(side), _air)
		sz = lerpf(sz, (0.75 + 0.25 * rising) * side, _air)
		ex = lerpf(ex, 0.35 + 0.3 * rising, _air)
		if _step_high > 0.0 and _step > 0.0:      # hands on the edge, pushing down
			var w := _step * _step_high
			var reach := clampf(_step_up / 0.7, 0.0, 1.0)
			sx = lerpf(sx, lerpf(0.15, 1.05, reach), w)
			sz = lerpf(sz, 0.16 * side, w)
			ex = lerpf(ex, lerpf(0.15, 0.55, reach), w)
		if _climb > 0.0:      # hands to the slope in turn
			sx = lerpf(sx, 1.35 + sn * 0.35, _climb)
			sz = lerpf(sz, 0.2 * side, _climb)
			ex = lerpf(ex, 0.55 - sn * 0.3, _climb)
		sx += _land * 0.3
		sz += _land * 0.25 * side
		if side > 0 and armed > 0.0:
			sx = lerpf(sx * 0.5 + 0.12, -0.35 + sn * 0.28, runs)      # running, the blade stays low beside them
			sy *= 1.0 - runs
			sz += 0.1
			ex = lerpf(ex + 0.35, 0.95 + sn * 0.12, runs)
		_pose_bone("shoulder_" + s, Vector3(sx, sy, sz))
		_pose_bone("elbow_" + s, Vector3(ex, 0, 0))
		_pose_bone("hand_" + s, Vector3(-0.1 * (1.0 - runs), 0, 0.05 * side))

	if in_saddle:
		# Hands forward low on the reins; a drawn weapon keeps its arm free.
		for side: float in [-1.0, 1.0]:
			if side > 0 and armed > 0.0:
				continue
			var s := "l" if side < 0 else "r"
			_pose_bone("shoulder_" + s, Vector3(0.38, 0.34 * side, 0.12 * side))
			_pose_bone("elbow_" + s, Vector3(1.02, 0, 0))
			_pose_bone("hand_" + s, Vector3(-0.12, 0, -0.06 * side))
		if rides:
			rides.pose_body(_bones, armed > 0.0)

	_swim = move_toward(_swim, 1.0 if in_water and not seated else 0.0, delta * 2.5)
	if _swim > 0.0:
		_pose_swim(delta, smoothstep(0.0, 1.0, _swim))


## Chin to crown of a model worn as it is (DIMS without "head_tall": the women), in metres.
const MODEL_HEAD_TALL := 0.294

## The top of the head and its hair when standing straight, in metres.
func crown() -> float:
	return ((_xf[_bones["head"]] as Transform3D).origin.y + float(_d.get("head_tall", MODEL_HEAD_TALL)) + 0.035) * tall


## Bends for something `height` metres above the feet. Holds a moment: keep asking.
func duck_under(height: float) -> void:
	_duck_to = clampf(crown() + 0.03 - height, 0.0, 0.35)
	_duck_msec = Time.get_ticks_msec() + 350


var _climb := 0.0        # how much of the pose is going up a steep slope
var _step := 0.0         # how much of the pose is stepping up a ledge
var _step_up := 0.0      # how far it still is above the feet, in the body's own metres
var _step_high := 0.0    # 1: high enough to use the hands
var _step_foot := 1.0
var _swim := 0.0         # how much of the pose is swimming
var _stroke := 0.0       # 0..1 through one breaststroke
## The breaststroke at four moments: reaching, arms swept wide, hands and heels
## drawn in, the kick. Arms: shoulder x, shoulder z, elbow. Legs: thigh, splay, knee.
const STROKE_AT := [0.0, 0.4, 0.68, 0.86, 1.0]
const STROKE_ARM := [Vector3(2.75, 0.12, 0.1), Vector3(2.1, 1.05, 0.35), Vector3(1.35, 0.25, 1.9), Vector3(2.3, 0.1, 0.8), Vector3(2.75, 0.12, 0.1)]
const STROKE_LEG := [Vector3(0.0, 0.06, -0.08), Vector3(0.05, 0.08, -0.15), Vector3(0.85, 0.5, -1.7), Vector3(0.35, 0.55, -0.5), Vector3(0.0, 0.06, -0.08)]

## In deep water: upright and treading water in place, stretched out along the
## surface with the head up while moving.
func _pose_swim(delta: float, w: float) -> void:
	var go := smoothstep(0.25, 1.4, _speed)
	_stroke = fposmod(_stroke + delta * lerpf(0.55, 0.8, go), 1.0)
	var i := 0
	while _stroke > STROKE_AT[i + 1]:
		i += 1
	var k := smoothstep(0.0, 1.0, inverse_lerp(STROKE_AT[i], STROKE_AT[i + 1], _stroke))
	var arm: Vector3 = (STROKE_ARM[i] as Vector3).lerp(STROKE_ARM[i + 1], k)
	var leg: Vector3 = (STROKE_LEG[i] as Vector3).lerp(STROKE_LEG[i + 1], k)
	var hips: Node3D = _bones["hips"]
	hips.position = hips.position.lerp(Vector3(0, lerpf(_d.hip_y as float, 1.12, go) + 0.03 * sin(_stroke * TAU), 0), w)
	_blend_bone("hips", Vector3(lerpf(-0.12, -1.2, go), 0, 0), w)
	_blend_bone("spine", Vector3(0.12 * go, 0, 0), w)
	_blend_bone("chest", Vector3(0.12 * go, 0, 0), w)
	_blend_bone("neck", Vector3(0.35 * go, 0, 0), w)
	_blend_bone("head", Vector3(0.05 + 0.4 * go, _look_yaw * (1.0 - go), 0), w)
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var tread := sin(_stroke * TAU + (PI if side < 0 else 0.0))
		var scull := sin(_stroke * TAU * 2.0)
		_blend_bone("shoulder_" + s, Vector3(0.8, 0, (0.75 + 0.25 * scull) * side).lerp(Vector3(arm.x, 0, arm.y * side), go), w)
		_blend_bone("elbow_" + s, Vector3(lerpf(0.55, arm.z, go), 0, 0), w)
		_blend_bone("hand_" + s, Vector3(-0.15, 0, 0), w)
		_blend_bone("thigh_" + s, Vector3(0.55 + 0.35 * tread, 0, 0.22 * side).lerp(Vector3(leg.x, 0, leg.y * side), go), w)
		_blend_bone("knee_" + s, Vector3(lerpf(-0.8 + 0.4 * tread, leg.z, go), 0, 0), w)
		_blend_bone("ankle_" + s, Vector3(-0.6, 0, 0), w)


func _blend_bone(bone: String, rot: Vector3, w: float) -> void:
	var n: Node3D = _bones.get(bone)
	if n:
		n.rotation = n.rotation.lerp(rot, w)


static func lead_arm(side: float) -> float:
	return 1.0 if side > 0 else 0.0


func _pose_bone(bone: String, rot: Vector3) -> void:
	var n: Node3D = _bones.get(bone)
	if n:
		n.rotation = rot
