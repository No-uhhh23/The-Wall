class_name RiderMotion
extends RefCounted
## How a mount's stride goes through its rider.
##
## The saddle carries the hips: up and down, forward and back, tilting. On top of that a rider rides: at a walk the
## hips swing with the back, at a trot they rise from the saddle every second beat and sink into it on the next, at a
## gallop they stand a little in the stirrups, folded forward, and rock with it. What the saddle does suddenly (a
## landing, a start, rough ground) throws them off it or presses them down, and knees, hips, back and neck take it up.
## The feet stay in the stirrups throughout, so the legs do the work, and the head goes about half as far as the hips.
##
## Mount steps this right after its rig has moved; CharacterLook asks for the pose.

const FOOT := [0.63, 0.085]        # the ankle of somebody just sitting there, down and ahead of the hip, in legs' lengths: in the stirrup
const SPREAD := 0.42
const SPRING := 190.0
const DAMP := 15.0

var rise := 0.0                    # metres the hips are off the saddle, by riding and by being thrown
var heave := 0.0                   # -1..1, what a stride does to loose cloth: up with the bound, down after it
var fold := 0.0                    # radians the trunk is bent forward
var squash := 0.0                  # 0..1, pressed into the saddle
var beat := 0.0                    # tests: how far the hips have gone up from where they sit still, metres

var _off := 0.0                    # thrown off the saddle (+) or pressed into it (-), and how fast
var _off_v := 0.0
var _was := Vector3.INF            # the saddle in the world
var _up := 0.0                     # its speed upward, and forward
var _on := 0.0
var _lean := 0.0                   # starts and stops
var _walk := 0.0
var _trot := 0.0
var _run := 0.0
var _air := 0.0
var _beat_at := 0.0                # where in the stride, radians
var _swing := 0.0                  # the stride, -1..1
var _side := 0.0
var _back := 0.0                   # tilt of the saddle this picture
var _roll := 0.0
var _nod := 0.0
var _hand := 0.0
var _rig: MountRig
var _back_of := {}
var _held := 0.0                   # 0..1, how surely the feet are in the stirrups
var _apart := {"l": 0.0, "r": 0.0}      # how far the knees point out, so that they pass the animal's sides


