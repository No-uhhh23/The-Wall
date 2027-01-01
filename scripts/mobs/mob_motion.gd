class_name MobMotion
extends RefCounted
## How monsters with legs move: feet that stay where they are put, and attacks
## with weight in them. MobRig owns the pivots; this poses them every frame.
##
## Feet. Every leg knows its joints in the rest pose. A walk cycle says where
## each foot is on the ground (planted and sliding back exactly as fast as the
## body moves on, or swinging forward); the body is posed on top, and the legs
## are bent to reach their feet. So a body that crouches, rears, twists or
## leans does it over planted feet. Gaits change with speed: a four-beat walk,
## a trot, a gallop with all feet off the ground.
##
## Attacks. ready() is the wind-up: the pose is reached early, then held and
## tightened until the blow. blow() is the strike: it snaps past its mark and
## settles during the hold. Both take a delay in seconds, so force travels:
## hips, then chest, then head or hand, then jaws.
##
## Signs: +x lifts a part that points forward, swings a hanging limb forward,
## and leans an upright one back.

## [walk, trot, gallop] places in the stride for front left, front right,
## hind left, hind right.
const QUAD_BEAT := [[0.25, 0.75, 0.0, 0.5], [0.0, 0.5, 0.5, 0.0], [0.42, 0.54, 0.0, 0.1]]

var rig: MobRig
var legs: Array[Dictionary] = []
var variant := ""            # which way to perform the current attack
var _shut := 0.0
const WIND_REST := 1.15           # how far to its left the cloak streams as sculpted (radians from straight back)
var _gale: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _gale_v := 0.0
var left_turn := false       # swings alternate sides
var beat := 0.0              # place in the stride, 0..1
var stepping := 0.0          # 0 standing .. 1 moving
var _speed := 0.0            # rig-size metres a second, smoothed
var _turn := 0.0
var _hip := 0.5              # hip height
var _stride := 0.5           # how far a planted foot travels
var _duty := 0.6             # share of the stride a foot is down
var _gallop := 0.0
var _trot := 0.0
var _heavy := 0.0            # 0 light .. 1 huge
var poses: MobPoses          # wings, flight, lying down: the hidden mounts only


func _init(to: MobRig) -> void:
	_shut = float(to.shape.get("shut", 0.0))
	rig = to
	_heavy = clampf((rig.size - 1.0) / 2.0, 0.0, 1.0)
	match rig.plan:
		"quadruped":
			for i in 4:
				var k := "leg%d" % i
				var front := i < 2
				# Two-part legs (bosses) stand straight; say which way they fold.
				_add_leg([k + "_u", k + "_l", k + "_f"], "body", 1.0 if front else -1.0, i)
				legs[-1]["front"] = front
		"biped":
			for i in 2:
				var sk := "lr"[i]
				_add_leg(["thigh_" + sk, "knee_" + sk, "foot_" + sk], "hips", 1.0, i)
		"arachnid":
			for i in rig._legs.size():
				_add_spider_leg(i)
	if not legs.is_empty():
		_hip = 0.0
		for l in legs:
			_hip += (l.hip as Vector3).y + float(l.up)
		_hip = maxf(_hip / legs.size(), 0.15)
	if rig.sculpt and rig.def.get("yields", false):
		poses = MobPoses.new(self)


# --- The attack's clock ----------------------------------------------------

func start(info: Dictionary) -> void:
	variant = ""
	var id := String(info.get("id", ""))
	var lunge := float(info.get("lunge", 0.0))
	var leap: bool = info.get("kind", "") == "leap"
	match rig.plan + "/" + String(rig.action):
		"quadruped/gore":
			if leap or id in ["pounce", "leap", "lunge"]:
				variant = "pounce"
			elif lunge >= 5.0:
				variant = "charge"
			elif id == "maul":
				variant = "maul"
			elif id.ends_with("sweep"):
				variant = "sweep"
				left_turn = not left_turn
		"quadruped/bite":
			if id == "swipe":
				variant = "paw"
			elif id == "tongue":
				variant = "tongue"
		"quadruped/tail":
			if not id.begins_with("tail"):
				variant = "stomp"
		"biped/smash":
			if leap:
				variant = "leap"
			elif "blade" in rig.features or "hammer" in rig.features:
				variant = "chop"
			elif id == "bash":
				variant = "bash"
			elif info.get("kind", "") in ["line", "breath"]:
				variant = id
		"biped/swipe":
			left_turn = not left_turn
			if id in ["thrust", "bash"]:
				variant = id
			elif left_turn and not ("blade" in rig.features or "hammer" in rig.features):
				variant = "left"
			elif left_turn:
				variant = "back"
		"serpent/strike":
			left_turn = not left_turn
		"arachnid/pinch":
			left_turn = not left_turn
			variant = "scythes" if "scythes" in rig.features else "claws"
			if id == "crush":
				variant = "both"
		"arachnid/bite", "arachnid/spit":
			variant = id if id in ["ram", "noon", "erupt"] else ""
		"arachnid/pounce":
			variant = "leap" if leap else ""
	if rig.plan == "quadruped" and "spines" in rig.features and rig.action == &"tail" and info.get("kind", "") == "projectile":
		variant = "quills"
	if rig.action == &"alert" and info.get("kind", "") == "breath":
		variant = "breath"


## 0..1 (a little over): the wind-up. Quickly into the pose, then tension.
func ready(late := 0.0) -> float:
	if rig.action == &"":
		return 0.0
	var t := rig._act_t - late
	var w := rig._act_len.x
	if t < w:
		var x := clampf(t / w, 0.0, 1.0)
		var reach := 1.0 - pow(1.0 - minf(x / 0.72, 1.0), 2.4)
		return reach + 0.12 * smoothstep(0.6, 1.0, x)
	return maxf(0.0, 1.12 * (1.0 - (t - w) / maxf(rig._act_len.y * 0.7, 0.03)))


## 0..1 (a little over): the blow, its follow-through and the way back.
func blow(late := 0.0) -> float:
	if rig.action == &"":
		return 0.0
	var t := rig._act_t - late - rig._act_len.x
	if t <= 0.0:
		return 0.0
	var s := maxf(rig._act_len.y, 0.04)
	var h := rig._act_len.z
	if t < s:
		var x := t / s
		return x * x * (3.0 - 2.0 * x) * 1.1 if s > 0.25 else (1.0 - pow(1.0 - x, 2.2)) * 1.1
	t -= s
	if t < h:
		return 1.0 + 0.1 * exp(-t * 9.0) * cos(t * 17.0)
	return 1.0 - smoothstep(0.0, 1.0, (t - h) / maxf(rig._act_len.w, 0.05))


## 0..1..0 over the strike: the moment of flight, or of greatest speed.
func arc(late := 0.0, tail := 0.0) -> float:
	if rig.action == &"":
		return 0.0
	var x := (rig._act_t - late - rig._act_len.x) / maxf(rig._act_len.y + tail, 0.05)
	return sin(PI * x) if x > 0.0 and x < 1.0 else 0.0


## Shivering with effort at the end of a wind-up.
func _strain() -> float:
	if rig.act_phase != 0 or rig.act_pt < 0.55:
		return 0.0
	return sin(rig._t * 47.0) * 0.012 * (rig.act_pt - 0.55) / 0.45


# --- Legs ------------------------------------------------------------------

func _add_leg(keys: Array, on: String, fold: float, index: int) -> void:
	if not rig.pivots.has(keys[0]):
		return
	var hip: Vector3 = rig._rest[keys[0]][0]
	var upper: Vector3 = rig._rest[keys[1]][0]
	var up := 0.0            # height of the leg's parent above the ground
	var n: Node3D = rig.pivots[on]
	while n != rig and n != null:
		up += n.position.y
		n = n.get_parent() as Node3D
	var has_foot: bool = rig.pivots.has(keys[2])
	var lower: Vector3
	var ankle := Vector3.ZERO     # from the foot's place on the ground up to the ankle
	if has_foot:
		lower = rig._rest[keys[2]][0]
		var j := hip + upper + lower
		ankle = Vector3(0.0, j.y + up, 0.0)
		var g: Vector3 = rig.sculpt.toe.get(keys[2], Vector3(j.x, 0.0, j.z - ankle.y * 0.4)) if rig.sculpt else Vector3(j.x, 0.0, j.z)
		ankle.z = j.z - g.z
	else:
		lower = Vector3(0.0, -(hip.y + up + upper.y), 0.0)
	var foot := hip + upper + lower + Vector3(0.0, up, 0.0) - ankle
	var line := _ang(upper + lower)
	var a0 := _ang(upper)
	var off := angle_difference(line, a0)
	legs.append({"u": keys[0], "l": keys[1], "f": keys[2] if has_foot else "", "on": on, "hip": hip, "up": up, "index": index,
		"a": Vector2(upper.y, upper.z).length(), "b": Vector2(lower.y, lower.z).length(), "ru": a0, "rl": _ang(lower),
		"fold": signf(off) if absf(off) > 0.03 else fold, "ankle": ankle, "foot": foot, "side": signf(hip.x),
		"at": Vector3.ZERO, "pitch": 0.0, "hold": 0.0, "pose": Vector3.ZERO, "pose_pitch": 0.0, "down": true, "straight": absf(off) <= 0.03})


