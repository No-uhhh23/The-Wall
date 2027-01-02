extends "res://scripts/mounts/mount_arrival.gd"
## Sent home: the way of an arrival, gone the other way round. From where it stands it trots off to a place you
## can't see. `gone` at the end of that; `none` if there is no such way.

signal gone


## From where it stands, the way it faces.
func leave() -> void:
	begin(_m.global_position, _m.rotation.y + PI)


func words() -> String:
	return "trots off home"


func _set_out() -> void:
	_tries.clear()
	_edge.clear()
	_cells.clear()
	_way.reverse()
	_air.reverse()
	_take_as_it_is()
	_gone = 0.0
	_held = 0.0
	_speed = 0.0


func _take_as_it_is() -> void:
	_far = [0.0]
	for i in range(1, _way.size()):
		_far.append(_far[-1] + Vector2(_way[i].x - _way[i - 1].x, _way[i].z - _way[i - 1].z).length())


func _run(delta: float) -> void:
	var pace := clampf(float(_m.info.walk), 5.0, 9.0)
	var on := minf(_gone + 2.0, _far[-1])
	if _far[-1] - _gone > 0.3 and not _m._has_room(_at(on), 1.3, Basis(Vector3.UP, _yaw(on))) and _held < 3.0:
		_held += delta      # somebody walks across: after them
		_speed = move_toward(_speed, 0.0, delta * 30.0)
	else:
		_speed = move_toward(_speed, pace, delta * 6.0)
	var was := _m.global_position.y
	_gone = minf(_gone + _speed * delta, _far[-1])
	var p := _at(_gone)
	p.y = maxf(p.y - SLIT, _m.ground_y(p.x, p.z, p.y))
	if delta > 0.0:
		p.y = move_toward(was, p.y, maxf(_speed * 1.1, 3.0) * delta)
	var yaw := _yaw(_gone)
	_m.rig.turn_rate = wrapf(yaw - _m.rotation.y, -PI, PI) / delta if delta > 0.0 else 0.0
	_m.rig.vert_speed = 0.0
	_m.rig.move_speed = _speed
	_m.global_position = p
	_m.rotation = Vector3(0, lerp_angle(_m.rotation.y, yaw, 1.0 - exp(-8.0 * delta)), 0)
	if _gone >= _far[-1] - 0.02:
		stop()
		gone.emit()
