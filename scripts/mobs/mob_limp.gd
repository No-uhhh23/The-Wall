class_name MobLimp
extends RefCounted
## What makes a dying monster go limp. MobDeath says where the trunk of the body
## goes; every limb, neck, tail and arm hangs from it here by its own weight.
##
## Each joint carries a point at its far end (the knee, the hoof, the snout, the
## next bone of a tail). The point falls, swings, is held at the bone's length,
## stops on the ground and drags there. The muscles let go over LET_GO seconds:
## from then on only a little stiffness is left, which keeps a knee a knee.
## The joint then points at where its point went.
##
## All of it happens in the rig's own space: the ground is y = 0, and GroundRest
## lays the whole of it on the slope afterwards.

const LET_GO := 0.28
const HELD := 900.0          ## pull towards the posed limb while it still lives
const SLACK := 14.0          ## ... and once it doesn't
const STEP := 1.0 / 60.0

## [what the key begins with, how far it may bend from the pose, thickness, slack]
const KINDS := {
	"leg": [1.15, 1.0, 1.0], "thigh": [0.9, 1.0, 1.4], "knee": [0.9, 1.0, 1.4], "foot": [0.8, 0.7, 2.0],
	"neck": [0.95, 1.5, 0.7], "head": [0.6, 1.3, 1.0], "tail": [0.5, 0.7, 0.8], "arm": [2.2, 1.0, 0.25],
	"elbow": [1.1, 1.0, 0.8], "f": [0.8, 1.0, 0.4], "trunk": [0.7, 0.8, 0.6],
	"wing": [2.3, 0.8, 0.1],
}

## What a hand holds, from the hand to its far end (its own space): it falls flat too.
const HELD_THINGS := {
	&"revenant": ["hand_r", Vector3(0.01, -0.19, -0.95)], &"revenant_shieldbearer": ["hand_r", Vector3(0.01, -0.18, -0.74)],
	&"sandscale_raider": ["hand_r", Vector3(0.01, -0.09, -0.74)], &"fen_witch": ["hand_r", Vector3(0.0, 0.85, -0.23)],
	&"false_lamp": ["hand_r", Vector3(0.03, 1.25, -0.26)], &"gale_guard": ["hand_r", Vector3(0.07, 1.48, -0.37)],
	&"ysolde_gale": ["hand_r", Vector3(1.56, 1.79, 0.33)],
	&"revenant_archer": ["hand_l", Vector3(0.0, 0.01, -0.76)], &"gale_bowman": ["hand_l", Vector3(0.0, 0.01, -0.76)],
}

var rig: MobRig
var joints: Array[Dictionary] = []
var calm := 0.0              # how long nothing has moved
var _held := {}              # key -> basis, once it all lies still
var _owed := 0.0


func _init(to: MobRig) -> void:
	rig = to
	var ends := {}           # leg joint -> where it ends, standing (rig space)
	for l in rig.motion.legs:
		ends[l.f if l.f != "" else l.l] = rig.sculpt.toe.get(l.f, l.foot) if rig.sculpt and l.f != "" else l.foot
	for key: String in rig.pivots:
		var kind := _kind(key)
		if kind == "":
			continue
		var n := rig._p(key)
		var tip := _tip(key, kind, n, ends)
		if tip.length() < 0.02:
			continue
		var spec: Array = KINDS[kind]
		joints.append({"key": key, "node": n, "tip": tip, "len": tip.length(), "max": spec[0],
			"thick": _thick(kind) * float(spec[1]), "slack": SLACK * float(spec[2]),
			"p": Vector3.ZERO, "was": Vector3.ZERO, "new": true})
	var held: Array = HELD_THINGS.get(StringName(rig.def.get("id", "")), [])
	if not held.is_empty() and rig.pivots.has(held[0]):
		joints.append({"key": held[0], "node": rig._p(held[0]), "tip": held[1], "len": (held[1] as Vector3).length(),
			"max": 2.8, "thick": 0.04, "slack": 0.0, "p": Vector3.ZERO, "was": Vector3.ZERO, "new": true})


	for j in joints:
		j["found"] = (j.node as Node3D).basis.orthonormalized()


func _kind(key: String) -> String:
	if rig.plan == "serpent":
		return "f" if key in rig._front else ("head" if key == "head" else "")
	if rig.plan == "quadruped" and key.begins_with("wing") and rig.pivots.has("wing_l_tip"):
		return "wing"
	for k: String in ["leg", "thigh", "knee", "foot", "neck", "head", "tail", "arm", "elbow", "trunk"]:
		if key.begins_with(k):
			return k
	return ""


func _tip(key: String, kind: String, n: Node3D, ends: Dictionary) -> Vector3:
	if ends.has(key):
		return _rest(n).affine_inverse() * (ends[key] as Vector3)
	if kind == "head":
		if rig.mouth and rig.mouth.get_parent() == n:
			return rig.mouth.position
		return Vector3(0, 0, -0.2)
	for c in n.get_children():       # the next bone
		if c is Node3D and rig.pivots.get(String(c.name)) == c and not String(c.name).begins_with("jaw") and _kind(String(c.name)) != "":
			return rig._rest[String(c.name)][0]
	if kind == "tail" or kind == "trunk" or kind == "f" or kind == "wing":
		return rig._rest[key][0]
	if kind == "elbow":
		var hand := rig._p("hand_" + key.right(1))
		return rig._rest["hand_" + key.right(1)][0] if hand else Vector3(0, -0.3, 0)
	return Vector3.ZERO


