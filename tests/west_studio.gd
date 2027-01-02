extends SceneTree
## One piece of the outpost's west side alone on a plain, in the light of the real outpost, a few seconds a picture (Vulkan):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/west_studio.gd -- --out=/tmp/w --size=1280x720 --what=stone:cairns name:ex,ey,ez:tx,ty,tz:hour[:fov] ...
## what: stone:<name> | home:<kind>:<seed> | crop:<name> | bed:<name> (a whole field)
## --sun=YAW,PITCH sets the sun by hand (degrees), for a look at relief.

const Steading := preload("res://scripts/outpost/reach/places/steading.gd")
const Crops := preload("res://scripts/outpost/reach/places/west_crops.gd")
const Carving := preload("res://scripts/polish/carving.gd")

const MID := Vector2(20, 20)      # the middle of a square: a house over a corner is cut in four


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/w"
	var what := "stone:cairns"
	var views: Array[String] = []
	var by_hand := Vector2.INF
	root.size = Vector2i(1280, 720)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		elif a.begins_with("--what="): what = a.substr(7)
		elif a.begins_with("--sun="): by_hand = Vector2(float(a.substr(6).get_slice(",", 0)), float(a.substr(6).get_slice(",", 1)))
		else: views.append(a)
	root.disable_3d = true
	root.msaa_3d = Viewport.MSAA_4X
	WorldTime.set_time(2, 12.0)
	var full: Node = load("res://scenes/main.tscn").instantiate()
	var world := Node3D.new()
	world.name = "Main"
	for n: String in ["WorldEnvironment", "Sun"]:
		var c := full.get_node(n)
		c.owner = null
		full.remove_child(c)
		world.add_child(c)
	full.free()
	(world.get_node("WorldEnvironment") as WorldEnvironment).environment = ArtStyle.environment("outpost_day")
	var rig: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	var sun: DirectionalLight3D = world.get_node("Sun")
	for prop in ["light_color", "light_energy", "light_angular_distance", "shadow_bias", "shadow_normal_bias", "shadow_blur", "directional_shadow_mode",
			"directional_shadow_split_1", "directional_shadow_split_2", "directional_shadow_split_3", "directional_shadow_blend_splits"]:
		sun.set(prop, rig.get(prop))
	rig.free()
	sun.directional_shadow_max_distance = 60.0
	root.add_child(world)
	current_scene = world
	var dn := DayNight.attach(world)
	var cam := Camera3D.new()
	cam.far = 3000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.30, 0.30, 0.13)
	gm.roughness = 1.0
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var hold := Node3D.new()
	world.add_child(hold)
	match what.get_slice(":", 0):
		"stone":
			Carving.old_stone(hold, Vector3.ZERO, 0.0, what.get_slice(":", 1))
		"home":
			var tm := TownMesh.new()
			tm.plants = []
			var level := func(_x: float, _z: float) -> float: return 0.0
			var t0 := Time.get_ticks_msec()
			Steading.draw(tm, level, MID, 0.0, what.get_slice(":", 1), int(what.get_slice(":", 2)))
			var sums := []
			for key: String in tm._surfaces:
				sums.append([tm._surfaces[key].v.size() / 3, key])
			sums.sort()
			sums.reverse()
			print("STUDIO tris ", sums.slice(0, 14), " in all ", sums.reduce(func(a: int, e: Array) -> int: return a + int(e[0]), 0), " in ", sums.size(), " surfaces")
			print("STUDIO drawn in %d ms" % (Time.get_ticks_msec() - t0))
			await tm.commit_in_squares_paced(hold, "home", 40.0, Reach.SEE, Reach.FINE)
			Steading.finish(hold, level, MID, 0.0, what.get_slice(":", 1), int(what.get_slice(":", 2)))
		"crop":      # one of each growth in a row, 1.4 m apart (a fourth part: the fineness)
			var made := Crops.growths(what.get_slice(":", 1))
			for g in made.size():
				var d := int(what.get_slice(":", 2)) if what.get_slice_count(":") > 2 else 0
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.use_custom_data = true
				mm.mesh = made[g][d]
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D(Basis(), Vector3((g - 2) * 1.4, 0, 0)))
				mm.set_instance_color(0, Color.WHITE)
				mm.set_instance_custom_data(0, Color(g * 0.19, g * 0.25, 0.5, 0.9))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				hold.add_child(mmi)
				print("STUDIO growth ", g, " tris ", [0, 1, 2].map(func(k: int) -> int: return made[g][k].surface_get_array_index_len(0) / 3))
		"bed":
			var plot := Crops.PLOTS[what.get_slice(":", 1)].duplicate() as Dictionary
			plot.merge({"at": Vector2.ZERO, "yaw": 0.0, "half": Vector2(6, 4.5), "seed": 3})
			var tm := TownMesh.new()
			var level := func(_x: float, _z: float) -> float: return 0.0
			Crops.bed(tm, level, plot)
			tm.commit(hold, "bed")
			var t0 := Time.get_ticks_msec()
			Crops.growths(plot.crop)
			print("STUDIO growths in %d ms" % (Time.get_ticks_msec() - t0))
			t0 = Time.get_ticks_msec()
			Crops.plant(hold, level, plot)
			print("STUDIO set out in %d ms" % (Time.get_ticks_msec() - t0))
	Reach.in_open(hold)
	if what.begins_with("home"):
		hold.position = -Vector3(MID.x, 0, MID.y)
	for v in views:
		var e := v.get_slice(":", 1).split_floats(",")
		var t := v.get_slice(":", 2).split_floats(",")
		WorldTime.set_time(2, float(v.get_slice(":", 3)))
		dn.update_now()
		if by_hand != Vector2.INF:
			sun.rotation_degrees = Vector3(by_hand.y, by_hand.x, 0)
		cam.fov = float(v.get_slice(":", 4)) if v.get_slice_count(":") > 4 else 60.0
		cam.position = Vector3(e[0], e[1], e[2])
		cam.look_at(Vector3(t[0], t[1], t[2]))
		root.disable_3d = false
		for i in 7:
			await process_frame
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.offset = Vector2(9999, 0)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v.get_slice(":", 0)], 0.92)
		root.disable_3d = true
		print("STUDIO %s  %d draws  %.2fM tris" % [v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])
	OS.kill(OS.get_process_id())