func _add_spider_leg(i: int) -> void:
	var key: String = rig._legs[i][0]
	var h: Array = rig._rest[key + "_h"]
	var thigh: Vector3 = rig._rest[key + "_k"][0]
	var hip: Vector3 = h[0]
	var up: float = rig.pivots["body"].position.y
	var yaw: float = h[1].y
	var out := Vector3(cos(yaw), 0.0, -sin(yaw))
	var a0: float = h[1].z + atan2(thigh.y, thigh.x)
	var knee := hip + out * cos(a0) * thigh.length() + Vector3(0.0, sin(a0) * thigh.length(), 0.0)
	var foot: Vector3
	if rig.sculpt:
		var e: Array = rig.sculpt.info.legs[i][2]
		foot = Vector3(e[0], e[1], e[2])
	else:
		var down: float = a0 + rig._rest[key + "_k"][1].z
		foot = knee + out * cos(down) * ((knee.y + up) / -sin(down))
		foot.y = 0.0
	var shin := foot - Vector3(0.0, up, 0.0) - knee
	legs.append({"u": key + "_h", "l": key + "_k", "f": "", "on": "body", "hip": hip, "up": up, "index": i, "yaw": yaw,
		"a": thigh.length(), "b": shin.length(), "ru": a0, "rl": atan2(shin.y, Vector2(shin.x, shin.z).length() * signf(shin.dot(out))),
		"foot": foot, "side": float(rig._legs[i][2]), "along": float(rig._legs[i][3]), "at": Vector3.ZERO, "pitch": 0.0, "hold": 0.0,
		"pose": Vector3.ZERO, "pose_pitch": 0.0, "down": true})


static func _ang(v: Vector3) -> float:
	return atan2(v.z, v.y)


## Advances the stride and puts every foot where the stride wants it.
var _flat := 1.0


func _step(delta: float, reach: float, quick: float) -> void:
	var v := rig.move_speed / maxf(rig.size, 0.1)
	_speed = lerpf(_speed, v, clampf(delta * 9.0, 0.0, 1.0))
	_turn = lerpf(_turn, clampf(rig.turn_rate, -6.0, 6.0), clampf(delta * 7.0, 0.0, 1.0))
	var spread := 0.0
	for l in legs:
		spread = maxf(spread, Vector2(l.foot.x, l.foot.z).length())
	var pace := _speed + absf(_turn) * spread * 0.8
	stepping = lerpf(stepping, smoothstep(0.08, 0.45, pace), clampf(delta * 8.0, 0.0, 1.0))
	# Same shape of stride at the same speed for its size (Froude).
	var fr := pace / sqrt(_hip * 9.8 / maxf(rig.size, 0.3))
	if rig.plan == "quadruped":
		_trot = smoothstep(0.55, 0.95, fr)
		_gallop = smoothstep(1.7, 2.6, fr)
		_duty = lerpf(lerpf(0.66, 0.48, _trot), 0.32, _gallop)
	elif rig.plan == "biped":
		_trot = smoothstep(0.7, 1.2, fr)
		_duty = lerpf(0.62, 0.36, _trot)
	else:
		_duty = lerpf(0.62, 0.45, smoothstep(0.8, 2.5, fr))
	var longest := 1.35
	if poses and poses.ridden:           # three times as fast as it ever ran at you: long bounds, not a blur of legs
		var flat_out := smoothstep(2.6, 7.0, fr)
		_duty = lerpf(_duty, 0.20, flat_out)
		longest = lerpf(longest, 1.7, flat_out)
	_stride = minf(_hip * (0.45 + 0.75 * fr) * reach, _hip * longest * reach)
	if poses and poses.ridden:           # the quicker the bounds, the flatter: no back flies up and down like a hammer
		var w := TAU * pace * _duty / maxf(_stride, 0.05)
		_flat = lerpf(_flat, clampf(10.0 / maxf(w * w, 1.0) / (0.10 * _hip * rig.size), 0.12, 1.0), 1.0 - exp(-5.0 * delta))
	beat = fposmod(beat + delta * pace * _duty / maxf(_stride, 0.05) * quick, 1.0)
	rig._phase = beat * TAU
	var dir := rig.move_dir
	for l in legs:
		var foot: Vector3 = l.foot
		# How the ground passes under this foot, turning included.
		var go := dir * _speed + Vector3(foot.z, 0.0, -foot.x) * _turn
		go = go / maxf(pace, 0.05)
		var p := fposmod(beat + _place(l), 1.0)
		var down := p < _duty
		var s: float
		var lift := 0.0
		var pitch := 0.0
		if down:
			var x := p / _duty
			s = 0.5 - x
			pitch = -0.55 * smoothstep(0.62, 1.0, x)
		else:
			var x := (p - _duty) / (1.0 - _duty)
			s = -0.5 + x * x * (3.0 - 2.0 * x)
			lift = sin(PI * pow(x, 0.8))
			pitch = lerpf(-0.55, 0.12, smoothstep(0.0, 1.0, x)) - 0.75 * lift
		if down and not l.down and stepping > 0.5:
			_footfall()
		l.down = down
		l.at = (go * _stride * s + Vector3(0.0, lift * _hip * lerpf(0.2, 0.34, minf(fr * 0.5, 1.0)), 0.0)) * stepping
		l.pitch = pitch * stepping
		l.hold = 0.0
		l.pose = Vector3.ZERO
		l.pose_pitch = 0.0


func _place(l: Dictionary) -> float:
	var i: int = l.index
	if rig.plan == "quadruped":
		var a: float = QUAD_BEAT[0][i]
		a += wrapf(QUAD_BEAT[1][i] - a, -0.5, 0.5) * _trot
		return a + wrapf(QUAD_BEAT[2][i] - a, -0.5, 0.5) * _gallop
	if rig.plan == "biped":
		return 0.5 * i
	return float(rig._legs[i][1]) / TAU + 0.07 * float(l.along)


func _footfall() -> void:
	if rig.size >= 1.3 or _gallop > 0.5:
		rig.sound_beat.emit(&"footfall", clampf(0.25 + 0.3 * _heavy + 0.25 * stepping * minf(_speed * 0.2, 1.0), 0.0, 1.0))


## Holds a foot at an offset from its standing place instead of the stride.
func _hold(l: Dictionary, amount: float, at: Vector3, pitch := 0.0) -> void:
	l.hold = maxf(l.hold, clampf(amount, 0.0, 1.0))
	l.pose = at
	l.pose_pitch = pitch


## A mount on uneven ground (MountGround): how high each foot's place is, and how far the feet hang towards the tail.
var _ground: RefCounted
var _size := 1.0
var _hang := 0.0


func stand(ground: RefCounted, hang: float, size: float) -> void:
	_ground = ground
	_size = size
	_hang = hang * _hip


## Bends every leg from the posed body to its foot.
func _plant() -> void:
	if legs.is_empty():
		return
	if rig.dead:             # a corpse's legs are MobDeath's
		for l in legs:
			rig._pose(l.u)
			rig._pose(l.l)
			if l.f != "":
				rig._pose(l.f)
		return
	var on: Node3D = rig.pivots[legs[0].on]
	var body: Transform3D = (rig.pivots["root"] as Node3D).transform * on.transform
	var inv := body.affine_inverse()
	var lean := body.basis.get_euler().x
	for l in legs:
		var k: float = l.hold
		var at: Vector3 = (l.foot as Vector3) + (l.at as Vector3).lerp(l.pose, k)
		if _ground:
			var firm := 1.0 - (maxf(poses.fly, float(poses.leap)) if poses else 0.0)
			if firm > 0.0:
				at.z += _hang * firm
				at.y += _ground.under(l.index, rig.global_transform * Vector3(at.x, 0.0, at.z)) / _size * firm
		if l.has("yaw"):
			_reach_spider(l, inv * at)
			continue
		var pitch := lerpf(l.pitch, l.pose_pitch, k)
		var ankle := at + Basis(Vector3.RIGHT, pitch) * (l.ankle as Vector3)
		var to: Vector3 = inv * ankle - (l.hip as Vector3)
		# Out to the side first, then the fold in the leg's own plane.
		var rest_out: float = (l.foot as Vector3).x + (l.ankle as Vector3).x - (l.hip as Vector3).x
		var side := clampf(atan2(to.x - rest_out, maxf(-to.y, 0.05)), -0.9, 0.9)
		to = Basis(Vector3.BACK, -side) * to
		var a: float = l.a
		var b: float = l.b
		var d := clampf(Vector2(to.y, to.z).length(), absf(a - b) + 0.02, (a + b) * 0.998)
		var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
		var line := _ang(to)
		var pu := line + float(l.fold) * bend
		var knee := Vector2(cos(pu), sin(pu)) * a
		var end := Vector2(cos(line), sin(line)) * d
		var turn_u := angle_difference(l.ru, pu)
		var turn_l := angle_difference(l.rl, atan2(end.y - knee.y, end.x - knee.x)) - turn_u
		(rig.pivots[l.u] as Node3D).basis = Basis(Vector3.BACK, side) * Basis(Vector3.RIGHT, turn_u)
		(rig.pivots[l.u] as Node3D).position = rig._rest[l.u][0]
		rig._pose(l.l, Vector3(wrapf(turn_l, -PI, PI), 0.0, 0.0))
		if l.f != "":
			rig._pose(l.f, Vector3(wrapf(pitch - lean - turn_u - turn_l, -PI, PI), 0.0, 0.0))


