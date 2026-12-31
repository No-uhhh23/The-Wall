extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Finds people and monsters a way on foot when the straight line fails: round slopes,
## out of dips, past rocks and walls. One of these per body, and it does nothing until
## that body has got no nearer to where it is going for a moment.
##
## The land is looked at as a grid of its own height samples (engine AStarGrid2D over a
## window round the walker). Steep ground costs more instead of being shut, so there is a
## way out of nearly every hole: gentle ground first, a short scramble where there is none.
## Things standing on the land are found by feeling along the way and remembered for all.
## On the floors and stairs of a castle or a town beyond that map is no use: there they follow one baked for it
## (castle_ways.res, tests/bake_castle_ways.gd: every metre one can stand on, and which join).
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
	_places.clear()


## Only by whoever set it: the next land may be up before the last one goes.
static func clear_land(body: RID) -> void:
	if ground != body:
		return
	height = Callable()
	ground = RID()
	_shut.clear()


## `go` from there, at the height of the land when they are on it and not on a floor above.
static func on_land(from: Vector3, go: Vector3) -> Vector3:
	var p := from + go
	if absf(from.y - float(height.call(from.x, from.z))) < 1.5:
		p.y = height.call(p.x, p.z)
	return p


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
	var place := _place_at(from)
	if not place.is_empty() and place.map.get_point_count() > 0:
		var ids: PackedInt64Array = place.map.get_point_ids()
		for i in 12:
			var p: Vector3 = place.map.get_point_position(ids[randi() % ids.size()])
			if p.distance_to(from) < 35.0:
				return p
		return from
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


## On a way over floors and stairs, by a castle's map.
func is_indoors() -> bool:
	return state == WALKING and _inside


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
		if absf(goal.y - here.y) > 2.5 and not _place_at(here).is_empty():
			d += absf(goal.y - here.y)      # on the floor above or below them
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
	var here := _body.global_position
	var from := _cell_of(here)
	_inside = false
	var place := _place_at(here)
	var on_ground := absf(here.y - float(height.call(here.x, here.z))) < 1.0
	if not place.is_empty() and not (on_ground and _spot_by(place, here, false) < 0):      # (a pocket at the foot of the walls is not on it)
		_ask_map(place, goal)
		return
	if absf(here.y - float(height.call(here.x, here.z))) > 2.5:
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
	var from := _cell_of(_body.global_position)
	if not r.has_point(from):      # carried off, or put down elsewhere, while this was being looked at
		_fail()
		return
	_grid.set_point_solid(from, false)
	state = FEELING
	_path.clear()


## Along the way found, a ball the size of a body: what it meets is gone round.
func _feel(since: int) -> void:
	if _path.is_empty():
		var from := _cell_of(_body.global_position)
		if not _grid.region.has_point(from):
			_fail()
			return
		_path = _grid.get_id_path(from, _cell_of(_goal), true)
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

func _meets(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, high := 1.05) -> bool:
	if _ball == null:
		_ball = SphereShape3D.new()
		_ball.radius = 0.42
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform.origin = a + Vector3.UP * high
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
		_look_t = 0.35
		# Whom they follow has moved on to where one can simply walk.
		if _inside:
			if _lost == 0:      # after a way that failed: step by step, as the map says
				_cut_corners()
		elif Vector2(goal.x - _asked.x, goal.z - _asked.z).length() > 5.0 and not is_scrambling() and clear_walk(here, goal):
			forget()
			return wish
	while not _points.is_empty():
		var to := _points[0] - here
		var near := 1.3
		if _inside:      # off the metre grid: the middle of a door
			near = 0.55 if absf(_points[0].x - roundf(_points[0].x)) < 0.005 else 0.25
		if Vector2(to.x, to.z).length() > near:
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
			if _inside:
				var place := _place_at(here)
				if not place.is_empty():
					for p: Vector3 in [here, _points[0]]:
						var i: int = place.map.get_closest_point(p)
						place.map.set_point_weight_scale(i, place.map.get_point_weight_scale(i) + 6.0)
			else:
				_shut[_cell_of(_points[0])] = true
			_fail()
			return wish
	if _inside:
		return way / d * clampf(wish.length(), 0.5, 1.0)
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


# --- on floors, stairs and bridges

const STEP := 1.0
const MAPS := "res://scripts/world/castle_ways.res"
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 1)]
static var _places := {}        # castle: {at, reach, map (AStar3D, on its way until ready), task}
var _inside := false


## A castle with a map of its own. `reach`: metres round `at` it covers.
static func add_place(name: String, at: Vector2, reach: float) -> void:
	_places[name] = {"at": at, "reach": reach, "map": null, "task": -1}


## The castle that spot is in, once its map is ready ({} otherwise). The first to ask has it unpacked on a worker.
static func _place_at(p: Vector3) -> Dictionary:
	for name: String in _places:
		var place: Dictionary = _places[name]
		if place.at.distance_squared_to(Vector2(p.x, p.z)) > place.reach * place.reach:
			continue
		if place.map != null:
			return place
		if place.task < 0:
			place.task = PaceJobs.add_task(_unpack.bind(name, place), false, "castle ways")
		elif PaceJobs.task_done(place.task):
			PaceJobs.task_wait(place.task)
			place.map = place.get("made")
			if place.map != null:
				return place
		return {}
	return {}


