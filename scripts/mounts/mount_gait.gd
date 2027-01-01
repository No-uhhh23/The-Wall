extends RefCounted
## Walks a sculpted animal (MountRig with a "model"): each foot follows a path
## over the ground (planted while it carries weight, then lifted and swung
## forward) and the leg bends at its real joints to reach it, so feet do not
## slide. Works on the rig's pivots: <leg>0 shoulder/hip, <leg>1 elbow/stifle,
## <leg>2 knee/hock, <leg>_foot fetlock, <leg>_hoof.

const WALK := {"fl": 0.0, "fr": 0.5, "hl": 0.75, "hr": 0.25}
const TROT := {"fl": 0.0, "fr": 0.5, "hl": 0.52, "hr": 0.02}      # diagonal pairs land together
const GALLOP := {"fl": 0.62, "fr": 0.72, "hl": 0.0, "hr": 0.1}     # paws: hinds, then fores
const CANTER := {"fl": 0.64, "fr": 0.78, "hl": -0.04, "hr": 0.1}   # hooves: da-da-da-dum
## How each bone turns when the leg folds (+ swings its lower end forward).
const FOLD_FRONT := [-0.18, 0.62, -1.15]
const FOLD_HIND := [0.5, -0.72, 0.62]

var legs := {}         # key -> {p: [Node3D], j: rest joints in body space, ...}
var _air := 0.0
const FEET := ["fl", "fr", "hl", "hr"]
var _ground: RefCounted      # MountGround, when it is out in the world: how high each foot's spot is
var _size := 1.0
var _hang := 0.0       # feet further to the tail (+) or the head, uphill and downhill
var _home := Vector3.ZERO     # where the body rests above the ground


## Where in the stride a leg is: it lands whenever phase + this passes a whole number.
static func offset(key: String, hooved: bool, trot: float, gallop: float) -> float:
	return lerpf(lerpf(WALK[key], TROT[key], trot), (CANTER if hooved else GALLOP)[key], gallop) - 0.25


func setup(pivots: Dictionary, body: Node3D) -> void:
	_home = body.position
	for key: String in WALK:
		var ps: Array = []
		var js: Array = []
		var at := Vector3.ZERO
		for part: String in ["0", "1", "2", "_foot", "_hoof"]:
			var n: Node3D = pivots[key + part]
			at += n.position
			ps.append(n)
			js.append(at)
		legs[key] = {"p": ps, "j": js, "front": key.begins_with("f"), "straight": 0.0}
		# The fold at which this leg is longest: past it a joint would bend the
		# wrong way.
		var seg := _segments(js)
		var fold: Array = FOLD_FRONT if key.begins_with("f") else FOLD_HIND
		var far := 0.0
		for i in 40:
			var f := -0.7 + i * 0.025
			if _end(seg, fold, f).length() > far:
				far = _end(seg, fold, f).length()
				legs[key].straight = f


func stand(ground: RefCounted, hang: float, size: float) -> void:
	_ground = ground
	_size = size
	_hang = hang * _home.y


