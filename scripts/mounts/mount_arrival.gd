extends RefCounted
## A whistled mount comes to you: from out of the picture, 11 to 22 m off, at its own gallop,
## slower over the last metres, and it stands beside you (Mount._place_near says where).
## A flyer glides down from GLIDE_FROM up.
## If you have walked on meanwhile it bends its way to where you are now.
##
## The way is looked for once, LOOK_USEC a frame for LOOK_FRAMES at most: a bend that ends
## the way you face, or a straight line, with room for the whole animal on every metre and
## no step too high. Among houses and on boards over a lake no such line fits: there the
## ground round the goal is felt out cell by cell (_feel) for a way with corners in it. Where
## that finds none either it is simply there (`none`).

signal none

const REACH := [22.0, 16.0, 11.0]       # metres away it starts; nearer only where the far ways are shut
const FROM_ASIDE := 1.4                 # radians off your back it likes to come from: it swings into view
const ROUND := 16                       # directions
const LOOK_USEC := 600
const LOOK_FRAMES := 24
const CELL := 1.25                      # metres
const CORNERED := 9.0                   # a way with corners may be this short
const LONGEST := 34.0                   # nor longer than this
const STEEP := 0.95                     # metres up or down on one metre of way
const FAST := Vector2(14.0, 19.0)       # its own gallop, but in time and not a blur
const SLOWS := 4.5                      # over the last metres
const LAST := 1.6                       # m/s as it comes to stand
const GLIDE_FROM := 12.0
const WINGS := 4.0
const STRAYED := 2.0                    # you have gone this far since it set out: it comes after you
const AGAIN := 0.25                     # seconds between two looks at that
const SLIT := 0.3                       # lower than the way was found: a gap between boards, not the ground
const KEEPS_UP := 8.0                    # seconds from the whistle it runs after you for, if you run on
const LEAD := 0.7                       # seconds: to where a running hero will be by then
const PATIENCE := 0.4                   # seconds it waits for somebody in its way

var _m: Mount
var _goal := Vector3.INF
var _facing := 0.0
var _tries: Array = []                  # [Vector3 start, bend, from the air]
var _looks := 0
var _cells := {}                        # Vector2i -> [Vector3, the cell before, metres to the goal]
var _edge: Array[Vector2i] = []         # to go on from, the nearest first
var _way: PackedVector3Array = []
var _air: PackedFloat32Array = []       # height over the ground at each point of the way
var _far: PackedFloat32Array = []       # metres from the start, there
var _gone := 0.0
var _speed := 0.0
var _held := 0.0
var _you := Vector3.ZERO                # where you stood when the way was chosen
var _again := 0.0
var _since := 0.0                       # seconds since the whistle
var _waits := false                     # at the end of its way, out of your reach, looking for the next one


func _init(mount: Mount) -> void:
	_m = mount


func busy() -> bool:
	return not _tries.is_empty() or not _edge.is_empty() or is_coming() or _waits


func is_coming() -> bool:
	return not _way.is_empty() or _waits


## What it does now, for the line on the screen.
func words() -> String:
	return "swoops down to you" if _m.rig.fly > 0.5 else "comes at a run"


func stop() -> void:
	_tries.clear()
	_edge.clear()
	_cells.clear()
	_way.clear()
	_waits = false


## To `goal`, where it will stand turned to `facing`.
func begin(goal: Vector3, facing: float) -> void:
	stop()
	_goal = goal
	_facing = facing
	_looks = 0
	_since = 0.0
	_you = _m.player.global_position
	var cam := _m.get_viewport().get_camera_3d()
	var back := Vector3.BACK.rotated(Vector3.UP, facing)
	var ranked: Array = []
	for r: float in REACH:
		for i in ROUND:
			var turn := TAU * ceilf(i * 0.5) / ROUND * (1.0 if i % 2 else -1.0)
			var at := goal + back.rotated(Vector3.UP, turn) * r
			var seen := cam != null and _in_picture(cam, at)
			for bend: bool in [true, false]:
				if bend and absf(turn) > 2.2:
					continue                 # it would have to double back
				ranked.append([float(seen) * 100.0 + absf(absf(turn) - FROM_ASIDE) + (22.0 - r) * 0.12 + (0.0 if bend else 0.4), at, bend])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if _m.ability() == "fly":
		for t: Array in ranked:
			if absf(t[1].distance_to(goal) - REACH[2]) > 1.0:
				_tries.append([t[1], t[2], true])
		_tries.resize(mini(_tries.size(), 24))
	for t: Array in ranked:
		_tries.append([t[1], t[2], false])


