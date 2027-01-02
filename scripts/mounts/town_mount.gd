class_name TownMount
extends Mount
## Your mount inside the outpost, for those who want it (Noah, Jan 2). It is only there while you have it out
## (TownWhistle makes it, it frees itself):
##   call_mount        comes to you; beside it, strokes its neck
##   call_mount, held  sends it home, also from the saddle
## It goes home by itself once you have left it standing far away.
##
## The town is no open country, so here it keeps its feet on the ground (no flying, no climbing), gallops at GALLOP at
## most and jumps no higher than you. It slows down for people and they step out of its way; its nose stops at walls;
## you hop off where a door or a low roof is ahead, and a duel takes you out of the saddle (RingDuel).

const DoorWay := preload("res://scripts/outpost/town/doors/door_way.gd")
const DoorKeeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
const Leaving := preload("res://scripts/mounts/mount_leaving.gd")
const GALLOP := 16.0
const JUMP := 5.5
const HOLD := 0.45             # seconds call_mount is held to send it home
const FORGOTTEN := 45.0        # metres: further off than this it goes home
const DOOR_ROOM := 1.9         # metres left between its nose and the door you hop off for
const ASIDE := 0.8             # how far past its flank people keep
const BRAKES := 11.0           # m/s² it slows down with

var _coming := true            # whistled for, not seen yet
var _leaving: Leaving
var _comes: Arrival            # the base's own, while it is leaving
var _home := false             # on its way home
var _unseen := false           # no way out of your sight: it goes when you look elsewhere
var _waiting := false
var _pressed := -1.0
var _far_t := 0.0
var _folk_t := 0.0
var _slow := INF               # as fast as it may go for whoever is ahead
var _round := Vector3.ZERO      # leaning round somebody who can't step aside
var _door_t := 0.0
var _stuck_t := 0.0
var _head: CollisionShape3D    # the rider up there has a head too
var _nose := 2.0               # metres from the saddle


static func make(scene: Node, who: Adventurer) -> TownMount:
	var m := TownMount.new()
	m.name = "Mount"
	m.info = MountCatalog.active().duplicate()
	m.info.gallop = minf(float(m.info.gallop), GALLOP)
	m.info.jump = minf(float(m.info.jump), JUMP)
	m.info.ability = ""
	m.player = who
	m.visible = false
	scene.add_child(m)
	m.global_position = who.global_position + Vector3.DOWN * 60.0
	return m


func _ready() -> void:
	super()
	_body.collision_layer = 0
	_body.collision_mask = 0
	_nose = _half.z - rig.middle + CHEST_OUT + 0.25
	_leaving = Leaving.new(self)
	_leaving.none.connect(func() -> void: _unseen = true)
	_leaving.gone.connect(func() -> void:
		if _is_seen():
			send_home()      # you came after it
		else:
			queue_free())


# ------------------------------------------------------------ coming and going

func whistle() -> void:
	var why := TownWhistle.refusal(player)
	if why != "":
		Notices.quick(why.strip_edges())
		if _coming:
			queue_free()
		return
	_stay()
	super()


## No way to you that it could run. In the open it is simply there; where it would have no room it stays away.
func _just_there() -> void:
	var to := place_beside_you()
	if not to.is_finite():
		Notices.quick("There is no room for %s here." % MountCatalog.called(info))
		if _coming:
			queue_free()
		return
	_shown()
	super()


func _shown() -> void:
	_coming = false
	visible = true


func _stay() -> void:
	_home = false
	_unseen = false
	_waiting = false
	if _comes:
		_leaving.stop()
		_arrival = _comes
		_comes = null


func send_home() -> void:
	if rider:
		if not rider.is_on_floor():
			return
		dismount()
	if _comes == null:
		_arrival.stop()
		_comes = _arrival
		_arrival = _leaving
	_home = true
	_unseen = false
	_waiting = player.look != null and player.look.vault != null      # until your feet are on the ground
	if not _waiting:
		_leaving.leave()


func is_going_home() -> bool:
	return _home


func _is_seen() -> bool:
	return visible and not Blackout.is_dark() and Adventurer.in_view(self, global_position, 90.0) \
			and sees(get_viewport().get_camera_3d().global_position - Vector3.UP * 1.2, global_position)


