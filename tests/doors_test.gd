extends SceneTree
## The town's doors: every house has one that can open; a shut door stops the
## player and nobody else; E, a shove and a townsperson each open it; it shuts
## behind them, never on somebody. Headless, about a minute, no town build.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/doors_test.gd

var fails := 0
var world: Node3D


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func _initialize() -> void:
	Engine.time_scale = 1.0
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var town: Node = load("res://scripts/outpost/town/town_builder.gd").new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var Building: GDScript = load("res://scripts/outpost/town/town_building.gd")
	var Keeper: GDScript = load("res://scripts/outpost/town/doors/door_keeper.gd")
	var designs := {}
	var tight := []
	var n := 0
	var doors := {}
	for s: Dictionary in town._building_specs():
		var q := s.duplicate()
		q.pos = Vector3(60.0 * (n % 8), 0, 60.0 * (n / 8))
		q.yaw = 0.0
		n += 1
		var b: Dictionary = await Building.build(world, q)
		if s.get("rooms", "") == "lily":      # they bring their own (LilyDoors)
			continue
		var d := b.node.get_node_or_null("Door") as Node3D
		if d == null:
			check(false, "%s has a door" % s.name)
			continue
		doors[String(s.name)] = d
		var mesh: Mesh = d.find_child("Leaf", true, false).mesh
		var arrays := mesh.surface_get_arrays(0)
		var mark := "%d %d" % [hash(arrays[Mesh.ARRAY_COLOR]), hash(arrays[Mesh.ARRAY_TEX_UV2])]
		if designs.has(mark):
			print("    %s is like %s: %s" % [s.name, designs[mark], mark])
		designs[mark] = s.name
		for l: Array in d.leaves:
			if l[2] < 85.0:
				tight.append("%s %d" % [s.name, l[2]])
	check(doors.size() >= 39, "%d houses have doors" % doors.size())
	check(designs.size() == doors.size(), "no two alike (%d different)" % designs.size())
	check(tight.is_empty(), "all swing at least 85 degrees into the room %s" % [tight])
	check(doors.LastHearthInn.get_parent().get_node_or_null("Room1") != null, "the inn's rooms have doors")

	# a floor, a player and a townsperson
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	gs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gs)
	world.add_child(ground)
	var player: Node3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(player)
	player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var door: Node3D = doors.Tailor
	var out := door.global_position
	player.global_position = out + Vector3(0, 0.1, 2.0)
	await wait(0.6)
	check(Keeper.at_hand() == door, "the door is at hand (%s)" % Keeper.words())
	check(player.test_move(player.global_transform, Vector3(0, 0, -2.6)), "a shut door is solid")
	Keeper.use()
	await wait(1.2)
	check(door.is_open and Keeper.words() == "Close the door", "E opens it")
	check(door._way > 0.0, "it swings away from the street")
	check(not player.test_move(player.global_transform.translated(Vector3(0, 0.1, 0)), Vector3(0, 0, -2.6)), "the way in is free")
	player.global_position = out + Vector3(0, 0.1, door.hang)
	await wait(0.3)
	check(Keeper.at_hand() == null, "it can't be shut on somebody in the doorway")
	player.global_position = out + Vector3(0, 0.1, 2.0)
	await wait(0.3)
	Keeper.use()
	await wait(1.0)
	check(not door.is_open and player.test_move(player.global_transform, Vector3(0, 0, -2.6)), "E shuts it again")
	# just walking at it
	player.move_intent = Vector3(0, 0, -1)
	await wait(1.6)
	player.move_intent = Vector3.ZERO
	check(player.global_position.z < out.z - 0.5, "walking into it opens it and leads inside")
	# and out again: it swings to the street
	door.close(true)
	player.global_position = out + Vector3(0, 0.15, -1.6)
	await wait(0.3)
	Keeper.use()
	await wait(1.0)
	check(door.is_open and door._way < 0.0, "from inside it swings out")
	player.global_position = out + Vector3(0, 0.1, 12.0)
	await wait(8.0)
	check(not door.is_open, "it shuts by itself once everybody has gone")
	# townspeople
	var folk: Node3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	folk.add_to_group("npcs")
	world.add_child(folk)
	folk.global_position = out + Vector3(0, 0.1, 4.0)
	folk.move_intent = Vector3(0, 0, -1)
	var opened := false
	for i in 150:
		await physics_frame
		opened = opened or door.is_open
	check(opened and folk.global_position.z < out.z - 0.8, "a townsperson opens it and walks in")
	folk.move_intent = Vector3.ZERO
	await wait(1.0)
	folk.global_position = out + Vector3(0, 0.1, 9.0)
	await wait(4.0)
	check(not door.is_open, "and it shuts behind them")
	# a passer-by along the wall leaves it alone
	folk.global_position = out + Vector3(-5.0, 0.1, 2.2)
	folk.move_intent = Vector3(1, 0, 0)
	opened = false
	for i in 150:
		await physics_frame
		opened = opened or door.is_open
	check(not opened, "a passer-by doesn't open it")
	# women have no head size of their own in DIMS: a door must still find their crown
	folk.move_intent = Vector3.ZERO
	folk.sex = "female"
	folk.look.sex = "female"
	folk.look.rebuild()
	var crown: float = folk.look.crown()
	check(crown > 1.5 and crown < 2.1, "a woman's crown is at %.2f m" % crown)
	# the tallest man bends for the inn's low room doors, and not for a house's
	folk.move_intent = Vector3.ZERO
	folk.sex = "male"
	folk.look.sex = "male"
	folk.look.features["height"] = 1.05
	folk.look.rebuild()
	var low: Node3D = doors.LastHearthInn.get_parent().get_node("Room1")
	var cam := Camera3D.new()      # people nobody sees rest, and do not bend
	world.add_child(cam)
	cam.make_current()
	for d: Node3D in [low, door]:
		cam.look_at_from_position(d.global_transform * Vector3(0, 1.6, 3.0), d.global_transform * Vector3(0, 1.4, 0.3))
		folk.set_physics_process(false)      # no floor up there
		player.set_physics_process(false)
		folk.global_position = d.global_transform * Vector3(0, 0, 0.3)
		player.global_position = d.global_transform * Vector3(0, 0, 3.0)
		await wait(1.2)
		var down: float = folk.look._duck
		check(down > 0.08 if d == low else down < 0.02, "a man of %.2f m under a door of %.2f m bends %.2f m" % [folk.look.crown(), d.headroom(), down])
	print("DOORS %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	OS.kill(OS.get_process_id())