func _thick(kind: String) -> float:
	var ll := float(rig.shape.get("leg_len", rig.shape.get("hip_h", 0.5)))
	match kind:
		"neck", "head":
			var h: Variant = rig.shape.get("head", 0.2)
			return ((h as Vector3).y if h is Vector3 else float(h)) * 0.5
		"arm", "elbow":
			return float(rig.shape.get("fist", 0.12)) * 0.75
		"f":
			return float(rig.shape.get("radius", 0.2)) * 0.8
	return clampf(ll * 0.10, 0.02, 0.14)


## A joint as it was built, in the rig's space.
func _rest(n: Node3D) -> Transform3D:
	var t := Transform3D()
	while n != null and n != rig:
		var r: Array = rig._rest.get(String(n.name), [n.position, n.rotation])
		t = Transform3D(Basis.from_euler(r[1]), r[0]) * t
		n = n.get_parent() as Node3D
	return t


func _above(n: Node3D) -> Transform3D:
	var t := Transform3D()
	n = n.get_parent() as Node3D
	while n != null and n != rig:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


## Before anything is posed: joints nobody poses start from where death found
## them, not from where they hung a frame ago.
func reset() -> void:
	for j in joints:
		(j.node as Node3D).basis = j.found


## After MobDeath has posed the trunk. `rest_after`: from when it may lie still.
func hang(delta: float, rest_after: float) -> void:
	if not _held.is_empty():
		for key: String in _held:
			(rig.pivots[key] as Node3D).basis = _held[key]
		return
	_owed = minf(_owed + delta, STEP * 8.0)
	var steps := int(_owed / STEP + 0.01)
	_owed -= steps * STEP
	var gone := smoothstep(0.0, LET_GO, rig._death_t)
	if rig.death_style == &"boss":      # it still has a roar in it
		var at: Array = MobDeath.BOSS_BEATS.get(rig.plan, [0.5, 1.8])
		gone = smoothstep(float(at[0]) + 0.8, float(at[1]), rig._death_t)
	var fall := 9.8 / maxf(rig.size, 0.3)
	var most := 0.0
	for j in joints:
		var n: Node3D = j.node
		var up := _above(n)
		var o := up * n.position
		var frame := up.basis * n.basis
		var want := frame * (j.tip as Vector3)
		var far: float = j.len
		if j.new:
			j.new = false
			j.p = o + want
			j.was = j.p
		var p: Vector3 = j.p
		var was: Vector3 = j.was
		var pull := lerpf(HELD, float(j.slack), gone)
		# On thin legs a joint may already be nearer the ground than its flesh is thick.
		var low := minf(float(j.thick), maxf(o.y, 0.0))
		for i in steps:
			var v := (p - was) / STEP
			var grounded := p.y <= low + 0.01
			v *= exp(-(9.0 if grounded else lerpf(24.0, 2.6, gone)) * STEP)
			v += (Vector3(0, -fall * gone, 0) + (o + want - p) * pull) * STEP
			was = p
			p += v.limit_length(14.0) * STEP
			p = _bound(p, o, want, far, low, float(j.max))
		if steps == 0:
			p = _bound(p, o, want, far, low, float(j.max))
		most = maxf(most, p.distance_to(j.p) / maxf(far, 0.05))
		j.p = p
		j.was = was
		var turn := _swing(want / far, (p - o).normalized())
		n.basis = (up.basis.inverse() * Basis(turn) * frame).orthonormalized()
	if rig._death_t > rest_after and steps > 0:
		calm = calm + delta if most < 0.004 * steps else 0.0
		if calm > 0.5 or rig._death_t > rest_after + 4.0:
			for j in joints:
				_held[j.key] = (j.node as Node3D).basis


## Bone's length from the joint, no further round than the joint goes, above the ground.
static func _bound(p: Vector3, o: Vector3, want: Vector3, far: float, low: float, most: float) -> Vector3:
	var d := p - o
	d = d.normalized() if d.length() > 0.001 else want / far
	var to := want / far
	var a := to.angle_to(d)
	if a > most:
		var round := to.cross(d)
		d = to.rotated(round.normalized(), most) if round.length_squared() > 0.000001 else to
	p = o + d * far
	if p.y < low:
		# Round the joint, along the ground: the bone ends on it, wherever that is.
		var h := clampf(low - o.y, -far, far)
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() < 0.02:
			flat = Vector3(to.x, 0, to.z) if Vector2(to.x, to.z).length() > 0.02 else Vector3(0, 0, 1)
		p = o + flat.normalized() * sqrt(maxf(far * far - h * h, 0.0)) + Vector3(0, h, 0)
	return p


static func _swing(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.9999:
		return Quaternion(Vector3.RIGHT, PI)
	return Quaternion(from, to)
