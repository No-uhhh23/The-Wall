class_name CharacterLook
extends Node3D
## The visible body of a character: one rounded humanoid shape shared by all
## five classes, dressed in the class material, class details (eyes, horns,
## sprouts...) and the class starter cloak.
##
## Put it under an Adventurer (or anything with a `velocity`) and it animates
## itself: idle breathing, walk and run cycles, a jump pose, and a cloak that
## streams back with speed. It never moves the parent, it only follows it.
##
## Equipment later: attach meshes to get_slot("head" / "chest" / "back" /
## "hand_l" / "hand_r" / "hip"), and call set_cloak_visible(false) when armour
## replaces the starter cloak.

signal rebuilt

@export_enum("shadow", "life", "metal", "water", "dragon") var class_id: String = "shadow":
	set(value):
		class_id = value
		_queue_rebuild()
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
var seated: bool = false
## Lean of the rider with the mount (radians, + leans back): wall climbs, dives.
var seat_pitch: float = 0.0

## Body proportions. Heights are in metres from the feet. Female is a
## little shorter with narrower shoulders, a narrower waist and wider hips;
## both stay abstract, rounded and faceless.
const DIMS := {
	"male": {
		"hip_y": 0.95, "spine_y": 0.05, "chest_y": 0.2,
		"pelvis": Vector3(0.165, 0.11, 0.115),
		"torso": [
			Vector4(0.485, 0.0, 0.0, 0.01), Vector4(0.475, 0.09, 0.06, 0.01),
			Vector4(0.45, 0.15, 0.09, 0.01), Vector4(0.41, 0.19, 0.11, 0.005),
			Vector4(0.34, 0.195, 0.125, 0.0), Vector4(0.24, 0.175, 0.12, -0.005),
			Vector4(0.12, 0.135, 0.1, 0.0), Vector4(0.04, 0.145, 0.105, 0.0),
			Vector4(-0.06, 0.15, 0.11, 0.0), Vector4(-0.11, 0.1, 0.08, 0.0),
			Vector4(-0.13, 0.0, 0.0, 0.0),
		],
		"shoulder": Vector3(0.19, 0.19, 0.0), "neck_y": 0.25,
		"neck": [0.075, 0.048, 0.044], "head": Vector4(0.1, 0.125, 0.115, 0.11),
		"upper_arm": [0.29, 0.056, 0.044], "forearm": [0.26, 0.045, 0.034],
		"hand": Vector3(0.042, 0.072, 0.03),
		"leg_x": 0.095, "thigh": [0.42, 0.085, 0.058], "shin": [0.42, 0.058, 0.04],
		"foot": Vector3(0.05, 0.04, 0.115),
	},
	"female": {
		"hip_y": 0.93, "spine_y": 0.05, "chest_y": 0.19,
		"pelvis": Vector3(0.185, 0.11, 0.12),
		"torso": [
			Vector4(0.465, 0.0, 0.0, 0.01), Vector4(0.455, 0.08, 0.055, 0.01),
			Vector4(0.43, 0.13, 0.085, 0.01), Vector4(0.38, 0.165, 0.1, 0.003),
			Vector4(0.3, 0.16, 0.115, -0.008), Vector4(0.22, 0.15, 0.115, -0.012),
			Vector4(0.12, 0.115, 0.09, 0.0), Vector4(0.04, 0.15, 0.105, 0.0),
			Vector4(-0.06, 0.175, 0.12, 0.0), Vector4(-0.11, 0.12, 0.09, 0.0),
			Vector4(-0.13, 0.0, 0.0, 0.0),
		],
		"shoulder": Vector3(0.165, 0.17, 0.0), "neck_y": 0.235,
		"neck": [0.08, 0.042, 0.038], "head": Vector4(0.094, 0.12, 0.11, 0.11),
		"upper_arm": [0.27, 0.049, 0.039], "forearm": [0.245, 0.04, 0.03],
		"hand": Vector3(0.038, 0.066, 0.027),
		"leg_x": 0.1, "thigh": [0.41, 0.09, 0.056], "shin": [0.4, 0.055, 0.037],
		"foot": Vector3(0.046, 0.038, 0.105),
	},
}

