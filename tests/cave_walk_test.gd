extends "res://tests/outpost_test.gd"
## Walks from the mouth of the cave to all 16 doorways, with only the cave
## loaded (headless, about two minutes; outpost_test does four in the real scene).
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/cave_walk_test.gd [-- first,last]

func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ob := OutpostBuilder.new()
	var spawns: Array = ob._spawns_by_level()
	ob.free()
	var shape := WallShape.new()
	shape.fissure_x = OutpostBuilder.FISSURE_X
	shape.fissure_hw0 = WallCavern.HW0
	shape.fissure_top = WallCavern.TOP
	var cave := WallCavern.new()
	world.add_child(cave)
	await cave.build(OutpostBuilder.FISSURE_X, shape, spawns, OutpostBuilder.SHAFT_NAMES.duplicate())
	var ground := StaticBody3D.new()      # the forest floor before the mouth
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 2, 40)
	cs.shape = box
	ground.add_child(cs)
	ground.position = Vector3(0, -1, -280)
	world.add_child(ground)
	var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	p.get_node("PlayerController").free()      # the test steers
	world.add_child(p)
	await _frames(5)
	var span := Array(OS.get_cmdline_user_args()[0].split(",")).map(func(s: String) -> int: return int(s)) if OS.get_cmdline_user_args().size() > 0 else [0, 15]
	var ok := 0
	for i in range(span[0], span[1] + 1):
		p.global_position = Vector3(cave.fx, 0.5, -293)
		p.velocity = Vector3.ZERO
		await _frames(5)
		var door: Node3D = cave.doors[i]
		var way := _cave_route(cave, i)
		if i == 0:      # in the side of the crack, before the first hall
			way = PackedVector3Array([Vector3(1, 0, -330), door.position + door.basis.z * 5.0])
		way.append(door.global_transform * Vector3(0, 0, 1))
		way.append(door.global_transform * Vector3(0, 0, -6))
		var stuck := await _walk(p, way, [], 0)
		var got := _flat_dist(p.global_position, door.global_transform * Vector3(0, 0, -6)) < 2.0
		ok += int(got)
		print("door %d: %s at %s%s" % [i, "reached" if got else "NOT REACHED", p.global_position, "" if got else ", first stuck before %s" % stuck])
	print("RESULT doors reached %d/%d" % [ok, span[1] - span[0] + 1])
	OS.kill(OS.get_process_id())
