extends SceneTree
## The land below the cliff as a spyglass shows it, on a stand-in plateau (fast,
## no town). Bearings: + = the player's right.
##   godot --path . --resolution 1280x720 --script res://tests/vista_zoom_shots.gd -- --out=/tmp/v
##     [--views=name:bearing:pitch:fov,...] [--hour=day|dusk] [--nocache] [--sights] [--lod=1] [--parts] [--hide=CloudSea,ValleyMist]
## --lod: 1 at 1920 wide is what a 4K screen at half scale draws. The hole behind the edge is where the town stands.
## fov 70 = the bare eye, no lens extras.

const VIEWS := "eye:0:-14:70,ice:-62:-13:12,vale:-26:-22:14,vale_near:-20:-34:12,magic:18:-20:14,magic_far:14:-12:12,dry:62:-17:13,clouds:-5:-15:20"
var args := {"out": "/tmp/v", "views": VIEWS, "hour": "day"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(args.out)
	var w := Node3D.new()
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_outpost_day.tres")
	w.add_child(we)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.basis = Basis.looking_at(Vector3(0.55, -0.5, 0.67).normalized())
	if args.hour == "dusk":
		we.environment.fog_light_color = Color(0.75, 0.42, 0.45)
		we.environment.sky.sky_material.set_shader_parameter("horizon_color", Color(0.72, 0.38, 0.45))
		sun.light_color = Color(1.0, 0.5, 0.3)
		sun.light_energy = 0.4
	w.add_child(sun)
	root.add_child(w)
	current_scene = w
	CliffVista.fine = not args.has("plain")
	var vista: CliffVista = load("res://scenes/vista/cliff_vista.tscn").instantiate()
	vista.position = Vector3(0, 0, 40)
	vista.name = "Vista"
	vista.use_cache = not args.has("nocache")
	w.add_child(vista)
	var cam := Camera3D.new()
	cam.far = 30000.0
	w.add_child(cam)
	cam.position = Vector3(0, 1.6, 42)
	cam.make_current()
	var t0 := Time.get_ticks_msec()
	root.disable_3d = true
	root.mesh_lod_threshold = float(args.get("lod", "1"))      # 0 = everything at its finest
	while not vista.is_built():
		await process_frame
	print("BUILT ", Time.get_ticks_msec() - t0, " ms")
	while vista.front and not vista.front.is_ready:
		await process_frame
	print("FRONT ", Time.get_ticks_msec() - t0, " ms")
	root.disable_3d = false
	t0 = Time.get_ticks_msec()
	vista.set_lens(true)
	if vista.front:
		print("LENS ", Time.get_ticks_msec() - t0, " ms, trees ", vista.front._lens.find_children("Trees*", "", true, false).map(func(t): return t.multimesh.instance_count))
	if args.has("parts"):      # what each part costs in the first view
		var q: PackedStringArray = args.views.split(",")[0].split(":")
		cam.fov = float(q[3])
		vista.set_lens(cam.fov < 50.0)
		cam.rotation = Vector3(deg_to_rad(float(q[2])), PI - deg_to_rad(float(q[1])), 0)
		for n: Node in [null] + vista.get_children() + w.get_children():
			if n and not n is Node3D or n == cam or n == vista:
				continue
			if n:
				n.visible = false
			for i in 3:
				await process_frame
			print("PART without ", n.name if n else &"nothing", "  ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " tris, ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " draws")
			if n:
				n.visible = true
	for n: String in str(args.get("hide", "")).split(",", false):
		vista.find_child(n, true, false).visible = false
	var list: Array = Array(args.views.split(",", false))
	if args.has("sights"):
		list = []
		for s: Dictionary in vista.front.sights():
			var d: Vector3 = s.at - cam.position
			print("SIGHT ", s.name, " ", s.at, " at ", d.length())
			list.append("sight%d:%f:%f:%s" % [list.size(), -rad_to_deg(atan2(d.x, d.z)), rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())), "3" if args.sights == "1" else args.sights])
	for v: String in list:
		var p := v.split(":")
		cam.fov = float(p[3])
		vista.set_lens(cam.fov < 50.0)
		cam.rotation = Vector3(deg_to_rad(float(p[2])), PI - deg_to_rad(float(p[1])), 0)
		if args.has("steps"):      # cost against looks
			vista._clouds[0].set_shader_parameter("steps", int(args.steps))
		var t1 := Time.get_ticks_msec()
		for i in 3:
			await process_frame
		print("FRAMES %d ms each" % ((Time.get_ticks_msec() - t1) / 3))
		var n := int(args.get("avg", "1"))      # --avg=8: about what FSR 2 makes of the grain
		vista.grain_moves = n > 1
		for i in n:
			if n > 1:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s%s.png" % [args.out, p[0], "" if n == 1 else "~%d" % i])
		print("SHOT ", p[0], "  ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, "M tris")
	if args.has("spyglass"):      # the thing itself, and what it looks like to look through it
		var floor_box := CSGBox3D.new()
		floor_box.size = Vector3(5, 0.1, 5)
		floor_box.position = Vector3(3, -0.05, 38.75)
		w.add_child(floor_box)
		var spy: GDScript = load("res://scripts/outpost/spyglass.gd")   # (needs the autoloads, so not by name)
		load("res://scripts/outpost/town/town_details.gd").spyglass_spot(w, Transform3D(Basis(), Vector3(3, 0, 38.75)), "lookout")
		spy.register(null, self)
		var s: Node = w.find_child("Spyglass", true, false)
		vista.visible = false
		cam.fov = 40.0
		for v: Array in [["model_side", Vector3(4.9, 1.7, 38.2), 1.0], ["model_back", Vector3(2.3, 1.75, 37.4), 1.25]]:
			if args.has("nomodel"):
				break
			cam.look_at_from_position(v[1], Vector3(3, v[2], 38.8))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [args.out, v[0]])
		vista.visible = true
		root.disable_3d = true
		s.look()
		while s._lens == null or not s._lens.visible:
			await process_frame
		s._yaw = float(args.get("yaw", "-24"))
		s._pitch = float(args.get("pitch", "-20"))
		s._zoom = float(args.get("zoom", "4"))
		s._zoom_want = s._zoom
		GameSettings.set_value("camera_shake", false)      # hold still for --avg
		s._shade.visible = false
		var m: ShaderMaterial = s._lens.material
		if args.has("mid"):          # halfway through opening, and out of focus
			s.set_process(false)
			m.set_shader_parameter("blur", float(args.mid))
			m.set_shader_parameter("iris", 0.55)
		root.disable_3d = false
		for i in 2:
			await process_frame
		var shots := int(args.get("avg", "1"))
		for i in shots:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/lens%s.png" % [args.out, "~%d" % i if shots > 1 else ""])
		print("SHOT lens")
	OS.kill(OS.get_process_id())
