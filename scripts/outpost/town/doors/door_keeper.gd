extends Node
## Minds every TownDoor in the scene. The player opens and shuts them with E
## (OutpostHosts and QuestBeyond show the prompt), or just walks into one and
## shoulders it open. Townspeople open the doors they walk up to. Doors swing
## shut again once nobody is near. Only doors close to the player do any work.
##
## Lives on the root, made by the first door that needs it.

const REACH := 2.6               # how close to work a door
const AWAKE := 55.0              # beyond this doors stand shut and still
const DIR := "res://audio/sfx/doors/"

static var _it: Node
static var _takes := {}

var doors: Array = []
var _near: Array = []            # doors in AWAKE range
var _player: Node3D
var _tick := 0.0
var _lean := 0.0
var _left := {}                  # door -> seconds since anybody was near


static func join(door: Node3D) -> void:
	if not is_instance_valid(_it):
		_it = new()
		_it.name = "DoorKeeper"
		door.get_tree().root.add_child.call_deferred(_it)
	_it.doors.append(door)
	door.tree_exiting.connect(_it._leave.bind(door), CONNECT_ONE_SHOT)


func _leave(door: Node3D) -> void:
	doors.erase(door)
	_near.erase(door)
	_left.erase(door)


# ------------------------------------------------------------- for the prompts

## The door the player could work now, or null.
static func at_hand() -> Node3D:
	return _it._pick() if is_instance_valid(_it) else null


static func words() -> String:
	var d := at_hand()
	return "" if d == null else "Try the door" if d.barred() and not d.is_open else ("Close the door" if d.is_open else "Open the door")


static func use() -> void:
	var d := at_hand()
	if d == null:
		return
	if d.is_open:
		d.opened_by_player = true
		d.close()
	elif d.barred():
		d.refuse()
	else:
		d.open(_it._player.global_position, true)


## Does the player look at the door they could work now?
static func looked_at() -> bool:
	var d := at_hand()
	return d != null and BedSide.towards(_it._player, d.global_transform * Vector3(0, 0, d.hang))


func _pick() -> Node3D:
	if not is_instance_valid(_player):
		return null
	var best: Node3D = null
	var best_d := REACH
	for d in _near:
		var q: Vector3 = d.to_local(_player.global_position) - Vector3(0, 0, d.hang)
		if absf(q.y) > 1.6:
			continue
		var dist := Vector2(q.x, q.z).length()
		if dist < best_d and not (d.is_open and d.in_the_way(_player.global_position)):
			best_d = dist
			best = d
	return best


# ---------------------------------------------------------------------- work

func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_look_round()
	_shoulder(delta)


func _find_player() -> void:
	var n: Node = get_tree().get_first_node_in_group("player_camera")
	while n and not n is Adventurer:
		n = n.get_parent()
	_player = n as Node3D


func _look_round() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		_find_player()
		if _player == null:
			return
	var me := _player as CharacterBody3D
	if me.collision_mask & 1 and not me.collision_mask & TownDoor.LAYER:      # riding clears it
		me.collision_mask |= TownDoor.LAYER
	_near.clear()
	for d in doors:
		if d.global_position.distance_squared_to(me.global_position) < AWAKE * AWAKE:
			_near.append(d)
		elif d.is_open:
			d.close(true)
	if _near.is_empty():
		return
	var folk: Array = [me]
	for g in ["npcs", "story_npcs"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is CharacterBody3D and n.visible and n != me and not n in folk:
				folk.append(n)
	for d in _near:
		var middle: Vector3 = d.global_transform * Vector3(0, 0, d.hang)
		var anybody := false
		for b: CharacterBody3D in folk:
			var off := middle - b.global_position
			if absf(off.y) > 1.8:
				continue
			off.y = 0.0
			var far := off.length()
			if far < 1.7 and d.headroom() < 2.3:
				_mind_head(b, d)
			if far < (4.5 if b == me else 2.6):
				anybody = true
			# a townsperson on their way in or out
			if b != me and not d.is_open and far < 2.4 and _heading(b).dot(off) > 0.25 * far:
				if absf(d.to_local(b.global_position).x) < d.half + 0.5:
					d.open(b.global_position)
		if anybody or not d.is_open:
			_left[d] = 0.0
		else:
			_left[d] = _left.get(d, 0.0) + 0.2
			if _left[d] > (6.0 if d.opened_by_player else 1.6):
				d.close()


## Tall people bend for a low door.
static func _mind_head(b: CharacterBody3D, d: Node3D) -> void:
	var look := b.get("look") as CharacterLook
	if look and absf(d.to_local(b.global_position).x) < d.half + 0.4:
		look.duck_under(d.headroom())


static func _heading(b: CharacterBody3D) -> Vector3:
	var v := Vector3(b.velocity.x, 0, b.velocity.z)
	return v.normalized() if v.length() > 0.3 else Vector3.ZERO


## Walking into a shut door for a moment opens it, so it never stops anybody.
func _shoulder(delta: float) -> void:
	if not is_instance_valid(_player) or _near.is_empty():
		return
	var want: Vector3 = (_player as Adventurer).move_intent
	want.y = 0.0
	if want.length() < 0.2:
		_lean = 0.0
		return
	for d in _near:
		if d.is_open:
			continue
		var q: Vector3 = d.to_local(_player.global_position) - Vector3(0, 0, d.hang)
		if absf(q.x) < d.half + 0.15 and absf(q.z) < 0.85 and absf(q.y) < 1.6:
			if (d.global_basis.inverse() * want).z * -signf(q.z) > 0.55 * want.length():
				_lean += delta
				if _lean > 0.22:
					_lean = 0.0
					if d.barred():
						d.refuse()
						return
					d.open(_player.global_position, true)
				return
	_lean = 0.0


# --------------------------------------------------------------------- sound

static func sound(door: Node3D, what: String, db: float) -> void:
	if not _takes.has(what):
		var list: Array = []
		while ResourceLoader.exists("%s%s_%d.ogg" % [DIR, what, list.size() + 1]):
			list.append(load("%s%s_%d.ogg" % [DIR, what, list.size() + 1]))
		_takes[what] = list
	if (_takes[what] as Array).is_empty() or not door.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	# every door has a voice of its own
	p.stream = _takes[what][(hash(door.who + String(door.get_parent().name)) + randi() % 2) % _takes[what].size()]
	p.pitch_scale = 0.9 + 0.2 * fposmod(hash(String(door.get_parent().name)) * 0.017, 1.0)
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = 26.0
	p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	door.add_child(p)
	p.position = Vector3(0, 1.2, 0)
	p.finished.connect(p.queue_free)
	p.play()
