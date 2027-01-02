class_name PoseDriver
extends Node
## Puts combat poses, reactions and grips on a CharacterLook, on top of the
## look's own locomotion. Lives as the look's "PoseDriver" child and runs after
## the look and the Combatant each frame (process_priority 60).
##
## Layers, in order:
##   1. locomotion: whatever CharacterLook wrote into the bones this frame
##   2. pose: the held pose the Combatant asked for (set_pose), reached with a
##      per-bone spring. Strikes use a looser spring so limbs overshoot a little
##      and settle (follow-through), and the body leads the arm by a few
##      milliseconds, hips first, hand last (overlap).
##   3. moves the pose can't express: rolls, sidesteps, backsteps, deaths
##      (they move the whole Rig node, not single bones)
##   4. additive reactions: hit flinches, block jolts, landing, all springs
##      that kick and settle back to zero
##   5. grips: two-bone IK that puts the left hand on a two-handed weapon's
##      OffGrip and the right hand on a bow's String
##
## Combat talks to it through Combatant._set_pose (pose dict + rate) and the
## weight it sets each frame; everything else it reads itself (Health signals,
## the Combatant's state, the Equipment's weapon markers).

## How long the whole-body moves last (seconds). The dodge matches Combatant.DODGE_TIME.
const ROLL_TIME := 0.48
const WaterWorld := preload("res://scripts/water/water_world.gd")
const AFLOAT_LOW := 0.1       # the hips of a floating body are this far under the surface
const DEATH_BUCKLE := 0.32
const DEATH_FALL := 0.55

## Body leads, hand follows: seconds each bone waits before chasing a strike.
const STRIKE_LAG := {
	"hips": 0.0, "spine": 0.008, "chest": 0.016, "neck": 0.02, "head": 0.026,
	"shoulder_r": 0.022, "shoulder_l": 0.02, "elbow_r": 0.03, "elbow_l": 0.028,
	"hand_r": 0.036, "hand_l": 0.034,
}
## Springiness per bone group (damping ratio): low = more overshoot.
const ZETA_STRIKE := {"arm": 0.58, "torso": 0.72, "leg": 0.9, "head": 0.62}
const ZETA_SOFT := {"arm": 0.92, "torso": 1.0, "leg": 1.0, "head": 0.95}

var look: Node3D          # CharacterLook
var body: CharacterBody3D
var combatant: Node

## 0..1, how much of the pose layer shows over locomotion (Combatant sets it).
var weight := 0.0

var _w := 0.0
var _target: Dictionary = {}
var _prev_target: Dictionary = {}
var _name := ""
var _rate := 10.0
var _since := 0.0
var _strike := false
var _x: Dictionary = {}     # bone -> Vector3 spring position
var _v: Dictionary = {}     # bone -> Vector3 spring velocity
var _bw: Dictionary = {}    # bone -> 0..1 weight of the pose on that bone

# additive reaction springs
var _ax: Dictionary = {}
var _av: Dictionary = {}

# whole-body moves
var _seq := ""
var _seq_t := 0.0
var _seq_dir := Vector3.ZERO   # local direction for dodges / falls
var _last_hit_dir := Vector3(0, 0, -1)   # local: where the last hit came FROM
var _dead := false

# hand targets ("rh"/"lh": yaw, height, reach around the body; "rb": blade direction)
var _hand: Dictionary = {}   # "r"/"l" -> {x: Vector3, v: Vector3, w: float, pos: Vector3}
var _blade_x := Vector3(0, 0.7, -0.7)
var _blade_v := Vector3.ZERO
var _edge := Vector3(0, 0, -1)

# grips
const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const Fallen := preload("res://scripts/characters/anim/fallen.gd")
const HandGrip := preload("res://scripts/characters/anim/hand_grip.gd")
var _ik_l := 0.0
var _ik_r := 0.0
var _health: Node


func _ready() -> void:
	process_priority = 60
	look = get_parent() as Node3D
	body = look.get_parent() as CharacterBody3D if look else null
	_bind.call_deferred()


func _bind() -> void:
	if body == null:
		return
	combatant = body.get_node_or_null("Combatant")
	_health = body.get_node_or_null("Health")
	if _health:
		if not _health.died.is_connected(_on_died):
			_health.died.connect(_on_died)
			_health.revived.connect(_on_revived)
			_health.damaged.connect(_on_damaged)


# --- input from combat ------------------------------------------------------

## The Combatant's entry point: hold this pose, reached at `rate`
## (8 = slow settle, 22 = windup, 40 = strike).
func set_pose(p: Dictionary, rate: float) -> void:
	var name_: String = str(p.get("_name", ""))
	if p == _target:
		return
	if name_.begins_with("guard") and _front == "r" and p.has("thigh_l"):
		p = _other_foot_first(p)
	_end_swing()
	_prev_target = _target
	_target = p
	_rate = rate
	_since = 0.0
	_strike = rate >= 30.0
	if name_ != _name:
		_name = name_
		match name_:
			"dodge":
				_start_dodge()
			"stagger":
				kick(_last_hit_dir, 1.2)
			"parry":
				_kick_bone("shoulder_r", Vector3(3.0, 0, 0))
				_kick_bone("spine", Vector3(1.2, 0, 0))


## True while an attack pose is turning the weapon itself (melee "rb" poses).
## Equipment's aim/carry layers leave the weapon alone then.
func is_orienting_weapon() -> bool:
	return _target.has("rb") and _w > 0.3 and _seq == "" and not _dead and not _aims()


## Bows, crossbows, wands and staves are aimed by Equipment, not by the pose.
func _aims() -> bool:
	return combatant != null and combatant.has_method("uses_aim") and combatant.uses_aim()


func clear() -> void:
	_end_swing()
	_target = {}
	_prev_target = {}
	_name = ""


## A flinch away from `from_dir` (local space, where the blow came from).
func kick(from_dir: Vector3, strength: float) -> void:
	var p := -from_dir
	p.y = 0.0
	if p.length_squared() < 0.001:
		p = Vector3(0, 0, 1)
	p = p.normalized()
	var s := strength * 10.0
	# Lean the way the blow pushes: +X on the spine leans back (+Z), -Z leans right (+X).
	var lean := Vector3(p.z, 0, -p.x)
	_kick_bone("spine", lean * s * 0.6)
	_kick_bone("chest", lean * s * 0.5 + Vector3(0, p.x * s * 0.3, 0))
	_kick_bone("head", lean * s * 0.9 + Vector3(0, p.x * s * 0.5, 0))
	_kick_bone("hips", lean * s * 0.22)
	_kick_bone("shoulder_r", Vector3(-p.z * s * 0.6, 0, s * 0.35))
	_kick_bone("shoulder_l", Vector3(-p.z * s * 0.6, 0, -s * 0.35))


func _kick_bone(bone: String, vel: Vector3) -> void:
	_av[bone] = (_av.get(bone, Vector3.ZERO) as Vector3) + vel
	if not _ax.has(bone):
		_ax[bone] = Vector3.ZERO


## A landing from a fall: the look calls this with the impact speed (m/s).
func land(impact: float) -> void:
	var s := clampf((impact - 3.0) / 9.0, 0.0, 1.0)
	if s <= 0.0:
		return
	_kick_bone("spine", Vector3(-2.0 * s - 0.6, 0, 0))
	_kick_bone("head", Vector3(2.0 * s, 0, 0))
	_kick_bone("shoulder_r", Vector3(1.5 * s, 0, 2.0 * s))
	_kick_bone("shoulder_l", Vector3(1.5 * s, 0, -2.0 * s))


# --- health -----------------------------------------------------------------

func _on_damaged(amount: float, source: Node, info: Dictionary) -> void:
	if source is Node3D and body:
		var d: Vector3 = (source as Node3D).global_position - body.global_position
		_last_hit_dir = body.global_basis.inverse() * d
		_last_hit_dir.y = 0.0
		if _last_hit_dir.length_squared() > 0.0001:
			_last_hit_dir = _last_hit_dir.normalized()
	var max_h: float = float(_health.get("max_health")) if _health else 100.0
	var s := clampf(amount / maxf(max_h, 1.0) * 6.0, 0.25, 1.4)
	if info.get("heavy", false):
		s *= 1.4
	if info.get("blocked", false):
		s *= 0.4
	var from := _last_hit_dir
	if info.has("push"):      # thrown the way the blade was going, not only backward
		var way: Vector3 = body.global_basis.orthonormalized().inverse() * (info.push as Vector3)
		s *= 1.25
		from = (from * 0.5 - Vector3(way.x, 0, way.z)).normalized()
		_kick_bone("chest", Vector3(0, way.x * s * 4.5, 0))
		_kick_bone("head", Vector3(way.y * s * 7.0, way.x * s * 6.0, -way.x * s * 3.0))
		_kick_bone("hips", Vector3(0, way.x * s * 2.0, 0))
	kick(from, s)


func _on_died(_killer: Node) -> void:
	_dead = true
	_seq = "death"
	_fallen = null
	_seq_t = 0.0
	_adrift = 0.0
	_drowned = _in_water()
	if _drowned:
		WaterWorld.stir(body, 0.4)
	_seq_dir = _last_hit_dir


func _on_revived() -> void:
	_dead = false
	_seq = ""
	if look and "lain" in look:
		look.lain = false
	clear()
	if _eyes_shut:
		_eyes_shut = false
		VrmFace.shut_eyes(body, false)
	var cloth := look.get_node_or_null("ClothDriver") if look else null
	if cloth:
		cloth.lying = 0.0
	var rig := _rig()
	if rig and _adrift > 0.0 and _in_water():      # from floating back to treading water
		create_tween().tween_method(_come_round.bind(rig, rig.transform), 0.0, 1.0, 0.7)
	else:
		_reset_rig()
	_adrift = 0.0


func _come_round(k: float, rig: Node3D, from: Transform3D) -> void:
	if _dead:
		return
	rig.transform = from.interpolate_with(Transform3D.IDENTITY, smoothstep(0.0, 1.0, k)) if _in_water() else Transform3D.IDENTITY


func _reset_rig() -> void:
	var rig := _rig()
	if rig:
		rig.transform = Transform3D.IDENTITY


func _rig() -> Node3D:
	return look.get_node_or_null("Rig") as Node3D if look else null


# --- the loop -----------------------------------------------------------------

var _skipped := 0.0
## Somebody who rested out of sight (CharacterLook.rest) is seen again: straight into
## the pose they should be in, not on the way there.
var at_once := false


func _process(delta: float) -> void:
	if look == null or not look.has_method("get_slot") or look.get_slot("hips") == null:
		return
	# Animation LOD: when the look skipped this frame (far / off screen), so do
	# we, then catch up in steps of at most 0.05 s so the springs stay stable.
	if not look.get("anim_frame") and look.get("anim_frame") != null:
		_skipped += delta
		return
	if at_once:
		at_once = false
		_settle()
	delta = minf(delta + _skipped, 0.3)
	_skipped = 0.0
	while delta > 0.0001:
		var step := minf(delta, 0.05)
		_step(step)
		delta -= step


func _settle() -> void:
	if _dead or _seq != "" or not _swing.is_empty():
		return
	_w = weight
	_bw.clear()
	_x.clear()
	_v.clear()
	_hand.clear()
	for bone: String in _target:
		if bone == "rh" or bone == "lh":
			_hand[bone.left(1)] = {"w": 1.0, "x": _target[bone], "v": Vector3.ZERO, "pos": _from_cyl(_target[bone])}
		elif not bone.begins_with("_") and bone != "drop" and look.get_slot(bone):
			_bw[bone] = 1.0
			_x[bone] = _target[bone]
			_v[bone] = Vector3.ZERO


var _aim_pitch := 0.0


func _step(delta: float) -> void:
	_since += delta
	var want_pitch := 0.0
	if _aims() and _seq == "" and not _dead:
		var eq := body.get_node_or_null("Equipment")
		if eq and eq.has_method("aim_pitch"):
			want_pitch = eq.aim_pitch()
	_aim_pitch = _approach(_aim_pitch, want_pitch, 16.0, delta)
	var target_w := weight
	if _dead or _seq != "":
		target_w = 0.0   # rolls and deaths own the body
	_w = _approach(_w, target_w, (_rate if target_w > _w else (18.0 if _seq != "" else 6.0)), delta)

	if not _swing.is_empty():
		_swing_layer(delta)
	_pose_layer(delta)
	_turn_in_saddle(delta)
	if _swing.is_empty():
		_hand_layer(delta)
	else:
		_swing_rig()
	_step_feet(delta)
	if not _swing.is_empty():
		_swing_hand(delta)
	_sequence_layer(delta)
	_additive_layer(delta)
	_grip_layer(delta)
	_sip_layer(delta)
	_touch_layer(delta)
	_push_layer(delta)
	_stirrup_layer(delta)
	_vault_layer()


