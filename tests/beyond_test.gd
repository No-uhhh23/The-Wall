extends SceneTree
## Headless check of the land beyond: loads it, visits every spawn, lets the
## player settle and walk, and prints what happened.
## Run: godot --headless --path . --script res://tests/beyond_test.gd

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	print("world ready in ", Time.get_ticks_msec() - t0, " ms; scatter instances=", scene.scatter.instance_count,
		" landmarks=", get_nodes_in_group("beyond_landmarks").size(), " spawns=", get_nodes_in_group("beyond_spawns").size())
	var p: Adventurer = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	var bad := 0
	for spawn in BeyondTravel.SPAWNS:
		scene._place_player(spawn)
		await _frames(60)
		var settled := p.global_position
		var ground: float = scene.gen.height_at(settled.x, settled.z)
		var ok := p.is_on_floor() and absf(settled.y - ground) < 3.0
		# Walk away from the way-back gate for 3 seconds.
		var fwd := -Vector3(sin(p.rotation.y), 0, cos(p.rotation.y))
		for i in 180:
			p.move_intent = fwd
			p.wants_sprint = true
			if p.is_on_wall() and p.is_on_floor():
				p.wants_jump = true
			await physics_frame
		p.move_intent = Vector3.ZERO
		var moved := Vector2(p.global_position.x - settled.x, p.global_position.z - settled.z).length()
		print("%-18s %-26s ground=%6.1f on_floor=%s walked=%5.1f m y=%.1f %s" % [spawn, BeyondWorldGen.BIOME_NAMES[scene.gen.biome_at(settled.x, settled.z)], ground, ok, moved, settled.y, "" if ok else "<-- PROBLEM"])
		if not ok:
			bad += 1
			for c in p.get_slide_collision_count():
				var col := p.get_slide_collision(c)
				print("    touching ", col.get_collider(), " normal=", col.get_normal(), " at ", col.get_position())
	print("spawn problems: ", bad)
	quit(1 if bad else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
