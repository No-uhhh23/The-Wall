class_name GroundRest
extends RefCounted
## Lays a fallen body on the ground it fell on. Monsters (Mob) and people
## (Combatant) each make one when they die and call tick() every physics frame.
##
##  - A plane is fitted to the ground under the part of the land the body really
##    covers (spots: its joints), and the body is tilted onto it (tilt, lift):
##    what lies flat on level ground then lies flat on the slope.
##  - Where it is steep the body slides downhill, and drags to a stop after a
##    metre or a few. It stops at walls, rocks and trunks.
##  - LootBag.follow() keeps the loot and its ring with the body.
##
## Ground = whatever is solid (land, rocks, floors, bridges), never other bodies.

const GRIP := 0.55            ## slides from about 29 degrees
const DRAG := 0.45            ## how fast sliding uses up its way (per half body length, 2 m at most)
const MAX_SPEED := 4.5
const MAX_TILT := deg_to_rad(58.0)
const EVERY := 0.08           ## seconds between looks at the ground while it moves
const SETTLE := 1.6           ## it still twitches: keep fitting this long after it stops

var body: Node3D
## Turns the body (in world space, about its feet) onto the slope.
var tilt := Quaternion.IDENTITY
## How far up or down its feet go so that it touches, in metres.
var lift := 0.0
## 0..1: how much of it lies down by now.
var lying := 0.0
var still := false
## Middle of the body on the ground, for the loot that rises out of it.
var middle := Vector3.ZERO
var normal := Vector3.UP

var _height: Callable         # height(x, z), where nothing solid is found
var _want_tilt := Quaternion.IDENTITY
var _want_lift := 0.0
var _reach := 0.6
var _speed := Vector3.ZERO
var _slid := 0.0
var _look := 0.0
var _quiet := 0.0
var _fitted := false
var _stood := Vector3.ZERO


func _init(who: Node3D, height := Callable()) -> void:
	body = who
	_height = height
	middle = who.global_position


## At rest, and still where it came to rest.
func settled() -> bool:
	return still and body.global_position.distance_to(_stood) < 0.02


## `spots`: joints of the body in the body's own level space (metres, y ignored).
## `thick`: half the width of what lies between them.
func tick(delta: float, down: float, spots: PackedVector3Array, thick: float) -> void:
	lying = down
	if settled():
		return
	if still:              # shoved or slipped on after all (people keep their collision)
		still = false
		_quiet = 0.0
		_look = 0.0
	if down > 0.6 and _fitted:
		_slide(delta)
	_look -= delta
	if _look <= 0.0:
		_look = EVERY
		_fit(spots, thick)
	var k := 1.0 - exp(-10.0 * delta)
	tilt = tilt.slerp(_want_tilt, k)
	lift = lerpf(lift, _want_lift, k)
	_quiet = _quiet + delta if down >= 1.0 and _speed == Vector3.ZERO else 0.0
	still = _quiet > SETTLE
	_stood = body.global_position


## The turn for a node inside the body: its basis on level ground -> on the slope.
func local_tilt() -> Basis:
	var b := body.global_basis.orthonormalized()
	return b.inverse() * Basis(Quaternion.IDENTITY.slerp(tilt, lying)) * b


func local_lift() -> float:
	return lift * lying


func _fit(spots: PackedVector3Array, thick: float) -> void:
	var from := body.global_position
	var turn := Basis(Vector3.UP, body.global_rotation.y)
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	var first := true
	for s in spots:
		var p := Vector2(s.x, s.z)
		box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
		first = false
	box = box.grow(thick)
	_reach = maxf(box.size.x, box.size.y) * 0.5
	var pts := PackedVector3Array()
	for i in 3:
		for j in 3:
			var at := from + turn * Vector3(box.position.x + box.size.x * i * 0.5, 0, box.position.y + box.size.y * j * 0.5)
			var y := _walk(from, at)
			var most := Vector2(at.x - from.x, at.z - from.z).length() * 1.7 + 0.5   # a cliff's edge is no slope
			at.y = clampf(y, from.y - most, from.y + most)
			pts.append(at)
	var plane := plane_through(pts)
	normal = plane.normal
	var steep := normal.angle_to(Vector3.UP)
	if steep > MAX_TILT:
		normal = Vector3.UP.slerp(normal, MAX_TILT / steep)
	_want_tilt = Quaternion(Vector3.UP, normal)
	var c := from + turn * Vector3(box.get_center().x, 0, box.get_center().y)
	# Ground that bulges up between the corners carries the body.
	var bulge := 0.0
	for p in pts:
		bulge = maxf(bulge, p.y - _on(plane, p))
	_want_lift = _on(plane, from) - from.y + minf(bulge * 0.4, thick * 0.6)
	c.y = _on(plane, c)
	middle = c
	_fitted = true


