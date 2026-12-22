extends SceneTree
## What each town beyond costs, without the land round it: from far off, at the
## gate and inside it with its people, by day and by night.
##   draws and triangles (camera / shadows), and what each kind of piece takes:
##     xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/town_perf.gd -- candlewake
##   script and physics time of a frame, no pictures:
##     godot --headless --path . --script res://tests/town_perf.gd -- candlewake

const PLAYER := preload("res://scenes/characters/player.tscn")


class World extends Node3D:
	var ready_to_play := true
	var player: Adventurer
	func _flash(_t: String) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cards := DisplayServer.get_name() != "headless"
	root.mesh_lod_threshold = root.size.y / 1080.0       # the levels of detail of a 1080p picture, however small this one is
	WorldTime.frozen = true
	WorldTime.set_time(3, 12.0)
	var w := World.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/lighting/env_beyond_day.tres")
	w.add_child(env)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.directional_shadow_max_distance = 300.0
	w.add_child(sun)
	w.player = PLAYER.instantiate()
	w.add_child(w.player)
	w.player.process_mode = Node.PROCESS_MODE_DISABLED
	w.player.visible = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 4000.0
	w.add_child(cam)
	Adventurer.water_level = 0.0
	SaveGame.extra = {}
	root.disable_3d = true
	var life := BeyondTownLife.attach(w)
	for id: String in BeyondTowns.TOWNS:
		if not id in OS.get_cmdline_user_args():
			continue
		var f := BeyondTowns.frame(id)
		var ground := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(400, 1, 400)
		cs.shape = box
		ground.add_child(cs)
		w.add_child(ground)
		ground.global_position = f.origin - Vector3(0, 0.5 if id != "stillreed" else 5.0, 0)
		w.player.global_position = f.origin + Vector3(0, 1, 0)
		var jobs := 0
		var since := Time.get_ticks_msec()
		while Time.get_ticks_msec() - since < 60000:
			await process_frame
			if life._workers.has(id) and life._workers[id].size() > 0:
				jobs = life._workers[id].filter(func(a: Variant) -> bool: return a != null).size()
				if jobs == life._workers[id].size() and life._walkers[id].size() >= TownFolk.WALKERS[id].n:
					break
		print("TOWN ", id, "  at work ", jobs, "  walking ", life._walkers[id].size())
		cam.current = true
		for hour: float in ([12.0, 22.0] if cards else [12.0]):
			WorldTime.set_time(3, hour)
			for at: Array in [["900 m", Vector3(0, 30, 900), 0], ["400 m", Vector3(0, 12, 400), 0], ["150 m", Vector3(0, 6, 150), 0], ["gate", Vector3(0, 1.8, -52), 1], ["middle", Vector3(12, 2.2, -16), 1], ["other way", Vector3(-12, 2.2, 14), 1]]:
				cam.global_position = f * (at[1] as Vector3)
				if not cards and at[0] in ["400 m", "gate", "other way"]:
					continue
				cam.look_at(f.origin + Vector3(0, 3, 0))
				# the player stays in town, so that its people do not go to bed between views
				if cards:
					root.disable_3d = false
					for i in 30:
						await process_frame
					_count("%s %02dh %-10s" % [id, hour, at[0]], life, id, "all")
					if at[0] in ["150 m", "middle"]:
						for part: String in ["people", "shade", "far", "near", "in", "floor", "rest"]:
							var hid := _part(life, id, part)
							for n: Node3D in hid:
								n.visible = false
							for i in 3:
								await process_frame
							_count("     without %-8s" % part, life, id, part)
							for n: Node3D in hid:
								n.visible = true
					root.disable_3d = true
				else:
					for i in 60:
						await process_frame
					await _time("%s %s" % [id, at[0]])
					if at[0] == "middle":
						var folk := _part(life, id, "people")
						life.set_process(false)
						await _time("     nobody thinks (BeyondTownLife stopped)")
						for n: Node3D in folk:
							n.process_mode = Node.PROCESS_MODE_DISABLED
						await _time("     nobody there")
						life.set_process(true)
						for n: Node3D in folk:
							n.process_mode = Node.PROCESS_MODE_INHERIT
						(life.bodies[id] as Node).process_mode = Node.PROCESS_MODE_DISABLED
						await _time("     the town itself stopped")
						(life.bodies[id] as Node).process_mode = Node.PROCESS_MODE_INHERIT
		ground.queue_free()
	OS.kill(OS.get_process_id())


func _part(life: BeyondTownLife, id: String, part: String) -> Array:
	if part == "people":
		return (life._named[id] + life._walkers[id].values() + life._workers[id]).filter(func(a: Variant) -> bool: return is_instance_valid(a) and a.visible)
	var out := []
	for m: MeshInstance3D in life.bodies[id].find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name)
		var what := "rest"
		if m.get_parent() == life.bodies[id].model:
			what = "shade" if m.has_meta("shade") else "floor" if n.contains("_floor") else "near" if n.contains("_near") else "in" if n.contains("_in") else "far" if n.contains("_far") else "rest"
		if what == part and m.visible:
			out.append(m)
	return out


func _count(label: String, _life: Node, _id: String, _part_: String) -> void:
	var v := root.get_viewport_rid()
	var n := func(type: int, what: int) -> int: return RenderingServer.viewport_get_render_info(v, type, what)
	print("PERF %-36s camera %4d draws %5.2f M   shadows %4d draws %5.2f M" % [label,
		n.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), n.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6,
		n.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), n.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6])


func _time(label: String) -> void:
	var t0 := Time.get_ticks_usec()
	var pr := 0.0
	var ph := 0.0
	var worst := 0.0
	var last := t0
	for i in 200:
		await process_frame
		pr += Performance.get_monitor(Performance.TIME_PROCESS)
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	print("TIME %-48s frame %5.2f ms   scripts %5.2f   physics step %5.2f   worst %5.1f" % [label, (last - t0) / 200000.0, pr * 5.0, ph * 5.0, worst])
