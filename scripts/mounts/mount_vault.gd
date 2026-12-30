class_name MountVault
extends Node
## Getting on a mount and hopping off it: a few quick steps to its flank, a foot in the stirrup, the far leg over
## its back and down into the saddle; and the other way about, a leg over, a drop and a landing.
##
## Only the picture. The rider's body is in the saddle (or on the ground beside it) from the first tick, as the
## rest of the game expects; for a second the look is drawn on its way there (CharacterLook.vault), and _physics_process
## keeps the keys off the animal meanwhile. PoseDriver._vault_layer asks for the pose and the hands and feet.
##
## Written for the animal's left flank and mirrored for the right: "n" is the leg and hand nearest the
## animal's head as they stand there, "f" the one that swings over.

const PACE := 5.6            # metres a second round the animal
const LONGEST_WALK := 0.8    # seconds; whoever is further away runs faster
const TAIL := 0.16           # seconds from the last key into whatever the body does next

## When, how far out from the saddle (1 = beside the animal), how much of the seat's height, metres over that,
## metres back, turned to the animal, leaning (+ back), rolled towards it.
const UP := [
	[0.0, 1.0, 0.0, 0.0, 0.0, 1.05, 0.0, 0.0],
	[0.16, 0.98, 0.0, -0.11, 0.0, 1.15, -0.16, 0.0],
	[0.42, 0.72, 0.62, 0.1, 0.02, 1.0, -0.42, 0.0],
	[0.62, 0.34, 1.0, 0.2, 0.05, 0.62, -0.5, 0.12],
	[0.8, 0.06, 1.0, 0.15, 0.04, 0.16, -0.28, 0.05],
	[0.92, 0.0, 1.0, 0.02, 0.0, 0.0, -0.1, 0.0],
	[1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]]
const DOWN := [
	[0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.24, 0.1, 1.0, 0.17, 0.04, 0.22, -0.42, 0.06],
	[0.44, 0.52, 1.0, 0.17, 0.04, 0.75, -0.42, 0.1],
	[0.6, 0.86, 0.8, 0.08, 0.02, 0.75, -0.2, 0.0],
	[0.82, 1.0, 0.36, 0.02, 0.0, 0.4, -0.06, 0.0],
	[1.0, 1.0, 0.0, -0.08, 0.0, 0.1, -0.12, 0.0]]

## Bones at a moment: x as ever (+ forward), y and z outwards.
const SEAT := {"thigh_n": Vector3(1.2, 0, 0.42), "knee_n": Vector3(-1.35, 0, 0), "ankle_n": Vector3(0.3, 0, 0),
	"thigh_f": Vector3(1.2, 0, 0.42), "knee_f": Vector3(-1.35, 0, 0), "ankle_f": Vector3(0.3, 0, 0),
	"shoulder_n": Vector3(0.38, 0.34, 0.12), "elbow_n": Vector3(1.02, 0, 0), "shoulder_f": Vector3(0.38, 0.34, 0.12), "elbow_f": Vector3(1.02, 0, 0),
	"spine": Vector3.ZERO, "chest": Vector3.ZERO, "head": Vector3.ZERO}
