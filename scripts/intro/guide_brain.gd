class_name GuideBrain
extends Node
## Brain for a scripted NPC (the guide, the innkeeper, the assessor).
## Walks to a point, waits for whoever it is leading, and otherwise turns to
## face the player when they are near. Drives the parent Adventurer through
## the same intent fields the player uses.
##
##   await brain.go_to(spot, player)   # walks there, pausing if player lags

signal arrived

var awaited := false         # somebody waits for them to arrive

## Turn to face this node when idle and it is within `notice_range`.
var watch: Node3D
var notice_range := 9.0
var lead_range := 11.0      # stop and wait if the led node is further than this

@onready var body: Adventurer = get_parent()

## A visitor in somebody's house: steps round the player (or slips past in a doorway),
## and never hops or gets moved on while the player could see it.
var mannered := false:
	set(on):
		mannered = on
		if is_instance_valid(body):
			body.composed = on

## Their pace while mannered, metres a second: a walk, not a run.
var stroll := 2.0

const ROOM := 0.85          # from the middle of one person to the middle of another, passing by
const UNSEEN := 25.0        # further from the player than this, a lost visitor may be put where they were going

var _by: PhysicsBody3D      # whom they are slipping past, nothing between them until they are apart
var _slow_t := 0.0          # how long she has kept them from getting on
var _pass := 0.0            # the side they are passing her on

## Set it and go_to follows the streets (TownBuilder.route) instead of a straight line.
var town: TownBuilder
var _path := PackedVector3Array()
var _final := Vector3.ZERO
var _target := Vector3.ZERO
var _moving := false
var _leading: Node3D
var _stuck_time := 0.0
var _last_pos := Vector3.ZERO
var _check_t := 0.0
var _face_yaw := NAN
var _best_dist := INF
var _best_t := 0.0


func go_to(point: Vector3, leading: Node3D = null) -> void:
	_path = PackedVector3Array()
	if town != null and is_instance_valid(town):
		_path = town.route(body.global_position, point)
	_final = point
	_target = point if _path.is_empty() else _path[0]
	_leading = leading
	_moving = true
	_stuck_time = 0.0
	_last_pos = body.global_position
	_best_dist = INF
	_best_t = 0.0
	awaited = true
	await arrived
	awaited = false


## They got stuck in a way nobody thought of: put where they were going, and whoever waits for them goes on.
func give_up() -> void:
	place(_final)
	stop()
	arrived.emit()


## No bumping into each other until they are apart again.
func slip_by(who: PhysicsBody3D) -> void:
	if who == null or _by == who:
		return
	_part()
	_by = who
	body.add_collision_exception_with(who)
	who.add_collision_exception_with(body)


func _past() -> bool:
	if not is_instance_valid(_by):
		return true
	var rel := _flat(_by.global_position - body.global_position)
	return rel.length() > 2.5 or (rel.length() > ROOM + 0.1 and (not _moving or rel.dot(_target - body.global_position) < 0.0))


func _part() -> void:
	if is_instance_valid(_by):
		body.remove_collision_exception_with(_by)
		_by.remove_collision_exception_with(body)
	_by = null


func stop() -> void:
	_moving = false
	body.move_intent = Vector3.ZERO


## Waits until the player isn't looking at them, so nobody vanishes before their eyes.
func out_of_sight(longest := 60.0) -> void:
	while longest > 0.0 and Adventurer.in_view(body, body.global_position):
		await create_tween().tween_interval(0.5).finished
		longest -= 0.5


func is_moving() -> bool:
	return _moving


## Snap to a spot (used when a scene starts or the guide gets stuck).
func place(point: Vector3, yaw: float = NAN) -> void:
	body.global_position = point + Vector3(0, 0.15, 0)
	body.velocity = Vector3.ZERO
	if not is_nan(yaw):
		body.rotation.y = yaw


func face_point(p: Vector3) -> void:
	var to := p - body.global_position
	_face_yaw = atan2(-to.x, -to.z)


var _floor_y := INF      # height of the last ground stood on
var _under_t := 0.0


