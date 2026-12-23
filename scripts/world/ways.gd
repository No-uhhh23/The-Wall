extends RefCounted
## Finds people and monsters a way on foot when the straight line fails: round slopes,
## out of dips, past rocks and walls. One of these per body, and it does nothing until
## that body has got no nearer to where it is going for a moment.
##
## The land is looked at as a grid of its own height samples (engine AStarGrid2D over a
## window round the walker). Steep ground costs more instead of being shut, so there is a
## way out of nearly every hole: gentle ground first, a short scramble where there is none.
## Things standing on the land are found by feeling along the way and remembered for all.
## Everybody together gets BUDGET a tick; a search takes some ticks and nobody waits for it.

const BUDGET := 350             # microseconds a physics tick, for all searches together
const MARGIN := 9               # cells kept round the walker and the goal
const WIDEST := 52              # cells across, at most
const PATIENCE := 1.4           # seconds without getting nearer before looking for a way
const STAND := 0.66             # normal's y of ground one walks on without trouble (49 degrees)
const SHEER := 0.2             # steeper than this (78 degrees) nobody climbs
const SCRAMBLE := deg_to_rad(82.0)
const SCRAMBLE_PACE := 1.7      # metres a second along the slope
const TRIES := 14               # how often things in the way are gone round before setting off

## The land everybody is on: height(x, z), metres between samples, the ground's own body. Beyond sets it.
static var height := Callable()
static var cell := 4.0
static var ground := RID()
static var _shut := {}          # cells where something stands
static var _tick := -1
static var _spent := 0

enum {IDLE, FILLING, FEELING, WALKING}
var state := IDLE

var _body: CharacterBody3D
var _goal := Vector3.ZERO
var _asked := Vector3.ZERO      # what they asked for; _goal is the nearest one can stand
var _gripping := false          # feet that hold on steep ground, until they are off it
var _grid: AStarGrid2D
var _row := 0
var _tries := 0
var _path: Array[Vector2i] = []
var _felt := 0
var _short := false            # the way ends before the goal: no more was to be had
var _points := PackedVector3Array()
var _best := INF
var _best_t := 0.0
var _lost := 0                  # ways that failed one after another
var _rest_t := 0.0
var _look_t := 0.0
var _angle := 0.0
var _snap := 0.0


func _init(body: CharacterBody3D) -> void:
	_body = body


static func set_land(height_at: Callable, spacing: float, body: RID) -> void:
	height = height_at
	cell = spacing
	ground = body
	_shut.clear()


## Only by whoever set it: the next land may be up before the last one goes.
static func clear_land(body: RID) -> void:
	if ground != body:
		return
	height = Callable()
	ground = RID()
	_shut.clear()


static func has_land() -> bool:
	return height.is_valid()


## How flat the ground is there: the normal's y, by the steepest side of the spot.
static func flatness(x: float, z: float, reach := 0.0) -> float:
	var r := reach if reach > 0.0 else cell
	var h: float = height.call(x, z)
	var dx := maxf(absf(float(height.call(x + r, z)) - h), absf(float(height.call(x - r, z)) - h))
	var dz := maxf(absf(float(height.call(x, z + r)) - h), absf(float(height.call(x, z - r)) - h))
	return r / sqrt(r * r + dx * dx + dz * dz)


## Whether one could walk straight from a to b as far as the slope goes.
static func clear_walk(a: Vector3, b: Vector3) -> bool:
	var to := Vector2(b.x - a.x, b.z - a.z)
	var n := ceili(to.length() / (cell * 0.5))
	var last: float = height.call(a.x, a.z)
	for i in range(1, n + 1):
		var h: float = height.call(a.x + to.x * i / n, a.z + to.y * i / n)
		if absf(h - last) > to.length() / n * 1.05 or h < -1.0:
			return false
		last = h
	return true


## A spot to stroll to: dry, level enough to stand on, reached without a climb if there is one such.
static func somewhere(from: Vector3, pick: Callable) -> Vector3:
	var good := Vector3.INF
	var level := 0.0
	for i in 8:
		var p: Vector3 = pick.call()
		p.y = height.call(p.x, p.z)
		if p.y < 0.3:
			continue
		var f := flatness(p.x, p.z)
		if f > STAND and clear_walk(from, p):
			return p
		if minf(f, STAND) >= level:
			level = minf(f, STAND)
			good = p
	return good


func is_walking() -> bool:
	return state == WALKING