const UP_POSES := [
	[0.0, {"thigh_n": Vector3(0.5, 0, 0.05), "knee_n": Vector3(-0.8, 0, 0), "ankle_n": Vector3(0, 0, 0),
		"thigh_f": Vector3(-0.05, 0, 0.06), "knee_f": Vector3(-0.2, 0, 0), "ankle_f": Vector3(0.1, 0, 0),
		"shoulder_n": Vector3(1.2, 0, 0.1), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(1.1, 0, 0.1), "elbow_f": Vector3(0.7, 0, 0),
		"spine": Vector3(-0.1, 0, 0), "chest": Vector3(-0.05, 0, 0), "head": Vector3(0.1, 0, 0)}],
	[0.16, {"thigh_n": Vector3(1.35, 0, 0.1), "knee_n": Vector3(-1.6, 0, 0), "ankle_n": Vector3(0.15, 0, 0),
		"thigh_f": Vector3(0.42, 0, 0.06), "knee_f": Vector3(-0.8, 0, 0), "ankle_f": Vector3(0.35, 0, 0),
		"shoulder_n": Vector3(1.4, 0, 0.1), "elbow_n": Vector3(0.7, 0, 0), "shoulder_f": Vector3(1.3, 0, 0.1), "elbow_f": Vector3(0.8, 0, 0),
		"spine": Vector3(-0.18, 0, 0), "chest": Vector3(-0.08, 0, 0), "head": Vector3(0.25, 0, 0)}],
	[0.42, {"thigh_n": Vector3(0.6, 0, 0.1), "knee_n": Vector3(-0.8, 0, 0), "ankle_n": Vector3(0.1, 0, 0),
		"thigh_f": Vector3(-0.25, 0, 0.2), "knee_f": Vector3(-0.3, 0, 0), "ankle_f": Vector3(-0.55, 0, 0),
		"shoulder_n": Vector3(1.0, 0, 0.15), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(0.9, 0, 0.2), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.2, 0, 0), "chest": Vector3(-0.1, 0, 0), "head": Vector3(0.4, 0, 0)}],
	[0.62, {"thigh_n": Vector3(0.35, 0, 0.12), "knee_n": Vector3(-0.3, 0, 0), "ankle_n": Vector3(0.1, 0, 0),
		"thigh_f": Vector3(-0.45, 0, 1.15), "knee_f": Vector3(-0.75, 0, 0), "ankle_f": Vector3(-0.5, 0, 0),
		"shoulder_n": Vector3(0.8, 0, 0.15), "elbow_n": Vector3(0.5, 0, 0), "shoulder_f": Vector3(0.8, 0, 0.3), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.2, 0, 0), "chest": Vector3(-0.1, 0, 0), "head": Vector3(0.45, 0, 0)}],
	[0.8, {"thigh_n": Vector3(0.7, 0, 0.35), "knee_n": Vector3(-0.75, 0, 0), "ankle_n": Vector3(0.2, 0, 0),
		"thigh_f": Vector3(0.45, 0, 0.95), "knee_f": Vector3(-0.9, 0, 0), "ankle_f": Vector3(-0.1, 0, 0),
		"shoulder_n": Vector3(0.6, 0.1, 0.15), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(0.7, 0, 0.2), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.15, 0, 0), "chest": Vector3(-0.08, 0, 0), "head": Vector3(0.2, 0, 0)}],
	[1.0, SEAT]]
