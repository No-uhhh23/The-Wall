extends SceneTree
## Every window in town looks out on something: none is half inside a tower, a
## chimney, a ruin, a hillside or the house next door. (headless)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load("res://scenes/outpost/outpost.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 30:
		await physics_frame
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.9, 0.3)
	var n := 0
	var bad := 0
	for b: Node in scene.find_children("*", "Node3D", true, false):
		if not b.has_meta("town_windows"):
			continue
		for e: Array in b.get_meta("town_windows"):
			n += 1
			var at: Vector3 = e[0]
			var out: Vector3 = e[1]
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at + out * 0.42)
			for hit in space.intersect_shape(q, 4):
				var c: Node = hit.collider
				if c is CharacterBody3D:
					continue
				bad += 1
				print("COVERED %s window at %s by %s/%s" % [b.name, at.snapped(Vector3.ONE * 0.1), c.get_parent().name, c.name])
				break
	print("windows: ", n, "  covered: ", bad)
	quit(1 if bad or n < 100 else 0)
