extends SceneTree
## The outpost, the Wall and the view off the cliff from far away, in the renderer players use,
## on a machine without a graphics card: no people, no player, no menus. Colours, haze and storm
## are only right here (opengl3 mixes them differently).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy \
##     --path . --script res://tests/town_far_shots.gd -- --out=/tmp/far [--size=960x540] [--serve=DIR] [--climb] name:x,z,up,yaw,pitch,hour ...
## yaw 0 looks north at the Wall, 180 out over the cliff. up = metres over the ground there (over y 0 if it starts with =).
## --serve=DIR stays open: write more views (one a line) to DIR/views.txt, DIR/done appears after them, DIR/quit ends it.
## --land leaves the town, the wood and the caves out: the land on both sides, the Wall and the view, up in seconds.
## Shaders named in DIR/views.txt as "shader=res://..." are read again from disk first.

var cam: Camera3D
var folk: ReachFolk            # --land: the people of the long ground
var out := "/tmp/far"
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var views: Array[String] = []
	var serve := ""
	CharacterLook.all_awake = true      # people off screen rest unposed
	root.size = Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--serve="): serve = a.substr(8)
		elif a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		elif a.begins_with("--ship="): SaveGame.extra["reach"] = {"ship": int(a.substr(7)), "paid": 0, "crowns": []}
		elif not a.begins_with("--"): views.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	WorldTime.set_time(2, 12.0)
	# main.tscn without what lives in it
	var full: Node = load("res://scenes/main.tscn").instantiate()
	world = Node3D.new()
	world.name = "Main"
	for n: String in ["WorldEnvironment", "Sun", "Vista", "Outpost"]:
		var c := full.get_node(n)
		c.owner = null
		full.remove_child(c)
		if n == "Outpost" and "--land" in OS.get_cmdline_user_args():
			c.free()
			c = Node3D.new()
			c.name = "Outpost"
		world.add_child(c)
	full.free()
	(world.get_node("WorldEnvironment") as WorldEnvironment).environment = ArtStyle.environment("outpost_day")
	var rig: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()      # as main.gd _apply_art_style
	var sun: DirectionalLight3D = world.get_node("Sun")
	for prop in ["light_color", "light_energy", "light_angular_distance", "shadow_bias", "shadow_normal_bias", "shadow_blur", "directional_shadow_mode",
			"directional_shadow_split_1", "directional_shadow_split_2", "directional_shadow_split_3", "directional_shadow_blend_splits"]:
		sun.set(prop, rig.get(prop))
	rig.free()
	sun.directional_shadow_max_distance = 200.0
	root.add_child(world)
	current_scene = world
	var dn := DayNight.attach(world)
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.far = 6000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	if "--land" in OS.get_cmdline_user_args():
		var bare := world.get_node("Outpost")
		var it := Reach.new()
		bare.add_child(it)
		var w := TheWall.new()
		w.carved_foot = true
		w.winged = true
		w.fissure_x = 0.0
		w.fissure_hw0 = WallCavern.HW0
		w.fissure_top = WallCavern.TOP
		w.position = Vector3(0, Rise.H, -300)
		bare.add_child(w)
		await it.build()
		folk = ReachFolk.new()
		folk.player = cam
		it.add_child(folk)
	else:
		var town: OutpostBuilder = world.get_node("Outpost")
		while not town.is_built:
			await process_frame
	var vista: CliffVista = world.get_node("Vista")
	while not vista.is_built() or (vista.front and not vista.front.is_ready):
		await process_frame
	var wall: TheWall = root.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is TheWall)[0]
	wall.finish_now()
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if "--climb" in OS.get_cmdline_user_args():
		var trail := ClimbTrail.new()
		trail.vista = vista
		world.add_child(trail)
		if not trail.is_built:
			await trail.built
		print("FAR climb: start %s, top %s, warden (%.0f, %.0f)" % [trail.start_point, trail.top_point, trail.statue_x, trail.statue_base])
	print("FAR ready %d s" % (Time.get_ticks_msec() / 1000))
	for v in views:
		await _shoot(v, dn, wall, vista)
	while serve != "" and not FileAccess.file_exists(serve + "/quit"):
		await create_timer(0.3).timeout
		var f := serve + "/views.txt"
		if FileAccess.file_exists(f):
			var lines := FileAccess.get_file_as_string(f).split("\n", false)
			DirAccess.remove_absolute(f)
			for l in lines:
				if l.begins_with("shader="):
					var path := l.substr(7)
					(load(path) as Shader).code = FileAccess.get_file_as_string(path)
				else:
					await _shoot(l, dn, wall, vista)
			FileAccess.open(serve + "/done", FileAccess.WRITE).store_string("ok")
	OS.kill(OS.get_process_id())


func _shoot(v: String, dn: Node, wall: TheWall, vista: CliffVista) -> void:
	var up: String = v.get_slice(":", 1).get_slice(",", 2)
	var n := v.get_slice(":", 1).replace("=", "").split_floats(",")
	cam.global_position = Vector3(n[0], n[2] + 30.0, n[1])
	var reach: Reach = root.find_children("Reach", "", true, false)[0]
	for i in 3000:      # the land beyond the town is built as someone comes near
		await create_timer(0.02).timeout
		if i > 40 and reach.near.stands(Vector2(n[0], n[1]), 1500.0) and not reach._cells.values().has(null):
			break
	var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(n[0], 120, n[1]), Vector3(n[0], -50, n[1])))
	cam.global_position = Vector3(n[0], n[2] + (0.0 if up.begins_with("=") or not hit else hit.position.y), n[1])
	cam.rotation_degrees = Vector3(n[4], n[3], 0)
	cam.make_current()
	WorldTime.set_time(2, n[5])
	dn.update_now()
	for i in 900 if folk else 0:      # everybody who belongs here
		await create_timer(0.02).timeout
		folk.settle()
		if not folk.making and folk.missing() == 0:
			break
	for i in 70 if folk else 0:       # and time to bend to their work
		await create_timer(0.02).timeout
	for i in 4:
		await process_frame
	wall.sync_with_scene()
	vista._sync_with_scene()
	var t := Time.get_ticks_msec()
	root.disable_3d = false
	for i in 12:         # the sky's light takes a few frames
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.offset = Vector2(9999, 0)          # (the clock shows itself again if hidden)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v.get_slice(":", 0)], 0.92)
	root.disable_3d = true
	print("FAR %s  %d draws  %.1fM tris  %d s" % [v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, (Time.get_ticks_msec() - t) / 1000])