const DOWN_POSES := [
	[0.0, SEAT],
	[0.24, {"thigh_n": Vector3(0.6, 0, 0.3), "knee_n": Vector3(-0.6, 0, 0), "ankle_n": Vector3(0.1, 0, 0),
		"thigh_f": Vector3(0.1, 0, 1.15), "knee_f": Vector3(-0.9, 0, 0), "ankle_f": Vector3(-0.3, 0, 0),
		"shoulder_n": Vector3(0.7, 0, 0.15), "elbow_n": Vector3(0.5, 0, 0), "shoulder_f": Vector3(0.7, 0, 0.2), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.18, 0, 0), "chest": Vector3(-0.08, 0, 0), "head": Vector3(0.25, 0, 0)}],
	[0.44, {"thigh_n": Vector3(0.12, 0, 0.1), "knee_n": Vector3(-0.2, 0, 0), "ankle_n": Vector3(-0.2, 0, 0),
		"thigh_f": Vector3(-0.45, 0, 0.75), "knee_f": Vector3(-0.8, 0, 0), "ankle_f": Vector3(-0.5, 0, 0),
		"shoulder_n": Vector3(0.7, 0, 0.15), "elbow_n": Vector3(0.4, 0, 0), "shoulder_f": Vector3(0.7, 0, 0.2), "elbow_f": Vector3(0.5, 0, 0),
		"spine": Vector3(-0.12, 0, 0), "chest": Vector3(-0.06, 0, 0), "head": Vector3(0.3, 0, 0)}],
	[0.62, {"thigh_n": Vector3(0.12, 0, 0.1), "knee_n": Vector3(-0.3, 0, 0), "ankle_n": Vector3(-0.45, 0, 0),
		"thigh_f": Vector3(0.0, 0, 0.12), "knee_f": Vector3(-0.35, 0, 0), "ankle_f": Vector3(-0.45, 0, 0),
		"shoulder_n": Vector3(0.75, 0, 0.35), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(0.4, 0, 0.6), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.05, 0, 0), "chest": Vector3(-0.03, 0, 0), "head": Vector3(-0.15, 0, 0)}],
	[0.84, {"thigh_n": Vector3(0.38, 0, 0.13), "knee_n": Vector3(-0.5, 0, 0), "ankle_n": Vector3(-0.25, 0, 0),
		"thigh_f": Vector3(0.16, 0, 0.13), "knee_f": Vector3(-0.42, 0, 0), "ankle_f": Vector3(-0.3, 0, 0),
		"shoulder_n": Vector3(0.45, 0, 0.6), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(0.25, 0, 0.75), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.08, 0, 0), "chest": Vector3(-0.05, 0, 0), "head": Vector3(-0.2, 0, 0)}],
	[1.0, {"thigh_n": Vector3(0.6, 0, 0.13), "knee_n": Vector3(-1.0, 0, 0), "ankle_n": Vector3(0.4, 0, 0),
		"thigh_f": Vector3(0.5, 0, 0.13), "knee_f": Vector3(-0.95, 0, 0), "ankle_f": Vector3(0.45, 0, 0),
		"shoulder_n": Vector3(0.35, 0, 0.45), "elbow_n": Vector3(0.6, 0, 0), "shoulder_f": Vector3(0.2, 0, 0.55), "elbow_f": Vector3(0.6, 0, 0),
		"spine": Vector3(-0.25, 0, 0), "chest": Vector3(-0.1, 0, 0), "head": Vector3(0.05, 0, 0)}]]

## Straight into the saddle and out of it, for tests that are about something else.
static var skipped := false

var look: CharacterLook
var up := true
var root := Vector3.ZERO       # where the feet would be, without the lean: what the camera follows
var vel := Vector3.ZERO        # of the steps to its flank
var _mount: Mount
var _rig: MountRig
var _air: Transform3D          # the animal's place, level
var _side := -1.0              # -1: from its left
var _path: Array[Vector3] = [] # the steps to its flank
var _far := 0.0                # how long they are
var _walk := 0.0               # seconds they take
var _time := 0.8               # seconds of the vault itself
var _t := 0.0
var _from := Transform3D()     # the look as it was when this began (or when it reached the flank)
var _flank := Vector3.ZERO
var _seat_y := 1.3
var _half := 0.3
var _sat := false
var _pushed := false


static func of(look_: CharacterLook, m: Mount) -> MountVault:
	stop(look_)
	var v := MountVault.new()
	v.name = "Vault"
	v.look = look_
	v._mount = m
	v._rig = m.rig
	v._air = Transform3D(Basis(Vector3.UP, m.global_rotation.y), m.global_position)
	v._seat_y = m.seat_y()
	v._half = m._half.x
	v._from = v._plain(look_.global_transform)
	v.root = v._from.origin
	return v


static func stop(look_: CharacterLook) -> void:
	if look_.vault and is_instance_valid(look_.vault):
		look_.vault.queue_free()
	look_.vault = null


