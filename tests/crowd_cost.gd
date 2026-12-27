extends SceneTree
## What the outpost's people cost each frame, on the street among them, and which
## of their scripts takes it. No pictures and no graphics card: scripts, physics
## and skeletons only. One physics tick a frame, as on a 60 Hz screen.
## --view: look north from --at itself (the street picture of tools/perf_pc) instead of finding the fullest one.
## --town=candlewake: stand in the middle of that town beyond the Wall instead, the mean of looking four ways.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/crowd_cost.gd [-- --at=0,-20 --view --kinds --gather]

var _people := []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	seed(3)
	var town := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--town="):
			town = a.substr(7)
	if town != "":
		await _go_beyond(town)
	else:
		change_scene_to_file("res://scenes/main.tscn")
		await _frames(5)
		while root.get_node("Loading").get("busy"):
			await process_frame
		await _frames(500)
	var at := Vector2(0, -20)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			at = Vector2(v[0], v[1])
	var me := current_scene.get_node("Player") as Node3D
	if town != "":
		at = Vector2(me.global_position.x, me.global_position.z)
		_people = get_nodes_in_group("town_people").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(me.global_position) < 90.0)
	else:
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120, at.y), Vector3(at.x, -50, at.y))
		var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
		me.global_position = Vector3(at.x, (hit.position.y if hit else 0.0) + 0.3, at.y)
		await _frames(240)
		_people = get_nodes_in_group("npcs")
	# the fullest picture there is: people within 25 m of an eye beside one of them
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.current = true
	var best := -1
	var from := Transform3D()
	for n: Node3D in _people:
		for i in 12:
			cam.global_transform = Transform3D(Basis(Vector3.UP, i * TAU / 12.0), n.global_position + Vector3(0, 1.8, 0)).translated_local(Vector3(0, 0, 3.0))
			var c := 0
			for o: Node3D in _people:
				if o.is_visible_in_tree() and cam.is_position_in_frustum(o.global_position + Vector3.UP) and cam.global_position.distance_to(o.global_position) < 25.0:
					c += 1
			if c > best:
				best = c
				from = cam.global_transform
	if town != "":
		from = Transform3D(Basis(), me.global_position + Vector3(0, 1.6, 0))
	if "--view" in OS.get_cmdline_user_args():
		from = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-3.0)), me.global_position + Vector3(0, 1.4, 0))
	cam.global_transform = from
	me.global_position = from.origin + from.basis.z * 3.0
	if "--gather" in OS.get_cmdline_user_args():      # a dozen of them in front of you, 5 to 20 m away, standing or walking by
		_people = _people.filter(func(n: Node) -> bool: return n.is_visible_in_tree()).slice(-12) as Array
		for n: Node in get_nodes_in_group("npcs"):
			if n not in _people:
				n.process_mode = Node.PROCESS_MODE_DISABLED
		for i in _people.size():
			var spot := from * Vector3((i % 3 - 1) * 2.0, 0, -5.0 - 5.0 * (i / 3))
			_people[i].global_position = Vector3(spot.x, me.global_position.y, spot.z)
	await _frames(60)
	var seen := [0, 0, 0, 0]
	var still := 0
	for n: Node3D in _people:
		var d := cam.global_position.distance_to(n.global_position)
		if n.is_visible_in_tree() and cam.is_position_in_frustum(n.global_position + Vector3.UP):
			seen[0 if d < 12.0 else (1 if d < 25.0 else (2 if d < 50.0 else 3))] += 1
		if n is CharacterBody3D and n.velocity.length() < 0.05:
			still += 1
	var here := _people.filter(func(n: Node3D) -> bool: return n.is_visible_in_tree() and Vector2(n.global_position.x, n.global_position.z).distance_to(at) < 30.0)
	print("CROWD %d people within 30 m of %s, on any side" % [here.size(), at])
	print("CROWD %d people, %d standing still; in the picture %d nearer than 12 m, %d than 25, %d than 50, %d farther" % [_people.size(), still, seen[0], seen[1], seen[2], seen[3]])
	# not process_mode: taking bodies in and out of physics costs more than they do
	var busy := []
	for n: Node in _people:
		for c: Node in [n] + n.find_children("*", "", true, false):
			if c.get_script() and (c.has_method("_process") or c.has_method("_physics_process")):
				busy.append([c, c.is_processing(), c.is_physics_processing()])
	var all := func(on: bool) -> void:
		for e: Array in busy:
			if is_instance_valid(e[0]):
				e[0].set_process(on and e[1])
				e[0].set_physics_process(on and e[2])
	if town != "":
		var sum := 0.0
		for i in 4:
			cam.global_transform = Transform3D(Basis(Vector3.UP, i * PI / 2.0), from.origin)
			await _frames(60)
			for e: Array in busy:      # resting depends on where you look
				e[1] = e[0].is_processing()
				e[2] = e[0].is_physics_processing()
			var one := await _worth(all)
			print("CROWD   looking %3d degrees round  %5.2f ms" % [i * 90, one])
			sum += one
		print("CROWD everything they do %5.2f ms a frame" % (sum / 4.0))
	else:
		print("CROWD everything they do %5.2f ms a frame" % await _worth(all))
	if "--kinds" in OS.get_cmdline_user_args():
		var kinds := {}
		for n: Node in _people:
			for c: Node in [n] + n.find_children("*", "", true, false):
				var k: String = c.get_script().resource_path.get_file() if c.get_script() else c.get_class()
				if c.is_processing() or c.is_physics_processing() or c is Skeleton3D or c is SkeletonModifier3D:
					if not kinds.has(k):
						kinds[k] = []
					kinds[k].append([c, c.is_processing(), c.is_physics_processing()])
		var rows := []
		for k: String in kinds:
			for part: String in ["frame", "tick"]:
				var some: Array = kinds[k].filter(func(e: Array) -> bool: return e[1 if part == "frame" else 2])
				if some.is_empty():
					continue
				rows.append([await _worth(func(on: bool) -> void:
					for e: Array in some:
						if is_instance_valid(e[0]):
							if part == "frame":
								e[0].set_process(on)
							else:
								e[0].set_physics_process(on)), k, part, some.size()])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for r: Array in rows:
			print("CROWD   %-26s %-5s x%-4d %5.2f ms" % [r[1], r[2], r[3], r[0]])
	OS.kill(OS.get_process_id())


