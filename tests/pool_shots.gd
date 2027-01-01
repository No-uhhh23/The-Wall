extends SceneTree
## Someone wading through the first hall's pool, and the pool left to itself a moment later.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##   --resolution 1280x720 --path . --script res://tests/pool_shots.gd -- <dir>


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	WorldTime.frozen = true
	WorldTime.set_time(2, 11.0)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var body := StaticBody3D.new()
	world.add_child(body)
	var cave := CaveModel.new()
	world.add_child(cave)
	await cave.build(body, [])
	var water: Node3D = preload("res://scripts/water/water_world.gd").attach(world, [cave])
	print("pools ", water.pools)
	water.event.connect(func(k: StringName, _b: Node3D, _at: Vector3, s: float) -> void: print("  ", k, " %.2f" % s))
	var q: Array = JSON.parse_string(FileAccess.get_file_as_string("res://models/cave/cave.json")).pools[0].p
	var mid := Vector3(q[0], float(q[4]) + 0.10, q[1])
	var who := Node3D.new()
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.75
	mi.mesh = cap
	mi.position.y = 0.87
	who.add_child(mi)
	var pc := Node.new()
	pc.name = "PlayerController"
	who.add_child(pc)
	who.add_to_group("players")
	world.add_child(who)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.near = 0.05
	world.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(mid + Vector3(-5.5, 3.6, 5.0), mid + Vector3(0.4, 0, -0.2))
	for f in 330:
		await physics_frame
		var a := f * 0.026
		who.position = mid + (Vector3(cos(a) * 3.0, -0.5, sin(a) * 1.9) if f < 200 else Vector3(0, -9, 0))
		if f in [100, 180, 215, 329]:
			await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/pool_%d.jpg" % [out, f], 0.9)
	OS.kill(OS.get_process_id())
