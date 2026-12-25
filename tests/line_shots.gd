extends SceneTree
## What is said in passing, on snow, grass and at night, at three interface sizes: pictures, and how far the
## letters stand out from the brightest spot behind them (4.5 to 1 is the least).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan \
##     --audio-driver Dummy --resolution 1152x648 --path . --script res://tests/line_shots.gd -- --out=/tmp/line

const LINES := [["", "A child's drawing of somebody with very long legs. On the back: \"so you can run\"."],
	["", "Somebody carried this a long way, and set it down just here. The straps are cut, not worn. Whoever did it was in a hurry, and never came back for the rest."],
	["Odric", "Mind the edge."]]
var out := "/tmp/line"
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	Controls.apply()
	SaveGame.new_game("metal", "male")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	world.add_child(env)
	var sun: Node = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(300, 300)
	world.add_child(ground)
	var floor_ := StaticBody3D.new()
	floor_.add_child(CollisionShape3D.new())
	(floor_.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	world.add_child(floor_)
	var p: Node3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	RenderingServer.render_loop_enabled = false
	await _wait(80)
	var it: Notices = Notices._it
	for kind: Array in [["snow", Color(0.93, 0.95, 1.0), "outpost_day"], ["grass", Color(0.36, 0.42, 0.22), "outpost_day"], ["night", Color(0.36, 0.42, 0.22), "outpost_night"]]:
		ground.material_override = ArtStyle.toon(kind[1])
		env.environment = ArtStyle.environment(kind[2] if ResourceLoader.exists("res://art/lighting/%s.tres" % kind[2]) or kind[2] == "outpost_day" else "outpost_day")
		for n in sun.find_children("*", "Light3D", true, false):
			(n as Light3D).visible = kind[0] != "night"
		for size: float in [0.8, 1.0, 1.5]:
			root.content_scale_factor = size
			for i in LINES.size():
				if i > 0 and kind[0] != "snow":
					continue
				Notices.ask(it, "interact" if i == 2 else "", "Sit with Tam" if i == 2 else "", 1)
				Notices.say(LINES[i][0], LINES[i][1])
				var t0 := Time.get_ticks_msec()
				while Time.get_ticks_msec() - t0 < 2500 and it._speech.modulate.a < 0.99:
					await process_frame
				var words := _picture()
				words.save_jpg("%s/%s_%.1f_%d.jpg" % [out, kind[0], size, i], 0.92)
				it._said.self_modulate.a = 0.0
				await _wait(2)
				var bare := _picture()
				it._said.self_modulate.a = 1.0
				var r: Rect2 = it._said.get_global_rect()
				var px := Rect2i(root.get_final_transform() * r).intersection(Rect2i(Vector2i.ZERO, bare.get_size()))
				var worst := 0.0
				for y in range(px.position.y, px.end.y):
					for x in range(px.position.x, px.end.x):
						worst = maxf(worst, _light(bare.get_pixel(x, y)))
				var far := (_light(Color(1.0, 0.96, 0.86)) + 0.05) / (worst + 0.05)
				var name_far := (_light(Color("f0cb85")) + 0.05) / (worst + 0.05)
				var rows := it._said.get_line_count()
				var good := far >= 4.5 and rows <= 2 and (i != 2 or name_far >= 4.5)
				failed += int(not good)
				print("%s %s, size %.1f, line %d: %.1f to 1 (a name %.1f), %d rows, band %s of %s" % ["ok  " if good else "FAIL", kind[0], size, i, far, name_far, rows, it._speech.get_global_rect(), root.get_visible_rect().size])
				it._line = {}
				it._lines.clear()
				it._speech.modulate.a = 0.0
				await _wait(2)
	print("line shots: %d failure(s)" % failed)
	OS.kill(OS.get_process_id())


func _picture() -> Image:
	for i in 2:
		RenderingServer.force_draw(false)
	return root.get_texture().get_image()


func _light(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b