func _in_picture(cam: Camera3D, at: Vector3) -> bool:
	for off: Vector3 in [Vector3.UP, Vector3(2, 1, 0), Vector3(-2, 1, 0), Vector3(0, 1, 2), Vector3(0, 1, -2)]:
		if cam.is_position_in_frustum(at + off):
			return true
	return false


## Every frame while busy().
func step(delta: float) -> void:
	if not is_instance_valid(_m.player):
		stop()
		return
	_since += delta
	if _waits:
		_look_after_you(delta)
		return
	if is_coming():
		_run(delta)
		return
	var until := Time.get_ticks_usec() + LOOK_USEC
	while not _tries.is_empty() and Time.get_ticks_usec() < until:
		var t: Array = _tries.pop_front()
		if _is_free(t[0], t[1], t[2]):
			_set_out()
			return
		if _tries.is_empty():
			_cells = {Vector2i.ZERO: [_goal, Vector2i.ZERO, 0.0]}
			_edge = [Vector2i.ZERO]
	while not _edge.is_empty() and Time.get_ticks_usec() < until:
		if _feel(_edge.pop_front()):
			_set_out()
			return
	_looks += 1
	if not busy() or _looks >= LOOK_FRAMES:
		stop()
		none.emit()


func _set_out() -> void:
	_tries.clear()
	_edge.clear()
	_cells.clear()
	_gone = 0.0
	_held = 0.0
	_speed = clampf(float(_m.info.gallop), FAST.x, FAST.y)
	_run(0.0)
	_m.rig.at_speed(_speed)


## Goes on from one cell to those round it. True when one of them will do as a start.
func _feel(cell: Vector2i) -> bool:
	var here: Array = _cells[cell]
	var cam := _m.get_viewport().get_camera_3d()
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
		var to := cell + d
		if _cells.has(to):
			continue
		var p := _goal + Vector3(to.x, 0, to.y) * CELL
		if not _is_clear_of_you(p, cam):
			continue
		var step := Vector2(d).length() * CELL
		p.y = _m.ground_y(p.x, p.z, here[0].y)
		if not _can_step(here[0], p, step):
			continue
		var far: float = here[2] + step
		_cells[to] = [p, cell, far]
		if far > LONGEST:
			continue
		_edge.append(to)
		var is_start := false
		if _waits:
			is_start = Vector2(p.x - _m.global_position.x, p.z - _m.global_position.z).length() < CELL * 0.75
		elif far >= CORNERED:
			is_start = cam == null or not _in_picture(cam, p) or not _m.sees(cam.global_position - Vector3.UP * 1.2, p)
		if is_start:
			var way: PackedVector3Array = [_m.global_position if _waits else p]
			while to != Vector2i.ZERO:
				to = _cells[to][1]
				way.append(_cells[to][0])
			if _take(_rounded(way)):
				return true
			to = cell + d
	return false


## Corners cut a little, where there is room for that.
func _rounded(way: PackedVector3Array) -> PackedVector3Array:
	var out := way.duplicate()
	for turn in 2:
		for i in range(1, out.size() - 1):
			var p := out[i].lerp((out[i - 1] + out[i + 1]) * 0.5, 0.6)
			p.y = _m.ground_y(p.x, p.z, out[i].y)
			if absf(p.y - out[i].y) < 0.4 and _m._has_room(p, 0.7, Basis(Vector3.UP, atan2(out[i - 1].x - out[i + 1].x, out[i - 1].z - out[i + 1].z))):
				out[i] = p
	return out


func _is_clear_of_you(p: Vector3, cam: Camera3D) -> bool:
	for who: Node3D in [_m.player, cam]:
		if who and Vector2(p.x - who.global_position.x, p.z - who.global_position.z).length() < _m._half.x + 0.7:
			return false
	return true


## From `at`, a step nearer to the goal, back to `p`: not too steep, not through deep water,
## and room for the whole animal there.
func _can_step(at: Vector3, p: Vector3, step: float) -> bool:
	var up := absf(p.y - at.y)
	if up > STEEP * maxf(step, 0.3):
		return false
	var lake: float = Adventurer.water_level if Adventurer.lake_at.is_null() else Adventurer.lake_at.call(p.x, p.z)
	if lake - p.y > 0.7:
		return false
	return _m._has_room(p, 0.7 if up < 0.4 * step else 1.3, Basis(Vector3.UP, atan2(p.x - at.x, p.z - at.z)))


