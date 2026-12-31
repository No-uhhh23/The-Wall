extends SceneTree
## Nobody blocks a doorway: whoever stands in one, or comes the other way, walks aside for the player, never in a hop,
## and nobody stays standing in one. Also: letting go of a lock-on takes its red mark away. Headless, no town build.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/doorway_free_test.gd

var fails := 0
var world: Node3D
var player: Adventurer
var hop := 0.0


func check(ok: bool, what: String) -> void:
	print("DOORWAY %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _person(at: Vector3) -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.add_to_group("npcs")
	a.position = at
	world.add_child(a)
	return a


## The player walks at the door from `from`; folk: [[where, move_intent], ...] in the door's space. Seconds until through, or INF.
func _through(door: TownDoor, from: Vector3, folk: Array, run := false) -> float:
	var on := Vector3(0, 0, -signf(from.z))
	player.move_intent = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.global_position = door.to_global(from)
	var who: Array = []
	for f: Array in folk:
		who.append(_person(door.to_global(f[0])))
	var eye := root.get_camera_3d()
	eye.top_level = true
	eye.global_position = door.to_global(Vector3(0, 2.5, 6.0))      # people far from the camera move in coarser steps
	for i in 20:
		await physics_frame
	var took := INF
	hop = 0.0
	var last := who.map(func(a: Adventurer) -> Vector3: return a.global_position)
	for i in 420:
		player.move_intent = door.global_basis * on
		player.wants_sprint = run
		for k in who.size():
			if not who[k].is_making_way():
				who[k].move_intent = door.global_basis * (folk[k][1] as Vector3)
		await physics_frame
		for k in who.size():
			hop = maxf(hop, who[k].global_position.distance_to(last[k]))
			last[k] = who[k].global_position
		if door.to_local(player.global_position).z * on.z > 1.3:
			took = i / 60.0
			break
	player.move_intent = Vector3.ZERO
	player.wants_sprint = false
	print("DOORWAY    brushed past: %d" % player.get_collision_exceptions().size())
	for a: Node in who:
		a.queue_free()
	for i in 30:
		await physics_frame
	return took


func _run() -> void:
	physics_frame.connect(func() -> void:      # as if the controls were in somebody's hands
		if is_instance_valid(player):
			player.hands_on = Engine.get_physics_frames())
	world = Node3D.new()
	root.add_child(world)
	var town: Node = load("res://scripts/outpost/town/town_builder.gd").new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var doors: Array = []
	for s: Dictionary in town._building_specs():
		if not String(s.name) in ["Tailor", "LastHearthInn", "LedgeTavern"]:
			continue
		var q := s.duplicate()
		q.pos = Vector3(60.0 * doors.size(), 0, 0)
		q.yaw = 0.0
		doors.append((await load("res://scripts/outpost/town/town_building.gd").build(world, q)).node.get_node("Door"))
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	gs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gs)
	world.add_child(ground)
	player = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(player)
	player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	for door: TownDoor in doors:
		var n := String(door.get_parent().name)
		var still := Vector3.ZERO
		var free := await _through(door, Vector3(0, 0.1, 3.0), [])
		for c: Array in [
				["one stands in it", 3.0, [[Vector3(0, 0.1, door.hang), still]], false],
				["one stands in it, from inside", -2.4, [[Vector3(0.1, 0.1, door.hang), still]], false],
				["one just inside", 3.0, [[Vector3(-0.2, 0.1, -1.2), still]], false],
				["one on the step, player running", 5.0, [[Vector3(0.2, 0.1, 0.9), still]], true],
				["one comes out", 3.0, [[Vector3(0, 0.1, -1.7), Vector3(0, 0, 1)]], false],
				["two, one behind the other", 3.0, [[Vector3(0, 0.1, door.hang + 0.1), still], [Vector3(0, 0.1, -1.3), still]], false]]:
			var took: float = await _through(door, Vector3(0, 0.1, c[1]), c[2], c[3])
			check(took < free + 1.3 and hop < 0.15, "%s, %s: through in %.1f s (%.1f s with nobody), most in one tick %.2f m" % [n, c[0], took, free, hop])
	# somebody who can't get up: after a moment they brush past, and are solid again afterwards
	var stuck := _person(doors[0].to_global(Vector3(0, 0.1, doors[0].hang)))
	stuck.set_meta("planted", true)
	var past: float = await _through(doors[0], Vector3(0, 0.1, 3.0), [])
	check(past < 4.0, "somebody planted in it: brushed past in %.1f s" % past)
	player.global_position = doors[0].to_global(Vector3(0, 0.1, -3.0))
	for i in 30:
		await physics_frame
	check(player.get_collision_exceptions().is_empty(), "and solid to each other again")
	stuck.queue_free()
	# nobody waiting: still no place to stand
	var d: TownDoor = doors[0]
	player.global_position = d.to_global(Vector3(3.0, 0.1, 7.0))
	var idler := _person(d.to_global(Vector3(0, 0.1, d.hang)))
	for i in 300:
		await physics_frame
	var p := d.to_local(idler.global_position)
	check(absf(p.x) > d.half + 0.3 or absf(p.z - d.hang) > 1.0, "nobody stays standing in a doorway (%s)" % p)
	idler.queue_free()
	await _marks()
	print("DOORWAY %s" % ("all good" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())


func _marks() -> void:
	var marks: FightMarks = FightMarks.it
	if marks == null:
		check(false, "the fight marks are there")
		return
	player.global_position = Vector3(0, 0.1, 40)
	player.rotation = Vector3.ZERO
	var foe := _person(Vector3(0, 0.1, 34))
	root.get_camera_3d().look_at_from_position(Vector3(0, 2.5, 45), foe.position)
	for i in 20:
		await physics_frame
	var cb := Combat.combatant_of(player)
	cb.lock_target = foe
	for i in 10:
		await process_frame
	check(marks._diamond.is_finite(), "locked on: the red mark is there")
	cb.lock_target = null
	for i in 5:
		await process_frame
	check(not marks._diamond.is_finite(), "let go: it is gone")
