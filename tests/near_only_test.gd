extends SceneTree
## Fields of small things sleep when far off and are back before they are due (scripts/essentials/near_only.gd).
## Needs a renderer: without one a MultiMesh has no box.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy \
##     --path . --script res://tests/near_only_test.gd

func _initialize() -> void:
	_run.call_deferred()


func _field(at: Vector3, far: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 4
	for i in 4:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3(i % 2, 0, i / 2) * 6.0))
	var m := MultiMeshInstance3D.new()      # the node itself stays in the middle, as in the game
	m.multimesh = mm
	m.visibility_range_end = far
	return m


func _run() -> void:
	root.size = Vector2i(64, 64)
	var land := Node3D.new()
	root.add_child(land)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.position = Vector3(-300, 2, 0)
	var fields: Array[MultiMeshInstance3D] = []
	for x in range(-400, 401, 20):
		for z in range(-100, 101, 50):
			fields.append(_field(Vector3(x, 0, z), 40.0 + absi(x + z) % 90))
			land.add_child(fields[-1])
	var goes := Node3D.new()      # one that is carried about is left alone
	goes.set_script(load("res://tests/near_only_mover.gd"))
	land.add_child(goes)
	goes.add_child(_field(Vector3(300, 0, 0), 30.0))
	(load("res://scripts/essentials/near_only.gd") as GDScript).watch(land)
	var n: Node = land.get_node("NearOnly")
	for i in 30:
		await process_frame
	var bad := 0
	var least := 9999
	var box := fields[0].global_transform * fields[0].get_aabb()
	for step in 240:      # 30 m/s at 60 frames a second, then a jump
		cam.position.x += 0.5 if step != 120 else 400.0
		await process_frame
		least = mini(least, n.asleep)
		for g: Array in n.groups:
			if g[3]:
				continue
			for m: MultiMeshInstance3D in g[2]:
				if cam.position.distance_to((m.global_transform * m.get_aabb()).get_center()) < m.visibility_range_end:
					bad += 1
	var late := _field(Vector3(-390, 0, 0), 50.0)
	land.add_child(late)
	for i in 15:
		await process_frame
	var known: int = n.groups.reduce(func(s: int, g: Array) -> int: return s + g[2].size(), 0)
	print("box %s  fields %d known %d  fewest asleep %d  asleep though due %d" % [box.size, fields.size() + 1, known, least, bad])
	var ok: bool = box.size.x > 5.0 and known == fields.size() + 1 and least > 100 and bad == 0
	print("NEAR ONLY TEST ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
