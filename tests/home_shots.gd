extends SceneTree
## The homes of the round land (RimHomes) by themselves, one sheet each: front, back, close, and at dusk.
##   godot --rendering-driver vulkan --resolution 640x480 --script res://tests/home_shots.gd -- --out=DIR [--who=lynx_den,owl_roost]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/homes"
	var who: Array = RimHomes.KINDS.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--who="):
			who = a.trim_prefix("--who=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var w := Node3D.new()
	root.add_child(w)
	current_scene = w
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	w.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 215, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.86, 1)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	we.environment = e
	w.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 45
	w.add_child(cam)
	cam.make_current()
	var soil := {"tusk_ring": "dfe6f0", "lynx_den": "dfe6f0", "owl_roost": "dfe6f0", "skua_ledge": "3d4046", "false_beacon": "3d4046", "tide_heap": "6b6455",
		"scarab_mound": "b0653a", "cobra_nest": "b0653a", "raider_camp": "b0653a", "quill_wallow": "6f7a42", "horn_stone": "3a3636", "crawler_cone": "3a3636"}
	for id: String in who:
		var mesh: ArrayMesh = load(RimHomes.FILES % id)
		var home := RimHomes.piece(id, mesh)
		w.add_child(home)
		if mesh.has_meta("land"):      # its earth, in the colour of the land it goes to
			var own := MeshInstance3D.new()
			own.mesh = BeyondTerrain._mesh(mesh.get_meta("land"))
			own.scale = Vector3.ONE * float(RimHomes.KINDS[id].size)
			own.material_override = ArtStyle.toon(Color(soil.get(id, "5d6b3a")))
			home.add_child(own)
		ground.material_override = ArtStyle.toon(Color(soil.get(id, "5d6b3a")))
		var box := mesh.get_aabb()
		var far := maxf(box.size.x * 1.35, box.size.y * 1.75)
		var sheet := Image.create(1280, 960, false, Image.FORMAT_RGB8)
		for v in 4:
			var yaw: float = [0.45, PI + 0.6, -0.35, 0.2][v]
			var d: float = far * [1.0, 1.0, 0.55, 1.1][v]
			var mid := Vector3(0, box.size.y * [0.42, 0.42, 0.30, 0.42][v], 0)
			cam.position = mid + Vector3(-sin(yaw), 0.32, -cos(yaw)) * d
			cam.look_at(mid)
			var dusk := v == 3
			sun.light_energy = 0.06 if dusk else 0.95
			e.ambient_light_energy = 0.10 if dusk else 0.32
			e.background_color = Color(0.05, 0.07, 0.13) if dusk else Color(0.62, 0.72, 0.84)
			for h in home.get_children():
				if h is MobHalo:
					h.flare = 0.25 if dusk else 0.0
			for f in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 640, 480), Vector2i(640 * (v % 2), 480 * (v / 2)))
		sheet.save_jpg("%s/%s.jpg" % [out, id], 0.9)
		home.free()
	print("DONE")
	OS.kill(OS.get_process_id())
