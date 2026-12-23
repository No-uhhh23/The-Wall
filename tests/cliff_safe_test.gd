extends SceneTree
## Nobody gets over the outpost's cliff edge by walking, and no townsperson by
## jumping; and the gate at the top of the climb opens and shuts as it should.
##   godot --headless --path . --script res://tests/cliff_safe_test.gd     (about a minute)

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	bad += 0 if ok else 1


## How far a body as wide as a child gets from z 34 towards the drop at x, its feet `up` above the ground there.
func _reach(town: TownBuilder, x: float, up: float, mask: int) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.2
	q.shape = s
	q.collision_mask = mask
	var space := root.world_3d.direct_space_state
	# from the nearest free spot: a cast that begins inside a pot sees nothing at all
	for z: float in [36.5, 36.0, 35.5, 35.0, 34.5, 34.0]:
		q.transform.origin = Vector3(x, town.ground.height(x, 37.5) + up + 0.3, z)
		if space.intersect_shape(q, 1).is_empty():
			q.motion = Vector3(0, 0, 10)
			return z + 10.0 * space.cast_motion(q)[0]
	return 0.0


func _run() -> void:
	SaveGame.intro_done = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	while not main.is_built:
		await process_frame
	for i in 5:
		await physics_frame
	var town: TownBuilder = main.find_child("Town", true, false)
	var walk := PackedFloat32Array()
	var leap := PackedFloat32Array()
	var x := -262.0
	while x <= 262.0:
		if _reach(town, x, 0.35, 1) > 41.2:
			walk.append(x)
		if _reach(town, x, 1.75, 1 | Adventurer.KEEP_BACK) > 41.2:
			leap.append(x)
		x += 0.25
	check(walk.is_empty(), "no way over on foot %s" % [walk])
	check(leap.is_empty(), "no way over for a townsperson who jumps %s" % [leap])
	var folk := get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n is Adventurer)
	check(not folk.is_empty() and folk.all(func(n: Adventurer) -> bool: return n.collision_mask & Adventurer.KEEP_BACK), "all %d townspeople are kept back" % folk.size())
	var me: Adventurer = main.get_node("Player")
	check(not me.collision_mask & Adventurer.KEEP_BACK, "the player is not")
	var gate := ClimbGate.of(self)
	check(gate != null and not gate.is_open, "the gate is shut in play")
	gate.open_now()
	for i in 3:
		await physics_frame
	var clear := true
	for dx: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		clear = clear and _reach(town, gate.global_position.x + dx, 0.35, 1) > 41.2
	check(clear, "open: a climber can come in")
	me.process_mode = Node.PROCESS_MODE_DISABLED
	me.global_position = gate.global_position + Vector3(0, 0, 1.0)
	gate.shut_behind([me])
	await create_timer(0.5).timeout
	check(gate.is_open, "it waits for the climber")
	me.global_position = gate.global_position + Vector3(0, 0, -3.0)
	await create_timer(2.5).timeout
	check(not gate.is_open and _reach(town, gate.global_position.x, 0.35, 1) < 39.0, "then it is shut and solid")
	print("RESULT ", "PASS" if bad == 0 else "%d FAILED" % bad)
	quit(mini(bad, 1))
