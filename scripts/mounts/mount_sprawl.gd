extends RefCounted
## Walks a mount whose legs stick out sideways (the cragback). At a walk the
## diagonal pairs go together and the spine swings with them; at a run it bounds
## like a galloping crocodile: both hinds, a stretch, both fores, a gather. Each
## foot stays where it was put while it carries weight, whatever the back does.

const WALK := {"fl": 0.0, "fr": 0.5, "hl": 0.56, "hr": 0.06}
const BOUND := {"fl": 0.50, "fr": 0.58, "hl": 0.0, "hr": 0.07}
const REACH := 0.80          # the most ground one planted foot covers, sculpt units

var legs := {}               # key -> [pivots 0,1,2/foot.., rest joints in body space]
var _home := Vector3.ZERO
var _air := 0.0
const FEET := ["fl", "fr", "hl", "hr"]
var _ground: RefCounted      # MountGround, when it is out in the world: how high each foot's spot is
var _size := 1.0


func setup(pivots: Dictionary, body: Node3D) -> void:
	_home = body.position
	for key: String in WALK:
		var ps: Array = []
		var js: Array = []
		var at := Vector3.ZERO
		for part: String in ["0", "1", "2", "_foot"]:
			var n: Node3D = pivots[key + part]
			at += n.position
			ps.append(n)
			js.append(at)
		legs[key] = [ps, js]


## The length of one whole stride, sculpt units. A heavy lizard goes faster by
## longer strides, not by whirling its legs: about three a second at most.
static func stride(speed: float, gallop: float) -> float:
	return lerpf(clampf(0.7 + speed * 0.24, 0.8, 2.6), 4.4, gallop)


## The part of a stride a foot stands: no longer than its reach covers, so it never slides.
static func duty(speed: float, gallop: float) -> float:
	return minf(lerpf(0.62, 0.26, gallop), REACH / stride(speed, gallop))


## When in the stride a foot comes down (MountSounds).
static func offset(key: String, gallop: float) -> float:
	return lerpf(WALK[key], BOUND[key], gallop)


func stand(ground: RefCounted, size: float) -> void:
	_ground = ground
	_size = size


func animate(body: Node3D, phase: float, gallop: float, speed: float, airborne: bool, delta: float) -> void:
	_air = move_toward(_air, 1.0 if airborne else 0.0, delta * 4.0)
	var amp := clampf(speed / 1.2, 0.0, 1.0)
	var stand := duty(speed, gallop)
	var travel := stride(speed, gallop) * stand
	var inv := body.transform.affine_inverse()
	var home := (body.get_parent() as Node3D).global_transform
	for key: String in legs:
		var ps: Array = legs[key][0]
		var js: Array = legs[key][1]
		var front := key.begins_with("f")
		var u := fposmod(phase + offset(key, gallop), 1.0)
		var along := 0.0
		var up := 0.0
		var curl := 0.0
		if u < stand:
			along = lerpf(0.5, -0.5, u / stand)
		else:
			var w := (u - stand) / (1.0 - stand)
			along = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, w))
			up = sin(w * PI) * lerpf(0.13, 0.24, gallop)
			curl = sin(w * PI)
		along = along * travel * amp * (1.0 - _air)
		up = up * amp * (1.0 - _air) + _air * 0.10
		var rest: Vector3 = js[2]
		var goal := rest + _home + Vector3(-signf(rest.x) * up * 0.35, up, -along + (0.12 if front else -0.16) * -_air)
		if _ground and _air < 1.0:
			goal.y += _ground.under(FEET.find(key), home * Vector3(goal.x, 0.0, goal.z)) / _size * (1.0 - _air)
		_reach(ps, js, inv * goal, curl * amp * lerpf(0.5, 0.9, gallop) + _air * 0.5, body)


## Shoulder and elbow turn so that the wrist comes to `goal` (body space); the
## foot stays level and its toes trail while it is in the air.
func _reach(ps: Array, js: Array, goal: Vector3, curl: float, body: Node3D) -> void:
	var s: Vector3 = js[0]
	var a := (js[1] as Vector3) - s
	var b := (js[2] as Vector3) - (js[1] as Vector3)
	var to := goal - s
	var d := clampf(to.length(), absf(a.length() - b.length()) + 0.02, a.length() + b.length() - 0.004)
	to = to.normalized()
	var pole := (a - to * a.dot(to)).normalized()          # the elbow stays on the side it was made on
	var x := (a.length_squared() - b.length_squared() + d * d) / (2.0 * d)
	var elbow := to * x + pole * sqrt(maxf(a.length_squared() - x * x, 0.0))
	var q0 := Quaternion(a.normalized(), elbow.normalized())
	var q1 := Quaternion((q0 * b).normalized(), (to * d - elbow).normalized())
	(ps[0] as Node3D).quaternion = q0
	(ps[1] as Node3D).quaternion = q0.inverse() * q1 * q0
	var level := body.quaternion.inverse() * Quaternion(Vector3.RIGHT, -curl)
	(ps[2] as Node3D).quaternion = (q1 * q0).inverse() * level
	(ps[3] as Node3D).quaternion = Quaternion(Vector3.RIGHT, -curl * 0.5)