func step(look: CharacterLook, rig: MountRig, velocity: Vector3, climb: float, delta: float, ground: RefCounted = null) -> void:
	if rig != _rig:
		_rig = rig
		_back_of = RideCloth.back_of(String(rig.look.get("id", "")))
	_held = move_toward(_held, 1.0 if look.vault == null else 0.0, delta * 4.0)
	var seat := rig.seat_now()
	var tilt := seat.basis.get_euler()
	var phase := rig._phase * TAU
	var moving := clampf(rig._speed / 1.5, 0.0, 1.0) * (1.0 - clampf(rig.fly, 0.0, 1.0)) * (0.0 if rig.airborne else 1.0) * (1.0 - clampf(climb, 0.0, 1.0))
	if rig.kind == "ray":
		moving = 0.0
	var ease := 1.0 - exp(-7.0 * delta)
	_run = lerpf(_run, rig._gallop * moving, ease)
	_trot = lerpf(_trot, rig._trot * (1.0 - rig._gallop) * moving, ease)
	_walk = lerpf(_walk, (1.0 - rig._trot) * (1.0 - rig._gallop) * moving, ease)
	_air = lerpf(_air, clampf(rig.fly, 0.0, 1.0) * clampf(rig._speed / 12.0, 0.0, 1.0), ease)
	# the quicker its stride, the stiller and the lower they sit over it
	var quiet := clampf(pow(2.7 / maxf(rig.pace, 0.1), 4.0), 0.32, 1.0)

	# Thrown and caught. The saddle in the world, the ground under it included.
	var here := rig.global_position + seat.origin
	if _was == Vector3.INF or _was.distance_to(here) > 5.0 or delta <= 0.0:
		_was = here
		_up = 0.0
		_on = velocity.length()
	else:
		var up := clampf((here.y - _was.y) / delta, -14.0, 14.0)
		_was = here
		up = lerpf(_up, up, 1.0 - exp(-30.0 * delta))
		_off_v -= clampf(up - _up, -2.2, 2.2) * 0.34
		_up = up
	var n := ceili(delta * 120.0)
	for i in n:
		var h := delta / n
		_off_v += (-_off * SPRING - _off_v * DAMP) * h
		_off += _off_v * h
	if _off < -0.055 or _off > 0.13:
		_off = clampf(_off, -0.055, 0.13)
		_off_v = 0.0

	# Starts press them back, stops throw them forward.
	var on := Vector2(velocity.x, velocity.z).length()
	_lean = lerpf(_lean, clampf((on - _on) / maxf(delta, 0.001) * 0.012, -0.24, 0.16), 1.0 - exp(-5.0 * delta))
	_on = on

	var post := 0.5 - 0.5 * cos(phase - 0.45 * TAU)          # up on one pair of legs, down on the other
	var bound := cos(phase - 0.02 * TAU)                      # +1 between two bounds, when nothing is on the ground
	var riding := _trot * post * 0.095 * quiet + _run * (0.062 + 0.052 * bound * quiet) + _walk * 0.020 * (1.0 + sin(phase * 2.0))
	rise = riding + _off
	squash = clampf(-_off / 0.055, 0.0, 1.0)
	beat = seat.origin.y + rise
	_swing = sin(phase)
	_beat_at = phase
	heave = cos(phase - 0.20 * TAU) * (_run + 0.6 * _trot * absf(cos(phase))) * quiet
	_side = sin(phase) * (1.9 * _walk + 0.35 * _trot)
	_back = tilt.x
	_roll = tilt.z
	fold = (0.11 + 0.17 * sin(phase * 2.0)) * _walk + (0.05 + 0.36 * post) * _trot + (0.54 + 0.14 * (1.0 - quiet) - 0.34 * cos(phase - 0.10 * TAU) * quiet) * _run + (0.52 + 0.09 * bound) * _air + squash * 0.16 - _lean
	_nod = (0.03 * cos(phase * 2.0) * _trot + 0.10 * sin(phase - 0.6) * _run) * quiet
	_hand = (0.34 * sin(phase - 0.4) * _run + 0.10 * sin(phase * 2.0 - 0.5) * (_walk + _trot * 0.5)) * quiet

	var slope: float = ground.pitch if ground else 0.0
	# Uphill they lean into it, downhill they sit back: the trunk stays nearer upright than the saddle.
	fold += clampf(slope * (1.7 if slope > 0.0 else 0.95), -0.48, 0.85)
	var turn: Basis = (ground.basis if ground else Basis()) * Basis(Vector3.RIGHT, climb)
	look.seat_shift = turn * (seat.origin + Vector3(sin(phase) * 0.030 * _walk, rise, -0.035 * _trot * post - _run * (0.045 + 0.035 * sin(phase)) * quiet - clampf(slope, -0.5, 0.6) * 0.09 + 0.012 * _walk * sin(phase * 2.0)))
	look.seat_pitch = climb * 0.85 + _back * 0.75 + slope * 0.55
	look.seat_roll = _roll * 0.85
	if ground:
		look.seat_shift.y += ground.lift
		look.seat_roll += ground.roll * 0.45