## Up into the saddle of `m`, from where they stand. Call it before the body is put there.
static func get_on(who: Adventurer, m: Mount) -> void:
	if skipped or who.look == null or not who.look.animate or not who.look.is_inside_tree():
		return
	var v := of(who.look, m)
	var at := v._air.affine_inverse() * v._from.origin
	# On its own spot (no room for it elsewhere) there is no flank to walk to.
	if absf(at.x) < v._half and absf(at.z - m.rig.middle) < m._half.z:
		v.free()
		return
	v._side = 1.0 if at.x > 0.0 else -1.0
	var there := v._beside(who, v._side)
	if not there.is_finite():
		there = v._beside(who, -v._side)
		if there.is_finite():
			v._side = -v._side
	if there.is_finite():
		v._plan_walk(at, there, m)
	else:
		v._flank = v._from.origin
	var high := maxf(m._seat_height_for(who), 0.0)
	v._time = clampf(0.72 + 0.17 * high, 0.72, 1.2)
	v._join()


## Down from the saddle: `who` already stands where they will land.
static func get_off(who: Adventurer, m: Mount, from: Transform3D) -> void:
	if skipped or who.look == null or not who.look.animate or not who.look.is_inside_tree():
		return
	var v := of(who.look, m)
	v.up = false
	v._from = v._plain(from)
	v.root = v._from.origin
	v._flank = who.global_position
	var at := v._air.affine_inverse() * v._flank
	v._side = 1.0 if at.x > 0.05 else -1.0
	v._time = clampf(0.6 + 0.2 * maxf(v._from.origin.y - v._flank.y, 0.0), 0.6, 1.1)
	v._join()


func _join() -> void:
	process_physics_priority = -2       # after the keys (-10, -5), before the blows (-1) and the body (0)
	look.vault = self
	look.add_child(self)


## Room to stand at its flank, or INF.
func _beside(who: Adventurer, side: float) -> Vector3:
	var own: Array[RID] = [_mount._body.get_rid()]
	var p := _air * Vector3(side * _out(), 0, 0.0)
	if who.swimming:
		return Vector3(p.x, _from.origin.y, p.z)
	return Standing.ground(who, p, own, 3.0)


func _out() -> float:
	return _half + 0.36


## Round its head or its tail, never through it.
func _plan_walk(at: Vector3, there: Vector3, m: Mount) -> void:
	_path = [_from.origin]
	var end := m._half.z + 0.35
	var z := at.z - m.rig.middle
	if absf(at.x) < _out() - 0.05 and absf(z) > m._half.z * 0.6:
		var c := _air * Vector3(_side * (_out() + 0.1), 0, m.rig.middle + signf(z) * minf(end, absf(z)))
		c.y = lerpf(_from.origin.y, there.y, 0.5)
		_path.append(c)
	_path.append(there)
	_flank = there
	for i in _path.size() - 1:
		_far += _path[i].distance_to(_path[i + 1])
	_walk = minf(_far / PACE, LONGEST_WALK) if _far > 0.25 else 0.0


## Keys and buttons wait until they sit, or stand.
func _physics_process(_delta: float) -> void:
	var who := look.get_parent() as Adventurer
	if who == null:
		return
	if who.is_dead():
		stop(look)
		return
	if _t >= _walk + _time:
		return
	who.move_intent = Vector3.ZERO
	who.wants_jump = false
	who.wants_rise = false
	var cb := who.get_node_or_null("Combatant")
	if cb:
		cb.want_light = false
		cb.want_heavy = false
		cb.want_dodge = false
		cb.want_block = false


