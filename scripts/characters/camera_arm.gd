class_name CameraArm
extends RefCounted
## How far behind you the camera can be, asked every frame by PlayerController. PlayerCombatInput says how far it
## would like to be (SpringArm3D.spring_length); the arm itself no longer looks for walls, this does:
##   walls, rock, big trunks   the camera is never behind them or in them. It sees them coming (AHEAD seconds) and is
##                             already most of the way in when they get there, then goes out again softly.
##   posts, stakes, rails      it stays where it is and lets them pass, unless it would end up inside one.
##                             Standing still between you and the picture is another matter: after HIDDEN seconds it
##                             comes round in front of them.
##   people, creatures         never move it.
## One cast and one ray a frame, a second one while you move or turn, and a few short rays while something is in the way.

const AHEAD := 0.14
const FEELERS: Array[float] = [0.4, 0.2]      # metres beside the arm; free there on both sides, a thing counts as thin
const TRUNK := 1.8         # metres: nothing wider is one (or a pillar)
const DODGE_FAST := 28.0   # metres a second while the lens is in it
const DODGE := 0.12        # seconds to come in front of one that slipped in behind you unseen
const OUT_TIME := 0.24     # smoothing going out
const THIN_PACE := 4.8     # metres a second, stepping in front of a post
const HIDDEN := 0.3        # seconds a thing may stand before the middle of your body
const SKIN := 0.14         # radius of the camera
const LENS := 0.08         # what of it really shows when something is that near

var body: CollisionObject3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var length := 0.0          # metres from the pivot now

var _free := true
var _hid := 0.0
var _speed := 0.0          # going out
var _pull := 0.0           # coming in, in front of a trunk
var _at := Vector3.INF
var _rot := Vector3.ZERO
var _moves := Vector3.ZERO
var _turns := Vector3.ZERO
var _pass: Array[RID] = []      # people and creatures met so far
var _ball := SphereShape3D.new()
var _cast := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _init(b: CollisionObject3D, p: Node3D, a: SpringArm3D, c: Camera3D) -> void:
	body = b
	pivot = p
	arm = a
	camera = c
	arm.set_physics_process_internal(false)
	length = arm.spring_length
	_ball.radius = SKIN
	_cast.shape = _ball
	_cast.collision_mask = 1
	_ray.collision_mask = 1


## Puts the camera behind the pivot, which already stands where it should this frame, `aside` metres right of you.
func place(delta: float, aside := 0.0) -> void:
	var want := arm.spring_length
	var at := pivot.global_position
	var rot := pivot.rotation
	var moved := _at.is_finite() and at.distance_to(_at) > 3.0
	if moved or not _at.is_finite():
		_moves = Vector3.ZERO
		_turns = Vector3.ZERO
		_free = true
		length = want
	elif delta > 0.0:
		var k := 1.0 - exp(-30.0 * delta)
		_moves = _moves.lerp((at - _at) / delta, k)
		_turns = _turns.lerp(Vector3(wrapf(rot.x - _rot.x, -PI, PI), wrapf(rot.y - _rot.y, -PI, PI), 0.0) / delta, k)
	_at = at
	_rot = rot
	if want < 0.05 or not body.is_inside_tree():
		_go(want)
		return

	if _pass.size() > 40:
		_pass.clear()
	if _pass.is_empty():
		_pass.append(body.get_rid())
	var space := body.get_world_3d().direct_space_state
	var most := want           # no further than this, at once
	var trunk := false         # or in DODGE seconds, if it is one of those
	var soon := want           # on the way to this
	var in_time := AHEAD       # and there by then
	var post := INF
	var here := _look(space, at, Basis.from_euler(rot), want)
	if here.x < want:
		if here.y > 0.0:
			# Already in front of it: never back out through it, only once it has gone.
			if length <= here.x + 0.05 or _stands_in(space, at, rot, want):
				post = here.x
		else:
			most = here.x
			trunk = here.z > 0.0
	var back := Basis.from_euler(rot)
	var hides := ray(space, at - back.x * aside + Vector3.DOWN * 0.5, at + back.z * want) if want > 1.0 else {}
	_hid = minf(_hid + delta, HIDDEN * 1.5) if not hides.is_empty() else maxf(_hid - delta, 0.0)
	if _hid > HIDDEN and not hides.is_empty():
		var front := ((hides.position as Vector3) - at).dot(back.z) - SKIN - 0.06
		if front > 0.3:      # nearer than that you would only see your own back
			post = minf(post, front)
	var inside := here.x < want and length > here.x and _holds(space, at + back.z * length)
	if most == want and (_moves.length_squared() > 0.04 or _turns.length_squared() > 0.01):
		for early: float in [AHEAD, AHEAD * 2.0]:
			var turn := (_turns * early).limit_length(0.9)
			var ahead := _open(space, at, at + _moves * early)
			var then := _look(space, ahead, Basis.from_euler(rot + turn), want)
			if then.x < want:
				if then.y > 0.0:
					if _stands_in(space, ahead, rot + turn, want):
						post = minf(post, then.x)
				else:
					soon = then.x
					in_time = early
				break

	if _free and most >= want and soon >= want and post >= want:
		_go(want)
		return
	_free = false
	length = minf(length, want)
	if length > most and trunk:
		_pull = minf(maxf(_pull, (length - most) / DODGE), DODGE_FAST)
		length = maxf(length - (DODGE_FAST if inside else _pull) * delta, most)
		_speed = 0.0
		_go(length)
		return
	_pull = 0.0
	if length > most:
		length = most
		_speed = 0.0
	elif inside:
		length = maxf(length - DODGE_FAST * delta, here.x)
		_speed = 0.0
	elif length > soon:
		length = maxf(lerpf(length, soon, 1.0 - exp(-delta / (in_time * 0.4))), length - DODGE_FAST * delta)
		_speed = 0.0
	elif length > post:
		length = move_toward(length, post, THIN_PACE * delta)
		_speed = 0.0
	else:
		_out(minf(minf(most, soon), post), delta)
		if length >= want - 0.01:
			_free = true
			_speed = 0.0
	_go(length)