var _twist := 0.0      # in the saddle: how far chest and arms are turned to the foe


func _turn_in_saddle(delta: float) -> void:
	var goal := 0.0
	if combatant and look.get("seated") == true and not _swing.is_empty() and combatant.has_method("saddle_twist"):
		goal = combatant.saddle_twist()
	elif _twist == 0.0:
		return
	_twist = lerp_angle(_twist, goal, 1.0 - exp(-(16.0 if goal != 0.0 else 7.0) * delta))
	if absf(_twist) < 0.005 and goal == 0.0:
		_twist = 0.0
		return
	for part: Array in [["spine", 0.35], ["chest", 0.45]]:
		var n: Node3D = look.get_slot(part[0])
		if n:
			n.rotation.y += _twist * float(part[1])


func _pose_layer(delta: float) -> void:
	# Bones fade in where the target names them and out where it doesn't.
	var bones := {}
	for b in _target:
		bones[b] = true
	for b in _bw:
		bones[b] = true
	for bone in bones:
		if bone.begins_with("_") or bone == "drop":
			continue
		var n: Node3D = look.get_slot(bone)
		if n == null:
			continue
		var base: Vector3 = n.rotation
		var in_target: bool = _target.has(bone)
		var bw: float = _bw.get(bone, 0.0)
		bw = _approach(bw, 1.0 if in_target else 0.0, _rate if in_target else 8.0, delta)
		_bw[bone] = bw
		if bw < 0.004 and not in_target:
			_bw.erase(bone)
			_x.erase(bone)
			_v.erase(bone)
			continue
		if not _x.has(bone) or bw < 0.02:
			_x[bone] = base
			_v[bone] = Vector3.ZERO
		var goal: Vector3 = _x[bone]
		if in_target:
			goal = _target[bone]
			var lag: float = STRIKE_LAG.get(bone, 0.0) if _strike and _swing.is_empty() else 0.0
			if _since < lag and _prev_target.has(bone):
				goal = _prev_target[bone]
		_spring_bone(bone, goal, delta)
		var c: Vector3 = _x[bone]
		var w := bw * _w
		if _group(bone) == "leg":
			w *= _leg_scale()
		n.rotation = Vector3(lerp_angle(base.x, c.x, w), lerp_angle(base.y, c.y, w), lerp_angle(base.z, c.z, w))
	_ground_feet()


## Keeps the lowest foot (or a kneeling knee) on the ground while a pose
## bends the legs, so stances, lunges and crouches never sink or float.
func _ground_feet() -> void:
	if not _swing.is_empty():
		return      # a blow steps: _step_feet
	var legw := 0.0
	for b in ["thigh_l", "thigh_r", "knee_l", "knee_r"]:
		legw = maxf(legw, float(_bw.get(b, 0.0)))
	var gw := legw * _w * _leg_scale()
	if gw < 0.01 or (body and not body.is_on_floor() and not body.has_meta(&"planted")):
		return
	var ground := look.global_position.y
	var k := _tall()
	var low := INF
	for s in ["l", "r"]:
		var ankle: Node3D = look.get_slot("ankle_" + s)
		var knee: Node3D = look.get_slot("knee_" + s)
		low = minf(low, ankle.global_position.y - 0.072 * k)
		low = minf(low, knee.global_position.y - 0.055 * k)
	var err := low - ground
	var hips: Node3D = look.get_slot("hips")
	hips.position.y -= err * gw / k
	# Then bring the other foot down too and set both soles flat.
	var flat := look.global_basis.orthonormalized()
	for s in ["l", "r"]:
		var ankle: Node3D = look.get_slot("ankle_" + s)
		var a := ankle.global_position
		if a.y - 0.072 * k > ground + 0.004:
			_solve_leg(s, Vector3(a.x, ground + 0.072 * k, a.z), gw)
		ankle.global_basis = ankle.global_basis.orthonormalized().slerp(flat, gw * 0.85).scaled(Vector3.ONE * k)


## How tall this person is drawn (CharacterLook.tall): bones are measured before that.
func _tall() -> float:
	return look.global_basis.get_scale().y


## Guard stances only plant the legs while standing still; walking keeps the gait.
func _leg_scale() -> float:
	if not _name.begins_with("guard") or body == null:
		return 1.0
	var spd := Vector2(body.velocity.x, body.velocity.z).length()
	return clampf(1.0 - spd / 1.5, 0.0, 1.0)


func _omega() -> float:
	if not _swing.is_empty():
		return _swing.om
	return _rate * (0.95 if _strike else 0.75)


func _group(bone: String) -> String:
	if bone.begins_with("shoulder") or bone.begins_with("elbow") or bone.begins_with("hand"):
		return "arm"
	if bone.begins_with("thigh") or bone.begins_with("knee") or bone.begins_with("ankle"):
		return "leg"
	if bone == "head" or bone == "neck":
		return "head"
	return "torso"


func _spring_bone(bone: String, goal: Vector3, delta: float) -> void:
	var om := _omega()
	var zeta: float = (ZETA_STRIKE if _strike else ZETA_SOFT)[_group(bone)] if _swing.is_empty() else 0.85
	var x: Vector3 = _x[bone]
	var v: Vector3 = _v[bone]
	# Substeps keep stiff springs stable at low frame rates.
	var steps := int(ceil(om * delta / 0.35))
	var h := delta / float(steps)
	for i in steps:
		var e := Vector3(wrapf(goal.x - x.x, -PI, PI), wrapf(goal.y - x.y, -PI, PI), wrapf(goal.z - x.z, -PI, PI))
		var a := e * (om * om) - v * (2.0 * zeta * om)
		v += a * h
		x += v * h
	_x[bone] = x
	_v[bone] = v


static func _approach(cur: float, goal: float, rate: float, delta: float) -> float:
	return lerpf(cur, goal, 1.0 - exp(-rate * delta))


# --- whole-body moves -------------------------------------------------------------

func _start_dodge() -> void:
	var dir := Vector3.ZERO
	if combatant and "_dodge_vel" in combatant:
		dir = combatant.get("_dodge_vel")
	var local := Vector3(0, 0, -1)
	if dir.length_squared() > 0.01 and body:
		local = body.global_basis.inverse() * dir
		local.y = 0.0
		local = local.normalized()
	_seq_dir = local
	_seq_t = 0.0
	# Moving forward or sideways: the body turns into it and rolls.
	# Straight back (facing kept, e.g. locked on): a low hop back.
	_seq = "backstep" if local.z > 0.55 else "roll"


func _sequence_layer(delta: float) -> void:
	var rig := _rig()
	if rig == null:
		return
	if _seq == "" and not _swing.is_empty():
		return      # _swing_rig has it
	if _seq == "":
		if rig.transform != Transform3D.IDENTITY:
			rig.transform = rig.transform.interpolate_with(Transform3D.IDENTITY, 1.0 - exp(-14.0 * delta))
			if rig.transform.origin.length() < 0.001 and rig.transform.basis.is_equal_approx(Basis()):
				rig.transform = Transform3D.IDENTITY
		return
	_seq_t += delta
	match _seq:
		"roll":
			_do_roll(rig)
		"backstep":
			_do_backstep(rig)
		"death":
			_do_death(rig, delta)
		"wake":
			_do_wake(rig)


func _set_bone(bone: String, rot: Vector3, w: float) -> void:
	var n: Node3D = look.get_slot(bone)
	if n == null:
		return
	n.rotation = Vector3(lerp_angle(n.rotation.x, rot.x, w), lerp_angle(n.rotation.y, rot.y, w), lerp_angle(n.rotation.z, rot.z, w))


func _do_roll(rig: Node3D) -> void:
	var t := clampf(_seq_t / ROLL_TIME, 0.0, 1.0)
	# Tuck in fast, open out at the end.
	var tuck := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.72, 1.0, t))
	_set_bone("spine", Vector3(-0.45, 0, 0), tuck)
	_set_bone("chest", Vector3(-0.25, 0, 0), tuck)
	_set_bone("head", Vector3(-0.45, 0, 0), tuck)
	_set_bone("thigh_l", Vector3(1.7, 0, -0.1), tuck)
	_set_bone("thigh_r", Vector3(1.45, 0, 0.1), tuck)
	_set_bone("knee_l", Vector3(-2.1, 0, 0), tuck)
	_set_bone("knee_r", Vector3(-1.9, 0, 0), tuck)
	_set_bone("shoulder_l", Vector3(0.9, 0, -0.4), tuck)
	_set_bone("shoulder_r", Vector3(0.9, 0, 0.4), tuck)
	_set_bone("elbow_l", Vector3(1.6, 0, 0), tuck)
	_set_bone("elbow_r", Vector3(1.6, 0, 0), tuck)
	# One full turn forward around the tucked middle (~0.45 m up).
	var spin := -TAU * _ease_in_out(clampf((t - 0.08) / 0.78, 0.0, 1.0))
	var pivot := Vector3(0, 0.55, 0)
	var b := Basis(Vector3.RIGHT, spin)
	rig.transform = Transform3D(b, pivot - b * pivot)
	# Roll along the ground: whatever part is lowest touches the floor.
	var contact := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.85, 1.0, t))
	rig.position.y += _clearance() * contact
	if t >= 1.0:
		_end_seq()


func _do_backstep(rig: Node3D) -> void:
	var t := clampf(_seq_t / ROLL_TIME, 0.0, 1.0)
	var hop := sin(clampf(t / 0.7, 0.0, 1.0) * PI) * 1.6
	var crouch := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.7, 1.0, t))
	_set_bone("spine", Vector3(-0.35, 0, 0), crouch)
	_set_bone("head", Vector3(0.3, 0, 0), crouch)
	_set_bone("thigh_l", Vector3(0.9, 0, -0.1), crouch)
	_set_bone("knee_l", Vector3(-1.1, 0, 0), crouch)
	_set_bone("thigh_r", Vector3(0.2, 0, 0.1), crouch)
	_set_bone("knee_r", Vector3(-1.2, 0, 0), crouch)
	_set_bone("shoulder_l", Vector3(0.7, 0, -0.5), crouch * 0.6)
	rig.transform = Transform3D(Basis(Vector3.RIGHT, 0.12 * hop), Vector3(0, 0.12 * hop - 0.12 * crouch, 0))
	if t >= 1.0:
		_end_seq()


## How a dying body lies on level ground, before the slope tilts it (for GroundRest).
static func level(rig: Node3D) -> Transform3D:
	return rig.get_meta(&"level", rig.transform)


var _adrift := 0.0         # 0..1: how far a dead body in deep water has come up to float
var _fallen: RefCounted     # Fallen: how this body comes to lie
var _eyes_shut := false
var _drowned := false      # killed while swimming: there is no ground to fall on


func _in_water() -> bool:
	return body != null and body.get("swimming") == true


