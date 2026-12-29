class_name MobPoses
extends RefCounted
## What the hidden mounts can do on top of MobMotion's walk and blows: wings
## with real fingers that fold along the back, open in a fight and carry them
## in the air; a second joint in a long neck; and lying down, which is how
## they sleep, how they give in when beaten, and how they let you up.
## MobMotion poses the animal first, then this, then the legs reach their feet.
## Sculpts: tools/sculpt/beasts_mount.py (Wing).

## Set by whoever drives the body.
var lie_goal := 0.0          # 1: lying down
var lie_speed := 0.8         # how fast it goes down or gets up
var asleep := false          # head on the ground
var fly := 0.0               # 0 on its feet .. 1 in the air
var rise := 0.0              # m/s up, while flying
var wide := 0.0              # holds the wings open on the ground, 0..1
var ridden := false          # has a rider: longer strides at the gallop
var leap := false            # off the ground but not flying: a jump

## Read by the rider's saddle.
var lie := 0.0
var heave := 0.0             # how far the wing beat lifts the body, rig metres

const FOLD_ARM := 86.0       # degrees back from straight out, each part folded
const FOLD_FORE := -72.0
const FOLD_HAND := 86.0
const FOLD_PITCH := 0.27      # its tip down over the rump
const FOLD_ROLL := 1.38      # the folded wing lies flat against the flank

var _m: MobMotion
var _rig: MobRig
var _wings := false
var _rest_deg := {}          # joint -> degrees back from straight out, spread
var _open := 0.0
var _beat := 0.0
var _amp := 0.0
var _glide := 0.0
var _bank := 0.0
var _nose := 0.0
var _leap := 0.0


func _init(to: MobMotion) -> void:
	_m = to
	_rig = to.rig
	_wings = _rig.pivots.has("wing_r_arm")
	if _wings:
		var at: Dictionary = _rig.sculpt.rest
		_rest_deg = {"arm": _back(at["wing_r_arm"] - at["wing_r"]), "fore": _back(at["wing_r_tip"] - at["wing_r_arm"]),
			"hand": _rig.sculpt.info.get("wings", [4.0, 31.0, 58.0, 86.0])}


static func _back(v: Vector3) -> float:
	return rad_to_deg(atan2(v.z, v.x))


func pose(delta: float) -> void:
	lie = move_toward(lie, lie_goal, delta * lie_speed)
	var down := smoothstep(0.0, 1.0, lie)
	var h := _m._hip
	var t := _rig._t
	var body: Node3D = _rig.pivots["body"]
	var neck: Node3D = _rig.pivots["neck"]
	var head: Node3D = _rig.pivots["head"]
	var tall: bool = _rig.pivots.has("neck2")

	_flight(delta)
	if fly > 0.01:
		_nose = lerpf(_nose, clampf(rise * 0.045, -0.55, 0.42), 1.0 - exp(-3.0 * delta))
		_bank = lerpf(_bank, clampf(-_rig.turn_rate * 0.20, -0.65, 0.65), 1.0 - exp(-3.5 * delta))
		body.rotation = body.rotation.lerp(Vector3(_nose, 0.0, _bank), fly)
		body.position.y += heave
		# The neck reaches out along the way it is going.
		var reach := fly * (0.45 if tall else 0.22)
		neck.rotation = neck.rotation.lerp(Vector3(-reach - _nose * 0.35, clampf(_rig.turn_rate * 0.10, -0.3, 0.3), -_bank * 0.3), fly)
		head.rotation = head.rotation.lerp(Vector3(reach * 1.1 - _nose * 0.3, clampf(_rig.turn_rate * 0.10, -0.3, 0.3), -_bank * 0.35), fly)
		for l in _m.legs:
			if l.front:
				_m._hold(l, fly, Vector3(-l.side * 0.02, 0.52 * h, 0.22 * h), -1.0)
			else:
				_m._hold(l, fly, Vector3(-l.side * 0.03, 0.62 * h + heave, 0.78 * h), -1.45)
	_leap = move_toward(_leap, float(leap), delta * 5.0)
	if _leap > 0.01:
		# Forelegs gathered, hind legs trailing; the back follows the arc.
		body.rotation.x += clampf(rise * 0.05, -0.35, 0.40) * _leap
		for l in _m.legs:
			_m._hold(l, _leap, Vector3(0.0, 0.42 * h, -0.10 * h) if l.front else Vector3(0.0, 0.34 * h, 0.55 * h), -0.9 if l.front else -1.2)
	if tall:
		# The lower joint has taken the whole bend; the upper one shares it.
		var bend := neck.rotation
		_rig._pose("neck2", Vector3(bend.x * 0.45, bend.y * 0.55, 0.0))
		neck.rotation = Vector3(bend.x * 0.65, bend.y * 0.55, bend.z)
	if down > 0.001:
		var low := h - float((_rig.shape.get("body", Vector3(0.3, 0.3, 0.7)) as Vector3).y) * 0.62
		var hoof: bool = _rig.sculpt.info.get("hoof", false)
		var breath := sin(t * (0.9 if asleep else 1.6)) * 0.012
		body.position.y += -low * down + breath * down
		body.rotation = body.rotation.lerp(Vector3(0.02, 0.0, 0.0), down)
		var drop := (0.62 if tall else 0.75) + (0.16 if asleep else 0.0)
		neck.rotation = neck.rotation.lerp(Vector3(-drop, 0.30 * float(asleep), 0.0), down)
		if tall:
			(_rig.pivots["neck2"] as Node3D).rotation = Vector3((-0.75 - 0.10 * float(asleep)) * down, 0.35 * float(asleep) * down, 0.0)
		head.rotation = head.rotation.lerp(Vector3((1.12 if tall else 0.62), 0.0, 0.0), down)
		for l in _m.legs:
			if l.front:
				# A cat's forelegs lie out in front; a stag folds its under it.
				_m._hold(l, down, Vector3(l.side * 0.06 * h, 0.0, (0.10 if hoof else -0.42) * h), -0.6 if hoof else 0.0)
			else:
				_m._hold(l, down, Vector3(l.side * 0.16 * h, 0.0, -0.22 * h), 0.0)
	if _wings:
		_pose_wings(delta, down)