func _reach_spider(l: Dictionary, foot: Vector3) -> void:
	var to := foot - (l.hip as Vector3)
	var yaw := atan2(-to.z, to.x)
	var turn := clampf(angle_difference(l.yaw, yaw), -0.9, 0.9)
	var flat := Vector2(to.x, to.z).length()
	var a: float = l.a
	var b: float = l.b
	var d := clampf(Vector2(flat, to.y).length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var line := atan2(to.y, flat)
	var pu := line + acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var knee := Vector2(cos(pu), sin(pu)) * a
	var end := Vector2(cos(line), sin(line)) * d
	var turn_u := angle_difference(l.ru, pu)
	var turn_l := angle_difference(l.rl, atan2(end.y - knee.y, end.x - knee.x)) - turn_u
	rig._pose(l.u, Vector3(0.0, turn, turn_u))
	rig._pose(l.l, Vector3(0.0, 0.0, wrapf(turn_l, -PI, PI)))


# --- Four legs -------------------------------------------------------------

func quadruped(delta: float) -> void:
	var by: float = (rig.shape.get("body", Vector3(0.4, 0.4, 0.7)) as Vector3).y
	var h := _hip
	_step(delta, 1.0, 1.0)
	var g := stepping
	var t := rig._t
	var slow := lerpf(1.0, 0.6, _heavy)
	var breath := sin(t * 2.2 * slow)
	var calm := 1.0 - g
	# Looks about: hold a direction, then turn quickly to another.
	var look := _glance(t * 0.55 * slow) * 0.5 * calm
	var trot_bob := cos(beat * TAU * 2.0)
	var bound := sin(beat * TAU)
	var pos := Vector3(0.0, 0.0, 0.0)
	pos.y += (trot_bob * 0.030 * (1.0 - _gallop) + (0.05 + bound * 0.10) * _gallop * _flat) * h * g + breath * 0.008
	pos.x = sin(beat * TAU) * 0.035 * h * g * (1.0 - _trot) + sin(t * 0.7) * 0.012 * calm
	var rot := Vector3(cos(beat * TAU) * 0.13 * _gallop * sqrt(_flat) * g, sin(beat * TAU) * 0.035 * g * (1.0 - _gallop), sin(beat * TAU) * 0.03 * g * (1.0 - _gallop))
	rot.z -= clampf(_turn * 0.045, -0.18, 0.18) * g
	var neck := Vector3(0.05 * calm + breath * 0.025 - 0.10 * _gallop * g + trot_bob * 0.035 * g, look, 0.0)
	neck.x -= rot.x * 0.6
	neck.y += clampf(_turn * 0.12, -0.35, 0.35)
	var head := Vector3(-0.05 * _gallop * g - rot.x * 0.4 - trot_bob * 0.03 * g, look * 0.7, sin(t * 0.43) * 0.05 * calm)
	var jaw := 0.03 + 0.03 * maxf(breath, 0.0) + 0.12 * _gallop * g
	var tail := Vector3(-0.10 * g, sin(t * 1.6) * 0.2 * calm + sin(beat * TAU) * 0.12 * g - clampf(_turn * 0.15, -0.4, 0.4), 0.0)
	var ear := 0.0
	var wing := 0.0
	var crest := 0.0       # quills lifted
	var strain := _strain()
	if rig.graze > 0.0:                          # head down, pulls at the grass, looks up again
		var q := smoothstep(0.0, 1.0, rig.graze) * calm
		var low: float = _graze_angle()
		neck = neck.lerp(Vector3(-low + 0.05 * sin(t * 2.6), look * 0.25, 0.0), q)
		head = head.lerp(Vector3(low * 0.30 + 0.05 * sin(t * 5.2), 0.0, 0.0), q)
		jaw += 0.10 * q * maxf(sin(t * 5.2), 0.0)
		rot.x -= 0.06 * q
		pos.y -= 0.05 * h * q

	match rig.action:
		&"bite":
			if variant == "paw":
				_paw(1.0, h, pos, rot, neck, head)
				var o := _out
				pos = o[0]; rot = o[1]; neck = o[2]; head = o[3]
				jaw += 0.45 * ready() + 0.3 * blow()
			elif variant == "tongue":
				var r0 := ready()
				var b0 := arc(-0.02, rig._act_len.z)
				pos += Vector3(0.0, -0.18 * r0 * h, 0.16 * r0 - 0.14 * b0)
				rot.x += 0.16 * r0 + 0.05 * b0
				head.x += 0.12 * r0
				jaw += 0.25 * r0 + 0.6 * b0
				_tongue(b0)
			else:
				# Weight sinks onto the hind legs and the neck coils; the hips
				# drive, the neck whips out, the jaws close last and hold.
				var r1 := ready()
				var b1 := blow()
				var b2 := blow(0.025)
				pos += Vector3(0.0, (-0.24 * r1 - 0.10 * b1) * h, (0.24 * r1 - 0.42 * b1) * by)
				rot.x += 0.13 * r1 - 0.13 * b1 + strain
				neck.x += 0.42 * ready(0.04) - 0.34 * b2
				head.x += -0.32 * ready(0.06) + 0.30 * b2
				var open := smoothstep(0.35, 0.95, ready(0.08))
				jaw += 0.75 * open * (1.0 - smoothstep(0.55, 0.95, blow(0.02)) * 0.92) + 0.55 * arc(0.0) * float(rig.act_phase == 1)
				if rig.act_phase >= 2:   # worries what it has hold of
					var shake := exp(-rig.act_pt * 2.0) if rig.act_phase == 2 else 0.0
					head.y += sin(rig._act_t * 34.0 * slow) * 0.22 * shake
					neck.y += sin(rig._act_t * 34.0 * slow - 0.7) * 0.10 * shake
				ear = maxf(r1, b1)
				tail.x += 0.25 * r1
				_brace(b1, h, 0.30)
		&"gore":
			ear = maxf(ready(), blow())
			match variant:
				"pounce":
					# Belly to the ground, haunches bunched and shifting; then
					# the whole length thrown through the air, forepaws first.
					var r1 := ready()
					var fly := arc(0.0, 0.05)
					var b1 := blow()
					var wiggle := sin(rig._act_t * 15.0) * 0.07 * float(rig.act_phase == 0) * smoothstep(0.35, 0.8, rig.act_pt)
					pos += Vector3(wiggle * 0.5, -0.46 * r1 * h + fly * 0.75 * h - 0.16 * b1 * h * float(rig.act_phase >= 2), (0.30 * r1 - 0.10 * b1) * by)
					rot.x += -0.08 * r1 + 0.34 * fly * cos(PI * minf(rig.act_pt, 1.0) * float(rig.act_phase == 1)) - 0.10 * b1 * float(rig.act_phase >= 2)
					rot.y += wiggle
					neck.x += -0.12 * r1 + 0.22 * fly
					head.x += 0.16 * r1 + 0.10 * fly
					jaw += 0.2 * r1 + 0.75 * fly
					tail.x += 0.15 * r1 - 0.35 * fly
					for l in legs:
						if l.front:
							var out := Vector3(l.side * 0.05, 0.42 * h, -0.75 * h)
							_hold(l, maxf(fly * 1.4, r1), Vector3(0.0, 0.0, -0.16 * r1 * h).lerp(out, clampf(fly * 1.3, 0.0, 1.0)), 0.75 * fly)
						else:
							_hold(l, maxf(fly * 1.4, r1), Vector3(l.side * 0.05 * r1, 0.0, -0.12 * r1 * h).lerp(Vector3(0.0, 0.34 * h, 0.85 * h), clampf(fly * 1.3, 0.0, 1.0)), -1.1 * fly)
				"charge":
					# Head down, pawing at the ground; the run; the toss.
					var r1 := ready()
					var up := blow(maxf(rig._act_len.y - 0.06, 0.0))
					var run := clampf(blow() - up, 0.0, 1.0)
					var paws := sin(maxf(rig._act_t, 0.0) * 9.0) * smoothstep(0.1, 0.35, rig.act_pt) * float(rig.act_phase == 0)
					pos += Vector3(0.0, (-0.12 * r1 - 0.08 * run + 0.05 * up) * h, 0.20 * r1 * by)
					rot.x += -0.12 * r1 - 0.08 * run + 0.17 * up
					neck.x += -0.42 * r1 - 0.42 * run + 0.55 * up
					head.x += -0.38 * r1 - 0.36 * run + 0.34 * up
					head.y += sin(rig._act_t * 5.0) * 0.12 * r1
					for l in legs:
						if l.index == 0:
							_hold(l, r1, Vector3(0.0, maxf(paws, 0.0) * 0.22 * h, paws * 0.34 * h), -0.5 * maxf(paws, 0.0))
						elif float(rig.act_phase) == 0.0:
							_hold(l, r1, Vector3.ZERO)
				"maul":
					_paw(1.5, h, pos, rot, neck, head)
					var o := _out
					pos = o[0]; rot = o[1]; neck = o[2]; head = o[3]
					jaw += 0.8 * ready() + 0.4 * blow()
				"sweep":
					# The head goes down and far out to one side, and the whole
					# front of the animal swings the tusks across the ground.
					var r1 := ready()
					var b1 := blow()
					var b2 := blow(0.03)
					var side := 1.0 if left_turn else -1.0
					pos += Vector3(side * (0.10 * r1 - 0.16 * b1) * h, (-0.16 * r1 - 0.10 * arc()) * h, (0.16 * r1 - 0.26 * b1) * by)
					rot += Vector3(-0.09 * r1 - 0.04 * b1 + strain, side * (0.24 * r1 - 0.40 * b1), side * (0.07 * r1 - 0.12 * b1))
					neck += Vector3(-0.30 * r1 - 0.14 * b1, side * (0.38 * r1 - 0.62 * b1), 0.0)
					head += Vector3(-0.26 * r1 + 0.10 * b2, side * (0.34 * ready(0.05) - 0.62 * b2), side * (0.22 * r1 - 0.42 * b2))
					jaw += 0.5 * b2
					_brace(b1, h, 0.26)
				_:
					# Chin tucked, horns levelled; then a hooking lift.
					var r1 := ready()
					var b1 := blow()
					var b2 := blow(0.03)
					pos += Vector3(0.0, (-0.18 * r1 + 0.05 * b1) * h, (0.26 * r1 - 0.46 * b1) * by)
					rot.x += -0.13 * r1 + 0.17 * b1 + strain
					neck += Vector3(-0.52 * r1 + 0.42 * b1, 0.10 * r1 - 0.20 * b2, 0.0)
					head += Vector3(-0.46 * r1 + 0.52 * b2, 0.0, 0.18 * r1 - 0.42 * b2)
					jaw += 0.1 * r1 + 0.25 * b2
					_brace(b1, h, 0.34)
		&"tail":
			if variant == "stomp":
				# Rears, hangs, and drops its whole weight on its forefeet.
				var r1 := ready()
				var b1 := blow()
				pos += Vector3(0.0, (0.34 * r1 - 0.24 * b1) * h, 0.22 * r1 * by)
				rot.x += 0.46 * r1 - 0.15 * b1 + strain
				neck.x += -0.10 * r1 - 0.20 * blow(0.04)
				head.x += -0.12 * r1 + 0.08 * b1
				jaw += 0.4 * r1
				for l in legs:
					if l.front:
						_hold(l, maxf(r1 * 1.5, b1), Vector3(l.side * 0.08 * b1, 0.85 * h * r1, -0.10 * r1 * h), -1.0 * r1)
					else:
						_hold(l, maxf(r1, b1), Vector3(l.side * 0.05, 0.0, -0.10 * r1 * h))
			else:
				# Coils away, then the hips throw the tail round, joint by joint.
				var r1 := ready()
				var b1 := blow()
				rot.y += 0.55 * r1 - 1.25 * b1
				pos.y -= (0.16 * r1 + 0.10 * b1) * h
				neck.y += -0.55 * r1 + 0.75 * b1
				head.y += -0.2 * r1 + 0.3 * b1
				rot.z += 0.10 * r1 - 0.14 * b1
				tail += Vector3(0.12 * r1, -0.55 * r1, 0.0)
				if "spines" in rig.features:      # every quill on end, shaking
					wing = maxf(r1, b1) + sin(rig._act_t * 44.0) * 0.06 * r1
				if variant == "quills":          # they stand straight up and rattle before they go
					rot.y -= 0.55 * r1 - 1.25 * b1      # its back is to you already (Mob, "rump")
					rot.x -= 0.16 * r1 + 0.10 * b1
					neck.y -= -0.55 * r1 + 0.75 * b1
					var shake := smoothstep(0.35, 0.9, r1) * (1.0 - b1)
					wing = 0.9 * maxf(r1, b1) + sin(rig._act_t * 52.0) * 0.16 * shake
					crest = -0.75 * maxf(r1, b1) + sin(rig._act_t * 41.0) * 0.10 * shake
		&"breath":
			# Fills its chest, then leans into the blast and sweeps it.
			var r1 := ready()
			var b1 := blow()
			var sweep := sin(rig._act_t * 2.1) * 0.16 * b1
			pos += Vector3(0.0, (0.05 * r1 - 0.14 * b1) * h, (0.30 * r1 - 0.26 * b1) * by)
			rot.x += 0.17 * r1 - 0.09 * b1
			neck += Vector3(0.50 * ready(0.04) - 0.32 * blow(0.02), sweep, 0.0)
			head += Vector3(-0.42 * r1 + 0.26 * b1 + sin(t * 31.0) * 0.012 * b1, sweep * 0.6, 0.0)
			jaw += 0.18 * r1 + 0.85 * blow(0.01)
			wing = 0.5 * r1 + 0.3 * b1
			_brace(b1, h, 0.22)
		&"alert":
			var a := maxf(ready() * 0.7, blow())
			pos += Vector3(0.0, -0.06 * a * h, 0.12 * ready() * by - 0.08 * blow() * by)
			rot.x += 0.08 * a
			neck.x += 0.34 * a
			head.x += 0.22 * ready() - 0.12 * blow()
			head.y += sin(rig._act_t * 26.0) * 0.05 * blow()
			jaw += 0.7 * blow(0.03)
			ear = a
			wing = a
			_brace(a, h, 0.12)
	# A blow taken: the body rocks back over its feet, the head snaps away.
	var f := rig.flinch
	rot.x += f * 0.12
	pos.y -= f * 0.10 * h
	neck += Vector3(f * 0.30, f * 0.18 * rig.fall_side, 0.0)
	head += Vector3(-f * 0.25, 0.0, f * 0.25 * rig.fall_side)
	jaw += f * 0.35

	rig._pose("root")
	rig._pose("body", rot, pos)
	rig._pose("neck", neck)
	rig._pose("head", head)
	if _shut > 0.0:      # lips that meet while nothing is going on
		jaw -= _shut * (1.0 - clampf(jaw * 3.0 - 0.2, 0.0, 1.0))
	rig._pose("jaw", Vector3(-jaw, 0.0, 0.0))
	for sk: String in ["l", "r"]:
		var sg := 1.0 if sk == "r" else -1.0
		var twitch := maxf(0.0, sin(t * 0.9 + sg) - 0.93) * sin(t * 30.0) * 3.0
		rig._pose("ear_" + sk, Vector3(-0.9 * ear + twitch * 0.4, sg * (0.25 * look + 0.2 * ear), 0.0))
		var flap := sin(t * 1.2) * 0.05 + wing * 0.9
		rig._pose("wing_" + sk, Vector3(crest, 0.0, sg * flap))
		rig._pose("wing_" + sk + "_tip", Vector3(0.0, -sg * wing * 0.6, 0.0))
	var n := rig._tail.size()
	for i in n:
		var whip := 0.0
		if rig.action == &"tail" and variant != "stomp":
			whip = (1.35 * blow(0.02 + i * 0.022) - 0.55 * ready(i * 0.03)) / n * 2.0
			whip += -0.5 * arc(0.03 * i, 0.1)
		var lag := sin(t * 1.6 - i * 0.8) * 0.14 * calm + sin(beat * TAU - i * 0.7) * 0.10 * g
		rig._pose(rig._tail[i], Vector3(tail.x / (i + 1.0) + sin(beat * TAU * 2.0 - i) * 0.05 * g, (tail.y if i == 0 else tail.y * 0.5) + lag + whip, 0.0))
	if rig.pivots.has("trunk0"):
		_trunk(g, calm)
	if rig.pivots.has("veil_r"):
		# Folded back along the neck; thrown open to frighten, and half open in flight.
		var open := maxf(maxf(ear, wing), maxf(_gallop * g * 0.7, f))
		if rig.action == &"tail":
			open = maxf(ready(), blow())
		rig.veil = lerpf(rig.veil, open, 1.0 - exp(-delta * 9.0))
		for sk: String in ["l", "r"]:
			var sg := 1.0 if sk == "r" else -1.0
			rig._pose("veil_" + sk, Vector3(0.0, -sg * 1.05 * (1.0 - rig.veil), sg * (0.10 - 0.18 * rig.veil) + sin(t * 5.0 + sg) * 0.03))
	if variant != "tongue" and rig.pivots.has("tongue"):
		_tongue(0.0)
	if poses:
		poses.pose(delta)
	_plant()


var _out := []


## On its back in the water with whatever it treasures on its chest: paws up,
## chin tucked, the tail stirring, rocked by the ripples.
func float_on_back() -> void:
	var k := smoothstep(0.0, 1.0, rig.afloat)
	var t := rig._t
	var by: float = (rig.shape.get("body", Vector3(0.4, 0.4, 0.7)) as Vector3).y
	var deep := _hip * 2.0 + by * 0.1
	rig._nudge("root", Vector3(0.05 * sin(t * 0.8) * k, 0.0, PI * k + 0.10 * sin(t * 0.6) * k), Vector3(0.0, (deep - by * 0.35 + 0.02 * sin(t * 1.1)) * k, 0.0))
	rig._nudge("neck", Vector3(-0.62 * k, 0.12 * sin(t * 0.5) * k, 0.0))
	rig._nudge("head", Vector3(-0.50 * k, 0.0, 0.10 * sin(t * 0.7) * k))
	for l in legs:
		var front: bool = l.index < 2
		(rig.pivots[l.u] as Node3D).rotation.x += (0.75 if front else -0.55) * k + 0.08 * sin(t * 1.4 + l.index) * k
		(rig.pivots[l.l] as Node3D).rotation.x += (1.0 if front else 0.5) * k
	for i in rig._tail.size():
		rig._nudge(rig._tail[i], Vector3(0.10 * k, 0.16 * sin(t * 1.2 - i * 0.7) * k, 0.0))


## A mammoth's trunk: swings with the walk, feels about while it stands, curls
## up out of the way before a blow, and stands straight up when it calls.
func _trunk(g: float, calm: float) -> void:
	var t := rig._t
	var call := 0.0
	var tuck := 0.0
	match rig.action:
		&"alert":
			call = maxf(ready(), blow())
		&"tail":
			call = ready() * (1.0 - blow())
		&"gore", &"bite":
			tuck = maxf(ready(), blow())
	var feel := calm * smoothstep(0.1, 0.8, sin(t * 0.31)) * (1.0 - call) * (1.0 - tuck)
	for i in 4:
		var x := sin(t * 0.9 - i * 0.7) * 0.08 * calm + (sin(beat * TAU * 2.0 - i * 0.9) * 0.13 + 0.10) * g
		x += feel * [0.30, 0.10, 0.30, 0.55][i] + tuck * [0.15, 0.85, 1.1, 1.1][i] + call * [1.25, 0.75, 0.25, -0.45][i]
		var y := (sin(t * 0.6 - i * 0.6) * 0.14 * calm + sin(beat * TAU - i * 0.7) * 0.17 * g) * (1.0 - call) * (1.0 - tuck)
		rig._pose("trunk%d" % i, Vector3(x + rig.flinch * 0.3, y, 0.0))


## A bear's swat: up on the hind legs, one paw raised, brought down across.
func _paw(size: float, h: float, pos: Vector3, rot: Vector3, neck: Vector3, head: Vector3) -> void:
	var r := ready()
	var b := blow()
	var hand := 1.0 if left_turn else -1.0
	if rig.act_phase == 0 and rig._act_t < 0.02:
		left_turn = not left_turn
	pos += Vector3(-hand * 0.10 * r + hand * 0.12 * b, (0.22 * r * size - 0.16 * b) * h, 0.16 * r - 0.24 * b)
	rot += Vector3(0.34 * r * size - 0.16 * b, -hand * 0.22 * r + hand * 0.34 * b, hand * 0.12 * r - hand * 0.18 * b)
	neck += Vector3(-0.12 * r - 0.10 * b, hand * 0.10 * r, 0.0)
	head += Vector3(-0.18 * r + 0.14 * b, 0.0, 0.0)
	for l in legs:
		if not l.front:
			_hold(l, maxf(r, b), Vector3(l.side * 0.06, 0.0, 0.0))
		elif l.side == hand:
			var high := Vector3(hand * 0.34 * h, 1.05 * h * size, -0.42 * h)
			var through := Vector3(-hand * 0.42 * h, 0.0, -0.62 * h)
			_hold(l, maxf(r * 1.4, b), high * r + through * b + Vector3(0.0, 0.5 * h * arc(), -0.5 * h * arc()), -0.2 * r + 0.5 * arc())
		else:
			_hold(l, maxf(r * 1.4, b), Vector3(0.0, 0.40 * h * r * size, -0.10 * h * r), -0.9 * r)
	_out = [pos, rot, neck, head]


## The feet dig in for a blow: one forefoot steps into it, the hind push.
func _brace(b: float, h: float, step: float) -> void:
	var r := ready()
	for l in legs:
		var k := maxf(r, b)
		if l.front:
			var lead: bool = (l.index == 0) == left_turn
			_hold(l, k, Vector3(l.side * 0.05 * h * k, 0.4 * h * arc() * float(lead), -(step if lead else 0.0) * h * b))
		else:
			_hold(l, k, Vector3(l.side * 0.05 * h * k, 0.0, 0.10 * h * b), -0.35 * b)


## The toad's tongue: out like a whip, back with a snap.
func _tongue(b: float) -> void:
	var p: Node3D = rig.pivots.get("tongue")
	if p:
		rig._pose("tongue", Vector3(-0.06 * b, 0.0, 0.0))
		p.scale = Vector3(1.0 - 0.45 * b, 1.0 - 0.4 * b, 1.0 + 4.6 * b)


## A wandering look: holds, then moves on. -1..1.
## How far down the neck must turn for the mouth to reach the ground.
func _graze_angle() -> float:
	if _graze_down < 0.0:
		var n: Node3D = rig.pivots.get("neck")
		var hd: Node3D = rig.pivots.get("head")
		if n == null or hd == null:
			_graze_down = 0.0
		else:
			var high: float = (rig.shape.get("leg_len", 0.4) as float) + (rig.shape.get("body", Vector3.ONE) as Vector3).y * 0.55
			var to: Vector3 = hd.position + Vector3(0, -0.05, -float((rig.shape.get("head", Vector3.ONE * 0.2) as Vector3).z) - float(rig.shape.get("snout", 0.1)))
			var up := atan2(to.y, -to.z)
			_graze_down = clampf(up + asin(clampf(high * 0.92 / maxf(to.length(), 0.01), 0.0, 1.0)), 0.0, 1.75)
	return _graze_down


var _graze_down := -1.0


static func _glance(t: float) -> float:
	var i := floorf(t)
	var a := sin(i * 12.9898) * 43758.5453
	var b := sin((i + 1.0) * 12.9898) * 43758.5453
	return lerpf((a - floorf(a)) * 2.0 - 1.0, (b - floorf(b)) * 2.0 - 1.0, smoothstep(0.7, 1.0, t - i))


# --- Two legs --------------------------------------------------------------

func biped(delta: float) -> void:
	var h := _hip
	_step(delta, lerpf(1.0, 0.85, _heavy), 1.0)
	var g := stepping
	var t := rig._t
	var calm := 1.0 - g
	var slow := lerpf(1.0, 0.6, _heavy)
	var breath := sin(t * 2.0 * slow)
	var look := _glance(t * 0.5 * slow) * 0.55 * calm
	var sw := sin(beat * TAU)          # which leg leads
	var bob := cos(beat * TAU * 2.0)
	var run := _trot * g
	var pos := Vector3(cos(beat * TAU) * 0.045 * g * h * (1.0 - _trot * 0.6) + sin(t * 0.6) * 0.012 * calm,
		(-0.035 - bob * 0.028 - 0.05 * run) * h * g + breath * 0.006 * calm - 0.012 * h, 0.0)
	var hips := Vector3(-0.05 * run, -sw * 0.13 * g, cos(beat * TAU) * (0.05 + 0.05 * _heavy) * g)
	var chest := Vector3(-0.05 * g - 0.16 * run + breath * 0.022, sw * 0.26 * g + clampf(_turn * 0.10, -0.3, 0.3), -cos(beat * TAU) * 0.05 * g)
	var head := Vector3(0.05 * g + 0.12 * run - breath * 0.012, look - sw * 0.12 * g, sin(t * 0.37) * 0.05 * calm)
	var jaw := 0.04 + 0.03 * maxf(breath, 0.0) + 0.10 * run
	var swing := lerpf(0.42, 0.75, _trot) * g
	var arm := [Vector3(sw * swing + breath * 0.015, 0.0, -0.03 * breath - 0.05), Vector3(-sw * swing + breath * 0.015, 0.0, 0.03 * breath + 0.05)]
	var elbow := [0.12 + 0.18 * g + 0.75 * run + maxf(sw, 0.0) * 0.2 * g, 0.12 + 0.18 * g + 0.75 * run + maxf(-sw, 0.0) * 0.2 * g]
	var wrist := [Vector3.ZERO, Vector3.ZERO]
	var strain := _strain()
	if rig.ease > 0.0:                           # crouched at the fire, hands towards it
		var q := smoothstep(0.0, 1.0, rig.ease)
		pos.y -= 0.50 * h * q
		pos.z += 0.10 * h * q
		chest.x -= 0.30 * q
		head.x += 0.22 * q
		for i in 2:
			arm[i] = (arm[i] as Vector3).lerp(Vector3(0.75 + 0.04 * sin(t * 1.3 + i), 0.0, 0.10 * (1 - 2 * i)), q)
			elbow[i] = lerpf(elbow[i], 0.75 + 0.05 * sin(t * 0.9 + i * 2.0), q)
	if rig.shape.has("proud"):                   # stands like somebody who has been waiting: hip out, the free hand on the empty scabbard, the staff planted wide
		var w := calm * (1.0 - maxf(ready(), blow())) * float(rig.shape.proud)
		pos.x += 0.055 * h * w
		hips += Vector3(0.0, 0.22, -0.075) * w
		chest += Vector3(0.07, -0.30, 0.10) * w
		head += Vector3(-0.13, 0.12, -0.05) * w
		arm[0] = (arm[0] as Vector3).lerp(Vector3(-0.30, 0.0, -0.52), w)
		elbow[0] = lerpf(elbow[0], 1.05, w)
		arm[1] = (arm[1] as Vector3).lerp(Vector3(0.62 + 0.02 * breath, 0.0, 0.34), w)
		elbow[1] = lerpf(elbow[1], 0.62, w)
		wrist[1] = Vector3(-1.02, 0.0, -0.22) * w
	var guard: bool = "shield" in rig.features
	if guard:
		arm[0] = Vector3(0.75, -0.85, 0.05) + arm[0] * 0.25
		elbow[0] = 1.15
	var r := ready()
	var b := blow()
	if "hammer" in rig.features:                 # carried low and out to the side, clear of face and chest, until it swings
		var idle := 1.0 - maxf(r, b)
		arm[1] += Vector3(-0.45, 0.0, 0.32) * idle
		elbow[1] *= 1.0 - 0.6 * idle

	match rig.action:
		&"smash":
			match variant:
				"leap":
					# Crouches, throws itself up with fists high, lands on them.
					var fly := arc()
					var land := b * float(rig.act_phase >= 2)
					pos += Vector3(0.0, (-0.42 * r + 0.10 * fly - 0.40 * land) * h, 0.0)
					chest += Vector3(-0.32 * r + 0.42 * fly - 0.75 * land, 0.0, 0.0)
					head.x += 0.30 * r + 0.25 * land
					jaw += 0.3 * r + 0.7 * fly
					for i in 2:
						var sg := i * 2.0 - 1.0
						arm[i] = arm[i] * (1.0 - maxf(r, b)) + Vector3(-0.7 * r + 2.9 * fly + 0.75 * land, 0.0, sg * (0.30 * r + 0.2 * fly))
						elbow[i] = 0.5 * r + 0.9 * fly + 0.2 * land
					for l in legs:
						_hold(l, maxf(r, b), Vector3(l.side * 0.14 * h, 0.30 * fly * h, (0.22 * fly - (0.18 if l.index == 0 else -0.10) * land) * h), -0.7 * fly)
				"bash":
					# Shield first, with the shoulder and hips behind it.
					var b1 := blow(0.02)
					pos += Vector3(0.0, (-0.16 * r - 0.14 * b) * h, 0.14 * r - 0.26 * b)
					hips.y += 0.25 * r - 0.35 * b
					chest += Vector3(-0.10 * r - 0.22 * b, 0.45 * r - 0.75 * b1, 0.0)
					head.y += -0.35 * r + 0.5 * b
					arm[0] = Vector3(0.55 + 0.1 * r + 0.75 * b1, 0.0, 0.35 * r - 0.1 * b)
					elbow[0] = 1.55 * maxf(r, 1.0 - b) * (1.0 - 0.7 * b1)
					arm[1] += Vector3(-0.5 * b, 0.0, 0.25 * b)
					_lunge(0, b, h, 0.42)
				"spores":
					var hold := b * (0.5 + 0.5 * sin(t * 22.0) * 0.15)
					pos.y += (-0.22 * r + 0.02 * hold) * h
					chest.x += -0.28 * r + 0.24 * b + sin(t * 24.0) * 0.02 * b
					head.x += -0.30 * r + 0.28 * b
					for i in 2:
						arm[i] = Vector3(0.45 * r - 0.35 * b, 0.0, (i * 2.0 - 1.0) * (0.10 * r + 0.85 * b))
						elbow[i] = 1.1 * r + 0.35 * b
					_stance(maxf(r, b), h)
				"roots", "mire", "icefield", "shardline", "fissure":
					# Draws up, then drives both hands into the ground and leans.
					var b1 := blow(0.02)
					pos += Vector3(0.0, (0.03 * r - 0.42 * b) * h, 0.08 * r - 0.16 * b)
					chest += Vector3(0.28 * r - 0.85 * b1 + strain, 0.0, 0.0)
					head.x += 0.10 * r + 0.55 * b1
					jaw += 0.35 * r + 0.3 * b
					for i in 2:
						var sg := i * 2.0 - 1.0
						arm[i] = Vector3(2.5 * r + 0.95 * b1, 0.0, sg * (0.30 * r + 0.16 * b))
						elbow[i] = 0.9 * r + 0.10 * b
						wrist[i] = Vector3(0.5 * r - 0.3 * b, 0.0, 0.0)
					_lunge(0, b, h, 0.40)
				"chop":
					# Two hands, over the shoulder, the hips turning under it.
					var b1 := blow(0.02)
					pos += Vector3(0.0, (0.04 * r - 0.26 * b) * h, 0.14 * r - 0.24 * b)
					hips.y += -0.22 * r + 0.18 * b
					chest += Vector3(0.24 * r - 0.62 * b1 + strain, -0.42 * r + 0.30 * b1, -0.10 * r)
					head += Vector3(-0.10 * r + 0.42 * b1, 0.36 * r - 0.22 * b1, 0.0)
					arm[1] = Vector3(2.75 * r + 0.95 * b1, 0.0, 0.12 * r - 0.10 * b)
					elbow[1] = 1.35 * r + 0.10 * b
					wrist[1] = Vector3(0.65 * r - 0.35 * blow(0.04), 0.0, 0.0)
					if not guard:
						arm[0] = Vector3(2.35 * r + 1.0 * b1, 0.0, 0.42 * r + 0.42 * b)
						elbow[0] = 1.25 * r + 0.35 * b
					jaw += 0.4 * r + 0.25 * b
					_lunge(0, b, h, 0.46)
				_:
					# Both fists: a full stretch up on the toes, then everything
					# comes down, chest over knees.
					var b1 := blow(0.02)
					pos += Vector3(0.0, (0.05 * r - 0.34 * b) * h, 0.12 * r - 0.20 * b)
					chest += Vector3(0.36 * r - 0.78 * b1 + strain, 0.0, 0.0)
					hips.x += 0.08 * r - 0.18 * b
					head.x += 0.10 * r + 0.40 * b1
					jaw += 0.5 * r + 0.35 * b
					for i in 2:
						var sg := i * 2.0 - 1.0
						arm[i] = Vector3(2.95 * ready(0.02) + 1.0 * b1, 0.0, sg * (-0.18 * r + 0.05 * b))
						elbow[i] = 0.95 * r + 0.12 * b
						wrist[i] = Vector3(0.4 * r - 0.3 * b1, 0.0, 0.0)
					_stance(maxf(r, b), h)
		&"swipe":
			var hand := 0 if variant == "left" else 1
			var sg := hand * 2.0 - 1.0
			var edge := 1.2 if "blade" in rig.features or "hammer" in rig.features else 0.0   # the point follows the arm out
			if variant == "bash":            # with a bow stave or the shoulder
				hand = 1
				sg = 1.0
			if variant == "thrust":
				# The point stays on line: elbow back, then the long step.
				var b1 := blow(0.015)
				pos += Vector3(0.0, (-0.14 * r - 0.22 * b) * h, 0.16 * r - 0.30 * b)
				hips.y += -0.40 * r + 0.30 * b
				chest += Vector3(-0.04 * r - 0.26 * b, -0.50 * r + 0.62 * b1, 0.0)
				head.y += 0.62 * r - 0.50 * b1
				arm[1] = Vector3(-0.55 * r + 1.45 * b1, 0.0, 0.16 * r)
				elbow[1] = 1.95 * r + 0.10 * b
				wrist[1] = Vector3(-1.05 * r - 1.35 * b1, 0.0, 0.0)
				_lunge(0, b, h, 0.62)
			elif variant == "back":
				# A backhand: across the body, unwinding from the hips.
				var b1 := blow(0.02)
				pos += Vector3(0.0, (-0.14 * r - 0.10 * b) * h, 0.08 * r - 0.18 * b)
				hips.y += 0.30 * r - 0.30 * b
				chest += Vector3(-0.10 * r - 0.06 * b, 0.70 * r - 0.85 * b1, 0.08 * r)
				head.y += -0.55 * r + 0.65 * b1
				arm[1] = Vector3(1.25 * r + 1.25 * b1, 0.0, -0.85 * r + 1.15 * b1)
				elbow[1] = 1.30 * r + 0.10 * b
				wrist[1] = Vector3(-edge * blow(0.04), 0.0, -0.5 * r + 0.5 * blow(0.04))
				if not guard:
					arm[0] += Vector3(0.2 * r - 0.6 * b, 0.0, -0.45 * b)
				jaw += 0.25 * r
				_lunge(1, b, h, 0.40)
			else:
				# Wound up from the feet; hips lead, then chest, arm, claws.
				var b1 := blow(0.02)
				var b2 := blow(0.035)
				pos += Vector3(sg * 0.05 * r - sg * 0.05 * b, (-0.15 * r - 0.12 * b) * h, 0.10 * r - 0.18 * b)
				hips.y += sg * (-0.34 * r + 0.32 * b)
				chest += Vector3(0.05 * r - 0.24 * b1 + strain, sg * (-0.70 * r + 0.88 * b1), sg * (-0.12 * r + 0.10 * b))
				head.y += sg * (0.62 * r - 0.62 * b1)
				arm[hand] = Vector3(1.15 * r + 1.35 * b2, 0.0, sg * (1.25 * r + 0.55 * arc(0.02) - 0.38 * b2))
				elbow[hand] = 1.05 * r + 0.20 * b2
				wrist[hand] = Vector3(0.35 * r - (0.25 + edge * float(hand)) * b2, 0.0, 0.0)
				if not (guard and hand == 1):
					arm[1 - hand] = Vector3(0.55 * r - 0.55 * b, 0.0, -sg * (0.25 * r + 0.30 * b))
					elbow[1 - hand] = 0.8 * r + 0.4 * b
				jaw += 0.35 * r + 0.2 * b
				_lunge(1 - hand, b, h, 0.42)
		&"throw":
			if "bow" in rig.features:
				# Draws to the cheek, stands still, looses.
				var loose := b
				pos.y -= 0.06 * r * h
				chest += Vector3(0.0, -0.62 * maxf(r, b), 0.0)
				hips.y -= 0.30 * maxf(r, b)
				head.y += 0.85 * maxf(r, b)
				arm[0] = Vector3(1.52 * maxf(r, b), 0.0, -0.62 * maxf(r, b))
				elbow[0] = 0.05
				arm[1] = Vector3(1.50 * r + 1.15 * loose, 0.0, 0.55 * r + 0.95 * loose)
				elbow[1] = 2.10 * r + 1.50 * loose
				_lunge(0, maxf(r, b), h, 0.24)
			else:
				var b1 := blow(0.02)
				var b2 := blow(0.035)
				pos += Vector3(0.0, (-0.12 * r - 0.16 * b) * h, 0.20 * r - 0.26 * b)
				hips.y += -0.35 * r + 0.30 * b
				chest += Vector3(0.24 * r - 0.40 * b1, -0.62 * r + 0.62 * b1, 0.0)
				head += Vector3(-0.10 * r + 0.22 * b1, 0.55 * r - 0.50 * b1, 0.0)
				arm[1] = Vector3(2.35 * r + 1.25 * b2, 0.0, 0.50 * r - 0.20 * b2)
				elbow[1] = 1.70 * r + 0.15 * b2
				wrist[1] = Vector3(0.6 * r - 0.6 * blow(0.05), 0.0, 0.0)
				arm[0] = Vector3(1.35 * r - 0.35 * b, 0.0, -0.15 * r - 0.35 * b)
				elbow[0] = 0.2 * r + 0.5 * b
				jaw += 0.3 * r + 0.2 * b
				_lunge(0, b, h, 0.45)
		&"alert":
			var a := maxf(r * 0.8, b)
			if variant == "breath":
				pos += Vector3(0.0, (0.03 * r - 0.16 * b) * h, 0.12 * r - 0.16 * b)
				chest.x += 0.34 * r - 0.42 * b
				head += Vector3(0.22 * r + 0.10 * b, sin(rig._act_t * 2.0) * 0.18 * b, 0.0)
				jaw += 0.25 * r + 0.85 * b
				for i in 2:
					arm[i] = Vector3(-0.25 * r - 0.55 * b, 0.0, (i * 2.0 - 1.0) * (0.55 * r + 0.45 * b))
					elbow[i] = 0.7 * maxf(r, b)
				_stance(maxf(r, b), h)
			else:
				# A challenge: chest out, arms wide, the roar shaking the head.
				pos.y += (-0.14 * r - 0.08 * b) * h
				chest.x += -0.22 * r + 0.32 * b
				head += Vector3(-0.15 * r + 0.42 * b, sin(rig._act_t * 25.0) * 0.045 * b, 0.0)
				jaw += 0.75 * b
				for i in 2:
					arm[i] = Vector3(0.45 * r - 0.25 * b, 0.0, (i * 2.0 - 1.0) * (0.25 * r + 0.85 * b))
					elbow[i] = 1.0 * r + 0.75 * b
				_stance(a, h)
	var f := rig.flinch
	chest += Vector3(f * 0.30, f * 0.22 * rig.fall_side, 0.0)
	head += Vector3(f * 0.22, 0.0, f * 0.22 * rig.fall_side)
	pos.y -= f * 0.07 * h
	jaw += f * 0.3

	rig._pose("root")
	rig._pose("hips", hips, pos)
	rig._pose("torso", chest)
	rig._pose("head", head)
	rig._pose("jaw", Vector3(-jaw, 0.0, 0.0))
	for i in 2:
		var sk := "lr"[i]
		rig._pose("arm_" + sk, arm[i])
		rig._pose("elbow_" + sk, Vector3(elbow[i], 0.0, 0.0))
		rig._pose("hand_" + sk, wrist[i])
	for i in rig._tail.size():
		rig._pose(rig._tail[i], Vector3(0.15 * r - 0.1 * g, sin(t * 2.0 - i * 0.8) * 0.28 - sw * 0.12 * g + chest.y * 0.12, 0.0))
	_plant()
	if rig.pivots.has("gale0"):
		_wind(delta)


## The cloak and the hair of the last reeve stand on the wind, and swing round behind their
## back when it turns: the root goes first, the hem comes after.
func _wind(delta: float) -> void:
	var goal := 0.0
	if rig.blown != Vector3.ZERO:
		var w := ((rig.pivots.torso as Node3D).global_basis.orthonormalized().inverse() * rig.blown)
		goal = clampf(atan2(w.x, w.z), -1.9, 1.9) + WIND_REST       # 0 = straight back, + = to its right
	var dt := minf(delta, 0.05)
	_gale_v += ((goal - _gale[0]) * 150.0 - _gale_v * 17.0) * dt
	_gale[0] += _gale_v * dt
	for i in range(1, _gale.size()):
		_gale[i] = lerpf(_gale[i], _gale[i - 1], 1.0 - exp(-dt * 17.0))
	var fast := clampf(absf(_gale_v) * 0.15, 0.0, 1.0)
	var t := rig._t
	var was := 0.0
	for i in 4:
		var now := _gale[0] * 0.5 if i == 0 else _gale[i - 1]
		var ripple := sin(t * (5.0 + 3.0 * fast) - i * 1.25) * (0.02 + 0.022 * i) * (1.0 + fast)
		rig._pose("gale%d" % i, Vector3(ripple * 0.6, now - was + ripple, 0.0))
		was = now
	rig._pose("lock0", Vector3(0.0, _gale[0] * 0.5 + sin(t * 6.1) * 0.03, 0.0))
	rig._pose("lock1", Vector3(0.0, _gale[1] - _gale[0] * 0.5 + sin(t * 6.1 - 1.4) * 0.07, 0.0))



## Feet wide and still.
func _stance(k: float, h: float) -> void:
	for l in legs:
		_hold(l, k, Vector3(l.side * 0.13 * h, 0.0, (0.07 if l.index == 0 else -0.07) * h))


## Steps into the blow with one foot; the other pushes off its toes.
func _lunge(lead: int, b: float, h: float, far: float) -> void:
	var r := ready()
	var k := maxf(r, b)
	for l in legs:
		if l.index == lead:
			_hold(l, k, Vector3(l.side * 0.06 * h, 0.22 * h * (arc() + 0.35 * r * (1.0 - b)), (0.05 * r - far * b) * h), 0.25 * arc())
		else:
			_hold(l, k, Vector3(l.side * 0.08 * h, 0.0, (0.12 * r + 0.16 * b) * h), -0.45 * b)


# --- Many legs -------------------------------------------------------------

func arachnid(delta: float) -> void:
	var h := _hip
	_step(delta, 1.9, 1.0)
	var g := stepping
	var t := rig._t
	var breath := sin(t * 2.0)
	var pos := Vector3(sin(beat * TAU) * 0.03 * h * g, cos(beat * TAU * 2.0) * 0.022 * h * g + breath * 0.010 * h, 0.0)
	var rot := Vector3(sin(beat * TAU) * 0.02 * g, sin(beat * TAU) * 0.04 * g, -clampf(_turn * 0.03, -0.1, 0.1))
	var head := Vector3(0.0, _glance(t * 0.7) * 0.25 * (1.0 - g), 0.0)
	var belly := Vector3(breath * 0.03 + 0.05 * cos(beat * TAU * 2.0) * g, sin(t * 1.3) * 0.05 - sin(beat * TAU) * 0.08 * g, 0.0)
	var fang := maxf(0.0, sin(t * 0.8) - 0.85) * 1.5
	var claw := [Vector3.ZERO, Vector3.ZERO]
	var pincer := [Vector3.ZERO, Vector3.ZERO]
	var open := [0.10 + breath * 0.05, 0.10 + breath * 0.05]
	var curl := 0.0
	var whip := 0.0
	var gape := 0.0       # jaws like tongs, opened sideways
	var cases := 0.0      # a beetle's wing cases
	var r := ready()
	var b := blow()
	var scythes: bool = "scythes" in rig.features
	var strain := _strain()
	if rig.graze > 0.0:      # head down in somebody's things, its front feet pulling at them by turns; then it looks up
		var q := smoothstep(0.0, 1.0, rig.graze) * (1.0 - g) * smoothstep(-0.95, -0.7, sin(t * 0.45))
		pos += Vector3(0.0, -0.16 * h + 0.02 * h * sin(t * 5.0), -0.12 * h) * q
		rot.x -= (0.26 + 0.03 * sin(t * 2.6)) * q
		head.x -= (0.30 + 0.08 * sin(t * 5.2)) * q
		fang += 0.5 * q * maxf(sin(t * 5.2), 0.0)
		for l in legs:
			if l.along < 0.2:
				var pull := sin(t * 4.0 + (PI if (l.hip as Vector3).x > 0.0 else 0.0))
				_hold(l, q, Vector3(-signf((l.hip as Vector3).x) * 0.25, 0.22 * maxf(pull, 0.0), 0.30 * minf(pull, 0.0)) * h)

	match rig.action:
		&"pounce":
			# Gathers its legs and sinks; springs; comes down fangs first.
			var fly := arc(0.0, 0.04)
			var land := b * float(rig.act_phase >= 2)
			pos += Vector3(0.0, (-0.42 * r + 0.55 * fly - 0.22 * land) * h, 0.28 * r * h - 0.25 * b * h)
			rot.x += 0.16 * r + 0.40 * fly - 0.22 * land + strain
			fang = 0.9 * r + 1.2 * fly - 0.25 * land
			belly.x += -0.18 * r + 0.25 * fly
			for l in legs:
				var out := (l.foot as Vector3) - Vector3((l.hip as Vector3).x, 0.0, (l.hip as Vector3).z)
				out.y = 0.0
				var up := Vector3(0.0, 0.75 * h * fly, 0.0)
				if l.along < 0.34:      # the front pair rises and reaches
					_hold(l, maxf(r, b) * 1.5, -out * 0.25 * r + Vector3(0.0, (1.15 * r) * h, -0.20 * r * h) + up * 1.5 + Vector3(0.0, 0.0, -0.6 * h * fly - 0.22 * h * land))
				else:
					_hold(l, maxf(r, b) * 1.5, -out * 0.22 * r + up + Vector3(0.0, 0.0, 0.5 * h * fly) + out * 0.12 * land)
			if scythes:
				for i in 2:
					claw[i] = Vector3(0.75 * r - 0.55 * b, 0.0, (i * 2.0 - 1.0) * 0.12 * r)
					pincer[i] = Vector3(0.55 * r + 0.95 * b, 0.0, 0.0)
					open[i] = 0.5 * r - 0.3 * b
		&"bite":
			if variant == "ram":
				# Backs up, chin to the sand and feet dug in; then it comes under you and tosses.
				pos += Vector3(0.0, (-0.24 * r + 0.16 * b) * h, (0.62 * r - 0.80 * b) * h)
				rot.x += -0.17 * r + 0.30 * b + strain
				head.x += -0.42 * r + 0.95 * blow(0.03)
				belly.x += 0.10 * r - 0.14 * b
				cases = 0.10 * r + 0.30 * arc(0.0, 0.2)
				for l in legs:
					_hold(l, maxf(r, b) * 1.3, Vector3(0.0, 0.0, 0.0) if l.along > 0.34 else Vector3(0.0, 0.30 * h * arc(0.0, 0.1), (0.30 * r - 0.45 * b) * h))
			else:
				# Rears with its tongs wide, drops on you and shuts them.
				pos += Vector3(0.0, (0.26 * r - 0.34 * b) * h, (0.50 * r - 0.85 * b) * h)
				rot.x += 0.30 * r - 0.20 * b + strain
				head.x += 0.30 * r - 0.42 * blow(0.02)
				gape = 0.62 * r - 0.42 * blow(0.05)
				fang = 0.8 * r
				for l in legs:
					_hold(l, maxf(r, b) * 1.3, Vector3(0.0, 0.55 * h * r, -0.35 * h * b) if l.along < 0.2 else Vector3.ZERO)
		&"spit" when variant == "erupt":
			# Sinks onto its legs while the pressure builds; the blast drives it into the ground.
			pos += Vector3(0.0, (-0.52 * r + 0.55 * arc(0.0, 0.25) - 0.30 * b) * h, 0.0)
			rot += Vector3(0.12 * r - 0.10 * b, 0.0, sin(t * 43.0) * 0.022 * r)
			belly += Vector3(-0.16 * r - 0.14 * b, 0.0, sin(t * 37.0) * 0.035 * r)
			head.x += 0.34 * r - 0.20 * b
			gape = 0.40 * r
			for l in legs:
				var wide := (l.foot as Vector3) - Vector3((l.hip as Vector3).x, 0.0, (l.hip as Vector3).z)
				wide.y = 0.0
				_hold(l, maxf(r, b) * 1.3, wide * 0.22 * maxf(r, b))
		&"spit" when variant == "noon":
			# Head down, back up: the cases swing open and the whole noon comes out.
			var a := maxf(r, b)
			pos += Vector3(0.0, 0.05 * a * h, 0.12 * a * h)
			rot.x -= 0.34 * a - 0.03 * sin(t * 31.0) * b
			belly.x -= 0.30 * a
			head.x += 0.18 * a
			cases = 1.15 * a + 0.06 * sin(t * 29.0) * b
			for l in legs:
				_hold(l, a * 1.3, Vector3.ZERO)
		&"spit":
			# Swings its belly under and through.
			belly.x += 0.85 * r - 0.35 * b
			pos += Vector3(0.0, (0.28 * r - 0.05 * b) * h, 0.08 * r * h - 0.12 * b * h)
			rot.x += 0.26 * r - 0.20 * b
			fang = 0.5 * b
			for l in legs:
				_hold(l, maxf(r, b) * 1.4, Vector3(0.0, 0.45 * h * r * float(l.along < 0.2), 0.0))
		&"pinch":
			var b1 := blow(0.02)
			pos += Vector3(0.0, (-0.10 * r - 0.06 * b) * h, (0.18 * r - 0.34 * b) * h)
			for i in 2:
				var sg := i * 2.0 - 1.0
				var lead := variant == "both" or (i == 1) == left_turn
				var k := 1.0 if lead else 0.35
				if scythes:
					# Rears, one blade cocked high and folded; then the arm
					# snaps out straight and the blade cuts down across.
					var ks := 1.0 if lead else 0.5
					claw[i] = Vector3(1.55 * r + 0.55 * b1, sg * (-0.55 * r + 0.60 * b1), 0.0) * ks
					pincer[i] = Vector3(-0.55 * r + 0.30 * blow(0.035), 0.0, 0.0) * ks
					open[i] = (0.75 * r - 1.05 * b1) * ks
				else:
					claw[i] = Vector3(0.22 * r - 0.10 * b, sg * (-0.55 * r + 0.42 * b1), 0.0) * k
					pincer[i] = Vector3(0.10 * r, sg * (-0.20 * r + 0.30 * b1), 0.0) * k
					open[i] = 0.10 + (0.85 * r) * k - 0.12 * blow(0.05)
			if scythes:
				rot.x += 0.30 * r - 0.22 * b1
				pos += Vector3(0.0, 0.14 * r - 0.16 * b1, 0.14 * r - 0.34 * b1) * h
			if variant == "both":
				# Stands up under its house, both claws over its head, and brings all of it down.
				pos += Vector3(0.0, 0.40 * r - 0.42 * b1, 0.20 * r - 0.35 * b1) * h
				rot.x += 0.36 * r - 0.34 * b1 + strain
				belly.x += 0.14 * r - 0.40 * blow(0.06)
				for i in 2:
					claw[i] = Vector3(1.05 * r - 0.42 * b1, (i * 2.0 - 1.0) * (-0.25 * r + 0.30 * b1), 0.0)
					pincer[i] = Vector3(0.45 * r - 0.35 * b1, 0.0, 0.0)
			rot += Vector3(0.12 * r - 0.10 * b, (0.16 * r - 0.24 * b1) * (1.0 if left_turn else -1.0) * float(variant != "both"), 0.0)
			for l in legs:
				_hold(l, maxf(r, b) * 0.9, Vector3(0.0, 0.0, 0.0))
		&"sting":
			# Tail drawn back and quivering, claws up; the tail goes over the
			# head joint after joint.
			curl = 0.07 * r + sin(t * 40.0) * 0.010 * r
			whip = 1.0
			pos += Vector3(0.0, (0.10 * r - 0.20 * b) * h, 0.22 * r * h - 0.30 * b * h)
			rot.x += 0.10 * r - 0.24 * b
			for i in 2:
				claw[i] = Vector3(0.35 * r, (i * 2.0 - 1.0) * -0.35 * r, 0.0)
				open[i] = 0.10 + 0.6 * r
			for l in legs:
				_hold(l, maxf(r, b) * 0.9, Vector3.ZERO)
		&"alert":
			var a := maxf(r * 0.8, b)
			rot.x += 0.28 * a
			pos.y += 0.10 * a * h
			fang = a + sin(t * 22.0) * 0.12 * b
			for i in 2:
				claw[i] = Vector3(0.55 * a, (i * 2.0 - 1.0) * -0.3 * a, 0.0)
				open[i] = 0.10 + 0.8 * a
			for l in legs:
				if l.along < 0.34:
					_hold(l, a * 1.3, Vector3(l.side * 0.10, 1.25 * h * a, -0.25 * h * a) + Vector3(0.0, sin(t * 9.0 + l.side) * 0.08 * h * b, 0.0))
				else:
					_hold(l, a, Vector3.ZERO)
	var f := rig.flinch
	rot.x += f * 0.22
	pos.y -= f * 0.14 * h

	rig._pose("root")
	rig._pose("body", rot, pos)
	rig._pose("head", head)
	rig._pose("abdomen", belly)
	for i in 2:
		var sk := "lr"[i]
		var sg := i * 2.0 - 1.0
		rig._pose("fang_" + sk, Vector3(fang * 0.6, -sg * gape, sg * fang * 0.12))
		rig._pose("elytra_" + sk, Vector3(-0.25 * cases, sg * 0.55 * cases, sg * 0.42 * cases))
		rig._pose("claw_" + sk, claw[i] + Vector3(breath * 0.03, sg * sin(t * 1.1 + i) * 0.03, 0.0))
		rig._pose("pincer_" + sk, pincer[i])
		if scythes and rig.sculpt:
			rig._pose("finger_" + sk, Vector3(-float(open[i]), 0.0, 0.0))
		else:
			rig._pose("finger_" + sk, Vector3(0.0, sg * float(open[i]) if rig.sculpt else -sg * float(open[i]), 0.0))
	for i in rig._tail.size():
		var lash := whip * (-0.42 * blow(0.012 * i) * (0.35 + 0.22 * i))
		rig._pose(rig._tail[i], Vector3(curl * (1.0 - 0.12 * i) + lash + sin(t * 1.5 - i * 0.6) * 0.04, sin(t * 0.8 - i * 0.3) * 0.05, 0.0))
	_plant()