static var _mesh_cache: Dictionary = {}

var _dirty := false
var _built := false
var _parts: Array[MeshInstance3D] = []
var _bones: Dictionary = {}   # name -> Node3D pivot
var _xf: Dictionary = {}      # Node3D -> rest Transform3D in body space
var _cloak: Node3D
var _cloak_mats: Array[ShaderMaterial] = []
var _d: Dictionary

# Animation state
var _phase := 0.0
var _speed := 0.0
var _air := 0.0
var _land := 0.0
var _was_on_floor := true
var _t := 0.0


func _ready() -> void:
	_t = randf() * 10.0
	rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _dirty:
		return
	_dirty = true
	rebuild.call_deferred()


## Tears down and rebuilds the whole look from class_id and sex.
func rebuild() -> void:
	_dirty = false
	for c in get_children():
		if c.has_meta("look_part"):
			remove_child(c)
			c.queue_free()
	_parts.clear()
	_bones.clear()
	_xf.clear()
	_cloak = null
	_cloak_mats.clear()
	if not ClassCatalog.is_valid(class_id):
		class_id = "shadow"
	_d = DIMS.get(sex, DIMS["male"])
	_build_body()
	_build_class_details()
	_cloak = CloakBuilder.build(self, class_id, sex)
	_cloak.visible = show_cloak
	_built = true
	rebuilt.emit()


func get_slot(slot_name: String) -> Node3D:
	return _bones.get(slot_name)


func set_cloak_visible(value: bool) -> void:
	show_cloak = value


## Cloak materials register here so the animation can drive their sway.
func register_cloak_material(mat: ShaderMaterial) -> void:
	_cloak_mats.append(mat)


func get_cloak() -> Node3D:
	return _cloak


# --- building --------------------------------------------------------------

func _build_body() -> void:
	var d := _d
	var body_mat := CharacterMaterials.body(class_id)
	var root := Node3D.new()
	root.name = "Rig"
	root.set_meta("look_part", true)
	add_child(root)
	_xf[root] = Transform3D.IDENTITY

	var hips := _bone("hips", root, Vector3(0, d.hip_y, 0))
	var pelvis: Vector3 = d.pelvis
	_part("pelvis", hips, CharacterMeshes.ellipsoid_rings(0.02, pelvis.x, pelvis.y, pelvis.z, 12), body_mat)
	var spine := _bone("spine", hips, Vector3(0, d.spine_y, 0))
	_part("torso", spine, CharacterMeshes.smooth_rings(d.torso, 3), body_mat, 28)
	var chest := _bone("chest", spine, Vector3(0, d.chest_y, 0))
	_bones["back"] = chest

	var neck := _bone("neck", chest, Vector3(0, d.neck_y, 0))
	var nk: Array = d.neck
	var head := _bone("head", neck, Vector3(0, nk[0], 0))
	# The neck hangs from the head down into the shoulders.
	_part("neck", head, CharacterMeshes.limb_rings(nk[0] + 0.03, nk[2], nk[1]), body_mat, 16)
	var hd: Vector4 = d.head
	# Egg-shaped head: rounder skull, narrower jaw, nudged forward a touch.
	_part("head", head, CharacterMeshes.ellipsoid_rings(hd.w, hd.x, hd.y, hd.z, 16, 0.22, -0.008), body_mat, 24)

	for side in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var sh: Vector3 = d.shoulder
		var shoulder := _bone("shoulder_" + s, chest, Vector3(sh.x * side, sh.y, 0), Vector3(0, 0, 0.09 * side))
		var ua: Array = d.upper_arm
		_part("upper_arm_" + s, shoulder, CharacterMeshes.limb_rings(ua[0], ua[1], ua[2], 0.95), body_mat)
		var elbow := _bone("elbow_" + s, shoulder, Vector3(0, -ua[0], 0))
		var fa: Array = d.forearm
		_part("forearm_" + s, elbow, CharacterMeshes.limb_rings(fa[0], fa[1], fa[2], 0.9), body_mat)
		var wrist := _bone("hand_" + s, elbow, Vector3(0, -fa[0], 0))
		var hn: Vector3 = d.hand
		_part("hand_" + s, wrist, CharacterMeshes.ellipsoid_rings(-hn.y * 0.85, hn.x, hn.y, hn.z, 10, 0.15), body_mat, 14)

		var hip := _bone("thigh_" + s, hips, Vector3(d.leg_x * side, -0.04, 0))
		var th: Array = d.thigh
		_part("thigh_" + s, hip, CharacterMeshes.limb_rings(th[0], th[1], th[2], 0.95), body_mat)
		var knee := _bone("knee_" + s, hip, Vector3(0, -th[0], 0))
		var sn: Array = d.shin
		_part("shin_" + s, knee, CharacterMeshes.limb_rings(sn[0], sn[1], sn[2], 0.95), body_mat)
		var ankle := _bone("ankle_" + s, knee, Vector3(0, -sn[0], 0))
		var ft: Vector3 = d.foot
		var foot_mi := _part("foot_" + s, ankle, CharacterMeshes.ellipsoid_rings(0.0, ft.x, ft.y, ft.z, 10, 0.0, 0.0), body_mat, 14)
		foot_mi.position = Vector3(0, -0.032, -0.045)
		_bones["foot_" + s] = ankle
	_bones["hip"] = hips