func _go(d: float) -> void:
	length = d
	# The whole place, not only how far: a talk (TalkView) leaves the camera turned to somebody's face.
	arm.transform = Transform3D.IDENTITY
	camera.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, d))


## Critically damped: starts gently, never overshoots.
func _out(to: float, delta: float) -> void:
	var om := 2.0 / OUT_TIME
	var x := om * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var off := length - to
	var t := (_speed + om * off) * delta
	_speed = (_speed - om * t) * e
	length = minf(to + (off + t) * e, to)


## x: how far back it is clear. y: 1 if what stops it there is only something thin. z: 1 if it is no wider than a trunk.
func _look(space: PhysicsDirectSpaceState3D, from: Vector3, way: Basis, want: float) -> Vector3:
	var back := way.z
	_cast.transform = Transform3D(Basis.IDENTITY, from)
	_cast.motion = back * want
	_ball.radius = SKIN
	var clear := want
	var edge := Vector3.ZERO      # from the middle of the arm to where it touches, and a little into the thing
	var narrow := false
	for i in 6:
		_cast.exclude = _pass
		var got := space.cast_motion(_cast)
		clear = want * got[0]
		if got[0] >= 1.0:
			return Vector3(want, 0.0, 0.0)
		_cast.transform.origin = from + back * want * got[1]
		_cast.motion = Vector3.ZERO
		var what := space.get_rest_info(_cast)
		_cast.transform.origin = from
		_cast.motion = back * want
		if what.is_empty():
			break
		if not _lets_through(instance_from_id(what.collider_id)):
			edge = (what.point as Vector3) - from
			edge -= back * edge.dot(back)
			edge += edge.limit_length(0.03)
			narrow = _is_trunk(what)
			break
		_pass.append(what.rid)
	if clear < 0.05:
		return Vector3(clear, 0.0, 1.0 if narrow else 0.0)
	var reach := want + SKIN
	var thin := _free_on(space, from, edge, way.x, back * reach) and _free_on(space, from, edge, -way.x, back * reach)
	if not thin:
		thin = _free_on(space, from, edge, way.y, back * reach) and _free_on(space, from, edge, -way.y, back * reach)
	return Vector3(clear, 1.0 if thin else 0.0, 1.0 if thin or narrow else 0.0)


## Upright and round, or square, and no wider than TRUNK.
static func _is_trunk(what: Dictionary) -> bool:
	if PhysicsServer3D.body_get_shape_count(what.rid) <= what.shape:
		return false
	var shape := PhysicsServer3D.body_get_shape(what.rid, what.shape)
	var size: Variant = PhysicsServer3D.shape_get_data(shape)
	match PhysicsServer3D.shape_get_type(shape):
		PhysicsServer3D.SHAPE_CYLINDER, PhysicsServer3D.SHAPE_CAPSULE:
			return size.radius * 2.0 < TRUNK
		PhysicsServer3D.SHAPE_BOX:
			return maxf(size.x, size.z) * 2.0 < TRUNK
	return false


static func _lets_through(what: Object) -> bool:
	return what is CharacterBody3D or what is RigidBody3D


func _free_on(space: PhysicsDirectSpaceState3D, from: Vector3, edge: Vector3, side: Vector3, back: Vector3) -> bool:
	for f in FEELERS:
		var a := from + edge + side * f
		if not _hits(space, from, a) and not _hits(space, a, a + back):
			return true
	return false


## Whether the thin thing is right where the camera is, or where it wants to be again.
func _stands_in(space: PhysicsDirectSpaceState3D, from: Vector3, rot: Vector3, want: float) -> bool:
	var back := Basis.from_euler(rot).z
	return (length < want - 0.01 and _holds(space, from + back * length)) or _holds(space, from + back * want)


func _holds(space: PhysicsDirectSpaceState3D, lens: Vector3) -> bool:
	_ball.radius = LENS
	_cast.motion = Vector3.ZERO
	_cast.transform.origin = lens
	return not space.intersect_shape(_cast, 1).is_empty()


func _hits(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return not ray(space, a, b).is_empty()


## The first solid thing between two points that is not a person or a creature.
func ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	_ray.from = a
	_ray.to = b
	for i in 6:
		_ray.exclude = _pass
		var hit := space.intersect_ray(_ray)
		if hit.is_empty() or not _lets_through(hit.collider):
			return hit
		_pass.append(hit.rid)
	return {}


## Where the pivot will be, but not through a wall.
func _open(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Vector3:
	var hit := ray(space, a, b)
	return b if hit.is_empty() else a.lerp(hit.position, 0.8)