## Looks along the way from its end, where the ground is known, to the start. `going`: it is
## on its way already, at that place, this way round and so high.
func _is_free(from: Vector3, bend: bool, glide: bool, going := Vector3.ZERO, high := GLIDE_FROM) -> bool:
	var flat := Vector2(from.x - _goal.x, from.z - _goal.z).length()
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, _facing)
	var last := _goal - (fwd * 4.5 if bend else (_goal - from).normalized() * minf(flat * 0.4, 8.0))
	var first := from + (going * minf(flat * 0.4, 8.0) if going != Vector3.ZERO else (last - from) * 0.4)
	var cam := _m.get_viewport().get_camera_3d()
	var n := maxi(ceili(flat * 1.15), 3)
	var way: PackedVector3Array = [_goal]
	var air: PackedFloat32Array = [0.0]
	var y := _goal.y
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := _goal.bezier_interpolate(last, first, from, t)
		var over := high * t * t if glide else 0.0
		if over < 4.0 and (going == Vector3.ZERO or i < n / 2) and not _is_clear_of_you(p, cam):
			return false
		if glide and cam and over < 7.0 and Vector2(p.x - cam.global_position.x, p.z - cam.global_position.z).length() < WINGS:
			return false                     # its wings would shut out the picture
		var step := Vector2(p.x - way[-1].x, p.z - way[-1].z).length()
		if glide:
			p.y = _goal.y + over
			var g := _m.ground_y(p.x, p.z, p.y)
			if g > p.y + 0.6:
				return false
			p.y = maxf(p.y, g)
			over = p.y - g
			if not _m._has_room(p, 0.7, Basis(Vector3.UP, atan2(p.x - way[-1].x, p.z - way[-1].z))):
				return false
		else:
			p.y = _m.ground_y(p.x, p.z, y)
			if not _can_step(way[-1], p, step):
				return false
		y = p.y
		way.append(p)
		air.append(over)
	if going == Vector3.ZERO and cam and _in_picture(cam, way[-1]) and _m.sees(cam.global_position - Vector3.UP * 1.2, way[-1]):
		return false                         # it would start before your eyes
	way.reverse()
	air.reverse()
	return _take(way, air)


## The way as it will be gone, looked over once more: turned as it will be turned there.
func _take(way: PackedVector3Array, air: PackedFloat32Array = []) -> bool:
	var before := [_way, _air, _far]
	_way = way
	_air = air
	_air.resize(way.size())
	_far = [0.0]
	for i in range(1, way.size()):
		_far.append(_far[-1] + Vector2(way[i].x - way[i - 1].x, way[i].z - way[i - 1].z).length())
	var far := 0.0
	while far < _far[-1]:
		var level := absf(_at(far).y - _at(minf(far + 1.0, _far[-1])).y) < 0.4
		if _is_on_you(far) or not _m._has_room(_at(far), 0.9 if level else 1.3, Basis(Vector3.UP, _yaw(far))):
			_way = before[0]
			_air = before[1]
			_far = before[2]
			return false
		far += 0.7
	return true


## There on its way it would touch you.
func _is_on_you(far: float) -> bool:
	var you := (_m.player.global_position - _at(far)) * Basis(Vector3.UP, _yaw(far)) - Vector3(0, 0, _m.rig.middle)      # as the animal sees it
	return absf(you.x) < _m._half.x + 0.45 and absf(you.z) < _m._half.z + 0.45 and _over(far) < 3.0


## You have moved on: from where it is, bend round to where you are.
func _follow() -> bool:
	_again = AGAIN
	var was := [_goal, _facing]
	_facing = _m.your_view()
	var high := 0.0 if _waits else _over(_gone)
	for lead: float in ([LEAD, 0.0] if _runs() else [0.0]):
		_goal = _m.place_beside_you(lead)
		if not _goal.is_finite():
			continue
		for bend: bool in [true, false]:
			if _is_free(_m.global_position, bend, high > 0.6, -_m.global_basis.z, high):
				_gone = 0.0
				_you = _m.player.global_position
				_waits = false
				return true
	_goal = was[0]
	_facing = was[1]
	return false


func _runs() -> bool:
	return Vector2(_m.player.velocity.x, _m.player.velocity.z).length() > 1.5