## Killed in deep water, or fallen into it: limp at once, a little down, then up to the surface on the back, hips and legs
## hanging lower, rocking with the same swell as a pack that floats. Turns slowly.
func _drift(rig: Node3D, from: Transform3D) -> void:
	var up := smoothstep(0.0, 1.0, _adrift)
	var limp := smoothstep(0.0, 0.35, _adrift)
	var t := _seq_t
	var sway := sin(t * 1.1) * 0.06
	_set_bone("spine", Vector3(0.06 + sway * 0.5, 0, 0.05), limp)
	_set_bone("chest", Vector3(0.08, 0.05, 0), limp)
	_set_bone("neck", Vector3.ZERO, limp)
	_set_bone("head", Vector3(0.16 + sway, 0.35, 0.06), limp)
	_set_bone("thigh_l", Vector3(-0.12 + sway, 0, -0.16), limp)
	_set_bone("thigh_r", Vector3(0.06 - sway, 0, 0.24), limp)
	_set_bone("knee_l", Vector3(-0.3 - sway, 0, 0), limp)
	_set_bone("knee_r", Vector3(-0.62 + sway, 0, 0), limp)
	_set_bone("ankle_l", Vector3(-0.5, 0, 0), limp)
	_set_bone("ankle_r", Vector3(-0.4, 0, 0), limp)
	_set_bone("shoulder_l", Vector3(-0.12 + sway, 0, -1.15 + sway), limp)
	_set_bone("shoulder_r", Vector3(-0.2 - sway, 0, 0.8 + sway), limp)
	_set_bone("elbow_l", Vector3(0.4, 0, 0), limp)
	_set_bone("elbow_r", Vector3(0.65, 0, 0), limp)
	_set_bone("hand_l", Vector3(-0.2, 0, 0), limp)
	_set_bone("hand_r", Vector3(-0.2, 0, 0), limp)
	var hips: Vector3 = (look.get_slot("hips") as Node3D).position
	var k := _tall()
	var top: float = (Adventurer.water_at(body.global_position.x, body.global_position.z) - body.global_position.y) / k
	var y := top - AFLOAT_LOW + sin(t * 1.7) * 0.05 / k
	var b := Basis(Vector3.UP, 0.07 * t * up) * Basis(Vector3.RIGHT, 1.36 + sway * 0.5) * Basis(Vector3.UP, sin(t * 0.9) * 0.08)
	var to := Transform3D(b, Vector3(0, y, 0)) * Transform3D(Basis(), -hips)
	var now := from.interpolate_with(to, up)
	# Interpolated round the hips, or the head would cut the corner.
	now.origin = (from * hips).lerp(to * hips, up) - now.basis * hips
	now.origin.y -= 0.22 * sin(PI * smoothstep(0.0, 0.8, _adrift))
	rig.transform = now
	rig.set_meta(&"level", now)


func _do_death(rig: Node3D, delta: float) -> void:
	if _in_water():
		_adrift = minf(_adrift + delta / 1.7, 1.0)
	if _drowned:
		_drift(rig, Transform3D.IDENTITY)
		return
	# Which way to fall: away from the killing blow.
	if _fallen == null:
		_fallen = Fallen.new(-_seq_dir, randf())
	var hips: Node3D = look.get_slot("hips")
	var t := _seq_t
	# 1. Buckle: knees give, torso slumps, arms go limp.
	var buckle := smoothstep(0.0, DEATH_BUCKLE, t)
	var back: bool = _fallen.towards.z > -0.3
	var side: float = _fallen.towards.x
	var limp := Vector3(0.15, 0, 0)
	_set_bone("hips", Vector3.ZERO, buckle)
	_set_bone("spine", Vector3(0.25 if back else -0.45, side * 0.3, -side * 0.2), buckle)
	_set_bone("chest", Vector3(0.1 if back else -0.25, 0, 0), buckle)
	_set_bone("head", Vector3(0.45 if back else -0.5, side * 0.5, 0), buckle)
	_set_bone("thigh_l", Vector3(0.6, 0, -0.08), buckle)
	_set_bone("thigh_r", Vector3(0.35, 0, 0.12), buckle)
	_set_bone("knee_l", Vector3(-1.1, 0, 0), buckle)
	_set_bone("knee_r", Vector3(-0.8, 0, 0), buckle)
	_set_bone("elbow_l", limp, buckle)
	_set_bone("elbow_r", limp, buckle)
	_set_bone("hand_l", Vector3.ZERO, buckle)
	_set_bone("hand_r", Vector3.ZERO, buckle)
	# 2. Fall: accelerate like a toppling plank, bounce once, lie still.
	var ft := clampf((t - DEATH_BUCKLE * 0.6) / DEATH_FALL, 0.0, 1.0)
	var fall := ft * ft
	var after := maxf(t - DEATH_BUCKLE * 0.6 - DEATH_FALL, 0.0)
	if ft >= 1.0:
		fall = 1.0 - sin(minf(after * 14.0, PI)) * 0.05
	var level: Transform3D = _fallen.body(fall, 0.42 * buckle * (1.0 - ft * ft), hips.position)
	# 3. Arms, legs and head come down after it and rest on the ground.
	var lands := smoothstep(0.55, 1.0, ft) * 0.55 + smoothstep(0.0, 0.28, after) * 0.45
	if lands > 0.0:
		_fallen.lay(look, rig, level, lands, absf(sin(after * 9.0)) * 0.05 * exp(-after * 6.0))
	rig.set_meta(&"level", level)
	var rest: GroundRest = combatant.get("rest") if combatant else null
	if rest and rest.body.is_inside_tree():      # on a slope: lie along it
		level = Transform3D(rest.local_tilt(), Vector3(0, rest.local_lift(), 0)) * level
	rig.transform = level
	if _adrift > 0.0:
		_drift(rig, level)
	# 4. Clothes settle over it, the eyes close.
	if after > 0.0 and not _eyes_shut:
		_eyes_shut = true
		VrmFace.shut_eyes(body, true)
	var cloth := look.get_node_or_null("ClothDriver")
	if cloth:
		cloth.lying = smoothstep(0.0, 0.5, after) * (1.0 - _adrift)
		var on := look.global_transform * Transform3D(rest.local_tilt(), Vector3(0, rest.local_lift(), 0)) if rest else look.global_transform
		cloth.ground = Plane(on.basis.y.normalized(), on.origin)
	# 5. Nothing moves any more.
	look.lain = after > 2.5 and _adrift <= 0.0 and rest != null and rest.still


# --- waking in the Moonwell ---------------------------------------------------
## Lying on your back in the water; then a gasp, a jolt upright, a fit of
## coughing with a hand at the mouth, and up onto your feet.
## begin_wake() lays the body down and holds it; release_wake() starts the rest.
## MoonwellWake (scripts/combat/moonwell_wake.gd) drives it.