func _bone(bone_name: String, parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = bone_name.to_pascal_case()
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	_xf[n] = (_xf[parent] as Transform3D) * n.transform
	_bones[bone_name] = n
	return n


func _part(part_name: String, parent: Node3D, rings: Array, mat: Material, segments := 18) -> MeshInstance3D:
	var key := "%s/%s" % [sex, part_name]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.lathe(rings, segments, _xf[parent])
	var mi := MeshInstance3D.new()
	mi.name = part_name.to_pascal_case()
	mi.mesh = _mesh_cache[key]
	mi.material_override = mat
	parent.add_child(mi)
	_parts.append(mi)
	return mi


## Small class touches that make each silhouette distinct.
func _build_class_details() -> void:
	var head: Node3D = _bones["head"]
	var hd: Vector4 = _d.head
	var eye_mat := CharacterMaterials.eyes(class_id)
	var eye_y := hd.w + 0.005
	var eye_z := -hd.z - 0.01
	match class_id:
		"metal":
			# A single visor slit instead of eyes.
			var visor := _simple(head, _sphere(0.5), eye_mat, Vector3(0, eye_y, eye_z - 0.004), Vector3(0.075, 0.009, 0.02))
			visor.rotation.x = -0.15
			# Crest ridge over the skull.
			var crest := _simple(head, _sphere(0.5), CharacterMaterials.body("metal"),
					Vector3(0, hd.w + hd.y * 0.55, 0.0), Vector3(0.022, 0.11, 0.2))
			crest.rotation.x = 0.35
		"dragon":
			for side in [-1.0, 1.0]:
				_simple(head, _sphere(0.5), eye_mat, Vector3(0.036 * side, eye_y, eye_z), Vector3(0.012, 0.03, 0.012))
				# Horns sweep back from the brow.
				var horn_mat := CharacterMaterials.toon("dragon_horn", Color(0.2, 0.12, 0.1),
						{"specular_strength": 1.0, "specular_glossiness": 60.0, "rim_strength": 0.5, "outline": true})
				var horn := _limb_mesh(head, 0.17, 0.022, 0.004, horn_mat,
						Vector3(0.045 * side, hd.w + hd.y * 0.55, -0.02), Vector3(-2.1, 0.0, -0.35 * side))
				var tip := _limb_mesh(horn, 0.08, 0.008, 0.002, horn_mat, Vector3(0, -0.16, 0), Vector3(0.6, 0, 0))
				tip.name = "HornTip"
		"life":
			for side in [-1.0, 1.0]:
				_simple(head, _sphere(0.5), eye_mat, Vector3(0.036 * side, eye_y, eye_z), Vector3(0.02, 0.014, 0.01))
			# Two leaf sprouts growing from the crown.
			var leaf_mat := CharacterMaterials.leaf(Color(0.3, 0.6, 0.15), Color(0.7, 0.85, 0.25))
			for i in 3:
				var leaf := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(0.07, 0.13)
				q.center_offset = Vector3(0, 0.065, 0)
				leaf.mesh = q
				leaf.material_override = leaf_mat
				leaf.position = Vector3(0.0, hd.w + hd.y * 0.95, 0.01)
				leaf.rotation = Vector3(-0.15 - 0.2 * i, (i - 1) * 1.2, (i - 1) * 0.55)
				head.add_child(leaf)
		"water":
			for side in [-1.0, 1.0]:
				_simple(head, _sphere(0.5), eye_mat, Vector3(0.036 * side, eye_y, eye_z), Vector3(0.017, 0.017, 0.008))
		_:
			for side in [-1.0, 1.0]:
				_simple(head, _sphere(0.5), eye_mat, Vector3(0.036 * side, eye_y, eye_z), Vector3(0.02, 0.011, 0.01))


func _sphere(radius: float) -> SphereMesh:
	var key := "sphere_%s" % radius
	if not _mesh_cache.has(key):
		var s := SphereMesh.new()
		s.radius = radius
		s.height = radius * 2.0
		s.radial_segments = 16
		s.rings = 8
		_mesh_cache[key] = s
	return _mesh_cache[key]


## A unit sphere stretched by `size` (full extents).
func _simple(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A tapered rounded spike/limb hanging along -Y from pos, rotated by rot.
func _limb_mesh(parent: Node3D, length: float, r_top: float, r_bot: float, mat: Material,
		pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var key := "limb_%s_%s_%s" % [length, r_top, r_bot]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = CharacterMeshes.lathe(CharacterMeshes.limb_rings(length, r_top, r_bot), 12)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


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
}
const BONES := ["hips", "spine", "chest", "neck", "head", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r",
		"hand_l", "hand_r", "thigh_l", "thigh_r", "knee_l", "knee_r", "ankle_l", "ankle_r"]

var _driver: PoseDriver
var _vy := 0.0             # vertical speed last frame (for landing impact)
var _yaw := 0.0
var _yaw_rate := 0.0
var _accel := 0.0          # forward acceleration, smoothed
var _prev_fwd_speed := 0.0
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


# Bodies move in physics ticks (60 a second). On a faster screen that shows
# as a stutter, so the look is drawn between the last two ticks instead.
var _tick_prev := Transform3D.IDENTITY
var _tick_cur := Transform3D.IDENTITY
var _ticks := 0


func _physics_process(_delta: float) -> void:
	var p := get_parent() as CharacterBody3D
	if p == null:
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
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	transform = now.affine_inverse() * _tick_prev.interpolate_with(_tick_cur, f)
	position.y += seat_height
	if seat_pitch != 0.0:
		# Lean about the hips, so the rider stays on the saddle.
		var piv := Vector3(0, float(_d.get("hip_y", 0.95)), 0)
		var B := transform.basis
		var R := Basis(Vector3.RIGHT, seat_pitch)
		transform = Transform3D(B * R, transform.origin + B * piv - B * R * piv)


## Animation level of detail. Every townsperson's body is posed in script
## each frame, which was most of the outpost's frame time. Bodies far from
## the camera or off screen are posed every few frames instead (with the
## time they missed, so they keep the same pace); the local player and anyone
## close and on screen still update every frame. Position stays smooth
## every frame either way (_follow_smoothly). PoseDriver follows anim_frame.
var anim_frame := true
var _anim_wait := 0
var _anim_acc := 0.0
var _anim_every := 1
var _is_local := -1
var _offscreen := false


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
	if d2 < 36.0:
		return 1
	_offscreen = not cam.is_position_in_frustum(at)
	if _offscreen:
		return 3 if d2 < 900.0 else 8
	if d2 < 400.0:
		return 1
	if d2 < 1600.0:
		return 2
	if d2 < 4900.0:
		return 3
	return 6


func _process(delta: float) -> void:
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
	delta = minf(delta, 0.05 * _anim_every)
	_t += delta
	var p := get_parent()
	var vel := Vector3.ZERO
	var on_floor := true
	if p is CharacterBody3D:
		vel = (p as CharacterBody3D).velocity
		on_floor = (p as CharacterBody3D).is_on_floor()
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
	if p and "swimming" in p and p.swimming:   # paddle: stroke cycle, no fall pose
		on_floor = true
		vel.y = 0.0
	if seated:   # the mount does the walking
		vel = Vector3.ZERO
		on_floor = true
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
	_run = lerpf(_run, smoothstep(2.4, 4.4, hs), 1.0 - exp(-4.0 * delta))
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

	# Idle life: breathing, weight shifting, looking around.
	var bear: Dictionary = BEARING.get(class_id, BEARING["shadow"])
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
	var legs := {}
	var deficit := 9.0
	var run_drop := 0.0
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ph := _phase + (0.0 if side < 0 else PI)
		var sn := sin(ph)
		var cs := cos(ph)
		var swing := maxf(0.0, cos(ph - 0.35))      # leg travelling forward
		var stance := maxf(0.0, -cs)                 # leg carrying weight
		var thigh := amp * sn + r * 0.22 * amp * maxf(0.0, sn)
		var knee := -swing * amp * (1.25 + 1.5 * r) - stance * amp * (0.12 + 0.45 * r)
		# Feet stay flat while planted, push off at the end, lift the toe in swing.
		var toe_off := maxf(0.0, -sn) * maxf(0.0, cs + 0.6) * amp * 0.9
		var ankle := -(thigh + knee) * (0.85 * stance + 0.4 * (1.0 - stance)) - toe_off + swing * amp * 0.25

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
		# Landing: both knees absorb.
		thigh += _land * 0.55
		knee -= _land * 1.0
		ankle += _land * 0.35

		legs["thigh_" + s] = Vector3(thigh, 0, splay)
		legs["knee_" + s] = Vector3(knee, 0, 0)
		legs["ankle_" + s] = Vector3(ankle, 0, -splay * 0.5)
		# How far above the ground this foot is with straight hips.
		var l1: float = _d.thigh[0]
		var l2: float = _d.shin[0]
		var short := (l1 + l2) - (l1 * cos(thigh) + l2 * cos(thigh + knee))
		deficit = minf(deficit, short)
		run_drop += short * stance * stance

	if seated:
		# Astride: thighs forward and apart over the barrel, shins down the flanks.
		for side: float in [-1.0, 1.0]:
			var s := "l" if side < 0 else "r"
			legs["thigh_" + s] = Vector3(1.2, 0, side * 0.42)
			legs["knee_" + s] = Vector3(-1.35, 0, 0)
			legs["ankle_" + s] = Vector3(0.3, 0, 0)
		deficit = 0.0
		run_drop = 0.0
	for k in legs:
		_pose_bone(k, legs[k])

	# Hips and torso ----------------------------------------------------------------
	var hips: Node3D = _bones["hips"]
	var drop := lerpf(deficit, run_drop, r) * g
	# Round off the bob: a softer rise and fall around the running average
	# (people level their head with their knees), and no corners.
	_drop_avg = lerpf(_drop_avg, drop, 1.0 - exp(-2.0 * delta))
	drop = _drop_avg + (drop - _drop_avg) * lerpf(0.9, 0.8, r)
	_drop_s = lerpf(_drop_s, drop, 1.0 - exp(-40.0 * delta))
	drop = _drop_s + still * 0.01 * absf(_shift)
	hips.position = Vector3(_shift * 0.028 * still, _d.hip_y - drop + breathe * 0.003 * still, 0)
	var pelvis_roll := sin(_phase) * 0.06 * amp
	var bank := clampf(_yaw_rate * _speed * 0.022, -0.32, 0.32) * g
	var stride_yaw := -sin(_phase) * 0.22 * amp
	hips.rotation = Vector3(0, _hip_yaw + stride_yaw, pelvis_roll + bank * 0.6 + _shift * 0.045 * still)
	var lean := -0.04 * moving - 0.2 * r * moving - clampf(_accel * 0.012, -0.15, 0.2) * g
	lean += float(bear.spine) * (1.0 - r)
	lean += _air * (0.06 - clampf(-_vy / 8.0, 0.0, 1.0) * 0.12) - _land * 0.35 + _takeoff * 0.15
	var sway_z := sin(_t * 0.7) * 0.012 * sway * still
	_pose_bone("spine", Vector3(lean, -_hip_yaw * 0.6 + sin(_phase) * 0.1 * amp, sway_z + bank * 0.3 - _shift * 0.03 * still))
	var chest_twist := -_hip_yaw * 0.35 + sin(_phase) * 0.18 * amp
	_pose_bone("chest", Vector3(breathe * 0.014 + float(bear.chest), chest_twist, 0))
	_pose_bone("neck", Vector3.ZERO)
	var head_pitch := -lean * 0.55 + float(bear.head) + sin(_t * 0.6) * 0.025 * still + _land * 0.25
	_pose_bone("head", Vector3(head_pitch, _look_yaw - chest_twist * 0.8 - sin(_phase) * 0.06 * amp, -bank * 0.4))

	# Arms ---------------------------------------------------------------------------
	var arm_ph := _phase - 0.3   # arms trail the legs a touch
	# Carrying a drawn weapon: that arm swings less, elbow bent, held a little out.
	var armed := 0.0
	var eq := p.get_node_or_null("Equipment") if p else null
	if eq and eq.has_method("is_drawn") and eq.is_drawn() and eq.has_method("get_weapon_node") and eq.get_weapon_node("main_hand"):
		armed = 1.0
	var arm_amp := amp * (0.55 + 0.35 * r)
	var spread := float(bear.spread)
	for side: float in [-1.0, 1.0]:
		var s := "l" if side < 0 else "r"
		var ph := arm_ph + (PI if side < 0 else 0.0)   # opposite to the same-side leg
		var sn := sin(ph)
		var fwd := maxf(0.0, sn)
		var sx := sn * arm_amp + breathe * 0.02 * still
		var sz := (0.09 + spread + 0.04 * moving + 0.08 * r) * side
		var ex := 0.12 + 0.22 * moving + 1.05 * r * moving + fwd * arm_amp * (0.5 + 0.5 * r)
		var sy := -sn * 0.12 * r * moving * side   # cross in front a little when running
		# In the air: arms rise and open for balance.
		var rising := clampf(_vy / 5.0, 0.0, 1.0)
		sx = lerpf(sx, 0.15 + rising * 0.35 - 0.2 * lead_arm(side), _air)
		sz = lerpf(sz, (0.75 + 0.25 * rising) * side, _air)
		ex = lerpf(ex, 0.35 + 0.3 * rising, _air)
		sx += _land * 0.3
		sz += _land * 0.25 * side
		if side > 0 and armed > 0.0:
			sx = sx * 0.5 + 0.12
			sz += 0.1
			ex += 0.35
		_pose_bone("shoulder_" + s, Vector3(sx, sy, sz))
		_pose_bone("elbow_" + s, Vector3(ex, 0, 0))
		_pose_bone("hand_" + s, Vector3(-0.1 - 0.15 * r * moving, 0, 0.05 * side))

	if seated:
		# Hands forward low on the reins; a drawn weapon keeps its arm free.
		for side: float in [-1.0, 1.0]:
			if side > 0 and armed > 0.0:
				continue
			var s := "l" if side < 0 else "r"
			_pose_bone("shoulder_" + s, Vector3(0.45, 0, 0.12 * side))
			_pose_bone("elbow_" + s, Vector3(1.05, 0, 0))
			_pose_bone("hand_" + s, Vector3(-0.2, 0, -0.1 * side))

	var cloak_speed := clampf(_speed / maxf(run_speed, 0.1), 0.0, 1.0) + _air * 0.35
	for m in _cloak_mats:
		m.set_shader_parameter("move_speed", cloak_speed)


static func lead_arm(side: float) -> float:
	return 1.0 if side > 0 else 0.0


func _pose_bone(bone: String, rot: Vector3) -> void:
	var n: Node3D = _bones.get(bone)
	if n:
		n.rotation = rot