## You ran on, and from here there was no way after you: it looks again every moment, from a stand.
func _look_after_you(delta: float) -> void:
	_m.rig.move_speed = move_toward(_m.rig.move_speed, 0.0, delta * 30.0)
	_m.rig.turn_rate = 0.0
	if _m.can_ride() and not _runs() or _since > KEEPS_UP:
		_stand()
		return
	if _m.can_ride():
		return
	_again -= delta
	if _again <= 0.0:
		if _follow():
			_go_on()
			return
		if _edge.is_empty() or _m.player.global_position.distance_to(_you) > STRAYED * 2.0:      # among houses: a way with corners
			_goal = _m.place_beside_you()
			_you = _m.player.global_position
			_cells = {Vector2i.ZERO: [_goal, Vector2i.ZERO, 0.0]}
			_edge.clear()
			if _goal.is_finite():
				_edge.append(Vector2i.ZERO)
	var until := Time.get_ticks_usec() + LOOK_USEC
	while not _edge.is_empty() and Time.get_ticks_usec() < until:
		if _feel(_edge.pop_front()):
			_go_on()
			return


func _go_on() -> void:
	_waits = false
	_gone = 0.0
	_held = 0.0
	_speed = maxf(_m.rig.move_speed, LAST)
	_cells.clear()
	_edge.clear()


func _run(delta: float) -> void:
	_again -= delta
	if _again <= 0.0 and delta > 0.0 and _m.player.global_position.distance_to(_you) > STRAYED:
		_follow()
	var left := _far[-1] - _gone
	var goal_speed := maxf(clampf(float(_m.info.gallop), FAST.x, FAST.y) * sqrt(clampf(left / SLOWS, 0.0, 1.0)), LAST)
	# Somebody has walked into the way: it holds, and goes on when they are past.
	var on := minf(_gone + 2.0, _far[-1])
	var ahead := _at(on)
	if delta > 0.0 and left > 0.3 and (_is_on_you(on) or _is_on_you(minf(_gone + 0.8, _far[-1])) or not _m._has_room(ahead, 1.3, Basis(Vector3.UP, _yaw(on)))):
		_held += delta
		goal_speed = 0.0
		_speed = move_toward(_speed, 0.0, delta * 60.0)
		if _held > PATIENCE:
			_end()
			return
	else:
		_held = 0.0
		_speed = minf(goal_speed, _speed + delta * 25.0)
	var was := _m.global_position.y
	_gone = minf(_gone + _speed * delta, _far[-1])
	var p := _at(_gone)
	var over := _over(_gone)
	if over < 0.6:
		p.y = maxf(p.y - (SLIT if over < 0.05 else 0.0), _m.ground_y(p.x, p.z, p.y))
	if delta > 0.0 and over < 0.6:           # up a step in a stride, not at once
		p.y = move_toward(was, p.y, maxf(_speed * 1.1, 3.0) * delta)
	var yaw := _yaw(_gone)
	var rig := _m.rig
	rig.turn_rate = wrapf(yaw - _m.rotation.y, -PI, PI) / delta if delta > 0.0 else 0.0
	rig.vert_speed = (p.y - was) / delta if delta > 0.0 and over > 0.1 else 0.0
	rig.fly = clampf(over / 1.5, 0.0, 1.0)
	rig.move_speed = _speed
	_m.global_position = p
	_m.rotation = Vector3(0, yaw, 0)
	if _gone >= _far[-1] - 0.02:
		# You went a few steps while it slowed down: it takes them too.
		if _m.player.global_position.distance_to(_you) > 0.7 and not _m.can_ride():
			_follow()
		if _gone >= _far[-1] - 0.02:
			_end()


func _end() -> void:
	if _since < KEEPS_UP and (_runs() or not _m.can_ride()):
		_way.clear()
		_waits = true
	else:
		_stand()


func _stand() -> void:
	stop()
	_m.stands_now()


func _index(far: float) -> int:
	return clampi(_far.bsearch(far) - 1, 0, _far.size() - 2)


func _part(i: int, far: float) -> float:
	return clampf((far - _far[i]) / maxf(_far[i + 1] - _far[i], 0.001), 0.0, 1.0)


func _at(far: float) -> Vector3:
	var i := _index(far)
	return _way[i].lerp(_way[i + 1], _part(i, far))


func _over(far: float) -> float:
	var i := _index(far)
	return lerpf(_air[i], _air[i + 1], _part(i, far))


## The way it goes there, looked at over a metre each side so that it bends smoothly.
func _yaw(far: float) -> float:
	var a := _at(maxf(far - 1.0, 0.0))
	var b := _at(minf(far + 1.0, _far[-1]))
	return atan2(a.x - b.x, a.z - b.z)
