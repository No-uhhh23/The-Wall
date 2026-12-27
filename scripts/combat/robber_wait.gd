class_name RobberWait
extends Node
## What a robber does while they wait for you by the Duel Ring (RobbersHome): stands about, walks in to the lowest row
## of seats, sits a while and looks at the sand, and comes back. They get up when you come near or call them out.
## Added to the person themselves; NpcBrain does the walking, from one `post` to the next.

## Thighs level, shins down, bent forward with the arms on the knees.
const SIT := {"_name": "g_sit_wait", "thigh_l": Vector3(1.5, 0, -0.12), "thigh_r": Vector3(1.5, 0, 0.12), "knee_l": Vector3(-1.5, 0, 0), "knee_r": Vector3(-1.5, 0, 0),
	"spine": Vector3(-0.3, 0, 0), "chest": Vector3(-0.08, 0, 0), "head": Vector3(0.26, 0, 0),
	"shoulder_l": Vector3(0.72, 0, -0.06), "shoulder_r": Vector3(0.72, 0, 0.06), "elbow_l": Vector3(0.75, 0.0, 0), "elbow_r": Vector3(0.75, 0.0, 0)}
const RISES := 7.5             # you are this near: up they get
const SEAT_R := 15.02          # hips, from the middle of the ring (TownBuilder._duel_seats: the row begins at 14.8)
const SEAT_UP := 0.54
const LANE := 14.1             # between the kerb and the seats
const EVERY := 0.2
const PATIENCE := 14.0         # for one stretch of the way

var ring: Vector3
var player: Node3D
var stand := Vector2(12.0, 26.0)      # seconds on their feet, and on the seat
var sit := Vector2(45.0, 100.0)
var seated := false
var _body: Adventurer
var _brain: NpcBrain
var _fighter: Node
var _way: Array[Vector3] = []         # from their place outside to the front of the seat
var _seat := Vector3.INF
var _at := 0                          # where on the way they are
var _step := 0                        # 1 going to sit, -1 coming back, 0 staying
var _left := 0.0
var _late := 0.0
var _t := 0.0
var _moving := false


func _ready() -> void:
	_body = get_parent()
	_brain = _body.get_node("NpcBrain")
	_fighter = _body.get_node_or_null("Combatant")
	var out := _brain.post - ring
	var angle := atan2(out.z, out.x)
	var door := 0.0 if absf(angle) < PI * 0.5 else PI      # the way in they stand by
	var off := angle_difference(door, angle)
	var side := signf(off)
	var place := door + side * (0.45 + absf(off) * 1.1 + maxf(out.length() - 17.0, 0.0) * 0.06)
	_way = [_brain.post, _on(LANE, door + side * 0.2), _on(LANE, place)]
	_seat = _on(SEAT_R, place)
	_left = randf_range(stand.x, stand.y)


func _on(r: float, angle: float) -> Vector3:
	return ring + Vector3(cos(angle) * r, 0.0, sin(angle) * r)


func _process(delta: float) -> void:
	if seated and _fighter and _fighter.is_processing():      # woken from their rest (CharacterLook.rest)
		_fighter.set_process(false)
		if not _moving:
			_bend(7.0)
	_t -= delta
	if _t > 0.0 or _moving:
		return
	_t = EVERY
	var called := Combat.duel_of(_body) or not Combat.pending_offer_for(_body).is_empty()
	var near := is_instance_valid(player) and player.global_position.distance_to(_body.global_position) < RISES
	if called or near:
		if seated:
			_rise()
		elif _step != 0:      # stops where they are, and looks at you
			_brain.post = _body.global_position
			_late = 0.0
		_left = maxf(_left, 6.0)
		return
	if _step != 0:
		_walk()
		return
	_left -= EVERY
	if _left > 0.0:
		return
	if seated:
		_rise()
	elif _at == 0 and _is_free():
		_step = 1
		_late = 0.0
	elif _at > 0:
		_step = -1
		_late = 0.0
	else:
		_left = stand.x


func _walk() -> void:
	var to := _way[_at + _step]
	_brain.post = to
	_late += EVERY
	var far := ((_body.global_position - to) * Vector3(1, 0, 1)).length()
	if far < 0.75 or (far < 2.0 and _at + _step < _way.size() - 1):
		_at += _step
		_late = 0.0
		if _at == _way.size() - 1:
			_step = 0
			_sit_down()
		elif _at == 0:
			_step = 0
			_left = randf_range(stand.x, stand.y)
	elif _late > PATIENCE:      # somebody or something in the way: the other way round
		_late = 0.0
		if _step > 0:
			_step = -1
			_at += 1
		else:
			_step = 0
			_left = stand.y
			_brain.post = _body.global_position


## Nobody else has that seat.
func _is_free() -> bool:
	for n in get_tree().get_nodes_in_group("npcs"):
		if n != _body and (n as Node3D).global_position.distance_to(_seat) < 1.3:
			return false
	return true


func _sit_down() -> void:
	_moving = true
	seated = true
	var ground := Standing.ground(_body, _way[-1] + Vector3.UP)
	_hold(true)
	var to := _seat
	to.y = ground.y if ground.is_finite() else _body.global_position.y
	var face := atan2(_seat.x - ring.x, _seat.z - ring.z)      # to the sand
	var turn := create_tween()
	turn.tween_property(_body, "rotation:y", _body.rotation.y + angle_difference(_body.rotation.y, face), 0.45).set_trans(Tween.TRANS_SINE)
	await turn.finished
	_bend(5.0)
	_cloth(true)
	var down := create_tween()
	down.tween_property(_body, "global_position", to, 0.6).set_trans(Tween.TRANS_SINE)
	await down.finished
	_left = randf_range(sit.x, sit.y)
	_moving = false


func _bend(rate: float) -> void:
	var d: PoseDriver = _body.look.get_driver()
	if d:
		var p := SIT.duplicate()
		var out := Vector3(acos(minf(1.0 / _body.look.tall, 1.0)), 0, 0)      # long legs reach further out
		p["knee_l"] += out
		p["knee_r"] += out
		d.weight = 1.0
		d.set_pose(p, rate)


func _rise() -> void:
	_moving = true
	var d: PoseDriver = _body.look.get_driver()
	if d:
		d.clear()
	_cloth(false)
	var up := create_tween()
	up.tween_property(_body, "global_position", Vector3(_way[-1].x, _body.global_position.y, _way[-1].z), 0.5).set_trans(Tween.TRANS_SINE)
	await up.finished
	_hold(false)
	_brain.post = _way[-1]
	seated = false
	_left = randf_range(2.0, 5.0)
	_moving = false


## While they sit nothing else moves them or their arms.
func _hold(on: bool) -> void:
	_body.move_intent = Vector3.ZERO
	_body.velocity = Vector3.ZERO
	_body.set_physics_process(not on)
	_brain.set_physics_process(not on)
	if _fighter:      # it drops any pose it didn't ask for
		_fighter.set_process(not on)
	if on:
		_body.set_meta(&"planted", true)
	else:
		_body.remove_meta(&"planted")


## Skirts lie along the thighs, coat tails and cloaks on the stone.
func _cloth(on: bool) -> void:
	var worn: Node = _body.look.get_node_or_null("VrmBody")
	if worn:
		worn.lap(on)
	var cloth: Node = _body.look.get_node_or_null("ClothDriver")
	if cloth:
		cloth.seat_y = _body.global_position.y + SEAT_UP
		cloth.seat_back = 0.13 if on else 0.0
