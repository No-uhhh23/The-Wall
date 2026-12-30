extends SceneTree
## Every kind of room in every one of the manor's seven slots: can one walk from the front door to every chest,
## every stand and board, every bed, out on the balcony and out at the back? The floor is tried with a body of
## a person's width on a grid, and filled from the door. About a minute, no town, headless:
##   godot --headless --path . --script res://tests/manor_reach_test.gd

const STEP := 0.2
const REACH := 1.35      # metres: homestead_site.gd offers a thing from farther
const HOUSE := preload("res://scripts/housing/manor_house.gd")
var bad := 0
var good := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.new_game("metal", "male")
	PlayerData.ensure_started()
	var slots: Array = Homestead.SLOTS.keys()
	var kinds: Array = Homestead.ROOMS.keys()
	for turn in kinds.size():
		var rooms := {}
		for i in slots.size():
			rooms[slots[i]] = {"kind": kinds[(i + turn) % kinds.size()], "chests": 4, "shown": {}}
		await _house(rooms, "turn %d" % turn)
	for few: Array in [["west"], ["northwest"], ["northeast", "east"]]:      # houses half built
		var rooms := {}
		for s: String in few:
			rooms[s] = {"kind": "great_hall" if s == few[0] else "armor", "chests": 4, "shown": {}}
		await _house(rooms, "only %s" % [few])
	print("RESULT manor_reach_test: %d checks, %d failed" % [good + bad, bad])
	OS.kill(OS.get_process_id())


func _ok(what: bool, name_: String) -> void:
	if what:
		good += 1
	else:
		bad += 1
		print("FAIL ", name_)


func _house(rooms: Dictionary, called: String) -> void:
	SaveGame.extra["homestead"] = {"v": 2, "plot": 3, "upper": rooms.size() == 7, "rooms": rooms, "work": {}, "ready_at": 0, "owed": 0}
	var on := Node3D.new()
	root.add_child(on)
	var h = HOUSE.new()
	await h.build(on)
	for r: String in h.plans:
		var at := 0
		for t: Transform3D in h.plans[r].chests:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			cs.shape.size = Vector3(1.0, 0.75, 0.62)
			cs.position.y = 0.47
			body.transform = t
			body.add_child(cs)
			on.add_child(body)
			at += 1
	for f in 4:
		await physics_frame
	var space := on.get_world_3d().direct_space_state
	var low := _fill(space, HOUSE.FLOOR, Vector2(0, 9.4))
	_ok(low.size() > 200, "%s: walks in at the front door (%d spots)" % [called, low.size()])
	if h.back != "":
		var door: Vector2 = h._back_door()
		_ok(_near(low, door + Vector2(0, -1.4), 0.4), "%s: out at the back door" % called)
	var up := {}
	if h.upper:
		up = _fill(space, HOUSE.UP, Vector2(-2.6, 7.2))
		_ok(_near(up, Vector2(0, 9.4), 0.4), "%s: out on the balcony" % called)
	for r: String in h.plans:
		var plan: Dictionary = h.plans[r]
		var free: Dictionary = up if r in Homestead.UPSTAIRS else low
		var kind: String = rooms[r].kind
		for what: String in ["chests", "places"]:
			for i in plan[what].size():
				var t: Transform3D = plan[what][i]
				var front := t * Vector3(0, 0, 0.7)
				var there := _near(free, Vector2(front.x, front.z), REACH - 0.7)
				_ok(there, "%s: %s in %s: %s %d" % [called, kind, r, what, i])
				if not there:
					_draw(free, HOUSE.CELLS[r], Vector2(front.x, front.z))
		if plan.has("bed"):
			_ok(_near(free, Vector2(plan.bed.x, plan.bed.z), 1.6), "%s: bed in %s" % [called, r])
	on.queue_free()
	await process_frame


## The room as the body finds it: . free, # taken, X where one would stand.
func _draw(free: Dictionary, c: Rect2, at: Vector2) -> void:
	for z in range(floori(c.position.y / STEP), ceili(c.end.y / STEP) + 1):
		var line := ""
		for x in range(floori(c.position.x / STEP), ceili(c.end.x / STEP) + 1):
			var k := Vector2i(x, z)
			line += "X" if k == Vector2i((at / STEP).round()) else ("." if free.has(k) else "#")
		print("  ", line)


func _near(free: Dictionary, p: Vector2, d: float) -> bool:
	var n := ceili(d / STEP)
	var c := Vector2i((p / STEP).round())
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			var k := c + Vector2i(x, y)
			if free.has(k) and (Vector2(k) * STEP).distance_to(p) <= d:
				return true
	return false


## Every spot a body can walk to from `from` on the floor at height y.
func _fill(space: PhysicsDirectSpaceState3D, y: float, from: Vector2) -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.3
	s.height = 1.3
	q.shape = s
	q.collision_mask = 1
	var free := {}
	var todo := [Vector2i((from / STEP).round())]
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var k: Vector2i = todo.pop_back()
		var p := Vector2(k) * STEP
		if absf(p.x) > 13.0 or absf(p.y) > 12.0:
			continue
		q.transform = Transform3D(Basis(), Vector3(p.x, y + 1.05, p.y))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		free[k] = true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not seen.has(k + d):
				seen[k + d] = true
				todo.append(k + d)
	return free