func ride(who: Adventurer = player) -> void:
	if rider or who == null:
		return
	var head := CapsuleShape3D.new()
	head.radius = 0.28
	var low := 1.5
	head.height = maxf(_seat_y + 0.95 - low, 0.6)
	var up := Vector3.UP * (low + head.height * 0.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = head
	q.transform = Transform3D(Basis(), global_position + up)
	q.collision_mask = 1
	q.exclude = [_body.get_rid(), who.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		Notices.quick("It's too low to ride here.")
		return
	_stay()
	super(who)
	_head = CollisionShape3D.new()
	_head.name = "RiderHead"
	_head.shape = head
	_head.position = up
	who.add_child(_head)
	who.collision_mask |= Adventurer.KEEP_BACK      # it has the sense not to run over the cliff
	_slow = INF
	_door_t = 0.0
	_stuck_t = 0.0


func dismount(step_off := true) -> void:
	if rider == null:
		return
	if is_instance_valid(_head):
		_head.free()
	if is_instance_valid(rider):
		rider.collision_mask &= ~Adventurer.KEEP_BACK
	super(step_off)
	if is_instance_valid(RingDuel._now):      # the ring is for two; it is dark just now
		queue_free()


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	super(delta)
	if _waiting and (player.look == null or player.look.vault == null):
		_waiting = false
		_leaving.leave()
	if _coming and _arrival.is_coming():
		_shown()
	if _pressed >= 0.0:
		_pressed += delta
		if _pressed >= HOLD:
			_pressed = -1.0
			send_home()
	if rider or _coming:
		_far_t = 0.0
		return
	if _unseen and not _is_seen():
		queue_free()
		return
	_far_t += delta
	if _far_t < 1.0:
		return
	_far_t = 0.0
	var left := global_position.distance_to(player.global_position) > FORGOTTEN and not _arrival.busy()
	if (left or is_instance_valid(RingDuel._now) or global_position.y < -40.0) and not _is_seen():
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("call_mount"):
		if not event.is_echo() and not _coming:
			_pressed = 0.0
			get_viewport().set_input_as_handled()
	elif event.is_action_released("call_mount"):
		if _pressed >= 0.0:
			_pressed = -1.0
			if rider == null:
				if _home or player.global_position.distance_to(global_position) > CALL_DISTANCE or not sees(player.global_position, global_position):
					if _home or not _arrival.busy():
						whistle()
				elif not _arrival.busy():
					stroke()
	else:
		super(event)


func _show_hint() -> void:
	Controls.say(_hint, "{interact}  get down    ·    {sprint}  gallop    ·    hold {call_mount}  send it home")
	_hint.visible = true


# ------------------------------------------------------------------ in the streets

func _physics_process(delta: float) -> void:
	super(delta)
	if rider == null or _arrival.busy():
		return
	var want := Vector3(rider.move_intent.x, 0, rider.move_intent.z)
	var pace := Vector2(rider.velocity.x, rider.velocity.z).length()
	_folk_t -= delta
	if _folk_t <= 0.0:
		_folk_t = 0.1
		_round = Vector3.ZERO
		_slow = _mind_folk(want, pace) if want.length() > 0.1 or pace > 0.5 else INF
	var most := _slow
	if want.length() > 0.2 and rider.look and rider.look.vault == null:
		var door := _door_ahead(want.normalized())
		if door < INF:
			most = minf(most, maxf(sqrt(2.0 * BRAKES * maxf(door, 0.0)), 2.5))
			_door_t = _door_t + delta if door < 0.25 else 0.0
			if _door_t > 0.1 and rider.is_on_floor():
				dismount()
				return
		else:
			_door_t = 0.0
		if _under_lintel(want.normalized(), pace, delta):
			dismount()
			return
	if want.length() > 0.1 and _round != Vector3.ZERO:
		rider.move_intent = (rider.move_intent + _round * want.length()).limit_length(want.length())
	if most < INF:
		var full := rider.sprint_speed if rider.wants_sprint else rider.walk_speed
		rider.move_intent = rider.move_intent.limit_length(most / full)
	_mind_nose()


## Metres its nose may still go until you hop off for a door it is heading into; INF: none.
func _door_ahead(want: Vector3) -> float:
	if not is_instance_valid(DoorKeeper._it):
		return INF
	var best := INF
	for d: Node3D in DoorKeeper._it._near:
		var q: Vector3 = d.to_local(rider.global_position) - Vector3(0, 0, d.hang)
		if absf(q.y) > 1.8 or absf(q.z) > 16.0 or absf(q.x) > 10.0:
			continue
		var way: Vector3 = d.global_basis.inverse() * want
		var into := -way.z * signf(q.z)
		if into < 0.7 or absf(q.x + way.x / into * absf(q.z)) > d.half + 0.25:
			continue
		var gap := absf(q.z) - _nose - DOOR_ROOM
		if gap < best and sees(rider.global_position, d.to_global(Vector3(0, q.y, d.hang + 0.9 * signf(q.z)))):
			best = gap
	return best


## Held up by something overhead that you could walk under.
func _under_lintel(want: Vector3, pace: float, delta: float) -> bool:
	if pace > 0.8 or not is_instance_valid(_head) or not rider.is_on_floor():
		_stuck_t = 0.0
		return false
	_stuck_t += delta
	if _stuck_t < 0.3:
		return false
	_stuck_t = 0.0
	if not rider.test_move(rider.global_transform, want * 0.5):
		return false
	_head.disabled = true
	var free := not rider.test_move(rider.global_transform, want * 0.5)
	_head.disabled = false
	return free


## Its nose is well ahead of you and has no body of its own: a wall there counts as well.
func _mind_nose() -> void:
	if _in_a_gateway():
		return
	var yaw := Basis(Vector3.UP, rider.global_rotation.y)
	var on := (yaw * _ground.basis * Vector3.FORWARD).normalized()
	var from := rider.global_position + Vector3.UP * minf(1.2, _seat_y)
	var q := PhysicsRayQueryParameters3D.create(from, from + on * _nose, 1 | TownDoor.LAYER | Adventurer.KEEP_BACK, [rider.get_rid(), _body.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or absf(hit.normal.y) > 0.6:
		return
	var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	for what: String in ["move_intent", "velocity"]:
		var v: Vector3 = rider.get(what)
		rider.set(what, v - n * minf(v.dot(n), 0.0))
	if from.distance_to(hit.position) < _nose - 0.25:      # turned into it: a step back
		rider.velocity += n * clampf(1.4 - rider.velocity.dot(n), 0.0, 1.4)


## Inside an open gate's short tunnel, where the way goes on in the dark.
func _in_a_gateway() -> bool:
	for shaft: Node in get_tree().get_nodes_in_group("shafts"):
		if shaft is Node3D and shaft.global_position.distance_squared_to(rider.global_position) < 81.0:
			return GateLocks.is_open(shaft.spawn)
	return false


## People in its way step aside. Returns how fast it may go for those who are still there.
func _mind_folk(want: Vector3, pace: float) -> float:
	var on := want.normalized() if want.length() > 0.1 else Vector3(rider.velocity.x, 0, rider.velocity.z).normalized()
	var right := on.cross(Vector3.UP)
	var wide := _half.x + ASIDE
	var reach := _nose + 2.0 + pace * 1.3
	var most := INF
	var nearest := INF
	for n: Node in get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("story_npcs"):
		var b := n as Adventurer
		if b == null or b == rider or not b.visible or b.collision_layer & 1 == 0:
			continue
		var rel := b.global_position - rider.global_position
		var ahead := rel.dot(on)
		if ahead < -_half.z or ahead > reach or absf(rel.y) > 2.2:
			continue
		var off := rel.dot(right)
		if absf(off) > wide:
			if b.is_making_way() and absf(off) < wide + 1.2:
				b.make_way([], 0.5)      # not back again under its feet
			continue
		if DoorWay._can(b) and not b.is_making_way():
			var side := signf(off) if absf(off) > 0.05 else 1.0
			for turn: float in [side, -side]:
				var to := b.global_position + right * (turn * (wide + 0.25) - off)
				if _may_step(b, to):
					b.make_way([to], 0.6)
					break
		if ahead > 0.3 and absf(off) < _half.x + 0.45:
			most = minf(most, sqrt(2.0 * BRAKES * maxf(ahead - _nose - 0.4, 0.0)))
			if ahead < _nose + 4.0 and ahead < nearest:
				nearest = ahead
				var side := -signf(off) if absf(off) > 0.05 else 1.0
				for turn: float in [side, -side]:
					if sees(rider.global_position, rider.global_position + (on + right * turn) * 2.5):
						_round = right * turn
						most = maxf(most, 1.6)      # round them at a walk
						break
	return most


## Nothing between them and that place, and ground there.
func _may_step(b: Adventurer, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var but: Array[RID] = [b.get_rid(), rider.get_rid(), _body.get_rid()]
	var out := (to - b.global_position).normalized() * 0.3
	for h: float in [0.6, 1.3]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(b.global_position + Vector3.UP * h, to + out + Vector3.UP * h, b.collision_mask, but)).is_empty():
			return false
	var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.9, to + Vector3.DOWN * 0.8, b.collision_mask, but))
	return not floor_.is_empty() and floor_.normal.y > 0.7