## Called by the look before it draws itself.
func step(delta: float) -> void:
	var was := _walk > 0.0 and _t < _walk
	_t += delta
	if was and _t >= _walk:
		_from = Transform3D(Basis(Vector3.UP, _air.basis.get_euler().y + _side * 1.05), _flank)
	vel = Vector3.ZERO
	if on_foot():
		vel = _along(minf(_t + 0.02, _walk)) - _along(_t - 0.02)
		vel = vel.normalized() * (_far / _walk) if vel.length_squared() > 1e-8 else Vector3.ZERO
	var u := _u()
	var there := _rig != null and is_instance_valid(_rig)
	if there and not _pushed and u > (0.2 if up else 0.1):
		_pushed = true
		_rig.give(0.0, -_side * (0.6 if up else 0.45))
	if up and not _sat and u >= 0.78:
		_sat = true
		if there and look.seated:
			_rig.held_by(look)
			_rig.give(-0.5, _side * 0.25)
	if not up and not _sat and u >= 1.0:
		_sat = true
		look.lands(0.55)
	if _t >= _walk + _time + (0.0 if up else TAIL):
		stop(look)


func on_foot() -> bool:
	return _t < _walk


func _u() -> float:
	return clampf((_t - _walk) / _time, 0.0, 1.0)


## 0 on the ground .. 1 in the saddle.
func seated() -> float:
	var u := smoothstep(0.15, 0.85, _u())
	return u if up else 1.0 - u


## Whether they still, or already, sit on it as far as the clothes go.
func astride() -> bool:
	return _u() > 0.72 if up else _u() < 0.2


func _along(t: float) -> Vector3:
	var k := clampf(t / _walk, 0.0, 1.0)
	if _path.size() == 2:
		return _path[0].lerp(_path[1], k)
	# a rounded corner
	return _path[0].bezier_interpolate(_path[0].lerp(_path[1], 0.75), _path[2].lerp(_path[1], 0.75), _path[2], k)


static func _plain(t: Transform3D) -> Transform3D:
	return Transform3D(t.basis.orthonormalized(), t.origin)


## Where the look is drawn, given where it would be without this.
func place(home: Transform3D) -> Transform3D:
	var size := home.basis.get_scale()
	var goal := _plain(home)
	var out: Transform3D
	if on_foot():
		var p := _along(_t)
		if _mount and is_instance_valid(_mount) and not (look.get_parent() as Adventurer).swimming:
			p.y = _mount.ground_y(p.x, p.z, p.y)
		var beside := _air.basis.get_euler().y + _side * 1.05
		var way := atan2(-vel.x, -vel.z) if vel != Vector3.ZERO else beside
		var yaw := lerp_angle(_from.basis.get_euler().y, way, smoothstep(0.0, 0.14, _t))
		yaw = lerp_angle(yaw, beside, smoothstep(maxf(_walk - 0.22, 0.0), _walk, _t))
		root = p
		out = Transform3D(Basis(Vector3.UP, yaw), p)
	else:
		var u := _u()
		var k := _sample(UP if up else DOWN, u)
		var saddle := goal.origin if up else _from.origin
		var p := saddle.lerp(_flank, clampf(k[0], 0.0, 1.0))
		p.y = lerpf(_flank.y, saddle.y, k[1]) + k[2]
		p += _air.basis.z * k[3]
		var yaw := _air.basis.get_euler().y + _side * k[4]
		var turn := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(k[5], 0, _side * k[6]))
		var hip := Vector3(0, 0.95 * look.tall, 0)
		out = Transform3D(turn, p + hip - turn * hip)
		root = p
		var begin := smoothstep(0.0, 0.2, u)
		var end := smoothstep(0.78, 1.0, u) if up else smoothstep(1.0, 1.0 + TAIL / _time, (_t - _walk) / _time)
		out = _from.interpolate_with(out, begin).interpolate_with(goal, end)
		root = _from.origin.lerp(root, begin).lerp(goal.origin, end)
	return Transform3D(out.basis.scaled(size), out.origin)