## Whether they are on, or looking for, a way of their own just now.
func is_busy() -> bool:
	return state != IDLE


## Which way to go now, given where they are headed and the straight `wish` they came with.
## Called on every tick they mean to walk.
func steer(goal: Vector3, wish: Vector3, pace: float, delta: float) -> Vector3:
	if not height.is_valid():
		return wish
	var here := _body.global_position
	if state == WALKING:
		return _follow(goal, wish, pace, delta)
	if _gripping and state != WALKING:      # the last steps of a climb, or somebody new to run after half way up
		if _body.is_on_floor() and not is_scrambling():
			_plain_feet()
		else:
			wish *= minf(SCRAMBLE_PACE / maxf(pace, 0.1), 1.0)
	if state == IDLE:
		var d := Vector2(goal.x - here.x, goal.z - here.z).length()
		_rest_t -= delta
		if d < _best - clampf(pace * 0.15, 0.1, 0.5) or d > _best + 6.0:
			_best = d
			_best_t = 0.0
			return wish
		_best_t += delta
		if _best_t < PATIENCE or _rest_t > 0.0 or d < 1.0:
			return wish
		_begin(goal)
		return wish
	if _tick != Engine.get_physics_frames():
		_tick = Engine.get_physics_frames()
		_spent = 0
	if _spent < BUDGET:
		var t := Time.get_ticks_usec()
		if state == FILLING:
			_fill(t)
		else:
			_feel(t)
		_spent += Time.get_ticks_usec() - t
	return wish


## They stopped, or were sent elsewhere.
func forget() -> void:
	state = IDLE
	_grid = null
	_best = INF
	_best_t = 0.0
	_lost = 0


static func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / cell), roundi(p.z / cell))


func _begin(goal: Vector3) -> void:
	var from := _cell_of(_body.global_position)
	if absf(_body.global_position.y - float(height.call(_body.global_position.x, _body.global_position.z))) > 2.5:
		_rest_t = 2.0        # up on a bridge, a wall, an island: this map is not of there
		return
	var off := Vector2(goal.x - _body.global_position.x, goal.z - _body.global_position.z)
	off = off.limit_length((WIDEST - MARGIN * 2) * cell * 0.95)
	_asked = goal
	_goal = _body.global_position + Vector3(off.x, 0, off.y)
	var to := _cell_of(_goal)
	_goal = _level_near(to)
	to = _cell_of(_goal)
	_grid = AStarGrid2D.new()
	var low := Vector2i(mini(from.x, to.x), mini(from.y, to.y)) - Vector2i.ONE * MARGIN
	var high := Vector2i(maxi(from.x, to.x), maxi(from.y, to.y)) + Vector2i.ONE * MARGIN
	_grid.region = Rect2i(low, high - low + Vector2i.ONE)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_row = 0
	_tries = 0
	state = FILLING


## The spot itself, or the nearest one beside it that can be stood on.
func _level_near(c: Vector2i) -> Vector3:
	for ring in 4:
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) == ring and flatness((c.x + x) * cell, (c.y + z) * cell) >= STAND:
					return _stand(c + Vector2i(x, z))
	return _stand(c)


func _fill(since: int) -> void:
	var r := _grid.region
	while _row < r.size.y:
		var z := r.position.y + _row
		_row += 1
		for x in range(r.position.x, r.end.x):
			var at := Vector2i(x, z)
			var f := flatness(x * cell, z * cell)
			if _shut.has(at) or f < SHEER:
				_grid.set_point_solid(at)
			elif f < STAND:
				_grid.set_point_weight_scale(at, 5.0 if f > 0.55 else (12.0 if f > 0.4 else 30.0))
			elif f < 0.76:
				_grid.set_point_weight_scale(at, 1.8)
			elif float(height.call(x * cell, z * cell)) < -1.0:
				_grid.set_point_weight_scale(at, 3.0)
		if Time.get_ticks_usec() - since + _spent > BUDGET:
			return
	# where they stand is never shut
	_grid.set_point_solid(_cell_of(_body.global_position), false)
	state = FEELING
	_path.clear()


