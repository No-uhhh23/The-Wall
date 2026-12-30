extends RefCounted
## How a dead body lies: on the back, crumpled, on the side, or face down (PoseDriver, "death").
##
## A way to lie is written down as a map seen from above, not as turns of joints: which way each upper arm, forearm,
## thigh and shin points, and how high above the ground its far end rests. From that the turns are worked out on the
## body itself, so hands, elbows, knees and heels touch the ground whatever the build. GroundRest then tilts the whole
## onto the slope.
##
## Directions are in degrees: 0 = towards the feet, 90 = outwards (lying on the side: forwards), 180 = past the head.


## turned: how the body is turned about its length against the way it falls (0 = face up, 180 = face down).
## hips: height of the hips. arm / leg: [upper degrees, lower degrees, height of elbow or knee, height of wrist or ankle].
## "_l" and "_r" are the body's left and right; for the side and the crumpled one: "_low" (it lies on it) and "_up".
const WAYS := {
	"back": {"turned": 0.0, "hips": 0.125, "spine": Vector3(0.02, 0, 0.06), "chest": Vector3(0.02, 0.06, 0.04), "look": 0.55,
		"arm_l": [58.0, 104.0, 0.055, 0.045], "arm_r": [103.0, 140.0, 0.06, 0.045],
		"leg_l": [12.0, 7.0, 0.085, 0.06], "leg_r": [33.0, -14.0, 0.085, 0.06], "toes": -0.45},
	"crumpled": {"turned": 62.0, "hips": 0.155, "spine": Vector3(-0.12, 0.34, -0.14), "chest": Vector3(-0.06, 0.38, -0.12), "look": 0.35,
		"arm_low": [88.0, 128.0, 0.055, 0.045], "arm_up": [-52.0, -20.0, 0.07, 0.045],
		"leg_low": [58.0, -28.0, 0.075, 0.06], "leg_up": [36.0, -46.0, 0.16, 0.075], "toes": -0.6},
	"side": {"turned": 112.0, "hips": 0.185, "spine": Vector3(-0.10, 0.06, 0.06), "chest": Vector3(-0.06, 0.08, 0.05), "look": 0.1,
		"arm_low": [118.0, 158.0, 0.055, 0.045], "arm_up": [62.0, 98.0, 0.15, 0.05],
		"leg_low": [6.0, -24.0, 0.075, 0.055], "leg_up": [60.0, -4.0, 0.09, 0.06], "toes": -0.7},
	"front": {"turned": 180.0, "hips": 0.13, "spine": Vector3(0.02, 0, -0.05), "chest": Vector3(0.04, 0.05, -0.03), "look": 1.15,
		"arm_l": [128.0, 168.0, 0.06, 0.045], "arm_r": [28.0, 8.0, 0.075, 0.05],
		"leg_l": [9.0, 5.0, 0.075, 0.07], "leg_r": [36.0, -8.0, 0.075, 0.07], "toes": -1.15},
}
const SKULL := 0.12            # from the neck's end to the middle of the head, and how high that lies
const LIES := 0.118

var way := "back"
var towards := Vector3(0, 0, 1)    # level, in the look's space: the way the head goes
var low := 1.0                     # the side it lies on: 1 = right, -1 = left (the back and the front have none)
var _turn := 0.0                   # about the body's length, on the way down
var _d: Dictionary


## push: the way the last blow drove the body, in its own space.
func _init(push: Vector3, dice: float) -> void:
	push.y = 0.0
	if push.length_squared() > 0.0001:
		towards = push.normalized()
	var a := atan2(towards.x, towards.z)              # 0 = pushed straight back
	if absf(a) < deg_to_rad(52.0):
		way = "back" if dice < 0.55 else "crumpled"
	elif absf(a) < deg_to_rad(125.0):
		way = "side" if dice < 0.7 else "crumpled"
	else:
		way = "front" if dice < 0.75 else "side"
	low = signf(a) if absf(a) > 0.15 else (1.0 if fmod(dice * 10.0, 1.0) < 0.5 else -1.0)
	_d = WAYS[way]
	_turn = wrapf(a - deg_to_rad(float(_d.turned)) * low, -PI, PI)


## The body on its way down (0..1), feet staying where they are.
func body(fall: float, sink: float, hips: Vector3) -> Transform3D:
	var pivot := towards * 0.12
	var b := Basis(Vector3.UP.cross(towards).normalized(), PI * 0.5 * fall) * Basis(Vector3.UP, _turn * smoothstep(0.0, 1.0, fall))
	var at := Transform3D(b, pivot - b * pivot - Vector3(0, sink, 0))
	var high: float = (at * hips).y
	at.origin.y += (float(_d.hips) - high) * pow(clampf(fall, 0.0, 1.0), 3.0)
	return at


