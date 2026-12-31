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
var _swing := 0.0                  # the stride, -1..1
var _side := 0.0
var _back := 0.0                   # tilt of the saddle this picture
var _roll := 0.0
var _nod := 0.0
var _hand := 0.0


func step(look: CharacterLook, rig: MountRig, velocity: Vector3, climb: float, delta: float) -> void:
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
	var quiet := clampf(2.7 / maxf(rig.pace, 0.1), 0.5, 1.0)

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
	var riding := _trot * post * 0.075 * quiet + _run * (0.038 + 0.022 * bound * quiet)
	rise = riding + _off
	squash = clampf(-_off / 0.055, 0.0, 1.0)
	beat = seat.origin.y + rise
	_swing = sin(phase)
	_side = sin(phase) * (_walk + 0.35 * _trot)
	_back = tilt.x
	_roll = tilt.z
	fold = 0.05 * _walk + (0.13 + 0.10 * post) * _trot + (0.40 - 0.07 * bound * quiet) * _run + 0.30 * _air + squash * 0.16 - _lean
	_nod = (0.03 * cos(phase * 2.0) * _trot + 0.06 * sin(phase - 0.6) * _run) * quiet
	_hand = (0.10 * sin(phase - 0.4) * _run + 0.04 * sin(phase * 2.0) * (_walk + _trot * 0.5)) * quiet

	var turn := Basis(Vector3.RIGHT, climb)
	look.seat_shift = turn * (seat.origin + Vector3(sin(phase * 2.0) * 0.0, rise, -0.035 * _trot * post - 0.04 * _run + 0.012 * _walk * sin(phase * 2.0)))
	look.seat_pitch = climb * 0.85 + _back * 0.75
	look.seat_roll = _roll * 0.85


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


## Hips, back, neck and arms, on top of how they sit. `armed`: the right arm is about something else.
func pose_body(bones: Dictionary, armed: bool) -> void:
	var hips: Node3D = bones["hips"]
	hips.rotation += Vector3(-fold * 0.34, _swing * 0.05 * (_walk + _trot * 0.5), _side * 0.055)
	var spine: Node3D = bones["spine"]
	spine.rotation += Vector3(-fold * 0.40 - _back * 0.30, -_swing * 0.05 * _walk, -_side * 0.045 - _roll * 0.35)
	var chest: Node3D = bones["chest"]
	chest.rotation += Vector3(-fold * 0.26 - _back * 0.22 - squash * 0.05, 0, -_side * 0.02 - _roll * 0.25)
	# the eyes stay on the way ahead
	var neck: Node3D = bones["neck"]
	neck.rotation += Vector3(fold * 0.45 + _back * 0.10 + _nod * 0.5, 0, _roll * 0.1)
	var head: Node3D = bones["head"]
	head.rotation += Vector3(fold * 0.45 - _nod - squash * 0.10, 0, _side * 0.01)
	for s: String in ["l", "r"]:
		if s == "r" and armed:
			continue
		var way := -1.0 if s == "l" else 1.0
		(bones["shoulder_" + s] as Node3D).rotation += Vector3(fold * 0.75 + _hand - rise * 0.8, 0, way * (0.10 * _run + 0.10 * squash + 0.04 * _trot))
		(bones["elbow_" + s] as Node3D).rotation += Vector3(-_hand * 0.7 + rise * 1.2 + squash * 0.10 - 0.18 * _run, 0, 0)