## The feet stay where the stirrups are while the hips go up and down over them.
func pose_legs(legs: Dictionary, d: Dictionary, tall: float) -> void:
	var l1: float = d.thigh[0]
	var l2: float = d.shin[0]
	var up := (rise / cos(SPREAD)) / tall
	var on := (0.035 * _trot + 0.04 * _run) / tall
	var down := (l1 + l2) * float(FOOT[0]) + up
	var ahead := (l1 + l2) * float(FOOT[1]) + on * 0.6
	# the saddle's tilt turns the whole rider; the stirrups hang down
	var turned := Vector2(down, ahead).rotated(-_back * 0.35)
	down = turned.x
	ahead = turned.y
	var reach := clampf(Vector2(down, ahead).length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.985)
	var bend := -acos(clampf((reach * reach - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	var hip := atan2(ahead, down) - atan2(l2 * sin(bend), l1 + l2 * cos(bend))
	for s: String in ["l", "r"]:
		var way := -1.0 if s == "l" else 1.0
		legs["thigh_" + s] = Vector3(hip, 0, way * (SPREAD - 0.05 * _run) - _side * 0.03)
		legs["knee_" + s] = Vector3(bend, 0, 0)
		# heels sink as weight comes onto them
		legs["ankle_" + s] = Vector3(0.15 - (hip + bend) * 0.9 + squash * 0.18 + 0.05 * _run, 0, 0)


## For PoseDriver, when everything has moved: where this ankle goes, the way the knee points, how the foot lies, all in
## the world, and how surely. Empty: a mount without stirrups.
func foothold(s: String, hip: Vector3, upper: float, lower: float, tall: float, delta: float) -> Array:
	var iron: Vector3 = _back_of.get("stirrup", Vector3.ZERO)
	if iron == Vector3.ZERO or _held <= 0.0 or not is_instance_valid(_rig):
		return []
	var way := -1.0 if s == "l" else 1.0
	var trunk := _rig.trunk()
	var out := trunk.basis.x * way
	var on := -trunk.basis.z
	# the ball of the foot on the tread, the heel a little below it
	var ankle := trunk * Vector3(iron.x * way, iron.y, iron.z) + trunk.basis.y * (0.085 - 0.02 * squash) * tall - on * 0.050 * tall
	# the leathers swing with the stride, and the lower leg with them
	ankle += on * (0.022 * sin(_beat_at - 0.8 + (0.35 if s == "l" else 0.0)) * (2.2 * _run + 0.7 * _trot + 0.5 * _walk) - 0.05 * _air) * tall
	var to := ankle - hip
	var d := clampf(to.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var n := to.normalized()
	var a := (upper * upper - lower * lower + d * d) / (2.0 * d)
	var h := sqrt(maxf(upper * upper - a * a, 0.0))
	var want := 1.4
	for k in 8:
		var try_it := k * 0.2
		var pole := on + out * try_it
		var knee := hip + n * a + (pole - n * pole.dot(n)).normalized() * h
		if _outside(trunk, knee, 0.075 * tall) and _outside(trunk, knee.lerp(hip + n * d, 0.5), 0.065 * tall):
			want = try_it
			break
	_apart[s] = lerpf(_apart[s], want, 1.0 - exp(-6.0 * delta))
	var foot := trunk.basis * Basis(Vector3.UP, -way * (0.12 + 0.25 * float(_apart[s]))) * Basis(Vector3.RIGHT, 0.24 + squash * 0.16 + _run * (0.05 + 0.16 * sin(_beat_at - 0.3)))
	return [ankle, on + out * float(_apart[s]), foot, smoothstep(0.0, 1.0, _held)]


func _outside(trunk: Transform3D, p: Vector3, thick: float) -> bool:
	var q := trunk.affine_inverse() * p - (_back_of.seat as Vector3)
	q.y += RideCloth.DEEP
	return Vector2(q.x, q.y).length() > RideCloth.reach(_back_of.rad, q.x, q.y, q.z) + thick


## Hips, back, neck and arms, on top of how they sit. `armed`: the right arm is about something else.
func pose_body(bones: Dictionary, armed: bool) -> void:
	var hips: Node3D = bones["hips"]
	hips.rotation += Vector3(-fold * 0.34, _swing * 0.07 * (_walk * 1.5 + _trot * 0.6), _side * 0.095)
	var spine: Node3D = bones["spine"]
	spine.rotation += Vector3(-fold * 0.40 - _back * 0.30, -_swing * (0.09 * _walk + 0.07 * _trot + 0.05 * _run), -_side * 0.085 - _roll * 0.35)
	var chest: Node3D = bones["chest"]
	chest.rotation += Vector3(-fold * 0.26 - _back * 0.22 - squash * 0.05, -_swing * (0.05 * _walk + 0.05 * _trot + 0.04 * _run), -_side * 0.02 - _roll * 0.25)
	# the eyes stay on the way ahead
	var neck: Node3D = bones["neck"]
	neck.rotation += Vector3(fold * 0.45 + _back * 0.10 + _nod * 0.5, 0, _roll * 0.1)
	var head: Node3D = bones["head"]
	head.rotation += Vector3(fold * 0.45 - _nod - squash * 0.10, 0, _side * 0.01)
	for s: String in ["l", "r"]:
		if s == "r" and armed:
			continue
		var way := -1.0 if s == "l" else 1.0
		(bones["shoulder_" + s] as Node3D).rotation += Vector3(fold * 0.75 + _hand - rise * 1.3, 0, way * (0.10 * _run + 0.10 * squash + 0.04 * _trot + rise * 1.2))
		(bones["elbow_" + s] as Node3D).rotation += Vector3(-_hand * 0.7 + rise * 2.0 + squash * 0.10 - 0.18 * _run, 0, 0)