func animate(body: Node3D, phase: float, trot: float, gallop: float, hooved: bool, speed: float, stride: float, airborne: bool, delta: float) -> void:
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 4.0)
	var amp := clampf(speed / 1.2, 0.0, 1.0)
	var duty := lerpf(lerpf(0.62, 0.4, trot), 0.24, gallop)
	var travel := minf(stride * duty, 1.25)
	body.position.y -= _hang * _hang * 0.5 / maxf(_home.y, 0.1)      # a slanting leg reaches less far down
	var inv := body.transform.affine_inverse()
	var home := (body.get_parent() as Node3D).global_transform
	for key: String in legs:
		var l: Dictionary = legs[key]
		var front: bool = l.front
		var u := fposmod(phase + offset(key, hooved, trot, gallop), 1.0)
		var along := 0.0      # forward of where it stands
		var up := 0.0
		var flick := 0.0      # fetlock folding back
		if u < duty:
			var k := u / duty
			along = travel * (0.5 - k)
			flick = -0.22 * sin(PI * k) * (0.4 + gallop)              # sinks under the weight
			flick -= smoothstep(0.82, 1.0, k) * 0.5
			up = smoothstep(0.85, 1.0, k) * 0.04
		else:
			var k := (u - duty) / (1.0 - duty)
			var e := k * k * (3.0 - 2.0 * k)
			along = travel * (-0.5 + e)
			var hi := sin(PI * pow(k, 0.8))
			up = hi * lerpf(lerpf(0.13, 0.2, trot), 0.34 if front else 0.26, gallop) + (1.0 - k) * 0.04
			flick = -0.5 * (1.0 - k) - hi * lerpf(0.55, 1.1, gallop) + smoothstep(0.7, 1.0, k) * 0.25
		along *= amp
		up *= amp
		flick *= amp
		if _air > 0.0:
			along = lerpf(along, 0.34 if front else -0.42, _air)
			up = lerpf(up, 0.36 if front else 0.2, _air)
			flick = lerpf(flick, -0.9 if front else -0.5, _air)
		along -= _hang * (1.0 - _air) * (1.5 if _hang < 0.0 and not front else 1.0)      # downhill the hind legs step well under it
		if _ground and _air < 1.0:
			up += _ground.under(FEET.find(key), home * Vector3(_home.x + l.j[4].x, 0.0, _home.z + l.j[4].z - along)) / _size * (1.0 - _air)
		_reach(l, inv, along, up, flick, front)


func _reach(l: Dictionary, inv: Transform3D, along: float, up: float, flick: float, front: bool) -> void:
	var j: Array = l.j
	var p: Array = l.p
	var hoof: Vector3 = j[4]
	var cup: Vector3 = (j[3] as Vector3) - hoof                       # fetlock above the hoof
	cup = cup.rotated(Vector3.RIGHT, flick)
	# Where the fetlock must be, from ground space into the body's.
	var goal := inv * (_home + hoof + Vector3(0, up, -along) + cup)
	# The shoulder blade and hip give a little.
	var hip: Vector3 = (j[0] as Vector3) + Vector3(0, clampf(absf(along) * -0.03, -0.03, 0.0), clampf(-along * 0.13, -0.08, 0.08))
	var want := Vector2(goal.z - hip.z, goal.y - hip.y)
	var seg := _segments(j)
	var fold: Array = FOLD_FRONT if front else FOLD_HIND
	var lo: float = l.straight
	var hi := 1.9
	for it in 12:
		var f := (lo + hi) * 0.5
		if _end(seg, fold, f).length() > want.length():
			lo = f
		else:
			hi = f
	var f := (lo + hi) * 0.5
	# In (z, y) a turn by +a about X runs from y towards z.
	var aim := -wrapf(want.angle() - _end(seg, fold, f).angle(), -PI, PI)
	(p[0] as Node3D).position = hip
	var before := 0.0
	for i in 3:
		var a := aim + f * float(fold[i])
		(p[i] as Node3D).rotation = Vector3(a - before, 0, 0)
		before = a
	var tilt := inv.basis.get_euler().x
	(p[3] as Node3D).rotation = Vector3(flick + tilt - before, 0, 0)
	(p[4] as Node3D).rotation = Vector3(flick * 0.35, 0, 0)


func _segments(j: Array) -> Array[Vector2]:
	var seg: Array[Vector2] = []
	for i in 3:
		var d: Vector3 = (j[i + 1] as Vector3) - (j[i] as Vector3)
		seg.append(Vector2(d.z, d.y))
	return seg


func _end(seg: Array[Vector2], fold: Array, f: float) -> Vector2:
	var e := Vector2.ZERO
	for i in 3:
		e += seg[i].rotated(-f * float(fold[i]))
	return e