## Below the town's ground (popped or pushed through it, there is a floor far
## underneath): back up, or whoever follows waits for him for ever.
func _climb_out(delta: float) -> void:
	_under_t += delta
	if _under_t < 0.5:
		return
	_under_t = 0.0
	if town == null or not is_instance_valid(town) or town.ground == null:
		return
	var p := body.global_position
	var gy := town.ground.height(p.x, p.z)
	if p.y < gy - 2.5:
		place(Vector3(p.x, maxf(gy, _final.y if Vector2(p.x - _final.x, p.z - _final.z).length() < 3.0 else gy), p.z))
		_floor_y = INF


func _physics_process(delta: float) -> void:
	_climb_out(delta)
	if _by != null and _past():
		_part()
	# Over the cliff edge (the player can be met right beside it): back on the
	# street, or the one who leads the tour would be gone for good.
	if body.is_on_floor():
		_floor_y = body.global_position.y
	elif _floor_y != INF and body.global_position.y < _floor_y - 6.0 and _moving:      # INF: hasn't stood anywhere yet
		place(_final if _leading == null else _target)
		_floor_y = INF
	if not _moving:
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false
		_idle_turn(delta)
		return
	var to := _target - body.global_position
	to.y = 0.0
	if _path.size() > 1 and to.length() < 2.0:
		_path.remove_at(0)
		_target = _path[0]
		_best_dist = INF
		_best_t = 0.0
		return
	# She stands right where they are headed: near enough will do, on to the next point.
	var taken := mannered and is_instance_valid(watch) and _flat(watch.global_position - _target).length() < 1.3
	if to.length() < (2.1 if taken else 1.0):
		stop()
		arrived.emit()
		return
	# Wait for whoever we are leading.
	if is_instance_valid(_leading):
		var gap := _leading.global_position - body.global_position
		gap.y = 0.0
		if gap.length() > lead_range:
			body.move_intent = Vector3.ZERO
			face_point(_leading.global_position)
			_idle_turn(delta, true)
			_last_pos = body.global_position
			_stuck_time = 0.0
			_best_t = 0.0
			return
		body.wants_sprint = gap.length() < 5.0 and to.length() > 6.0
	# No real progress for a while (walking round and round a building):
	# give up and step to the target.
	if to.length() < _best_dist - 1.0:
		_best_dist = to.length()
		_best_t = 0.0
	else:
		_best_t += delta
		if _best_t > 7.0 and _may_be_moved(_best_t):
			place(_final)
			stop()
			arrived.emit()
			return
	var dir := _steer(TalkView.round_us(body.global_position, to.normalized()), minf(to.length(), 2.6))
	body.way_goal = _target
	if not mannered and fmod(_best_t, 4.0) > 2.0:      # no way round: is it a terrace to step up on?
		dir = to.normalized()
		if body.is_on_wall():
			body.step_up(dir)
	if mannered:
		dir = _round_her(dir, delta)
		# round on the heel first, then off
		var turned := lerpf(0.2, 1.0, maxf(dir.dot(-body.global_basis.z), 0.0))
		body.move_intent = dir * maxf(_pace() / body.walk_speed * turned, 0.11)
	else:
		body.move_intent = dir * (0.6 if to.length() < 2.5 else 1.0)
	_check_t += delta
	if _check_t > 0.5:
		var moved := body.global_position.distance_to(_last_pos)
		_stuck_time = _stuck_time + _check_t if moved < 0.4 else 0.0
		_last_pos = body.global_position
		_check_t = 0.0
		if _stuck_time > 1.0 and body.is_on_floor() and not mannered:
			body.step_up(dir)
		if _stuck_time > 4.0 and _may_be_moved(_best_t):
			# Something is in the way (a building moved since this was written):
			# step around it by popping to the target.
			place(_final)
			stop()
			arrived.emit()


var _side := 1.0
var _side_hold := 0.0


