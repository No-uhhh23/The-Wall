extends RefCounted
## Keeps doorways free (Noah, Dec 31: people standing in them stopped the player).
## Whoever is in one when the player comes walks out of it and to one side, and waits there
## until the player is through. Nobody stays standing in one either. They walk, always:
## nobody is moved. Where there is no room to step to, the two brush past each other.
## DoorKeeper asks five times a second; Adventurer.make_way does the walking.

const DEEP := 1.6            # this far in front of a door and behind it counts as in the way
const LINGER := 0.8          # seconds one may stand in a doorway with nobody waiting
const AGAIN := 20.0          # and until the same person is asked about that again
const BRUSH := 0.6           # seconds the player pushes in vain before they brush past

var _to := {}                # who -> where they were sent
var _stood := {}             # who -> seconds standing in a doorway; below 0: asked already
var _pushed := 0.0
var _by: Array = []          # people the player is brushing past


## Every `delta` seconds. near: doors about the player.
func mind(me: Adventurer, near: Array, folk: Array, delta: float) -> void:
	_part(me)
	for b: Variant in _to.keys():
		if not is_instance_valid(b) or not b.is_making_way():
			_to.erase(b)
	for b: Variant in _stood.keys():
		if not is_instance_valid(b):
			_stood.erase(b)
	if Engine.get_physics_frames() - me.hands_on > 20:      # a talk, a menu or a scene: everybody stays where that wants them
		_pushed = 0.0
		return
	var want := Vector3(me.move_intent.x, 0, me.move_intent.z)
	var pace := Vector2(me.velocity.x, me.velocity.z).length()
	var held := false
	for d: TownDoor in near:
		var q := _at(d, me)
		var through := 0.0      # which way the player is going through it: along the door's z, 0 not at all
		if want.length() >= 0.2 and absf(q.y) < 1.6 and absf(q.z) < 2.2 + pace * 0.5:
			var way := d.global_basis.inverse() * want.normalized()
			var on := signf(way.z)
			var left := -q.z * on      # metres still to go to the doorway
			if absf(way.z) > 0.5 and left > -0.8 and absf(q.x + way.x / absf(way.z) * maxf(left, 0.0)) < d.half + 0.3:
				through = on
		for b: Adventurer in folk:
			if b == me or b.collision_layer & 1 == 0:
				continue
			var p := _at(d, b)
			if absf(p.y) > 1.6 or absf(p.z) > DEEP or absf(p.x) > d.half + 0.35:
				continue
			if not b in _by and me in b.get_collision_exceptions():      # ask them, not the player: the player's list may still hold people long gone
				continue
			var v := d.global_basis.inverse() * b.velocity
			if through != 0.0 and (p.z - q.z) * through > 0.0:
				if v.z * through > 1.2 and not b.is_making_way():
					continue      # going the same way, ahead of the player
				if _can(b):
					_ask(d, b, me, through)
				if absf(p.x - q.x) < 0.9 and absf(p.z - q.z) < 1.1 and pace < me.walk_speed * 0.3:
					held = true
					if _pushed > BRUSH and not b in _by:
						_by.append(b)
						b.add_collision_exception_with(me)
						me.add_collision_exception_with(b)
			elif through == 0.0 and _can(b):
				_linger(d, b, me, p, delta)
	_pushed = _pushed + delta if held else 0.0


static func _at(d: TownDoor, b: Node3D) -> Vector3:
	return d.to_local(b.global_position) - Vector3(0, 0, d.hang)


## Not the sleeping, the sitting, the riding or the fighting: past those the player can still brush.
static func _can(b: Adventurer) -> bool:
	return b.can_process() and b.is_physics_processing() and not b.has_meta(&"planted") and not (b.look and b.look.seated) \
			and b.mount == null and not Combat.is_dead(b) and b.is_calm()


