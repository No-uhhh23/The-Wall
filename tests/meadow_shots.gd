extends SceneTree
## The town's land with its trees, grass, paving, wild flowers and loose stones, without houses, people or places: the renderer
## players use can draw that in the cloud (the whole town takes too much memory). About two minutes, then 10 s a picture.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/meadow_shots.gd -- --out=/tmp/meadow [--hour=11] [--v=name,x,z,up,yaw,pitch ...] [--bare=1: without the meadow]

const VIEWS := ["lawn,-36,8,1.8,40,-16", "south,30,14,1.8,-60,-14", "west,-120,-60,1.8,120,-14", "east,120,-90,1.8,-30,-14", "down,-60,-20,4.5,0,-50", "north,40,-140,1.8,10,-14"]


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var out := "/tmp/meadow"
	var hour := 11.0
	var views := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--hour="): hour = float(a.substr(7))
		if a.begins_with("--v="): views.append(a.substr(4))
	if views.is_empty():
		views = VIEWS
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	root.disable_3d = true
	var world := Node3D.new()
	world.name = "Outpost"
	root.add_child(world)
	current_scene = world
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("outpost_day")
	we.environment.ssao_enabled = false
	world.add_child(we)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(world)
	var town := TownBuilder.new()
	town.name = "Town"
	town.ground = TownGround.new(town.town_seed)
	town._rng.seed = town.town_seed
	town.anim = TownAnim.new()
	town.add_child(town.anim)
	var specs: Array = await town._plan()
	await town._stamp_all(specs)
	town.ground.finish()
	town.ground.level_plots()
	world.add_child(town)
	await town._build_ground()
	town._plants = []
	await town._build_nature()
	await town._grow_plants()
	await town.Cobbles.lay(town, town.ground)
	var meadow: GDScript = load("res://scripts/outpost/town/places/meadow.gd") if ResourceLoader.exists("res://scripts/outpost/town/places/meadow.gd") else null
	if meadow and not "--bare=1" in OS.get_cmdline_user_args():
		var t0 := Time.get_ticks_msec()
		await meadow.lay(town, meadow.begin(town))
		print("MEADOW laid in %d ms, %d parts" % [Time.get_ticks_msec() - t0, town.get_node("Meadow").get_child_count()])
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 70.0
	world.add_child(cam)
	cam.make_current()
	for v: String in views:
		var s := v.split(",")
		WorldTime.set_time(5, hour)
		cam.position = Vector3(float(s[1]), town._gy(float(s[1]), float(s[2])) + float(s[3]), float(s[2]))
		cam.rotation_degrees = Vector3(float(s[5]), float(s[4]), 0)
		root.disable_3d = false
		for i in 12:
			await process_frame
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		await process_frame
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s[0]], 0.92)
		print("MEADOW %s  %d draws  %d triangles" % [s[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		root.disable_3d = true
	OS.kill(OS.get_process_id())
