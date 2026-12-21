extends SceneTree
## What a crowd of monsters costs. Needs a real graphics card and a window:
##   godot --path . --resolution 1920x1080 --script res://tests/mob_pack_perf.gd [-- --pack=24]
## Times an empty field, the crowd with the old bodies built from parts, and
## the crowd with the sculpted ones, five times over. Half a minute;
## --parts also times the new ones without LOD, shadows and outlines (a minute).

const KINDS: Array[StringName] = [&"rimefang_wolf", &"glassblade_mantis", &"shardling", &"thornback_boar", &"glassback_tortoise", &"crag_gryphon",
	&"revenant", &"revenant_shieldbearer", &"rimeclaw", &"mire_serpent", &"rotback_centipede", &"barkhide_treant"]

var _world: Node3D
var _pack: Array[MobRig] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var count := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pack="):
			count = int(a.substr(7))
	_world = Node3D.new()
	root.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_day")
	_world.add_child(env)
	_world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	ground.material_override = load("res://art/materials/ground_grass.tres")
	_world.add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 4.0, 11.0)
	cam.fov = 70.0
	_world.add_child(cam)
	cam.look_at(Vector3(0, 0.8, -4))
	cam.make_current()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _measure("warm-up")
	var all := {}
	var rounds := 5
	var kinds := ["empty", "old", "new"]
	if "--parts" in OS.get_cmdline_user_args():
		kinds.append_array(["new-full", "new-noshadow", "new-noline"])
	for i in rounds:
		for what: String in kinds:
			_fill(what, count)
			var m := await _measure(what)
			(all.get_or_add(what, []) as Array).append(m)
	# The best round of each: other programs can only add time.
	for what: String in all:
		var best := Vector3.INF
		for m: Vector3 in all[what]:
			best = best.min(m)
		printerr("BEST %-12s frame %.2f ms   GPU %.2f ms   render CPU %.2f ms" % [what, best.x, best.y, best.z])
	printerr("%s, %d monsters, %s" % [RenderingServer.get_video_adapter_name(), count, root.size])
	OS.kill(OS.get_process_id())


func _fill(what: String, count: int) -> void:
	for r in _pack:
		r.queue_free()
	_pack.clear()
	if what == "empty":
		return
	MobBody.enabled = what != "old"
	for i in count:
		var r := MobRig.new()
		r.setup(MobCatalog.get_def(KINDS[i % KINDS.size()]))
		_world.add_child(r)
		r.position = Vector3((i % 6 - 2.5) * 3.4, 0, 4.0 - (i / 6) * 4.5)
		r.rotation.y = PI + (i % 5 - 2) * 0.4
		_pack.append(r)
		if what.begins_with("new-"):
			var mi: MeshInstance3D = r.sculpt.get_node("Mesh")
			match what:
				"new-full":
					mi.lod_bias = 1.0
				"new-noshadow":
					r.sculpt.get_node("Shade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"new-noline":
					for k in mi.mesh.get_surface_count():
						mi.get_surface_override_material(k).next_pass = null


func _measure(what: String) -> Vector3:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 900:      # shaders and shadows settle
		await process_frame
	var gpu := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var all := PackedFloat32Array()
	var t0 := Time.get_ticks_usec()
	var last := t0
	while last - t0 < 1000000:
		for r in _pack:
			r.move_speed = 3.0
		await process_frame
		var now := Time.get_ticks_usec()
		all.append((now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
	var m := Vector3(_middle(all), _middle(gpu), _middle(cpu))
	printerr("%-12s frame %.2f  GPU %.2f  render CPU %.2f  draws %d  triangles %d" % [what, m.x, m.y, m.z,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	return m


func _middle(a: PackedFloat32Array) -> float:
	a.sort()
	return a[a.size() / 2]
