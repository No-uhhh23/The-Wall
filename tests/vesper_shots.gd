extends SceneTree
## Vesper as the story shows them, on an empty stage in the light players see:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --resolution 900x900 --script res://tests/vesper_shots.gd -- --out=/tmp/vesper [--hour=12] [--film] [--claim]
## front, three quarters, side, back, face, 10 m and 30 m; --film: eight moments of leaving; --walk: eight of walking, from the side; --claim: as the
## fighter on the pass, with --swing eight moments of two blows; --only=face,neck: just those. Says how long the longest piece of building them took.

var opt := {"out": "/tmp/vesper", "hour": "12"}
var world: Node3D
var cam := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _shot(what: String, from: Vector3, at: Vector3, fov := 40.0) -> void:
	if opt.has("only") and not what in opt.only.split(","):
		return
	cam.fov = fov
	cam.look_at_from_position(from, at)
	for i in 30:
		await process_frame
	_save(what)


func _save(what: String) -> void:
	for c: Node in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	for i in 2:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [opt.out, opt.hour, what], 0.92)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, float(opt.hour))
	WorldTime.frozen = true
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	world.add_child(ground)
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	mi.mesh.size = Vector2(300, 300)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.36, 0.38, 0.33)
	mi.material_override = mt
	world.add_child(mi)
	world.add_child(cam)
	cam.current = true
	var watch := Node3D.new()
	world.add_child(watch)
	watch.position = Vector3(0.5, 0, -4)
	var v: Adventurer
	var worst := 0.0
	if opt.has("claim"):
		v = Lanternbound.spawn(world, Vector3.ZERO, null, Callable(), 6, true)
		v.get_node("NpcBrain").process_mode = Node.PROCESS_MODE_DISABLED
	else:
		v = Vesper.make(world, Vector3.ZERO, watch)
	for i in 240:
		var t := Time.get_ticks_usec()
		await process_frame
		if i > 1:
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		if v.visible:
			break
	print("PASS  longest frame while they are built %.1f ms, longest piece %.1f ms" % [worst, v.look.longest_step])
	for i in 60:
		await physics_frame
	var y := v.global_position.y
	if opt.has("swing"):
		var hands: Node = v.get_node("Combatant")
		v.get_node("NpcCombatBrain").process_mode = Node.PROCESS_MODE_DISABLED
		for i in 8:
			if i % 4 == 0:
				hands._start_attack(i == 4)
			for k in 8:
				await physics_frame
			var side := -1.0 if i % 2 else 1.0
			cam.fov = 45.0
			cam.look_at_from_position(v.global_position + Vector3(side * 1.3, 1.8, 1.0 if i < 4 else -1.1), v.global_position + Vector3(0, 1.35, 0))
			await process_frame
			_save("swing%d" % i)
	elif opt.has("walk"):
		v.get_node("GuideBrain").process_mode = Node.PROCESS_MODE_DISABLED
		for i in 8:
			for k in 9:
				v.rotation.y = 0.0
				v.move_intent = Vector3(0, 0, -1)
				await physics_frame
			cam.fov = 40.0
			cam.look_at_from_position(v.global_position + Vector3(-3.4, 1.3, -0.3), v.global_position + Vector3(0, 0.95, 0))
			_save("walk%d" % i)
			cam.look_at_from_position(v.global_position + Vector3(-1.1 if i % 2 else 1.1, 1.75, 0.5), v.global_position + Vector3(0, 1.42, -0.25))
			await process_frame
			_save("walkneck%d" % i)
	elif opt.has("film"):
		cam.fov = 45.0
		cam.look_at_from_position(Vector3(1.6, 1.7, -4.6), Vector3(0, 1.0, 0))
		Vesper.leave(v)
		for i in 8:
			for k in 5:
				await process_frame
			_save("film%d" % i)
	else:
		await _shot("front", Vector3(0, 1.35, -3.4), Vector3(0, 0.95 + y, 0))
		await _shot("three", Vector3(2.0, 1.5, -2.7), Vector3(0, 0.95 + y, 0))
		await _shot("side", Vector3(-3.3, 1.2, 0.2), Vector3(0, 0.95 + y, 0))
		await _shot("back", Vector3(1.0, 1.6, 3.3), Vector3(0, 0.95 + y, 0))
		await _shot("face", Vector3(0.10, 1.55, -1.15), Vector3(0, 1.52 + y, 0))
		await _shot("face_side", Vector3(-0.95, 1.5, -0.75), Vector3(0, 1.5 + y, 0))
		await _shot("face_other", Vector3(0.95, 1.5, -0.75), Vector3(0, 1.5 + y, 0))
		await _shot("face_34", Vector3(-0.62, 1.52, -1.0), Vector3(0, 1.5 + y, 0))
		await _shot("face_34b", Vector3(0.62, 1.52, -1.0), Vector3(0, 1.5 + y, 0))
		await _shot("neck", Vector3(-0.8, 1.6, 0.8), Vector3(0, 1.45 + y, 0))
		await _shot("far10", Vector3(3, 1.7, -9.5), Vector3(0, 1.0, 0), 65.0)
		await _shot("far30", Vector3(6, 2.2, -29.4), Vector3(0, 1.4, 0), 65.0)
	OS.kill(OS.get_process_id())