## A new hero, through the Wall and into the middle of that town, until everybody is there.
func _go_beyond(town: String) -> void:
	SaveGame.new_game("metal", "male", "T")
	var journey := root.get_node("Journey")
	journey.reset_for_new_game()
	journey.finish_intro()
	PlayerData.started = false
	PlayerData.ensure_started()
	load("res://scripts/beyond/beyond_travel.gd").pending_spawn = &"glasswind_steppe"
	load("res://scripts/ui/loading/loading_screen.gd").go(self, "res://scenes/beyond/beyond.tscn", {})
	while not (current_scene and current_scene.get("ready_to_play") and not root.get_node("Loading").get("busy")):
		await process_frame
	var o: Vector3 = load("res://scripts/beyond/towns/beyond_towns.gd").frame(town).origin
	current_scene.player.global_position = Vector3(o.x, current_scene.gen.height_at(o.x, o.z) + 1.0, o.z)
	await _frames(3600)


## What a frame saves with this off: many short turns on and off, so a slow
## moment of the machine hits both alike.
func _worth(switch: Callable) -> float:
	var with := []
	var without := []
	for turn in 24:
		for on: bool in [true, false]:
			switch.call(on)
			await _frames(3)
			for i in 24:
				var t := Time.get_ticks_usec()
				await process_frame
				(with if on else without).append((Time.get_ticks_usec() - t) / 1000.0)
	switch.call(true)
	return _mean(with) - _mean(without)


## The mean without the slowest tenth (other programs, world events).
func _mean(a: Array) -> float:
	a.sort()
	var n := int(a.size() * 0.9)
	var sum := 0.0
	for i in n:
		sum += a[i]
	return sum / n


func _frames(n: int) -> void:
	for i in n:
		await process_frame