## The numbers of a row at `u`, on a curve through all of them.
static func _sample(rows: Array, u: float) -> PackedFloat32Array:
	var i := 0
	while i < rows.size() - 2 and u > float(rows[i + 1][0]):
		i += 1
	var a: Array = rows[maxi(i - 1, 0)]
	var b: Array = rows[i]
	var c: Array = rows[i + 1]
	var d: Array = rows[mini(i + 2, rows.size() - 1)]
	var span: float = c[0] - b[0]
	var k := (u - float(b[0])) / span
	var out := PackedFloat32Array()
	for n in range(1, b.size()):
		var m0: float = (c[n] - a[n]) / (c[0] - a[0]) * span
		var m1: float = (d[n] - b[n]) / (d[0] - b[0]) * span
		var k2 := k * k
		var k3 := k2 * k
		out.append((2 * k3 - 3 * k2 + 1) * b[n] + (k3 - 2 * k2 + k) * m0 + (3 * k2 - 2 * k3) * c[n] + (k3 - k2) * m1)
	return out


## How much of the body is this (the rest is what the look does by itself).
func weight() -> float:
	if on_foot():
		return 0.0
	if up:
		return smoothstep(0.0, 0.12, _u()) * (1.0 - smoothstep(0.9, 1.0, _u()))
	return 1.0 - smoothstep(0.0, TAIL, _t - _walk - _time)


## Bone -> rotation now.
func pose() -> Dictionary:
	var rows: Array = UP_POSES if up else DOWN_POSES
	var u := _u()
	var i := 0
	while i < rows.size() - 2 and u > float(rows[i + 1][0]):
		i += 1
	var k := smoothstep(0.0, 1.0, (u - float(rows[i][0])) / (float(rows[i + 1][0]) - float(rows[i][0])))
	var out := {}
	for bone: String in rows[i][1]:
		var r: Vector3 = (rows[i][1][bone] as Vector3).lerp(rows[i + 1][1][bone], k)
		var s := _limb(bone)
		var side := 0.0 if s == "" else (-1.0 if s == "l" else 1.0)
		out[bone.trim_suffix("_n").trim_suffix("_f") + ("_" + s if s != "" else "")] = Vector3(r.x, r.y * side, r.z * side)
	return out


func _limb(bone: String) -> String:
	if bone.ends_with("_n"):
		return "l" if _side < 0.0 else "r"
	if bone.ends_with("_f"):
		return "r" if _side < 0.0 else "l"
	return ""


func near() -> String:
	return _limb("_n")


## The foot in the stirrup: [where the ankle goes, how surely].
func foothold() -> Array:
	var u := _u()
	var w := smoothstep(0.04, 0.16, u) * (1.0 - smoothstep(0.52, 0.7, u)) if up else 0.0
	return [_air * Vector3(_side * (_half + 0.06), clampf(_seat_y * 0.36, 0.34, 0.95) + 0.09, -0.12), w]


## A hand on the saddle: [where the palm goes, the way its fingers point, the way its back faces, how surely].
## From below it holds on to the side of it, once they are over it the palm presses down.
func handhold(s: String) -> Array:
	var u := _u()
	var first := s == near()
	var w: float
	if up:
		w = smoothstep(0.02, 0.15, u) * (1.0 - smoothstep(0.8, 0.95, u) if first else 1.0 - smoothstep(0.76, 0.92, u))
	else:
		w = smoothstep(0.03, 0.14, u) * (1.0 - smoothstep(0.5, 0.66, u) if first else 1.0 - smoothstep(0.42, 0.56, u))
	var at := Vector3(_side * 0.05, _seat_y + 0.07, -0.3) if first else Vector3(_side * 0.09, _seat_y + 0.04, -0.12)
	var way := (Vector3(-_side, 0, -0.5) if first else Vector3(-_side * 0.8, 0, -0.7)).normalized()
	var over := smoothstep(0.25, 0.5, u) if up else 1.0 - smoothstep(0.4, 0.6, u)
	var tilt := Vector3(_side, 0, 0).lerp(Vector3.UP, lerpf(0.25, 1.0, over)).normalized()
	way = (way + Vector3.UP * (1.0 - over) * 1.2)
	way = (way - tilt * way.dot(tilt)).normalized()
	return [_air * at, _air.basis * way, _air.basis * tilt, w]