static func _unpack(name: String, place: Dictionary) -> void:
	var map := AStar3D.new()
	var cells: PackedInt32Array = (load(MAPS) as Resource).get_meta(name.to_snake_case(), PackedInt32Array())
	var columns := {}
	map.reserve_space(maxi(cells.size() / 5, 1))
	for i in range(0, cells.size(), 5):      # x, y, z in cm, then the cells it leads to: two in each number
		map.add_point(i / 5, Vector3(cells[i], cells[i + 1], cells[i + 2]) / 100.0)
		var column := Vector2i(roundi(cells[i] / 100.0), roundi(cells[i + 2] / 100.0))
		if not columns.has(column):
			columns[column] = PackedInt32Array()
		columns[column].append(i / 5)
	for i in range(0, cells.size(), 5):
		for k in [cells[i + 3] & 0xffff, (cells[i + 3] >> 16) & 0xffff, cells[i + 4] & 0xffff, (cells[i + 4] >> 16) & 0xffff]:
			if k != 0xffff:
				map.connect_points(i / 5, k)
	place["columns"] = columns
	place["made"] = map


## The spot of the map one would step on from p: the nearest with no wall between (else `or_any`, the nearest).
func _spot_by(place: Dictionary, p: Vector3, or_any := true) -> int:
	var map: AStar3D = place.map
	var c := Vector2i(roundi(p.x / STEP), roundi(p.z / STEP))
	var near: Array[Vector2] = []      # distance, spot
	for x in range(-2, 3):
		for z in range(-2, 3):
			for i: int in place.columns.get(c + Vector2i(x, z), PackedInt32Array()):
				var at := map.get_point_position(i)
				var above := absf(at.y - p.y)
				if above < 1.3:
					near.append(Vector2(at.distance_squared_to(p) + above * 6.0, i))      # the floor they are on before the stair beside it
	near.sort()
	var space := _body.get_world_3d().direct_space_state
	var skip := _lost if p == _body.global_position else 0      # the last ways failed: start another way round
	var good := -1
	for n in near:
		if not _meets(space, p, map.get_point_position(int(n.y))):
			good = int(n.y)
			if skip <= 0:
				return good
			skip -= 1
	if good >= 0 or not or_any:
		return good
	# In a corner the map leaves out, as under a stair: out over the same floor.
	var out := Vector2(INF, -1)
	for x in range(-6, 7):
		for z in range(-6, 7):
			for i: int in place.columns.get(c + Vector2i(x, z), PackedInt32Array()):
				var at := map.get_point_position(i)
				var d := at.distance_squared_to(p)
				if absf(at.y - p.y) < 0.7 and d < out.x and not _meets(space, p, at):
					out = Vector2(d, i)
	if out.y >= 0.0:
		return int(out.y)
	if not near.is_empty():
		return int(near[0].y)
	return map.get_closest_point(p)


## Whether they could walk from a to b in a castle or town: put nobody down in a shut room. True on open land.
func is_joined(a: Vector3, b: Vector3) -> bool:
	var place := _place_at(b)
	if place.is_empty() or place != _place_at(a):
		return true
	var i := _spot_by(place, a, false)
	var j := _spot_by(place, b, false)
	return j < 0 or (i >= 0 and place.map.get_id_path(i, j).size() in range(1, 30))


func _ask_map(place: Dictionary, goal: Vector3) -> void:
	var map: AStar3D = place.map
	_asked = goal
	_goal = goal
	if map.get_point_count() == 0:
		_rest_t = 5.0
		return
	var to := goal
	if place.at.distance_to(Vector2(goal.x, goal.z)) > place.reach:      # out by the side they are headed for
		var rim: Vector2 = place.at + (Vector2(goal.x, goal.z) - place.at).normalized() * (place.reach - 2.0)
		to = Vector3(rim.x, height.call(rim.x, rim.y), rim.y)
	var last := _spot_by(place, to)
	var end := map.get_point_position(last)
	_points = map.get_point_path(_spot_by(place, _body.global_position), last)
	_short = _points.is_empty() or end.distance_to(goal) > 4.0 or _meets(_body.get_world_3d().direct_space_state, end, goal)
	if _points.size() < 2:
		_fail()
		return
	_inside = true
	state = WALKING
	_best = INF
	_best_t = 0.0


## The floor at `to`, a step from p: NAN when a wall, a drop or a ledge is between.
func _feel_step(space: PhysicsDirectSpaceState3D, p: Vector3, to: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.3, to + Vector3.DOWN * 1.7, _body.collision_mask & ~TownDoor.LAYER, [_body.get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and hit.collider is CharacterBody3D:
		q.exclude = [_body.get_rid(), hit.rid]
		hit = space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.6 or hit.position.y - p.y > 1.0:
		return NAN
	to.y = hit.position.y
	return NAN if _meets(space, p, to, 0.96) or _meets(space, p, to, 1.4) else to.y      # from a rail too high to step over to the head, under stairs


## Straight on to a later point of the way when nothing is between.
func _cut_corners() -> void:
	var space := _body.get_world_3d().direct_space_state
	for ahead in [5, 3, 1]:
		if _points.size() <= ahead:
			continue
		var from := _body.global_position
		var to := _points[ahead] - from
		var n := ceili(Vector2(to.x, to.z).length() / STEP)
		var open := n > 0
		var p := from
		for i in range(1, n + 1):
			var next := from + to * (float(i) / n)
			next.y = p.y
			var y := _feel_step(space, p, next)
			if is_nan(y) or p.y - y > 0.7:
				open = false
				break
			next.y = y
			p = next
		if open and absf(p.y - _points[ahead].y) < 0.6:
			_points = _points.slice(ahead)
			_best = INF
			return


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