## Timeline after release_wake(), in seconds. Each key: [time, pose, body tilt]
## (tilt = how far the whole body leans back from upright; ~1.5 = lying flat).
## Between keys the body eases (smoothstep), so nothing snaps.
const WAKE_COUGHS := [2.55, 3.2, 3.62, 4.55, 5.45]
const WAKE_END := 9.0
const WAKE_LIE := {
	"spine": Vector3(0.06, 0, 0), "chest": Vector3(0.0, 0, 0), "head": Vector3(0.12, 0.25, 0),
	"thigh_l": Vector3(1.53, 0, -0.12), "thigh_r": Vector3(1.51, 0, 0.1), "knee_l": Vector3(-0.12, 0, 0), "knee_r": Vector3(-0.05, 0, 0),
	"shoulder_l": Vector3(-0.08, 0.2, -0.75), "shoulder_r": Vector3(-0.1, -0.2, 0.65), "elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.25, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO,
}
## The first breath: chest lifts, head comes up off the water, arms still loose.
const WAKE_GASP := {
	"spine": Vector3(-0.05, 0, 0), "chest": Vector3(0.12, 0, 0), "head": Vector3(-0.45, 0.05, 0),
	"thigh_l": Vector3(1.55, 0, -0.12), "thigh_r": Vector3(1.6, 0, 0.1), "knee_l": Vector3(-0.15, 0, 0), "knee_r": Vector3(-0.35, 0, 0),
	"shoulder_l": Vector3(-0.35, 0.1, -0.45), "shoulder_r": Vector3(-0.35, -0.1, 0.4), "elbow_l": Vector3(0.7, 0, 0), "elbow_r": Vector3(0.6, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO,
}
## Propped up on both elbows, forearms flat in the water.
const WAKE_ELBOWS := {
	"spine": Vector3(-0.2, 0, 0), "chest": Vector3(-0.1, 0, 0), "head": Vector3(-0.55, 0, 0),
	"thigh_l": Vector3(1.56, 0, -0.12), "thigh_r": Vector3(1.66, 0, 0.1), "knee_l": Vector3(-0.15, 0, 0), "knee_r": Vector3(-0.55, 0, 0),
	"shoulder_l": Vector3(-0.95, 0.15, -0.3), "shoulder_r": Vector3(-0.95, -0.15, 0.3), "elbow_l": Vector3(1.45, 0, 0), "elbow_r": Vector3(1.45, 0, 0),
	"hand_l": Vector3(0.3, 0, 0), "hand_r": Vector3(0.3, 0, 0),
}
## Sitting, both hands planted behind.
const WAKE_BRACE := {
	"spine": Vector3(-0.25, 0, 0), "chest": Vector3(-0.1, 0, 0), "head": Vector3(-0.3, 0, 0),
	"thigh_l": Vector3(1.56, 0, -0.14), "thigh_r": Vector3(1.66, 0, 0.12), "knee_l": Vector3(-0.12, 0, 0), "knee_r": Vector3(-0.6, 0, 0),
	"shoulder_l": Vector3(-0.6, 0.1, -0.3), "shoulder_r": Vector3(-0.6, -0.1, 0.3), "elbow_l": Vector3(0.15, 0, 0), "elbow_r": Vector3(0.15, 0, 0),
	"hand_l": Vector3(0.6, 0, 0), "hand_r": Vector3(0.6, 0, 0),
}
## Coughing: hunched, right hand at the mouth, left still propping.
const WAKE_COUGH := {
	"spine": Vector3(-0.35, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(-0.3, 0, 0),
	"thigh_l": Vector3(1.56, 0, -0.14), "thigh_r": Vector3(1.7, 0, 0.12), "knee_l": Vector3(-0.15, 0, 0), "knee_r": Vector3(-0.75, 0, 0),
	"shoulder_l": Vector3(-0.5, 0, -0.32), "shoulder_r": Vector3(1.35, 0, -0.35), "elbow_l": Vector3(0.12, 0, 0), "elbow_r": Vector3(2.25, 0, 0),
	"hand_l": Vector3(0.6, 0, 0), "hand_r": Vector3(-0.4, 0, 0),
}
## Getting the breath back: forearm on the raised knee, head down.
const WAKE_REST := {
	"spine": Vector3(-0.42, 0, 0), "chest": Vector3(-0.12, 0, 0), "head": Vector3(-0.15, 0, 0),
	"thigh_l": Vector3(1.56, 0, -0.14), "thigh_r": Vector3(1.85, 0, 0.12), "knee_l": Vector3(-0.2, 0, 0), "knee_r": Vector3(-1.3, 0, 0),
	"shoulder_l": Vector3(-0.35, 0, -0.3), "shoulder_r": Vector3(0.75, 0, 0.05), "elbow_l": Vector3(0.2, 0, 0), "elbow_r": Vector3(0.7, 0, 0),
	"hand_l": Vector3(0.5, 0, 0), "hand_r": Vector3(0.2, 0, 0),
}
const WAKE_CROUCH := {
	"spine": Vector3(-0.55, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(0.25, 0, 0),
	"thigh_l": Vector3(1.55, 0, -0.18), "thigh_r": Vector3(1.35, 0, 0.18), "knee_l": Vector3(-2.3, 0, 0), "knee_r": Vector3(-2.0, 0, 0),
	"shoulder_l": Vector3(0.7, 0, -0.35), "shoulder_r": Vector3(0.9, 0, 0.1), "elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(1.4, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO,
}
const WAKE_KEYS := [
	[0.0, WAKE_LIE, 1.51],
	[0.55, WAKE_GASP, 1.42],      # the gasp
	[1.6, WAKE_ELBOWS, 0.95],     # up onto the elbows
	[2.35, WAKE_BRACE, 0.2],      # push up to sitting
	[2.75, WAKE_COUGH, -0.1],     # hand to the mouth
	[5.7, WAKE_COUGH, -0.12],
	[6.35, WAKE_REST, -0.18],     # a breath, forearm on the knee
	[7.1, WAKE_REST, -0.15],
	[7.85, WAKE_CROUCH, -0.42],   # feet under you
	[WAKE_END, WAKE_CROUCH, 0.0], # stand (weight fades out over this last stretch)
]

var wake_holding := false
var _wake_calm := false         # in a bed: no cold water, no gasp, no coughs
signal wake_cue(what: String)   # "gasp", "cough", "up", "done"
var _wake_hip := 0.95
var _wake_cued := 0


## calm: asleep in a bed (hands folded, slow breathing); release_wake() then
## only sits up, and says "done" there: whoever put you to bed gets you out.
func begin_wake(calm := false) -> void:
	_dead = false
	_wake_calm = calm
	clear()
	_reset_rig()
	if look:
		var hips: Node3D = look.get_slot("hips")
		if hips:
			_wake_hip = clampf(hips.global_position.y - look.global_position.y, 0.5, 1.3)
	_seq = "wake"
	_seq_t = 0.0
	_wake_cued = 0
	wake_holding = true


func release_wake() -> void:
	if _seq == "wake" and wake_holding:
		wake_holding = false
		_seq_t = 0.0


func is_waking() -> bool:
	return _seq == "wake"


## Thigh X values in the WAKE poses are the leg's angle in the world (from
## straight down, + forward), so the legs stay on the ground however far the
## whole body is tipped: the rig's own tilt is taken back off them here.
func _wake_pose(a: Dictionary, b: Dictionary, k: float, w: float, ang: float) -> void:
	for bone in a:
		var r: Vector3 = (a[bone] as Vector3).lerp(b.get(bone, Vector3.ZERO), k)
		if bone.begins_with("thigh"):
			r.x -= ang
		_set_bone(bone, r, w)


func _do_wake(rig: Node3D) -> void:
	if _wake_calm:
		_do_bed(rig)
		return
	var t := _seq_t
	var lift := 0.0
	var contact := 1.0
	var pa: Dictionary = WAKE_LIE
	var pb: Dictionary = WAKE_LIE
	var pk := 0.0
	var pw := 1.0
	var ang: float = WAKE_KEYS[0][2]
	if wake_holding:
		# Still, on the back, buoyed a little; the water breathes, you don't.
		lift = 0.1 + sin(t * 1.3) * 0.012
	else:
		if _wake_cued == 0:
			_wake_cued = 1
			wake_cue.emit("gasp")
		var i := 0
		while i < WAKE_KEYS.size() - 2 and t >= WAKE_KEYS[i + 1][0]:
			i += 1
		var k0: Array = WAKE_KEYS[i]
		var k1: Array = WAKE_KEYS[i + 1]
		var k := smoothstep(float(k0[0]), float(k1[0]), t)
		pa = k0[1]
		pb = k1[1]
		pk = k
		ang = lerpf(k0[2], k1[2], k)
		lift = 0.1 * (1.0 - smoothstep(0.0, 1.6, t))
		if i == WAKE_KEYS.size() - 2:
			pw = 1.0 - k
			contact = 1.0 - k
		# Coughs: a sharp contraction, shoulders up, then a slow sag back.
		while _wake_cued - 1 < WAKE_COUGHS.size() and t >= WAKE_COUGHS[_wake_cued - 1]:
			var s := randf_range(0.8, 1.1)
			_kick_bone("spine", Vector3(-1.5 * s, 0, 0))
			_kick_bone("chest", Vector3(-1.1 * s, 0, 0))
			_kick_bone("head", Vector3(-1.4 * s, randf_range(-0.3, 0.3), 0))
			_kick_bone("shoulder_l", Vector3(0, 0, 0.5 * s))
			_wake_cued += 1
			wake_cue.emit("cough")
		for c in WAKE_COUGHS:
			if t >= c:
				var d: float = (t - c) / 0.07
				if d < 9.0:
					ang -= 0.04 * d * exp(1.0 - d)   # peaks 0.07 s after the cough
		# Heavy breathing while sitting: the whole chest rises and falls.
		var sitting := smoothstep(2.3, 2.8, t) * (1.0 - smoothstep(7.1, 7.8, t))
		ang += sin(t * TAU * 0.45) * 0.025 * sitting
		if t >= 7.85 and _wake_cued <= WAKE_COUGHS.size() + 1:
			_wake_cued = WAKE_COUGHS.size() + 2
			wake_cue.emit("up")
	var pivot := Vector3(0, _wake_hip, 0)
	var b := Basis(Vector3.RIGHT, ang)
	rig.transform = Transform3D(b, pivot - b * pivot)
	_wake_pose(pa, pb, pk, pw, ang)
	rig.position.y += _clearance() * contact + lift
	if not wake_holding and t >= WAKE_END:
		_end_seq()
		wake_cue.emit("done")


## Asleep on the back, one hand on the heart, the other by the pillow.
const BED_LIE := {
	"spine": Vector3(0.0, 0, 0), "chest": Vector3(-0.04, 0, 0), "head": Vector3(-0.1, 0.32, 0.05),
	"thigh_l": Vector3(1.55, 0, -0.05), "thigh_r": Vector3(1.6, 0, 0.07), "knee_l": Vector3(-0.06, 0, 0), "knee_r": Vector3(-0.2, 0, 0),
	"shoulder_l": Vector3(0.25, 0.1, -0.22), "shoulder_r": Vector3(0.45, 0.5, 0.2), "elbow_l": Vector3(0.75, 0, 0), "elbow_r": Vector3(1.75, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3(0.1, 0, 0),
}
## Sat up against the pillows, a stretch still in the shoulders.
const BED_SIT := {
	"spine": Vector3(-0.1, 0, 0), "chest": Vector3(0.05, 0, 0), "head": Vector3(0.02, -0.1, 0),
	"thigh_l": Vector3(1.56, 0, -0.08), "thigh_r": Vector3(1.62, 0, 0.1), "knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.35, 0, 0),
	"shoulder_l": Vector3(-0.45, 0.1, -0.3), "shoulder_r": Vector3(-0.45, -0.1, 0.3), "elbow_l": Vector3(0.2, 0, 0), "elbow_r": Vector3(0.2, 0, 0),
	"hand_l": Vector3(0.5, 0, 0), "hand_r": Vector3(0.5, 0, 0),
}
var lie_breath := 0.012  # how far a breath moves them
var lie := BED_LIE       # another way to lie, for somebody not in a bed
const BED_UP := 1.7      # seconds from lying down to sitting


func _do_bed(rig: Node3D) -> void:
	var k := 0.0 if wake_holding else smoothstep(0.0, BED_UP, _seq_t)
	var breath := sin(Time.get_ticks_msec() * 0.0013) * lie_breath * (1.0 - k)
	var ang := lerpf(1.5, 0.12, k) + breath
	var pivot := Vector3(0, _wake_hip, 0)
	var b := Basis(Vector3.RIGHT, ang)
	rig.transform = Transform3D(b, pivot - b * pivot)
	_wake_pose(lie, BED_SIT, k, 1.0, ang)
	rig.position.y += _clearance()
	if not wake_holding and _wake_cued < 2 and _seq_t >= BED_UP + 0.5:
		_wake_cued = 2
		wake_cue.emit("done")


## Out of bed: back to standing at once (the screen is dark, or should be).
func end_wake() -> void:
	if _seq == "wake":
		wake_holding = false
		_wake_calm = false
		_end_seq()
		_reset_rig()


## How far the lowest part of the body is above (+) or below (-) the floor,
## negated: add it to the rig height to rest the body on the ground.
func _clearance() -> float:
	var floor_y := look.global_position.y
	var low := INF
	for e in [["head", 0.13], ["chest", 0.16], ["spine", 0.15], ["hips", 0.15], ["knee_l", 0.06], ["knee_r", 0.06],
			["ankle_l", 0.08], ["ankle_r", 0.08], ["elbow_l", 0.05], ["elbow_r", 0.05], ["shoulder_l", 0.07], ["shoulder_r", 0.07]]:
		var n: Node3D = look.get_slot(e[0])
		if n:
			low = minf(low, n.global_position.y - float(e[1]))
	return floor_y - low if low != INF else 0.0


func _end_seq() -> void:
	_seq = ""
	_seq_t = 0.0


static func _ease_in_out(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


# --- reactions ----------------------------------------------------------------------

func _additive_layer(delta: float) -> void:
	var om := 16.0
	var zeta := 0.42
	for bone in _av.keys():
		var x: Vector3 = _ax[bone]
		var v: Vector3 = _av[bone]
		var a := -x * (om * om) - v * (2.0 * zeta * om)
		v += a * delta
		x += v * delta
		_ax[bone] = x
		_av[bone] = v
		if x.length_squared() < 0.00001 and v.length_squared() < 0.0001:
			_ax.erase(bone)
			_av.erase(bone)
			continue
		var n: Node3D = look.get_slot(bone)
		if n:
			n.rotation += x


# --- grips --------------------------------------------------------------------------

func _weapon_node(slot: String) -> Node3D:
	if body == null:
		return null
	var eq := body.get_node_or_null("Equipment")
	if eq and eq.has_method("get_weapon_node"):
		var n: Node3D = eq.get_weapon_node(slot)
		if n and eq.has_method("is_drawn") and eq.is_drawn():
			return n
		return null
	# Combat's placeholder weapons (no Equipment node).
	if combatant and "_mounts" in combatant:
		var m: Dictionary = combatant.get("_mounts")
		var side := "right" if slot == "main_hand" else "left"
		var mount: Node3D = m.get(side)
		if mount and is_instance_valid(mount) and mount.get_child_count() > 0:
			return mount.get_child(0) as Node3D
	return null


static func _marker(weapon: Node3D, marker: String) -> Node3D:
	if weapon == null:
		return null
	var n := weapon.get_node_or_null(marker) as Node3D
	if n == null:
		n = weapon.find_child(marker, true, false) as Node3D
	return n


func _state() -> int:
	return int(combatant.get("state")) if combatant else 0


func _grip_layer(delta: float) -> void:
	var st := _state()
	# Combatant.State: IDLE 0, ATTACK 1, CAST 2, DRAW 3, RELOAD 4, BLOCK 5, DODGE 6, STAGGER 7, YIELD 8, DEAD 9
	var free := _seq == "" and not _dead and st not in [6, 8, 9]
	var main := _weapon_node("main_hand")
	var side := _main_side()
	var type := str(main.get_meta("weapon_type", "")) if main else ""
	var eq := body.get_node_or_null("Equipment") if body else null
	var carry := float(eq.carry_weight()) if eq and eq.has_method("carry_weight") else 0.0
	# Out of a fight the weapon rests: low at the side, on the shoulder, or upright like a walking stick.
	if main and free and carry > 0.01 and eq.has_method("resting_basis") and look.get("seated") != true:
		var turn: Basis = (eq.resting_basis() as Basis) * main.transform.basis.orthonormalized().inverse()
		var spot: Variant = CARRY_AT.get(type)
		if spot != null:
			var chest: Node3D = look.get_slot("chest")
			_place_hand(side, chest.global_position + look.global_basis * ((spot as Vector3) + Vector3(0, 0, 0.35 * look.get_slot("shoulder_l").rotation.x * 0.12)), turn, carry * (1.0 - _w))
		else:
			_turn_hand(side, turn, carry * (1.0 - _w))
	if main and free and side == "r" and not _aims():
		_keep_tip_above_ground(main, look.get_slot("hand_r"))
	# The second hand on the haft of two-handers. On the shoulder one hand is enough.
	var off_grip: Node3D = _marker(main, "OffGrip")
	var sip := _sipping()
	var want_l := (1.0 - carry * (0.0 if type == "crossbow" else 1.0)) if (free and off_grip and st != 4 and sip == null) else 0.0
	_ik_l = _approach(_ik_l, want_l, 14.0 if want_l > _ik_l else 10.0, delta)
	if _ik_l > 0.01 and off_grip:
		_second_hand(main, off_grip, _ik_l)
	# A bow on its way to a shot: the arm out straight behind it.
	var aim_w := float(eq.aim_weight()) if side == "l" and free and eq and eq.has_method("aim_weight") else 0.0
	if aim_w > 0.01:
		var sl: Vector3 = (look.get_slot("shoulder_l") as Node3D).global_position
		var arm: float = ((look.get_slot("elbow_l") as Node3D).position.length() + (look.get_slot("hand_l") as Node3D).position.length()) * _tall()
		var bow: Basis = eq.resting_basis()
		_place_hand("l", sl - bow.z * (arm + _knuckle() * 0.8) * 0.97, bow * main.transform.basis.orthonormalized().inverse(), aim_w)
	# Right hand on the bow string while drawing.
	var string: Node3D = _marker(main, "String") if side == "l" else null
	var want_r := 1.0 if (free and string and st == 3) else 0.0
	_ik_r = _approach(_ik_r, want_r, 18.0, delta)
	if _ik_r > 0.01 and string:
		var draw: float = float(combatant.get("draw_amount")) if combatant else 0.0
		var head: Node3D = look.get_slot("head")
		var anchor := head.global_position + body.global_basis * Vector3(0.06, -0.06, -0.08)
		_solve_arm("r", string.global_position.lerp(anchor, clampf(draw, 0.0, 1.0)), _ik_r)
	_close_fingers(main, type, side, off_grip != null and _ik_l > 0.5, st, delta)


# --- eating and drinking (Sip) ---------------------------------------------------

const SIP_BELT := Vector3(0.2, 0.02, -0.12)       # where the flask hangs, from the hips joint (x to that hand's side)
const SIP_MOUTH := Vector3(0.0, 0.0, -0.062)     # the lips, from the head joint
var _sip_w := 0.0
var _sip_k := 0.0         # 0 at the belt, 1 at the mouth
var _sip_side := "l"
var _sip_eats := false


func _sipping() -> Sip:
	if combatant == null or combatant.get("sip") == null or look.get("seated") == true or (body and body.get("swimming") == true):
		return null
	var s: Sip = combatant.sip
	return s if s.busy() and not s.get("_waiting") else null


## The free hand goes to the belt, up to the mouth, tips the flask, and sinks again, over whatever the body does.
func _sip_layer(delta: float) -> void:
	var s := _sipping()
	var st := _state()
	if s and (_seq != "" or _dead or st in [6, 8, 9]):
		s = null
	if s == null and _sip_w < 0.01:
		return
	if s:
		_sip_side = s.side
		_sip_eats = s.eaten
		var up := smoothstep(Sip.OUT, 0.44, s.t)
		_sip_k = up * (1.0 - smoothstep(Sip.DOWN, Sip.ENDS, s.t))
	var going := s != null and s.t < Sip.ENDS - 0.14
	_sip_w = _approach(_sip_w, 1.0 if going else 0.0, 20.0 if going else 12.0, delta)
	var sx := -1.0 if _sip_side == "l" else 1.0
	var flat := look.global_basis.orthonormalized()
	var k := _tall()
	var head: Node3D = look.get_slot("head")
	var tip := smoothstep(0.55, 1.0, _sip_k)
	# Seen from behind the hero the body would hide it all: the head turns over that shoulder and goes back, the elbow is out.
	var turned := -sx * 0.55 * tip * _sip_w
	head.rotation.y += turned
	head.rotation.x += (0.08 if _sip_eats else 0.34) * tip * _sip_w
	var chest: Node3D = look.get_slot("chest")
	if chest:
		chest.rotation.y += turned * 0.3
	var off: Array[Vector3] = _seen_off(_sip_side)          # Lily's own body: her hand is not where the pivots have it
	var lips := SIP_MOUTH + Vector3(sx * 0.016, 0.0, 0.0)          # every body has its lips a little elsewhere
	if off[0] != Vector3.ZERO:
		lips += Vector3(0.0, 0.016, -0.03)
	else:
		lips.y += 0.012 if str(look.get("sex")) == "female" else -0.004
	var mouth := head.global_transform.orthonormalized() * (lips * k) + off[1]
	var hips: Node3D = look.get_slot("hips")
	var belt := hips.global_position + flat * (Vector3(SIP_BELT.x * sx, SIP_BELT.y, SIP_BELT.z) * k)
	var neck := Vector3.UP
	var face := flat * Basis(Vector3.UP, turned * 1.3)
	var at := mouth + face * Vector3(sx * 0.01, -0.045, -0.075) * k
	if not _sip_eats:
		# The neck of the flask points at the lips; its foot rises as it empties.
		neck = (face * Vector3(-sx * 0.3, lerpf(1.0, -0.06, tip), 0.95 * tip + 0.15)).normalized()
		at = mouth - neck * s.lip * k if s else mouth - neck * 0.09 * k
	at = belt.lerp(at, _sip_k) + flat * Vector3(sx * 0.02, 0.0, -0.13) * sin(_sip_k * PI) * k
	var to := belt + flat * Vector3(sx * 0.12, 0.1, 0.05) - at
	var hand: Node3D = look.get_slot("hand_" + _sip_side)
	_elbow_out = tip * _sip_w
	_place_hand(_sip_side, at - off[0], _round_haft(_sip_side, neck, to if to.length_squared() > 0.01 else Vector3.DOWN), _sip_w)
	_elbow_out = 0.0
	_sip_was = [flat.inverse() * (hand.global_position - look.global_position), flat.inverse() * (head.global_position - look.global_position)]
	if s and is_instance_valid(s.thing) and off[0] != Vector3.ZERO:
		s.thing.position = (s.thing.get_meta(&"at") as Vector3) + hand.global_basis.inverse() * (off[0] as Vector3)


var _touch_at := Vector3.INF
var _touch_out := Vector3.BACK
var _touch_w := 0.0


## The right palm goes flat onto something that stands there, fingers up, until told otherwise (INF). `out`: away from it.
func touch(at: Vector3, out := Vector3.BACK) -> void:
	if at.is_finite():
		_touch_out = out.normalized()
		if _touch_w < 0.01 or not _touch_at.is_finite():
			_touch_place = at
	_touch_at = at


var _touch_place := Vector3.ZERO


func _touch_layer(delta: float) -> void:
	var on := _touch_at.is_finite() and _seq == "" and not _dead
	if not on and _touch_w < 0.004:
		_touch_w = 0.0
		return
	_touch_w = _approach(_touch_w, 1.0 if on else 0.0, 4.5 if on else 6.0, delta)
	var k := _tall()
	var up := (Vector3.UP - _touch_out * _touch_out.y).normalized()
	up = up.rotated(_touch_out, 0.25)                                  # a hand laid on a wall leans inward
	var turn := Basis(_touch_out, -up, _touch_out.cross(-up))          # the right palm faces -X, fingers -Y, thumb -Z
	var wrist := _touch_place + _touch_out * (0.035 * k + 0.12 * (1.0 - _touch_w)) - up * 0.075 * k
	_place_hand("r", wrist + turn * _seat("r") * k, turn, _touch_w)


## In the saddle the feet stay in the stirrups, whatever the hips do over them (RiderMotion.foothold).
func _stirrup_layer(delta: float) -> void:
	var r: RiderMotion = look.get("rides")
	if r == null or _dead or not look.get("seated"):
		return
	var k := _tall()
	for s: String in ["l", "r"]:
		var th: Node3D = look.get_slot("thigh_" + s)
		var an: Node3D = look.get_slot("ankle_" + s)
		var hold := r.foothold(s, th.global_position, (look.get_slot("knee_" + s) as Node3D).position.length() * k, an.position.length() * k, k, delta)
		if hold.is_empty():
			return
		_solve_leg(s, hold[0], hold[3], hold[1])
		an.global_basis = an.global_basis.orthonormalized().slerp((hold[2] as Basis).orthonormalized(), hold[3]).scaled(Vector3.ONE * k)


## On the way into a saddle or out of it (MountVault): over everything else.
func _vault_layer() -> void:
	var v: MountVault = look.get("vault")
	if v == null or _dead:
		return
	var w := v.weight()
	if w < 0.004:
		return
	var now := v.pose()
	for bone: String in now:
		_set_bone(bone, now[bone], w)
	var foot := v.foothold()
	if foot[1] > 0.004:
		_solve_leg(v.near(), foot[0], foot[1])
	var k := _tall()
	for s: String in ["l", "r"]:
		if _weapon_node("main_hand") and _main_side() == s or s == "l" and _weapon_node("off_hand"):
			continue
		var h := v.handhold(s)
		if h[3] < 0.004:
			continue
		var sx := 1.0 if s == "r" else -1.0
		var fingers: Vector3 = h[1]
		var back: Vector3 = h[2]
		var turn := Basis(back * sx, -fingers, (back * sx).cross(-fingers))
		var wrist: Vector3 = h[0] + back * 0.03 * k - fingers * 0.075 * k
		_place_hand(s, wrist + turn * _seat(s) * k, turn, h[3])


var _push := {}          # "l"/"r" -> {spot: where the palm goes, w, at and out: the last of them, in the look's space}


## A palm goes flat onto something that moves, a door: `spot` answers [where, which way it faces]
## in the world in every frame. An empty Callable lets go. Both hands at once if need be.
func push(s: String, spot: Callable) -> void:
	if spot.is_valid():
		_push[s] = {"spot": spot, "w": _push[s].w if _push.has(s) else 0.0, "at": Vector3.INF, "out": Vector3.BACK}
	elif _push.has(s):
		_push[s].spot = Callable()


## Nothing in this hand, and nothing else for it to do.
func hand_free(s: String) -> bool:
	if _seq != "" or _dead or _state() != 0 or look.get("seated") == true:
		return false
	var sip := _sipping()
	if sip and sip.side == s:
		return false
	return not (_weapon_node("main_hand") and _main_side() == s) and not (s == "l" and _weapon_node("off_hand"))


func _push_layer(delta: float) -> void:
	if _push.is_empty():
		return
	var most := 0.0
	for s: String in _push.keys():
		var p: Dictionary = _push[s]
		var on: bool = p.spot.is_valid() and hand_free(s)
		if on:
			var now: Array = p.spot.call()
			on = not now.is_empty()
			if on:
				p.at = look.to_local(now[0])
				p.out = look.global_basis.inverse() * (now[1] as Vector3)
		p.w = _approach(p.w, 1.0 if on else 0.0, 13.0 if on else 7.0, delta)
		if (not on and p.w < 0.01) or not (p.at as Vector3).is_finite():
			if not p.spot.is_valid():
				_push.erase(s)
			continue
		most = maxf(most, p.w)
	# some of the weight goes into it
	var spine: Node3D = look.get_slot("spine")
	if spine:
		spine.rotation.x -= 0.1 * most
	var k := _tall()
	for s: String in _push:
		var p: Dictionary = _push[s]
		if p.w < 0.01 or not (p.at as Vector3).is_finite():
			continue
		var out := (look.global_basis * (p.out as Vector3)).normalized()
		var sx := 1.0 if s == "r" else -1.0
		var up := (Vector3.UP - out * out.y).normalized().rotated(out, 0.2 * sx)
		var turn := Basis(out * sx, -up, (out * sx).cross(-up))      # the palm faces the door, fingers up
		var wrist: Vector3 = look.to_global(p.at) + out * 0.03 * k - up * 0.075 * k
		_place_hand(s, wrist + turn * _seat(s) * k, turn, p.w)


var _sip_was: Array[Vector3] = []       # where the hand and head pivots stood last frame, from the feet
var _sip_off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## How far the hand and head you see are from their pivots, on a model that keeps its own proportions.
func _seen_off(side: String) -> Array[Vector3]:
	var b = look.get_node_or_null("VrmBody")
	if b == null or not b.own or b.skel == null:
		return [Vector3.ZERO, Vector3.ZERO]
	var flat := look.global_basis.orthonormalized()
	if _sip_w < 0.02:
		_sip_was = []
	if _sip_was.size() == 2:
		for i in 2:
			var bone: int = b.bone_of(["hand_" + side, "head"][i])
			if bone >= 0:
				var seen: Vector3 = flat.inverse() * (b.skel.global_transform * b.skel.get_bone_global_pose(bone).origin - look.global_position)
				_sip_off[i] = _sip_off[i].lerp(seen - _sip_was[i], 0.6)
	return [flat * _sip_off[0], flat * _sip_off[1]]


## Where the weapon hand rests out of a fight, from the chest joint, for weapons
## that aren't simply carried in a hanging arm.
const CARRY_AT := {
	"greatsword": Vector3(0.2, 0.06, -0.24), "greatblade": Vector3(0.2, 0.06, -0.24),
	"greataxe": Vector3(0.2, 0.06, -0.24), "maul": Vector3(0.2, 0.06, -0.24),
	"spear": Vector3(0.3, -0.06, -0.26), "halberd": Vector3(0.3, -0.06, -0.26), "staff": Vector3(0.3, -0.06, -0.26),
	"crossbow": Vector3(0.17, -0.1, -0.23),
}


func _close_fingers(main: Node3D, type: String, side: String, second: bool, st: int, delta: float) -> void:
	var g: RefCounted = look.hand_grip() if look.has_method("hand_grip") else null
	if g == null:
		return
	var r := -1.0
	var l := -1.0
	if main and not _dead:
		var thick: Vector2 = look.get_meta(&"grip_r", Vector2(0.016, -1.0))
		if side == "r":
			r = thick.x
		else:
			l = thick.x
			if st == 3:
				r = 0.004       # hooked round the string
		if second:
			l = thick.y
	if _weapon_node("off_hand"):
		l = 0.014
	var reins := str(look.get("holds_reins")) if look.get("seated") == true else ""
	if "r" in reins:
		r = 0.007
	if "l" in reins:
		l = 0.007
	if reins == "" and main == null and combatant and _w > 0.3 and _name != "" and st != 9 and not str(_name).begins_with("g_"):
		r = 0.0                 # bare fists
		l = 0.0
	var sip := _sipping()
	if sip:
		if sip.side == "l":
			l = 0.03
		else:
			r = 0.03
	if look._run > 0.5 and _w < 0.3 and reins == "" and sip == null and look._air < 0.5 and not look.seated:
		r = maxf(r, 0.012)      # running hands close loosely
		l = maxf(l, 0.012)
	g.hold("r", r)
	g.hold("l", l)
	g.tick(delta)


## The left hand round the second grip. The fist can sit at any angle round a
## haft: it takes the one that lets the forearm come in straight.
func _second_hand(main: Node3D, off_grip: Node3D, w: float) -> void:
	var q := off_grip.global_position
	var axis := main.global_basis.y.normalized()
	if str(main.get_meta("weapon_type", "")) == "crossbow":
		axis = -main.global_basis.z.normalized()
	var sh: Node3D = look.get_slot("shoulder_l")
	var from := sh.global_position + look.global_basis * Vector3(-0.14, -0.3, 0.0)     # about where the elbow hangs
	_place_hand("l", q, _round_haft("l", axis, from - q), w)


## A hand closed round a haft along `axis` (thumb that way), its wrist toward `to`.
func _round_haft(s: String, axis: Vector3, to: Vector3) -> Basis:
	var a: Vector3 = Equipment.HAFT
	var b := (Vector3.UP - a * a.y).normalized()
	var hand := Basis(a, b, a.cross(b))
	var up := to - axis * to.dot(axis)
	if up.length_squared() < 1e-5:
		up = Vector3.UP - axis * axis.y
	up = up.normalized()
	return Basis(axis, up, axis.cross(up)) * hand.transposed()


# How far wrists go: bend (radians) and turn of the forearm, shared by elbow and wrist.
const WRIST_BEND := 1.25
const WRIST_TURN := 2.0


## Brings the middle of a fist to `at` with the hand turned as `turn`, elbow where
## it strains the wrist least.
## With `haft` (the weapon's length, in the world) the arm also looks for the elbow
## and the turn round the haft that hold it without wringing the wrist: a blow
## goes where it is meant to, whatever the arm has to do for it.
func _place_hand(s: String, at: Vector3, turn: Basis, w: float, haft := Vector3.ZERO) -> void:
	var sh: Node3D = look.get_slot("shoulder_" + s)
	var el: Node3D = look.get_slot("elbow_" + s)
	var hand: Node3D = look.get_slot("hand_" + s)
	if sh == null or el == null or hand == null or w < 0.004:
		return
	turn = turn.orthonormalized()
	var k := _tall()
	var upper := el.position.length() * k
	var fore := hand.position.length() * k
	var S := sh.global_position
	var to := at - turn * _seat(s) * k - S
	var d := clampf(to.length(), absf(upper - fore) + 0.01, (upper + fore) * 0.998)
	var n := to.normalized().normalized()
	var side := -1.0 if s == "l" else 1.0
	var flat := look.global_basis.orthonormalized() * Basis(Vector3.UP, _spin + _twist)
	var rest := flat * Vector3(side * 0.7, -1.0, 0.35).lerp(Vector3(side * 1.6, -0.25, 0.3), _elbow_out)
	rest = (rest - n * rest.dot(n)).normalized()
	var ease := turn.y - n * turn.y.dot(n)
	var perp := rest + ease * 1.3
	var inward := perp.dot(flat.x) * side       # an elbow doesn't go through the ribs
	if inward < -0.25:
		perp -= flat.x * side * (inward + 0.25)
	perp = (perp - n * perp.dot(n))
	perp = perp.normalized() if perp.length_squared() > 1e-4 else rest
	var a := (upper * upper - fore * fore + d * d) / (2.0 * d)
	var h := sqrt(maxf(upper * upper - a * a, 0.0))
	if haft != Vector3.ZERO:
		var best := INF
		var best_e := 0.0
		var was: float = _elbow_at.get(s, 0.0)
		for i in 9:
			var e := (-0.8 + i * 0.36)
			var strain := _strain(n, rest.rotated(n, e * side), a, h, d, upper, flat, turn) + 0.34 * e * e + 0.35 * (e - was) * (e - was)
			if strain < best:
				best = strain
				best_e = e
		_elbow_at[s] = lerpf(was, best_e, 0.55)
		haft = haft.normalized()
		perp = rest.rotated(n, float(_elbow_at[s]) * side)
		var by := 0.0
		best = _strain(n, perp, a, h, d, upper, flat, turn)
		for i: float in [-1.5, -1.0, -0.5, 0.5, 1.0, 1.5]:
			var strain := _strain(n, perp, a, h, d, upper, flat, Basis(haft, i) * turn) + 0.4 * i * i
			if strain < best:
				best = strain
				by = i
		_roll_at[s] = lerpf(_roll_at.get(s, 0.0), by, 0.55)
		turn = Basis(haft, _roll_at[s]) * turn
	var u := (n * a + perp * h).normalized()
	var f := (n * d - u * upper).normalized()
	var fz := f - u * f.dot(u)
	if fz.length_squared() < 1e-6:
		fz = -flat.z
	var z_axis := -fz.normalized()
	var goal_sh := Basis((-u).cross(z_axis).normalized(), -u, z_axis).orthonormalized()
	var up := (sh.get_parent() as Node3D).global_basis.orthonormalized()
	sh.quaternion = sh.quaternion.slerp((up.inverse() * goal_sh).get_rotation_quaternion(), w)
	_set_forearm(el, hand, goal_sh * Basis(Vector3.RIGHT, u.angle_to(f)), turn, u.angle_to(f), w)


var _elbow_out := 0.0    # 1: the elbow is lifted to the side (drinking)
var _elbow_at := {}      # "l"/"r" -> how far the elbow is raised from hanging (radians)
var _roll_at := {}       # ...and how far the fist is turned round the haft


## What it costs a wrist to hold `turn` with the elbow on the side of `perp`.
static func _strain(n: Vector3, perp: Vector3, a: float, h: float, d: float, upper: float, flat: Basis, turn: Basis) -> float:
	var u := (n * a + perp * h).normalized()
	var f := (n * d - u * upper).normalized()
	var fz := f - u * f.dot(u)
	if fz.length_squared() < 1e-6:
		fz = -flat.z
	var z := -fz.normalized()
	var x := (-u).cross(z).normalized()
	# the forearm's own frame, then how far the hand is bent and rolled from it
	var y := -f
	var rel := Basis(x, y, x.cross(y)).orthonormalized().inverse() * turn
	var q := rel.get_rotation_quaternion()
	var roll := absf(wrapf(2.0 * atan2(q.y, q.w), -PI, PI))
	var tilt := acos(clampf(rel.y.y, -1.0, 1.0))
	return pow(maxf(roll - 0.9, 0.0), 2.0) * 2.0 + pow(maxf(tilt - 0.95, 0.0), 2.0) * 5.0 + roll * 0.05


## Only the wrist and forearm: for a weapon carried in a hanging arm.
func _turn_hand(s: String, turn: Basis, w: float) -> void:
	var el: Node3D = look.get_slot("elbow_" + s)
	var hand: Node3D = look.get_slot("hand_" + s)
	if el == null or hand == null or w < 0.004:
		return
	_set_forearm(el, hand, el.global_basis.orthonormalized(), turn.orthonormalized(), INF, w)


## Splits what the hand has to turn: rolling is shared along the forearm, as
## bones do it, and the wrist bends no further than a wrist can.
func _set_forearm(el: Node3D, hand: Node3D, fore: Basis, turn: Basis, bend: float, w: float) -> void:
	var rel := (fore.inverse() * turn).get_rotation_quaternion()
	var roll := 2.0 * atan2(rel.y, rel.w)
	roll = wrapf(roll, -PI, PI)
	var tilt := rel * Quaternion(Vector3.UP, -roll)
	var ang := tilt.get_angle()
	if ang > PI:
		ang = TAU - ang
	var most := WRIST_BEND if _swing.is_empty() else 1.45
	if ang > most:
		tilt = Quaternion.IDENTITY.slerp(tilt, most / ang)
	roll = clampf(roll, -WRIST_TURN, WRIST_TURN)
	var shared := roll * 0.55
	var el_q := (Quaternion(Vector3.RIGHT, bend) if bend != INF else el.quaternion) * Quaternion(Vector3.UP, shared)
	var hand_q := Quaternion(Vector3.UP, -shared) * tilt * Quaternion(Vector3.UP, roll)
	el.quaternion = el.quaternion.slerp(el_q, w)
	hand.quaternion = hand.quaternion.slerp(hand_q.normalized(), w)


## The middle of a closed fist, seen from the hand pivot.
func _seat(s: String) -> Vector3:
	var thick: Vector2 = look.get_meta(&"grip_r", Vector2(0.016, -1.0))
	return HandGrip.seat(s, thick.x if s == _main_side() else maxf(thick.y, 0.014), _knuckle())


func _knuckle() -> float:
	var g: RefCounted = look.hand_grip() if look.has_method("hand_grip") else null
	return g.knuckle if g else 0.075


## Two-handed: the weapon comes only as far out as the second hand can follow.
func _within_reach(s: String, at: Vector3, turn: Basis) -> Vector3:
	if s != "r" or _ik_l < 0.3:
		return at
	var main := _weapon_node("main_hand")
	var off := _marker(main, "OffGrip")
	if off == null:
		return at
	var q := at + turn * (main.transform.basis.orthonormalized() * off.position) * _tall()
	var sh: Vector3 = (look.get_slot("shoulder_l") as Node3D).global_position
	var el: Node3D = look.get_slot("elbow_l")
	var far := (el.position.length() + (look.get_slot("hand_l") as Node3D).position.length()) * _tall() + 0.03
	var v := q - sh
	return at - v.normalized() * maxf(v.length() - far, 0.0) if v.length() > far else at


## Two-bone IK for a leg: knee forward, shin bending back (negative knee angle).
func _solve_leg(s: String, target: Vector3, w: float, ahead := Vector3.ZERO) -> void:
	var th: Node3D = look.get_slot("thigh_" + s)
	var kn: Node3D = look.get_slot("knee_" + s)
	var an: Node3D = look.get_slot("ankle_" + s)
	var k := _tall()
	var upper := kn.position.length() * k
	var lower := an.position.length() * k
	var S := th.global_position
	var to := target - S
	var d := clampf(to.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.999)
	var n := to.normalized()
	var pole := look.global_basis * Vector3(0, 0, -1) if ahead == Vector3.ZERO else ahead   # knees point ahead
	var a := (upper * upper - lower * lower + d * d) / (2.0 * d)
	var h := sqrt(maxf(upper * upper - a * a, 0.0))
	var perp := pole - n * pole.dot(n)
	if perp.length_squared() < 1e-6:
		return
	var E := S + n * a + perp.normalized() * h
	var T := S + n * d
	var u := (E - S).normalized()
	var f := (T - E).normalized()
	var fz := f - u * f.dot(u)
	if fz.length_squared() < 1e-6:
		fz = look.global_basis.z
	var z_axis := fz.normalized()   # shin swings toward +Z of the thigh frame
	var y_axis := -u
	var x_axis := y_axis.cross(z_axis).normalized()
	var goal := Basis(x_axis, y_axis, z_axis).orthonormalized()
	th.global_basis = th.global_basis.orthonormalized().slerp(goal, w).scaled(Vector3.ONE * k)
	var kr := kn.rotation
	kn.rotation = Vector3(lerp_angle(kr.x, -u.angle_to(f), w), kr.y * (1.0 - w), kr.z * (1.0 - w))


## Two-bone IK: turns shoulder and elbow so the hand's grip point reaches `target`.
func _solve_arm(s: String, target: Vector3, w: float) -> void:
	var sh: Node3D = look.get_slot("shoulder_" + s)
	var el: Node3D = look.get_slot("elbow_" + s)
	var hand: Node3D = look.get_slot("hand_" + s)
	if sh == null or el == null or hand == null:
		return
	var k := _tall()
	var upper := el.position.length() * k
	var fore := (hand.position.length() + 0.065) * k   # to the middle of the palm
	var S := sh.global_position
	var to := target - S
	var d := clampf(to.length(), absf(upper - fore) + 0.01, (upper + fore) * 0.999)
	var n := to.normalized()
	# Elbows point down and out to the side.
	var side := -1.0 if s == "l" else 1.0
	var pole := body.global_basis * Vector3(side * 0.7, -1.0, 0.35)
	var a := (upper * upper - fore * fore + d * d) / (2.0 * d)
	var h := sqrt(maxf(upper * upper - a * a, 0.0))
	var perp := pole - n * pole.dot(n)
	if perp.length_squared() < 1e-6:
		perp = body.global_basis.y
	perp = perp.normalized()
	var E := S + n * a + perp * h
	var T := S + n * d
	var u := (E - S).normalized()
	var f := (T - E).normalized()
	var y_axis := -u
	var fz := f - u * f.dot(u)
	if fz.length_squared() < 1e-6:
		fz = -body.global_basis.z
	var z_axis := -fz.normalized()
	var x_axis := y_axis.cross(z_axis).normalized()
	var goal_sh := Basis(x_axis, y_axis, z_axis).orthonormalized()
	var cur_sh := sh.global_basis.orthonormalized()
	sh.global_basis = cur_sh.slerp(goal_sh, w).scaled(Vector3.ONE * k)
	var bend := u.angle_to(f)
	var er := el.rotation
	el.rotation = Vector3(lerp_angle(er.x, bend, w), lerp_angle(er.y, 0.0, w), lerp_angle(er.z, 0.0, w))
	var hr := hand.rotation
	hand.rotation = Vector3(lerp_angle(hr.x, -0.2, w), hr.y * (1.0 - w), hr.z * (1.0 - w))


# --- blows --------------------------------------------------------------------------
#
# Swings knows where fist, blade, body and hips are at every moment of a blow; here
# they are followed, the feet step under them and the arms are solved to them.
#
#   driver.swing(..., true), then let_go(t)     stay wound up until told
#   driver.swing("down_left", 0.09, 0.16)      wind up for 0.09 s, then cut for 0.16 s

const Swings := preload("res://scripts/characters/anim/swings.gd")
const STANCE_X := 0.13
const FEET_AHEAD := 0.36      # the front foot, metres before the hips
const FEET_BEHIND := 0.34
const STRIDE := 0.8           # a planted foot is left no further behind than this
var _swing: Dictionary = {}   # {name, wind, cut, t, om, now: the sample}; empty = no blow
var _spin := 0.0              # how far a whirl has turned the body (radians)
var _front := "l"             # the foot that stands ahead
var _feet: Dictionary = {}    # "l"/"r" -> {p: where it stands, from, u: 0..1 of its step, len, lift}
var _feet_w := 0.0
var _sunk := Vector2.ZERO     # hips: down and forward
var _heel := 0.0              # the back heel, off the ground


func swing(name_: String, wind: float, cut: float, waiting := false) -> void:
	var rig := _rig()
	if _spin != 0.0 and rig:
		rig.transform = Transform3D.IDENTITY
	_prev_target = {}
	_since = 0.0
	_name = "swing"
	_strike = false
	_spin = 0.0
	_swing = {"name": name_, "wind": maxf(wind, 0.03), "cut": maxf(cut, 0.03), "t": 0.0, "om": 30.0, "stepped": false, "now": {}, "waiting": waiting}
	_rate = 30.0
	for s: String in ["l", "r"]:
		var a: Node3D = look.get_slot("ankle_" + s)
		if a == null:
			_swing = {}
			return
		if _feet_w < 0.3 or not _feet.has(s):
			_feet[s] = {"p": _on_ground(a.global_position), "from": Vector3.ZERO, "u": 1.0, "len": 0.1, "lift": 0.0}


## The blow that was held back, wound up, comes after `t` seconds of windup.
func let_go(t: float) -> void:
	if not _swing.is_empty():
		_swing["waiting"] = false
		_swing["t"] = t


## The weapon has met something in mid-blow: it bites (slows), or a guard or a
## shield throws it back the way it came.
func meet(thrown_back: bool, heavy: bool) -> void:
	if _swing.is_empty():
		return
	_swing["held"] = 0.11 if thrown_back else (0.09 if heavy else 0.05)
	_swing["pace"] = -0.75 if thrown_back else 0.2


func is_swinging() -> bool:
	return not _swing.is_empty()


func _end_swing() -> void:
	if _swing.is_empty():
		return
	var h: Dictionary = _hand.get(_swing.get("side", "r"), {})
	if h.has("pos"):
		h["x"] = _to_cyl(h.pos)
		h["v"] = Vector3.ZERO
	_blade_v = Vector3.ZERO
	_swing = {}
	if absf(_spin) > PI:      # nearly round: no turning back
		var rig := _rig()
		if rig:
			rig.transform = Transform3D(Basis(Vector3.UP, wrapf(_spin, -PI, PI)), rig.position)
	_spin = 0.0


## Guarding with the right foot ahead: the same stance in the mirror.
static func _other_foot_first(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	for part: String in ["thigh", "knee", "ankle"]:
		for s: Array in [["_l", "_r"], ["_r", "_l"]]:
			if p.has(part + s[1]):
				var v: Vector3 = p[part + s[1]]
				out[part + s[0]] = Vector3(v.x, -v.y, -v.z)
	if p.has("hips"):
		out["hips"] = (p.hips as Vector3) * Vector3(1, -0.6, -1)
	return out


func _swing_layer(delta: float) -> void:
	var sw := _swing
	# In the body it slows for a moment; off a guard it springs back.
	var held: float = sw.get("held", 0.0)
	if held > 0.0:
		sw["held"] = held - delta
	sw.t = maxf(float(sw.t) + delta * (float(sw.get("pace", 1.0)) if held > 0.0 else 1.0), float(sw.wind) + 0.001 if held > 0.0 else 0.0)
	var wind: float = sw.wind
	if sw.waiting:
		sw.t = minf(sw.t, wind)
	var s: float = (sw.t - wind) / wind if sw.t < wind else (sw.t - wind) / float(sw.cut)
	sw["s"] = s
	# Slow blows are hauled back slowly; the cut itself is followed closely.
	sw.om = clampf(4.6 / wind, 9.0, 55.0) if s < 0.0 else 62.0
	_rate = maxf(sw.om, 14.0)
	var now := Swings.sample(sw.name, s, _weapon_node("off_hand") != null)
	sw.now = now
	sw["side"] = now._hand
	_spin = now._spin if look.get("seated") != true else 0.0
	_target = now


## The whole figure during a blow: a leap off the ground, a turn on the heel.
func _swing_rig() -> void:
	var rig := _rig()
	if rig == null or _seq != "":
		return
	var hop: float = _swing.now._hop
	var up := 0.0
	if hop > 0.0 and look.get("seated") != true:
		var a: float = _swing.wind * 0.3
		var b: float = _swing.wind + _swing.cut * Swings.contact(_swing.name) * 0.95
		var u := clampf((_swing.t - a) / maxf(b - a, 0.01), 0.0, 1.0)
		up = hop * 4.0 * u * (1.0 - u)
	_swing["up"] = up
	rig.transform = Transform3D(Basis(Vector3.UP, _spin), Vector3(0, up, 0))


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, look.global_position.y, p.z)


## Where a foot belongs under the body as it stands now.
func _stand(s: String, ahead: bool) -> Vector3:
	var x := STANCE_X if s == "r" else -STANCE_X
	return _on_ground(look.global_transform * (Basis(Vector3.UP, _spin) * Vector3(x, 0, -FEET_AHEAD if ahead else FEET_BEHIND)))


func _begin_step(s: String, secs: float, lift: float) -> void:
	var f: Dictionary = _feet[s]
	if float(f.u) >= 1.0:
		f.from = f.p
		f.u = 0.0
		f.len = maxf(secs, 0.05)
		f.lift = lift


func _step_feet(delta: float) -> void:
	var airborne: bool = body != null and not body.is_on_floor() and not body.has_meta(&"planted")
	var on := not _swing.is_empty() and _seq == "" and not _dead and not airborne
	var walks := body != null and Vector2(body.velocity.x, body.velocity.z).length() > 1.2
	_feet_w = _approach(_feet_w, 1.0 if on else 0.0, 24.0 if on else (16.0 if walks else 8.0), delta)
	if _feet_w < 0.01 or _feet.size() < 2 or _dead or _seq != "" or airborne:
		if not on:
			_feet_w = 0.0 if _feet_w < 0.01 else _feet_w
		return
	var k := _tall()
	var back := "r" if _front == "l" else "l"
	if on:
		var sw := _swing
		var c: float = Swings.contact(sw.name)
		var start: float = sw.wind * (0.3 if float(sw.now._hop) > 0.0 else 0.45)
		var land: float = sw.wind + float(sw.cut) * c
		if not sw.stepped:
			# from a run or a turn: first get the feet under the body
			for s: String in ["l", "r"]:
				if (_feet[s].p as Vector3).distance_to(_stand(s, s == _front)) > 0.3 * k:
					_begin_step(s, 0.09, 0.05)
			if sw.t >= start and not sw.waiting:
				start = minf(sw.t, land)      # later than usual if it was held back
				sw.stepped = true
				match str(sw.now._step):
					"pass":
						_feet[back].u = 1.0
						_begin_step(back, land - start, 0.13)
						_front = back
						back = "r" if _front == "l" else "l"
					"in":
						_feet[_front].u = 1.0
						_begin_step(_front, land - start, 0.08)
		elif sw.t > land + 0.02 and float(_feet[_front].u) >= 1.0:
			if not sw.get("landed", false):
				sw["landed"] = true
				stepped.emit(_feet[_front].p, float(sw.now._hop) > 0.0)
			# the foot left behind is drawn up after the blow
			if (_feet[back].p as Vector3).distance_to(_stand(back, false)) > 0.16 * k:
				_begin_step(back, 0.16, 0.05)
	var up: float = _swing.get("up", 0.0) if on else 0.0
	var w := _feet_w * (_w if on else 1.0)
	var hips: Node3D = look.get_slot("hips")
	if on:
		_sunk = Vector2(float(_swing.now._drop), 0.07 * clampf(float(_swing.s) + 0.3, -0.6, 1.0))
		_heel = clampf(float(_swing.s), 0.0, 1.0) * 0.55
	# after the blow it all eases back into the guard
	hips.position.y -= _sunk.x * w
	hips.position.z -= _sunk.y * w      # weight onto the front foot
	for s: String in ["l", "r"]:
		var f: Dictionary = _feet[s]
		var goal := _stand(s, s == _front)
		var lift := 0.0
		if float(f.u) < 1.0:
			f.u = minf(float(f.u) + delta / float(f.len), 1.0)
			var e := smoothstep(0.0, 1.0, float(f.u))
			f.p = (f.from as Vector3).lerp(goal, e)
			lift = sin(float(f.u) * PI) * float(f.lift)
		elif on:
			var gone: Vector3 = f.p - goal
			if gone.length() > STRIDE * k:
				f.p = goal + gone.limit_length(STRIDE * k)
		var ahead := s == _front
		var out := (0.12 if ahead else 0.6) * (-1.0 if s == "r" else 1.0)
		var way := look.global_basis.orthonormalized() * Basis(Vector3.UP, _spin + out)
		# off the ground both knees come up; spent, the back heel does
		var tuck := 0.16 * clampf(up * 4.0, 0.0, 1.0) * (1.0 if ahead else 0.5)
		var heel := 0.0 if ahead else _heel
		var at: Vector3 = f.p + Vector3.UP * (0.072 + up + tuck + lift + heel * 0.1) * k
		if up > 0.0:
			at = at.lerp(goal + Vector3.UP * (0.072 + up + tuck) * k, clampf(up * 3.0, 0.0, 1.0))
		_solve_leg(s, at, w, -way.z)
		var ankle: Node3D = look.get_slot("ankle_" + s)
		var sole := way * Basis(Vector3.RIGHT, -heel - lift * 2.0)
		ankle.global_basis = ankle.global_basis.orthonormalized().slerp(sole, w).scaled(Vector3.ONE * k)


## A foot has come down in a blow (heavy = out of a leap).
signal stepped(at: Vector3, heavy: bool)


func _swing_hand(delta: float) -> void:
	var now: Dictionary = _swing.now
	var s: String = now._hand
	var other := "l" if s == "r" else "r"
	var root := look.global_transform * Transform3D(Basis(Vector3.UP, _spin + _twist), Vector3(0, _swing.get("up", 0.0), 0))
	var cutting: bool = _swing.s >= 0.0
	var pos := _follow_hand(s, now.at, cutting, root, delta)
	var w: float = float(_hand[s].w) * _w
	var at := root * (pos - Vector3(0, _sunk.x * 0.85 * _feet_w, 0))      # the arms sink with the body
	var model := _weapon_node("main_hand")
	if model and s == _main_side():
		var blade := _swing_blade(root, at, cutting, delta)
		var turn := blade * model.transform.basis.orthonormalized().inverse()
		_place_hand(s, _within_reach(s, at, turn), turn, w, blade.y)
	else:      # a fist: the wrist straight behind it
		_solve_arm(s, at, w)
		var hand: Node3D = look.get_slot("hand_" + s)
		hand.quaternion = hand.quaternion.slerp(Quaternion.IDENTITY, w)
	if now.has("rh_free"):
		var p := _follow_hand(other, now.rh_free, false, root, delta)
		_solve_arm(other, root * p, float(_hand[other].w) * _w)
	elif _hand.has(other):
		_hand.erase(other)


## Moves a fist after its goal (body space) and says where it is.
func _follow_hand(s: String, goal: Vector3, close: bool, root: Transform3D, delta: float) -> Vector3:
	var h: Dictionary = _hand.get(s, {})
	if h.is_empty() or float(h.get("w", 0.0)) < 0.02:
		h = {"pos": root.affine_inverse() * (look.get_slot("hand_" + s) as Node3D).global_position, "v": Vector3.ZERO, "w": 0.0, "x": Vector3.ZERO}
	h.w = _approach(float(h.w), 1.0, 30.0, delta)
	var x: Vector3 = h.pos
	var was := x
	if not _swing.has("hv_" + s):
		_swing["hv_" + s] = Vector3.ZERO
	var v: Vector3 = _swing["hv_" + s]
	var om: float = _swing.om
	# Far to go: round the front of the chest and face, not through them.
	var far := smoothstep(0.22, 0.5, Vector2(goal.x - x.x, goal.y - x.y).length())
	if not close:
		goal.z = lerpf(goal.z, minf(goal.z, -0.36), far)
	if close:      # as close behind as the blade is, or the two would come apart
		x = x.lerp(goal, 1.0 - exp(-95.0 * delta))
		v = (x - was) / maxf(delta, 0.001)
	else:
		var steps := int(ceil(om * delta / 0.3))
		var dt := delta / float(steps)
		for i in steps:
			v += ((goal - x) * (om * om) - v * (2.0 * om)) * dt
			x += v * dt
	_swing["hv_" + s] = v
	h.pos = x
	h["vel"] = (x - was) / maxf(delta, 0.001)
	_hand[s] = h
	return x


## The blade during a blow, in the world.
func _swing_blade(root: Transform3D, at: Vector3, cutting: bool, delta: float) -> Basis:
	var now: Dictionary = _swing.now
	var goal: Vector3 = now.rb
	if Swings.LINES.has(_swing.name):
		var lt = combatant.get("lock_target") if combatant else null
		if lt is Node3D and is_instance_valid(lt):
			var to := root.basis.inverse() * (Combat.aim_point_of(lt) - at)
			if to.length_squared() > 0.09 and to.normalized().dot(Swings.AHEAD) > 0.5:
				goal = goal.lerp(to.normalized(), 0.8).normalized()
	var blade := _blade_x.normalized() if _blade_x.length_squared() > 0.001 else goal
	var om: float = 95.0 if cutting else float(_swing.om) * 0.9
	if blade.dot(goal) < -0.4 and not cutting:      # the long way round goes over the top
		goal = (goal + Vector3(0, 1.6, -0.4)).normalized()
	var w := 1.0 - exp(-om * delta)
	if blade.dot(goal) > 0.9999:      # as good as there: slerp finds no clean axis between the two
		blade = blade.lerp(goal, w).normalized()
	else:
		blade = blade.slerp(goal, w).normalized() if blade.dot(goal) > -0.999 else goal
	_blade_x = blade
	var edge: Vector3 = now.re
	edge -= blade * edge.dot(blade)
	if edge.length_squared() > 0.001:
		_edge = _edge.lerp(edge.normalized(), 1.0 - exp(-(60.0 if cutting else 24.0) * delta))
	_edge -= blade * _edge.dot(blade)
	if _edge.length_squared() < 0.0001:
		_edge = blade.cross(Vector3.UP if absf(blade.y) < 0.9 else Vector3.RIGHT)
	_edge = _edge.normalized()
	return (root.basis.orthonormalized() * Basis(_edge, blade, _edge.cross(blade))).orthonormalized()


# --- hand targets -------------------------------------------------------------------
#
# Attack poses place the weapon hand rather than bend the arm: "rh" is
# Vector3(yaw, height, reach) around the body's upright axis (yaw 0 = straight
# ahead, + = toward the body's left, height in metres above the feet, reach
# in metres out from the spine), "rb" the blade direction in body space
# (x right, y up, -z ahead). The springs run in those round coordinates, so
# a swing from the right shoulder to the left hip sweeps around in front of
# the body instead of through it. Arm IK then finds the shoulder and elbow,
# and the wrist turns the weapon onto the blade direction with its edge
# leading the swing. "lh" does the same for a free left hand (fists).

func _hand_layer(delta: float) -> void:
	if body == null:
		return
	var root := look.global_transform
	for s: String in ["r", "l"]:
		var key := s + "h"
		var h: Dictionary = _hand.get(s, {})
		var in_target: bool = _target.has(key)
		var hw: float = h.get("w", 0.0)
		hw = _approach(hw, 1.0 if in_target else 0.0, _rate if in_target else 8.0, delta)
		if hw < 0.004 and not in_target:
			_hand.erase(s)
			continue
		if h.is_empty() or hw < 0.02:
			# Start from wherever the hand is now.
			var hand_node: Node3D = look.get_slot("hand_" + s)
			var local := root.affine_inverse() * hand_node.global_position
			h = {"x": _to_cyl(local), "v": Vector3.ZERO, "pos": local}
		h["w"] = hw
		var goal: Vector3 = h.x
		if in_target:
			goal = _target[key]
			var lag: float = STRIKE_LAG.get("hand_" + s, 0.0) if _strike else 0.0
			if _since < lag and _prev_target.has(key):
				goal = _prev_target[key]
		var x: Vector3 = h.x
		var v: Vector3 = h.v
		var om := _omega()
		var zeta: float = ZETA_STRIKE.arm if _strike else ZETA_SOFT.arm
		var steps := int(ceil(om * delta / 0.35))
		var dt := delta / float(steps)
		for i in steps:
			var e := Vector3(wrapf(goal.x - x.x, -PI, PI), goal.y - x.y, goal.z - x.z)
			v += (e * (om * om) - v * (2.0 * zeta * om)) * dt
			x += v * dt
		x.z = maxf(x.z, 0.16)   # never through the spine
		h.x = x
		h.v = v
		var pos := _from_cyl(x)
		var vel: Vector3 = (pos - (h.pos as Vector3)) / maxf(delta, 0.001)
		h.pos = pos
		h["vel"] = vel
		_hand[s] = h
		var w := hw * _w
		if w < 0.004:
			continue
		var at := root * _pitched(pos)
		var turn: Variant = _weapon_turn(root, vel, delta) if s == _main_side() else null
		if turn == null:
			_solve_arm(s, at, w)
		else:
			_place_hand(s, _within_reach(s, at, turn), turn, w)


## The hand that holds the weapon: bows sit in the left.
func _main_side() -> String:
	var model := _weapon_node("main_hand")
	return "l" if model and str(model.get_meta("weapon_type", "")) == "bow" else "r"


## Aimed weapons follow the aim up and down: the hands turn round the shoulders.
func _pitched(pos: Vector3) -> Vector3:
	if absf(_aim_pitch) < 0.01:
		return pos
	var mid := Vector3(0, 1.4, 0)
	return mid + Basis(Vector3.RIGHT, _aim_pitch) * (pos - mid)


## How the weapon hand has to be turned (in the world) for the weapon to point
## where this moment wants it. null: nothing to say about it.
func _weapon_turn(root: Transform3D, vel: Vector3, delta: float) -> Variant:
	var model := _weapon_node("main_hand")
	if model == null or not model.is_inside_tree():
		return null
	var grip := model.transform.basis.orthonormalized()
	if not _aims() and _target.has("rb"):
		return _swung(root, vel, delta) * grip.inverse()
	var eq := body.get_node_or_null("Equipment")
	if eq and eq.has_method("resting_basis"):
		return (eq.resting_basis() as Basis) * grip.inverse()
	return null


static func _to_cyl(p: Vector3) -> Vector3:
	return Vector3(atan2(-p.x, -p.z), p.y, Vector2(p.x, p.z).length())


static func _from_cyl(c: Vector3) -> Vector3:
	return Vector3(-sin(c.x) * c.z, c.y, -cos(c.x) * c.z)


## The weapon in the world with its blade (+Y) along "rb" and its edge (+X)
## leading the swing.
func _swung(root: Transform3D, vel: Vector3, delta: float) -> Basis:
	var goal_b: Vector3 = _target.get("rb", _blade_x)
	if goal_b.length_squared() < 0.0001:
		goal_b = Vector3(0, 0.7, -0.7)
	if _name.begins_with("thrust"):
		var lt = combatant.get("lock_target") if combatant else null
		if lt is Node3D and is_instance_valid(lt):
			var to: Vector3 = root.basis.inverse() * ((lt as Node3D).global_position + Vector3(0, 1.1, 0) - look.get_slot("hand_r").global_position)
			if to.length_squared() > 0.01:
				goal_b = to.normalized()
	goal_b = goal_b.normalized()
	var om := _omega()
	var zeta: float = ZETA_STRIKE.arm if _strike else ZETA_SOFT.arm
	var steps := int(ceil(om * delta / 0.35))
	var dt := delta / float(steps)
	for i in steps:
		_blade_v += ((goal_b - _blade_x) * (om * om) - _blade_v * (2.0 * zeta * om)) * dt
		_blade_x += _blade_v * dt
	if _blade_x.length_squared() < 0.0001:
		_blade_x = goal_b
	var blade := _blade_x.normalized()
	# The edge leads when the hand moves fast, otherwise it faces ahead
	# (or wherever the pose says with "re").
	var want_edge: Vector3 = _target.get("re", Vector3(0, 0, -1))
	if vel.length() > 1.5:
		want_edge = want_edge.lerp(vel.normalized(), clampf((vel.length() - 1.5) / 3.0, 0.0, 1.0))
	want_edge -= blade * want_edge.dot(blade)
	if want_edge.length_squared() < 0.0001:
		want_edge = _edge
	_edge = _edge.lerp(want_edge.normalized(), 1.0 - exp(-20.0 * delta))
	_edge -= blade * _edge.dot(blade)
	if _edge.length_squared() < 0.0001:
		_edge = blade.cross(Vector3.UP if absf(blade.y) < 0.9 else Vector3.RIGHT)
	_edge = _edge.normalized()
	return (root.basis.orthonormalized() * Basis(_edge, blade, _edge.cross(blade))).orthonormalized()


## However a pose is authored, a blade or hammer head never goes into the floor:
## if the Tip marker is below the ground, the wrist lifts it to rest on it.
func _keep_tip_above_ground(weapon: Node3D, hand: Node3D) -> void:
	var tip := _marker(weapon, "Tip")
	if tip == null:
		return
	var floor_y := look.global_position.y + 0.03
	var hp := hand.global_position
	var v := tip.global_position - hp
	var length := v.length()
	if tip.global_position.y >= floor_y or length < 0.05 or hp.y <= floor_y:
		return
	var axis := v.cross(Vector3.UP)
	if axis.length_squared() < 1e-6:
		return
	var ang := asin(clampf((floor_y - hp.y) / length, -1.0, 1.0)) - asin(clampf(v.y / length, -1.0, 1.0))
	hand.global_basis = Basis(axis.normalized(), ang) * hand.global_basis
