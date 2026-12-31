extends Node
## Minds every TownDoor in the scene. The player opens and shuts them with E
## (OutpostHosts and QuestBeyond show the prompt), or just walks into one and
## pushes it open: a hand goes out to it on the way, it gives slowly under the
## palm for a moment and then swings ahead of them. Townspeople open the doors they walk up to. Doors swing
## shut again once nobody is near. Only doors close to the player do any work.
##
## Lives on the root, made by the first door that needs it.

const DoorWay := preload("res://scripts/outpost/town/doors/door_way.gd")
const REACH := 2.6               # how close to work a door
const AWAKE := 55.0              # beyond this doors stand shut and still
const DIR := "res://audio/sfx/doors/"

static var _it: Node
static var _takes := {}

var doors: Array = []
var _near: Array = []            # doors in AWAKE range
var _player: Node3D
var _tick := 0.0
var _way := DoorWay.new()        # nobody blocks a doorway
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


## Its middle, or far below the ground.
static func where() -> Vector3:
	var d := at_hand()
	return d.global_transform * Vector3(0, 0, d.hang) if d else Vector3(0, -999, 0)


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
		_it._reach(d)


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
	_push(delta)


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
	for g in ["npcs", "story_npcs", "friends"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is CharacterBody3D and n.visible and n != me and not n in folk:
				folk.append(n)
	if me is Adventurer:
		_way.mind(me, _near, get_tree().get_nodes_in_group("players").filter(func(n: Node) -> bool: return n is Adventurer and n.visible), 0.2)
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


const ARM := 0.66                # a door gives when they are this close
const HEAVY := 0.45              # how much of their pace is left when it starts to give
const GIVES := 0.4               # seconds until they have it all back

var _hands: Array = []           # [side, leaf, how far along it, from the street +1] of each palm on _on
var _on: Node3D                  # the door those hands are on or going to
var _since := INF                # since it began to give


## Walking at a shut door opens it, with a moment's weight and no stop.
func _push(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var me := _player as Adventurer
	_since += delta
	me.door_drag = lerpf(HEAVY, 1.0, smoothstep(0.0, GIVES, _since)) if _since < GIVES else 1.0
	var want := Vector3(me.move_intent.x, 0, me.move_intent.z)
	var ahead: Node3D = null
	var lean := false
	if want.length() >= 0.2:
		want = want.normalized()
		for d in _near:
			if d.is_open:
				continue
			var q: Vector3 = d.to_local(me.global_position) - Vector3(0, 0, d.hang)
			var dist := absf(q.z)
			if dist > 3.4 or absf(q.y) > 1.6 or absf(q.x) > d.half + 3.0:
				continue
			var way: Vector3 = d.global_basis.inverse() * want
			var into := -way.z * signf(q.z)
			if into < 0.55:
				continue
			var meets := q.x + way.x / into * maxf(dist - ARM, 0.0)       # where they get to it
			if absf(meets) > d.half + 0.1:
				continue
			var pace := maxf(Vector3(me.velocity.x, 0, me.velocity.z).dot(want), 0.0) * into
			if dist > ARM + pace * 0.3:
				continue
			ahead = d
			if d.barred():
				if dist < 0.85:
					lean = true
					_lean += delta
					if _lean > 0.22:
						_lean = 0.0
						d.refuse()
			# one that comes towards them has to start sooner
			elif dist < (ARM + pace * 0.035 if d.opens_from(me) else 1.3 + pace * 0.12):
				d.open(me.global_position, true, me)
				if me.mount == null:
					_since = 0.0
			break
	if not lean:
		_lean = 0.0
	if ahead and ahead != _on:
		_reach(ahead)
	elif _on and not ahead and not _still_on():
		_let_go()


func _driver() -> Node:
	var look: Node3D = (_player as Adventurer).look if is_instance_valid(_player) else null
	return look.get_driver() if is_instance_valid(look) else null


## The hand on the handle's side goes out to the door beside it; both hands to a pair.
func _reach(d: Node3D) -> void:
	_let_go()
	var me := _player as Adventurer
	var driver := _driver()
	if driver == null or me.mount or me.swimming:
		return
	var q: Vector3 = d.to_local(me.global_position) - Vector3(0, 0, d.hang)
	var side := 1.0 if q.z > 0.0 else -1.0
	var hung: Array = d.hung()
	for i in hung.size():
		var s: float = hung[i][0]
		var wide: float = hung[i][1]
		var hand := "r" if s * side * (1.0 if hung.size() > 1 else -1.0) > 0.0 else "l"
		if not driver.hand_free(hand):
			hand = "l" if hand == "r" else "r"
			if hung.size() > 1 or not driver.hand_free(hand):
				continue
		# in front of that shoulder, or nearer the handle where the arm is long enough
		var x := clampf(q.x, -d.half, d.half) + side * (0.2 if hand == "r" else -0.2)
		var along := clampf(move_toward(d.half - s * x, wide - 0.16, 0.2), 0.2, wide - 0.1)
		_hands.append([hand, i, along, side])
		driver.push(hand, _palm.bind(d, i, along, side))
	if not _hands.is_empty():
		_on = d


## Asked by PoseDriver in every frame it draws.
func _palm(d: Node3D, leaf: int, along: float, side: float) -> Array:
	if not is_instance_valid(d) or not d.is_inside_tree():
		return []
	return d.spot(leaf, along, 1.16, side)


## Until the arm no longer gets to it, or they are through.
func _still_on() -> bool:
	if not is_instance_valid(_on) or not _on.is_inside_tree() or not _on.is_open or not _on.opens_from(_player) and _on._t > 0.12:
		return false
	var h: Array = _hands[0]
	var q: Vector3 = _on.to_local(_player.global_position) - Vector3(0, 0, _on.hang)
	if q.z * float(h[3]) < -0.35 or _on._t > 0.9:
		return false
	var p: Vector3 = _palm(_on, h[1], h[2], h[3])[0] - _player.global_position
	return Vector2(p.x, p.z).length() < 1.0 and p.dot(-_player.global_basis.z) > 0.0


func _let_go() -> void:
	var driver := _driver()
	if driver:
		for h: Array in _hands:
			driver.push(h[0], Callable())
	_hands.clear()
	_on = null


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