## Feelers at knee and chest height: if the way ahead is blocked (a bench, a
## fountain, a stall), turn to the first free direction, preferring the side
## that worked last time so we walk around things instead of dithering.
func _steer(want: Vector3, reach: float) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position
	_side_hold -= get_physics_process_delta_time()
	var exclude := [body.get_rid()]
	if is_instance_valid(_leading) and _leading is CollisionObject3D:
		exclude.append((_leading as CollisionObject3D).get_rid())
	if mannered and is_instance_valid(watch) and watch is CollisionObject3D:
		exclude.append((watch as CollisionObject3D).get_rid())      # _round_her sees to her
	for ang in [0.0, 30.0, 60.0, 90.0, 120.0]:
		for sgn in ([_side, -_side] if ang > 0.0 else [1.0]):
			var d := want.rotated(Vector3.UP, deg_to_rad(ang) * sgn)
			if _free(space, from, d, reach, exclude):
				if ang > 0.0:
					_side = sgn
					_side_hold = 0.6
				return d
	return want


func _free(space: PhysicsDirectSpaceState3D, from: Vector3, d: Vector3, reach: float, exclude: Array) -> bool:
	for h in [0.45, 1.3]:
		var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, h, 0), from + Vector3(0, h, 0) + d * (reach + 0.4))
		q.exclude = exclude
		q.collision_mask &= ~TownDoor.LAYER      # a shut door opens for them (DoorKeeper)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.7:      # 0.7 and up is the street climbing, not a wall
			return false
	if mannered:      # a door frame catches a shoulder that a single feeler misses
		for w: float in [-0.32, 0.32]:
			var at := from + Vector3(0, 1.1, 0) + d.cross(Vector3.UP) * w
			var q := PhysicsRayQueryParameters3D.create(at, at + d * minf(reach + 0.3, 1.1))
			q.exclude = exclude
			q.collision_mask &= ~TownDoor.LAYER
			if not space.intersect_ray(q).is_empty():
				return false
	return true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _pace() -> float:
	return minf(stroll, body.walk_speed)


## Not while the player could see them go or arrive. Somebody whose errand others
## wait for is moved in the end all the same.
func _may_be_moved(lost_for: float) -> bool:
	if not mannered:
		return lost_for > 20.0 or not (Adventurer.in_view(body, body.global_position) or Adventurer.in_view(body, _final))
	return not is_instance_valid(watch) or watch.global_position.distance_to(body.global_position) > UNSEEN


## The player is in the way: pass her on the side with more room. In a doorway
## there is none, and they brush past.
func _round_her(dir: Vector3, delta: float) -> Vector3:
	if not is_instance_valid(watch):
		return dir
	var rel := _flat(watch.global_position - body.global_position)
	var ahead := rel.dot(dir)
	var right := dir.cross(Vector3.UP)
	var aside := rel.dot(right)
	if ahead < -0.15 or ahead > 1.9 or absf(aside) > ROOM:
		_slow_t = 0.0
		_pass = 0.0
		return dir
	if _by != null:
		return dir
	_slow_t = _slow_t + delta if body.get_real_velocity().dot(dir) < _pace() * 0.3 else 0.0
	if _slow_t > 0.5:
		slip_by(watch as PhysicsBody3D)
		return dir
	var want := _pass
	if want == 0.0:
		want = -signf(aside) if absf(aside) > 0.12 else _side
	var space := body.get_world_3d().direct_space_state
	var but := [body.get_rid(), (watch as CollisionObject3D).get_rid()]
	for sgn: float in [want, -want]:
		var need := ROOM - absf(aside) if signf(aside) != sgn else ROOM + absf(aside)
		var beside := body.global_position + right * sgn * need + dir * maxf(ahead, 0.0)
		var on := _flat(_target - beside)
		if _free(space, body.global_position, right * sgn, need, but) and _free(space, beside, on.normalized(), minf(on.length(), 1.8), but):
			_pass = sgn
			return (dir * clampf(ahead - 0.5, 0.15, 1.0) + right * sgn * clampf(need / 0.5, 0.3, 1.0)).normalized()
	slip_by(watch as PhysicsBody3D)
	return dir


func _idle_turn(delta: float, forced := false) -> void:
	if not forced and is_instance_valid(watch):
		var d := watch.global_position.distance_to(body.global_position)
		if d < notice_range:
			face_point(watch.global_position)
	if not is_nan(_face_yaw):
		TurnTo.track(body, _face_yaw, delta)
