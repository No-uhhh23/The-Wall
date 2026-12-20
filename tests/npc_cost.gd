extends SceneTree
## Experiments: what part of a person costs CPU? (headless)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0   # headless sleeps ~6.9 ms a frame otherwise
	change_scene_to_file("res://scenes/main.tscn")
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		await process_frame
	await create_timer(8.0).timeout
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):   # --at=x,z: stand there first (town square: 0,-20)
			var xz := a.substr(5).split_floats(",")
			var q := PhysicsRayQueryParameters3D.create(Vector3(xz[0], 120, xz[1]), Vector3(xz[0], -50, xz[1]))
			var hit: Dictionary = current_scene.get_world_3d().direct_space_state.intersect_ray(q)
			(current_scene.get_node("Player") as Node3D).global_position = Vector3(xz[0], (hit.position.y if hit else 0.0) + 0.5, xz[1])
			await create_timer(3.0).timeout
	await _m("base")
	var on := 0
	for s: SpringBoneSimulator3D in root.find_children("*", "SpringBoneSimulator3D", true, false):
		if s.active: on += 1
	print("COST springs running: ", on)
	# worst case: stand among the most people
	var ppl := root.find_children("*", "CharacterBody3D", true, false)
	var best := Vector3.ZERO
	var most := 0
	for a: Node3D in ppl:
		var c := 0
		for b: Node3D in ppl:
			if a.global_position.distance_to(b.global_position) < 15.0: c += 1
		if c > most:
			most = c
			best = a.global_position
	var pl: Node3D = current_scene.get_node("Player")
	pl.global_position = best + Vector3(4, 0.5, 4)
	await create_timer(1.0).timeout
	await _m("in crowd of %d" % most)
	on = 0
	for s: SpringBoneSimulator3D in root.find_children("*", "SpringBoneSimulator3D", true, false):
		if s.active: on += 1
	print("COST springs running: ", on)
	var all := root.find_children("*", "SpringBoneSimulator3D", true, false)
	for s: SpringBoneSimulator3D in all: s.active = false
	await _m("springs off (%d)" % all.size())
	var ba := root.find_children("*", "BoneAttachment3D", true, false)
	for b: Node in ba: b.process_mode = Node.PROCESS_MODE_DISABLED
	await _m("+ bone attachments disabled (%d)" % ba.size())
	var sk := root.find_children("*", "Skeleton3D", true, false)
	for s: Skeleton3D in sk:
		if s.get_parent().get_parent() is CharacterLook or (s.get_parent().get_parent() and s.get_parent().get_parent().get_script() and str(s.get_parent().get_parent().get_script().resource_path).ends_with("vrm_body.gd")):
			s.process_mode = Node.PROCESS_MODE_DISABLED
	await _m("+ vrm skeletons disabled")
	quit(0)
func _m(label: String) -> void:
	var t0 := Time.get_ticks_usec()
	for i in 240: await process_frame
	print("COST %-40s %.2f ms" % [label, (Time.get_ticks_usec() - t0) / 240000.0])