## Ground height at `at`, found by walking there from the feet: a slope rises above
## where the look for it would start, a roof mustn't be taken for the ground.
func _walk(from: Vector3, at: Vector3) -> float:
	var flat := Vector3(at.x - from.x, 0, at.z - from.z)
	var steps := clampi(ceili(flat.length() / 1.2), 1, 6)
	var stride := flat.length() / steps
	var y := from.y
	for i in range(1, steps + 1):
		y = height_under(body, from + flat * i / steps, _height, y + stride * 0.8)
	return y


static func _on(plane: Plane, p: Vector3) -> float:
	return (plane.d - plane.normal.x * p.x - plane.normal.z * p.z) / plane.normal.y


## The plane that lies closest to these points (least squares in height).
static func plane_through(pts: PackedVector3Array) -> Plane:
	var mid := Vector3.ZERO
	for p in pts:
		mid += p / pts.size()
	var xx := 0.0
	var zz := 0.0
	var xz := 0.0
	var xy := 0.0
	var zy := 0.0
	for p in pts:
		var d := p - mid
		xx += d.x * d.x
		zz += d.z * d.z
		xz += d.x * d.z
		xy += d.x * d.y
		zy += d.z * d.y
	var det := xx * zz - xz * xz
	if det < 0.000001:
		return Plane(Vector3.UP, mid)
	var n := Vector3(-(xy * zz - zy * xz) / det, 1.0, -(zy * xx - xy * xz) / det).normalized()
	return Plane(n, mid)


func _slide(delta: float) -> void:
	var way := Vector3(normal.x, 0, normal.z)
	var angle := normal.angle_to(Vector3.UP)
	var grip := GRIP + DRAG * _slid / (0.6 + minf(_reach, 2.0))
	var pull := 9.8 * (sin(angle) - grip * cos(angle))
	if way.length() < 0.01 or (pull <= 0.0 and _speed == Vector3.ZERO):
		return
	way = way.normalized()
	var v := clampf(_speed.length() + pull * delta, 0.0, MAX_SPEED)
	if v <= 0.02:
		_speed = Vector3.ZERO
		return
	_speed = way * v
	var step := way * v * cos(angle) * delta
	if _blocked(step):
		_speed = Vector3.ZERO
		_slid += 1.0 + _reach      # leaning on it now
		return
	var at := body.global_position + step
	at.y = height_under(body, at, _height, at.y)
	body.global_position = at
	_slid += v * delta


## Something upright in the way: a wall, a trunk, a boulder.
func _blocked(step: Vector3) -> bool:
	if not body.is_inside_tree():
		return false
	var along := (step.normalized() - normal * step.normalized().dot(normal)).normalized()
	var from := middle + normal * 0.45
	var hit := _cast(body, from, from + along * (_reach * 0.7 + 0.2))
	return not hit.is_empty() and (hit.normal as Vector3).y < 0.55


## Height of the solid ground at `at`, looking from a little above `near` down.
static func height_under(who: Node3D, at: Vector3, height := Callable(), near := INF) -> float:
	var y := at.y if near == INF else near
	if who.is_inside_tree():
		var hit := _cast(who, Vector3(at.x, y + 1.6, at.z), Vector3(at.x, y - 60.0, at.z))
		if not hit.is_empty():
			return hit.position.y
	if height.is_valid():
		return float(height.call(at.x, at.z))
	return y


## First solid thing between two points that isn't somebody.
static func _cast(who: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = []
	if who is CollisionObject3D:
		skip.append((who as CollisionObject3D).get_rid())
	for i in 6:
		q.exclude = skip
		var hit := who.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not hit.collider is CharacterBody3D:
			return hit
		skip.append(hit.rid)
	return {}


## Slope of the ground at a spot, for small things that lie there by themselves.
static func normal_at(who: Node3D, at: Vector3, radius := 0.6) -> Vector3:
	var pts := PackedVector3Array()
	for d: Vector3 in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		var p := at + d
		p.y = clampf(height_under(who, p, Callable(), at.y), at.y - radius * 2.0, at.y + radius * 2.0)
		pts.append(p)
	return plane_through(pts).normal