## Along the way found, a ball the size of a body: what it meets is gone round.
func _feel(since: int) -> void:
	if _path.is_empty():
		_path = _grid.get_id_path(_cell_of(_body.global_position), _cell_of(_goal), true)
		_felt = 1
		if _path.size() < 2:
			_fail()
			return
	var space := _body.get_world_3d().direct_space_state
	while _felt < _path.size():
		var a := _path[_felt - 1]
		var b := _path[_felt]
		if _tries < TRIES and _meets(space, _stand(a) if _felt > 1 else _body.global_position, _stand(b)):
			_tries += 1
			if _shut.size() > 6000:
				_shut.clear()
			_shut[b] = true
			_grid.set_point_solid(b)
			_path.clear()
			return
		_felt += 1
		if Time.get_ticks_usec() - since + _spent > BUDGET:
			return
	_points.clear()
	_short = _path[-1] != _cell_of(_goal)
	for i in range(1, _path.size()):
		_points.append(_stand(_path[i]))
	_straighten()
	_grid = null
	state = WALKING
	_best = INF
	_best_t = 0.0
	if not _gripping:
		_angle = _body.floor_max_angle
		_snap = _body.floor_snap_length
	_gripping = true


func _stand(c: Vector2i) -> Vector3:
	return Vector3(c.x * cell, height.call(c.x * cell, c.y * cell), c.y * cell)


static var _ball: SphereShape3D

func _meets(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if _ball == null:
		_ball = SphereShape3D.new()
		_ball.radius = 0.42
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform.origin = a + Vector3.UP * 1.05
	q.motion = b - a
	q.collision_mask = _body.collision_mask & ~TownDoor.LAYER      # shut doors open for whoever walks up
	q.exclude = [_body.get_rid(), ground]
	var f := space.cast_motion(q)
	if f[0] >= 1.0:
		return false
	q.transform.origin += q.motion * f[1]
	q.motion = Vector3.ZERO
	var hit := space.get_rest_info(q)
	return hit.is_empty() or not instance_from_id(hit.collider_id) is CharacterBody3D      # people move out of the way


## Corners that open, level ground makes needless.
func _straighten() -> void:
	var i := 0
	while i < _points.size() - 2 and _points.size() > 2:
		var a := _points[i]
		var c := _points[i + 2]
		if Vector2(c.x - a.x, c.z - a.z).length() < cell * 4.0 and clear_walk(a, c) and flatness((a.x + c.x) * 0.5, (a.z + c.z) * 0.5) > 0.76 \
				and not _meets(_body.get_world_3d().direct_space_state, a, c):
			_points.remove_at(i + 1)
		else:
			i += 1


func _follow(goal: Vector3, wish: Vector3, pace: float, delta: float) -> Vector3:
	var here := _body.global_position
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		# Whom they follow has moved on to where one can simply walk.
		if Vector2(goal.x - _asked.x, goal.z - _asked.z).length() > 5.0 and not is_scrambling() and clear_walk(here, goal):
			forget()
			return wish
	while not _points.is_empty():
		var to := _points[0] - here
		if Vector2(to.x, to.z).length() > 1.3:
			break
		_points.remove_at(0)
		_best = INF
	if _points.is_empty():
		var lost := _lost + 1 if _short else 0
		forget()
		_lost = lost
		_rest_t = minf(0.5 * lost, 6.0)
		return wish
	var way := Vector3(_points[0].x - here.x, 0, _points[0].z - here.z)
	var d := way.length()
	if d < _best - 0.25:
		_best = d
		_best_t = 0.0
	else:
		_best_t += delta
		if _best_t > 1.8:          # something the ball did not feel
			_shut[_cell_of(_points[0])] = true
			_fail()
			return wish
	# On hands and feet where it is steep, slowly.
	_body.floor_max_angle = SCRAMBLE
	_body.floor_constant_speed = true
	_body.floor_snap_length = 0.45
	var dir := way / d
	if is_scrambling():
		return dir * minf(SCRAMBLE_PACE / maxf(pace, 0.1), 1.0)
	return dir * clampf(wish.length(), 0.5, 1.0)


## Several ways in a row led nowhere.
func is_hopeless() -> bool:
	return _lost >= 3


func is_scrambling() -> bool:
	return _gripping and _body.is_on_floor() and _body.get_floor_normal().y < STAND


func _plain_feet() -> void:
	_gripping = false
	_body.floor_max_angle = _angle
	_body.floor_constant_speed = false
	_body.floor_snap_length = _snap


func _fail() -> void:
	state = IDLE
	_grid = null
	_lost += 1
	_best = INF
	_best_t = PATIENCE * 0.5
	_rest_t = minf(0.5 * _lost, 6.0)
