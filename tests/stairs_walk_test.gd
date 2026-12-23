extends SceneTree
## Every stair in the town walked up and down by the player's body, every upper
## floor looked over for places one cannot get to or out of, and everything
## that should be up there found. Each house alone, no renderer needed.
## Run: LOAD_PACE=0 godot --headless --path . --script res://tests/stairs_walk_test.gd [-- Bakery,Scribe --map]

const Stairs := preload("res://scripts/outpost/town/town_stairs.gd")
const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const STEP := 0.25
var _bad := 0
var _stage: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_physics_steps_per_frame = 1
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			continue
		only.append_array(a.split(","))
	await process_frame
	var town := TownBuilder.new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var n := 0
	for s: Dictionary in town._building_specs():
		if s.has("rooms") or s.name in TownBuilder.GONE or int(s.get("floors", 1)) < 2 or (not only.is_empty() and not (String(s.name) in only)):
			continue
		n += 1
		await _house(s)
	town.free()
	print("STAIRS %d houses, %s" % [n, "all good" if _bad == 0 else "%d FAILED" % _bad])
	OS.kill(OS.get_process_id())


func _house(s: Dictionary) -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(60, 1, 60)
	ground.add_child(shape)
	ground.position.y = -0.5
	_stage.add_child(ground)
	var d := s.duplicate()
	d.pos = Vector3.ZERO
	d.yaw = 0.0
	var b := TownBuilding.new()
	await b._build(_stage, d)
	var a: Adventurer = ADVENTURER.instantiate()
	a.class_id = "life"
	a.sex = "male"
	_stage.add_child(a)
	for i in 3:
		await physics_frame
	var said := []
	if b.flights.size() != b.floors - 1:
		said.append("%d stairs for %d floors" % [b.flights.size(), b.floors])
	var all := [Vector3(b.door_x, 0.1, b.hd - 1.2)]
	for fl: Dictionary in b.flights:
		var way: Array = Stairs.path(b, fl)
		var up := await _walk(a, way)
		if up != "":
			said.append("up %d: %s" % [fl.f, up])
		way.reverse()
		var down := await _walk(a, way)
		if down != "":
			said.append("down %d: %s" % [fl.f, down])
	a.queue_free()
	await physics_frame
	for f in range(0, b.floors):
		var way: Array = Stairs.path(b, b.flights[f - 1] if f > 0 else b.flights[0])
		var from: Vector3 = way[-1] if f > 0 else way[0]
		var got := _look_round(b, f, from)
		if got != "":
			said.append("floor %d: %s" % [f, got])
	for m: String in ["OwnerBed", "OwnerSpot", "Upstairs"]:
		if not b.markers.has(m) and s.get("kind", "") != "inn" and not (m.begins_with("Owner") and s.get("kind", "") == "warden"):
			said.append("no " + m)
	print("STAIRS %s  %s%s" % ["ok  " if said.is_empty() else "FAIL", s.name, "" if said.is_empty() else "  " + "; ".join(said)])
	if not said.is_empty():
		_bad += 1
	_stage.free()


## "" when the body gets from the first point to the last, else where it stuck.
func _walk(a: Adventurer, way: Array) -> String:
	a.global_position = way[0] + Vector3(0, 0.1, 0)
	a.velocity = Vector3.ZERO
	for i in 8:
		await physics_frame
	for k in range(1, way.size()):
		var target: Vector3 = way[k]
		var there := false
		for i in 240:
			var by := target - a.global_position
			if Vector2(by.x, by.z).length() < 0.25:
				there = true
				break
			by.y = 0.0
			a.move_intent = by.normalized() * 0.6
			await physics_frame
		if not there:
			a.move_intent = Vector3.ZERO
			var by := ""
			for i in a.get_slide_collision_count():
				var c := a.get_slide_collision(i)
				by += " (touches %.1v, faces %.1v)" % [c.get_position(), c.get_normal()]
			return "stuck at %.2v on the way to %.1v%s" % [a.global_position, target, by]
	a.move_intent = Vector3.ZERO
	for i in 10:
		await physics_frame
	return "" if absf(a.global_position.y - way[-1].y) < 0.25 else "ends at height %.2f, not %.2f" % [a.global_position.y, way[-1].y]


## Where a body fits on this floor, and how much of that is cut off from the stair.
func _look_round(b: TownBuilding, f: int, from: Vector3) -> String:
	var body := CapsuleShape3D.new()
	body.radius = 0.36
	body.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1      # doors open
	var space := root.world_3d.direct_space_state
	var free := {}
	var wide: float = b.hw + b.jetty * f - b.T
	var deep: float = b.hd + b.jetty * f - b.T
	var y: float = b.floor_y(f)
	var first := Vector2i(roundi(from.x / STEP), roundi(from.z / STEP))
	for i in range(-int(wide / STEP), int(wide / STEP) + 1):
		for k in range(-int(deep / STEP), int(deep / STEP) + 1):
			var p := Vector3(i * STEP, y + 0.25 + 0.75, k * STEP)
			if b.spec.get("round", false) and Vector2(p.x, p.z).length() > wide - 0.3:
				continue
			q.transform = Transform3D(Basis(), p)
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var ray := PhysicsRayQueryParameters3D.create(p, Vector3(p.x, y - 0.4, p.z))
			if not space.intersect_ray(ray).is_empty():
				free[Vector2i(i, k)] = true
	var near := first
	var best := 9.0
	for c: Vector2i in free:
		if Vector2(c - first).length() < best:
			best = Vector2(c - first).length()
			near = c
	if best > 3.0:
		return "no room to stand at the stair"
	var todo := [near]
	var seen := {near: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if free.has(c + by) and not seen.has(c + by):
				seen[c + by] = true
				todo.append(c + by)
	var lost := free.size() - seen.size()
	var area := seen.size() * STEP * STEP
	var words := "" if area > 3.0 else "only %.1f m2 to walk on" % area
	if lost * STEP * STEP > 3.2:      # (a corner behind a bed or an oven may be shut off)
		var where := Vector2.ZERO
		for c: Vector2i in free:
			if not seen.has(c):
				where += Vector2(c) * STEP / lost
		if "--map" in OS.get_cmdline_user_args():
			for k in range(-int(deep / STEP), int(deep / STEP) + 1):
				var row := ""
				for i in range(-int(wide / STEP), int(wide / STEP) + 1):
					var c := Vector2i(i, k)
					row += "S" if c == near else ("." if seen.has(c) else ("x" if free.has(c) else "#"))
				print("STAIRS   ", row)
		words += " %.1f m2 cut off near %.1v" % [lost * STEP * STEP, where]
	return words