## The beat itself: down hard and up easy, long glides when fast or sinking.
func _flight(delta: float) -> void:
	if not _wings:
		heave = 0.0
		return
	var speed := _rig.move_speed
	var glide := smoothstep(14.0, 24.0, speed) * smoothstep(4.0, -1.0, rise)
	glide = maxf(glide, smoothstep(-3.0, -8.0, rise))
	_glide = lerpf(_glide, glide, 1.0 - exp(-1.8 * delta))
	var slow := 1.0 / sqrt(maxf(_rig.size, 0.6))
	_beat = fmod(_beat + delta * TAU * slow * lerpf(1.25, 0.55, _glide) * (1.0 + clampf(rise, 0.0, 10.0) * 0.045), TAU * 64.0)
	_amp = lerpf(_amp, fly * lerpf(1.0, 0.16, _glide), 1.0 - exp(-4.0 * delta))
	heave = -sin(_beat + 0.35 * sin(_beat)) * 0.10 * _amp


func _pose_wings(delta: float, down: float) -> void:
	var r := _m.ready()
	var b := _m.blow()
	var want := wide
	match _rig.action:
		&"breath": want = maxf(want, maxf(r, b) * 0.75)
		&"alert": want = maxf(want, maxf(r, b))
		&"gore": want = maxf(want, maxf(r * 0.7, _m.arc()))
		&"tail": want = maxf(want, maxf(r, b) * 0.45)
	want = maxf(want, 0.04 * _m._gallop * _m.stepping)
	_open = lerpf(_open, clampf(want, 0.0, 1.0) * (1.0 - down), 1.0 - exp(-7.0 * delta))
	var t := _rig._t
	var flap := sin(_beat + 0.35 * sin(_beat))
	var lift := maxf(cos(_beat), 0.0) * _amp          # on the way up the hand draws in
	var fold := clampf((1.0 - _open) * (1.0 - minf(fly * 1.5, 1.0)), 0.0, 1.0)      # open well before it has left the ground behind
	var fanning: float = sin(t * 7.0) * 0.10 * _open * (1.0 - fly)
	for sk: String in ["l", "r"]:
		var sg := 1.0 if sk == "r" else -1.0
		# Each part turned in the plane of the wing, then the plane stood up.
		var arm := lerpf(0.0, FOLD_ARM - float(_rest_deg.arm), fold) + 8.0 * lift
		var fore := lerpf(0.0, FOLD_FORE - float(_rest_deg.fore), fold) - 14.0 * lift
		var hand := lerpf(0.0, FOLD_HAND - float(_rest_deg.hand[0]), fold) + 16.0 * lift
		var up := fold * FOLD_ROLL + fold * sin(t * 0.8 + sg) * 0.015
		up += flap * 0.62 * _amp + 0.12 * fly + 0.10 * _glide * fly + 0.42 * _open * (1.0 - fly) + fanning
		up += _bank * sg * 0.25 * fly
		var root := "wing_" + sk
		_turn(root, Basis(Vector3.RIGHT, FOLD_PITCH * fold) * Basis(Vector3.BACK, sg * up) * Basis(Vector3.RIGHT, -0.10 * cos(_beat) * _amp) * Basis(Vector3.UP, -sg * deg_to_rad(arm)))
		_turn(root + "_arm", Basis(Vector3.BACK, sg * (sin(_beat - 0.7) * 0.22 * _amp - 0.10 * _open)) * Basis(Vector3.UP, -sg * deg_to_rad(fore - arm)))
		_turn(root + "_tip", Basis(Vector3.BACK, sg * (sin(_beat - 1.2) * 0.34 * _amp - 0.12 * _open)) * Basis(Vector3.UP, -sg * deg_to_rad(hand - fore)))
		for i in 4:
			var spread: float = float(_rest_deg.hand[i]) - float(_rest_deg.hand[0])
			var shut := lerpf(spread, 5.0 * i, fold) - spread - lift * 0.18 * spread
			_turn(root + "_f%d" % i, Basis(Vector3.BACK, sg * sin(_beat - 1.5 - 0.15 * i) * 0.12 * _amp) * Basis(Vector3.UP, -sg * deg_to_rad(shut)))


func _turn(key: String, how: Basis) -> void:
	var p: Node3D = _rig.pivots[key]
	p.position = _rig._rest[key][0]
	p.basis = how
