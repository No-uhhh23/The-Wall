class_name WayBack
extends RefCounted
## Frees a player who is caught inside something solid: after three seconds of pushing without
## getting anywhere they are set back on the last ground they walked on. That can't skip a gate
## or reach a roof, since they have been there on their own feet.

const PUSHING := 3.0       # seconds
const AGAIN := 0.4
const FAR := 40.0          # older footing is not gone back to
const STEP := 1.75         # metres: less than this in three seconds is getting nowhere; marks lie so far apart
const KEPT := 8

var body: Adventurer
var _marks: Array[Vector3] = []
var _last := Vector3.INF
var _held_at := Vector3.INF
var _held := 0.0
var _freeing := false


func _init(who: Adventurer) -> void:
	body = who


## Every physics tick, after the move.
func after_move(delta: float) -> void:
	if _freeing:
		return
	var at := body.global_position
	var gone := at.distance_squared_to(_last) if _last.is_finite() else INF
	_last = at
	if gone > 4.0:         # set down here by something else
		_held = 0.0
		_held_at = at
		return
	if body.move_intent.length_squared() <= 0.09 or body.move_scale <= 0.0 or body.push_weight > 0.0 or body.composed \
			or body.swimming or Engine.get_physics_frames() - body.hands_on > 1:     # in a talk, a menu, a scene
		_held = 0.0
		_held_at = at
		return
	if at.distance_squared_to(_held_at) < STEP * STEP:
		_held += delta
		if _held >= PUSHING:
			_held = PUSHING - AGAIN      # wriggling, they may be clear of the wall just now
			if Standing.is_inside(body):
				_free()
		return
	_held_at = at
	if _held > 1.0 and Standing.is_inside(body):      # squeezed along inside a wall: that is not walking
		return
	_held = 0.0
	if body.is_on_floor():
		_marks.append(at)
		if _marks.size() > KEPT:
			_marks.pop_front()


## The ground walked on lately, newest first.
func marks() -> Array[Vector3]:
	var out := _marks.filter(func(m: Vector3) -> bool: return m.distance_to(body.global_position) < FAR)
	out.reverse()
	return out


## The last ground walked on that `lost` doesn't refuse, however far off; INF if there is none.
func last_ground(lost: Callable) -> Vector3:
	for i in range(_marks.size() - 1, -1, -1):
		if not lost.call(_marks[i]):
			return _marks[i]
	return Vector3.INF


func _free() -> void:
	var to := Vector3.INF
	while not to.is_finite() and not _marks.is_empty():
		var mark: Vector3 = _marks.pop_back()
		if mark.distance_to(body.global_position) < FAR:
			to = Standing.rest(body, mark)
	if not to.is_finite():
		to = _near()
	if not to.is_finite():
		return
	_freeing = true
	var dark := Blackout.sheet(body)
	var fade := body.create_tween()
	fade.tween_property(dark, "color:a", 1.0, 0.15)
	fade.tween_callback(_set_down.bind(to))
	fade.tween_interval(0.1)            # the camera is there before the light is
	fade.tween_property(dark, "color:a", 0.0, 0.35)
	fade.tween_callback(dark.get_parent().queue_free)


func _set_down(to: Vector3) -> void:
	_freeing = false
	body.velocity = Vector3.ZERO
	body.global_position = to + Vector3.UP * 0.05
	body.reset_physics_interpolation()
	body.fall.moved()
	_last = body.global_position


## Nobody has walked here yet (a quest or a loaded place set them down inside something):
## the nearest open ground, not higher than a step.
func _near() -> Vector3:
	for off: float in [1.0, 1.8, 2.6, 3.6, 5.0, 7.0, 10.0]:
		for i in 12:
			var to := Standing.ground(body, body.global_position + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * off, [], 6.0)
			if to.is_finite() and to.y - body.global_position.y < Adventurer.KERB and _open(to):
				return to
	return Vector3.INF


## Room to walk off in at least four of eight directions.
func _open(at: Vector3) -> bool:
	var space := body.get_world_3d().direct_space_state
	var ways := 0
	for i in 8:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 4.0
		ways += int([0.6, 1.3].all(func(high: float) -> bool:
			return space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * high, at + Vector3.UP * high + out, body.collision_mask, [body.get_rid()])).is_empty()))
	return ways >= 4