## Nobody waits, but a doorway is no place to stand. Not in the middle of a talk with the player.
func _linger(d: TownDoor, b: Adventurer, me: Adventurer, p: Vector3, delta: float) -> void:
	if absf(p.z) > 1.0 or b.is_making_way():
		return
	var s: float = _stood.get(b, 0.0)
	if s < 0.0:
		_stood[b] = minf(s + delta, 0.0)
	elif Vector2(b.velocity.x, b.velocity.z).length() > 0.3 or b.global_position.distance_to(me.global_position) < 3.0:
		_stood.erase(b)
	elif s < LINGER:
		_stood[b] = s + delta
	else:
		_stood[b] = -AGAIN
		_ask(d, b, me, 1.0 if p.z > 0.0 else -1.0, 4.0)


func _ask(d: TownDoor, b: Adventurer, me: Adventurer, through: float, stay := 0.7) -> void:
	if b.is_making_way():
		b.make_way([], stay)      # still wanted
		return
	var p := _at(d, b)
	# Away from the player; only who has come out on the player's side already steps aside there.
	var side := -through if p.z * through < -0.5 else through
	var way := _aside(d, b, me, p, side)
	if way.is_empty():
		way = _aside(d, b, me, p, -side) if side != through else []
	if not way.is_empty():
		_to[b] = way[-1]
		b.make_way(way, stay)


## The way to a free place beside the door on that side, or straight on from it. []: there is none.
func _aside(d: TownDoor, b: Adventurer, me: Adventurer, p: Vector3, side: float) -> Array:
	var mid := clampf(p.x, -maxf(d.half - 0.45, 0.0), maxf(d.half - 0.45, 0.0))
	var nearer := 1.0 if p.x >= 0.0 else -1.0
	var leaf := 0.0      # a single leaf stands open there: rather the other side
	if d.hung().size() == 1 and d._way * side < 0.0:
		leaf = float(d.hung()[0][0])
	var turns := [nearer, -nearer] if leaf != nearer else [-nearer, nearer]
	for deep: float in [1.0, 1.4, 1.9]:
		for turn: float in turns:
			for wide: float in [0.65, 1.0]:
				var got := _way_to(d, b, me, p, Vector3(mid, 0, side * deep), Vector3(turn * (d.half + wide), 0, side * deep))
				if not got.is_empty():
					return got
	for deep: float in [3.4, 2.6]:
		for x: float in [nearer, -nearer, 0.0]:
			var got := _way_to(d, b, me, p, Vector3(mid, 0, side * 1.0), Vector3(x * d.half, 0, side * deep))
			if not got.is_empty():
				return got
	return []


func _way_to(d: TownDoor, b: Adventurer, me: Adventurer, p: Vector3, first: Vector3, last: Vector3) -> Array:
	var out: Array = []
	var from := b.global_position
	var feet := Vector3(0, p.y, d.hang)
	if absf(p.z) < 0.85:      # out from between the posts first
		out.append(d.to_global(first + feet))
	out.append(d.to_global(last + feet))
	var at: Vector3 = out[-1]
	for w: Variant in _to:
		if w != b and is_instance_valid(w) and (_to[w] as Vector3).distance_to(at) < 0.9:
			return []
	var space := b.get_world_3d().direct_space_state
	var but := [b.get_rid(), me.get_rid()]
	var mask := b.collision_mask & ~TownDoor.LAYER
	for to: Vector3 in out:
		for h: float in [0.6, 1.3]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * h, to + Vector3.UP * h, mask, but)).is_empty():
				return []
		from = to
	# ground to stand on, and room for a body
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.7, mask, but))
	if hit.is_empty() or hit.normal.y < 0.7:
		return []
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = 0.36
	ball.height = 1.3
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 1.05)
	q.collision_mask = mask
	q.exclude = but
	return out if space.intersect_shape(q, 1).is_empty() else []


## Solid to each other again once they are apart.
func _part(me: Adventurer) -> void:
	for b: Variant in _by.duplicate():
		if is_instance_valid(b):
			var gap: Vector3 = b.global_position - me.global_position
			if Vector2(gap.x, gap.z).length() < 0.9 and absf(gap.y) < 2.0:
				continue
			b.remove_collision_exception_with(me)
			me.remove_collision_exception_with(b)
		_by.erase(b)
