class_name GuideBrain
extends Node
## Brain for a scripted NPC (the guide, the innkeeper, the assessor).
## Walks to a point, waits for whoever it is leading, and otherwise turns to
## face the player when they are near. Drives the parent Adventurer through
## the same intent fields the player uses.
##
##   await brain.go_to(spot, player)   # walks there, pausing if player lags

signal arrived

## Turn to face this node when idle and it is within `notice_range`.
var watch: Node3D
var notice_range := 9.0
var lead_range := 11.0      # stop and wait if the led node is further than this

@onready var body: Adventurer = get_parent()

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
	await arrived


func stop() -> void:
	_moving = false
	body.move_intent = Vector3.ZERO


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
	if to.length() < 1.0:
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
		if _best_t > 7.0:
			place(_final)
			stop()
			arrived.emit()
			return
	var dir := _steer(to.normalized(), minf(to.length(), 2.6))
	body.move_intent = dir * (0.6 if to.length() < 2.5 else 1.0)
	_check_t += delta
	if _check_t > 0.5:
		var moved := body.global_position.distance_to(_last_pos)
		_stuck_time = _stuck_time + _check_t if moved < 0.4 else 0.0
		_last_pos = body.global_position
		_check_t = 0.0
		if _stuck_time > 1.0 and body.is_on_floor():
			body.wants_jump = true
		if _stuck_time > 4.0:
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
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _idle_turn(delta: float, forced := false) -> void:
	if not forced and is_instance_valid(watch):
		var d := watch.global_position.distance_to(body.global_position)
		if d < notice_range:
			face_point(watch.global_position)
	if not is_nan(_face_yaw):
		body.rotation.y = lerp_angle(body.rotation.y, _face_yaw, clampf(6.0 * delta, 0.0, 1.0))