## Lays head, arms and legs on the ground (weight w); up: how far they still bounce off it.
func lay(look: Node3D, rig: Node3D, level: Transform3D, w: float, up: float) -> void:
	var tall := maxf(look.global_basis.get_scale().y, 0.01)
	_ease(look, "spine", Basis.from_euler(_sided(_d.spine)), w)
	_ease(look, "chest", Basis.from_euler(_sided(_d.chest)), w)
	_ease(look, "neck", Basis.IDENTITY, w)
	_head(look, rig, level, w, tall)
	for limb: String in ["arm_l", "arm_r", "leg_l", "leg_r"]:
		var side := 1.0 if limb.ends_with("_r") else -1.0
		var how: Array = _d[limb] if _d.has(limb) else _d[limb.left(3) + ("_low" if side == low else "_up")]
		_limb(look, rig, level, limb, side, how, w, up, tall)


func _sided(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y * low, v.z * low)


func _limb(look: Node3D, rig: Node3D, level: Transform3D, limb: String, side: float, how: Array, w: float, up: float, tall: float) -> void:
	var arm := limb.begins_with("arm")
	var s := "_r" if side > 0.0 else "_l"
	var upper: Node3D = look.get_slot(("shoulder" if arm else "thigh") + s)
	var lower: Node3D = look.get_slot(("elbow" if arm else "knee") + s)
	var end: Node3D = look.get_slot(("hand" if arm else "ankle") + s)
	if upper == null or lower == null or end == null:
		return
	var frame := level * _in_rig(rig, upper.get_parent())
	var from := frame * upper.position
	var l1 := lower.position.length()
	var l2 := end.position.length()
	var wide := Vector3.UP.cross(towards)
	match way:
		"back": wide *= side
		"front": wide *= -side
		_: wide *= low
	var u := _reach(from, l1, float(how[0]), float(how[2]) / tall + up, wide)
	var f := _reach(from + u * l1, l2, float(how[1]), float(how[3]) / tall + up * 1.4, wide)
	# The joint bends about its X: elbows forwards, knees backwards. A straight one takes its turn from the body.
	var hinge := u.cross(f) * (1.0 if arm else -1.0)
	var own := frame.basis.x.normalized()
	if not arm:
		own = (own + frame.basis.z.normalized() * -0.6 * side).normalized()       # feet fall outwards
	var bent := smoothstep(0.10, 0.45, hinge.length())
	hinge = (own.slide(u).normalized() * (1.0 - bent) + hinge.normalized() * bent).slide(u).normalized()
	if hinge.length_squared() < 0.5:
		hinge = own.slide(u).normalized()
	var b1 := Basis(hinge, -u, hinge.cross(-u))
	var hinge2 := hinge.slide(f).normalized()
	var b2 := Basis(hinge2, -f, hinge2.cross(-f))
	_ease(look, upper, frame.basis.orthonormalized().inverse() * b1, w)
	_ease(look, lower, b1.inverse() * b2, w)
	if arm:
		_ease(look, end, Basis(Vector3.RIGHT, 0.12), w)
	else:
		_ease(look, end, Basis(Vector3.RIGHT, float(_d.toes)), w)


## The direction of a bone of this length so that its far end lies this high.
func _reach(from: Vector3, long: float, degrees: float, high: float, wide: Vector3) -> Vector3:
	var a := deg_to_rad(degrees)
	var flat := (-towards * cos(a) + wide * sin(a)).normalized()
	var y := clampf((high - from.y) / maxf(long, 0.01), -0.94, 0.94)
	return flat * sqrt(1.0 - y * y) + Vector3(0, y, 0)


## The head rolls to the side it falls to and rests there.
func _head(look: Node3D, rig: Node3D, level: Transform3D, w: float, tall: float) -> void:
	var head: Node3D = look.get_slot("head")
	if head == null:
		return
	var frame := level * _in_rig(rig, head.get_parent())
	var now := frame.basis.orthonormalized()
	var y := clampf((LIES / tall - (frame * head.position).y) / (SKULL / tall), -0.75, 0.6)
	var flat := Vector3(now.y.x, 0, now.y.z).normalized()
	var crown := flat * sqrt(1.0 - y * y) + Vector3(0, y, 0)
	var b := Basis(Quaternion(now.y, crown)) * now * Basis(Vector3.UP, float(_d.look) * low)
	_ease(look, head, now.inverse() * b, w)


static func _in_rig(rig: Node3D, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != null and n != rig:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _ease(look: Node3D, slot: Variant, to: Basis, w: float) -> void:
	var n: Node3D = look.get_slot(slot) if slot is String else slot
	if n:
		var big := n.scale
		n.quaternion = n.quaternion.slerp(to.get_rotation_quaternion(), w)
		n.scale = big
