extends SceneTree
## Pictures of the Outpost's chart alone, from the town's plan. The first run loads the town (about 1.5 min) and keeps
## the plan in user://town_plan.var; with --kept the next ones draw from that, in seconds:
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --resolution 1600x900 --script res://tests/ink_town_shots.gd -- --out=DIR
const VIEWS := "town:0,-130,640;plaza:10,-100,190;inn:30,-118,60;edge:0,0,130;west:-560,-110,420;graves:-480,-110,110;join:-300,-130,300;east_join:300,-130,300;whole:0,-130,4500;mini:0,-96,110"


func _initialize() -> void:
	var out := "/tmp/inkt"
	var views := VIEWS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--views="): views = a.trim_prefix("--views=")
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	if "--kept" in OS.get_cmdline_user_args():
		await process_frame
		var plan: Dictionary = FileAccess.open("user://town_plan.var", FileAccess.READ).get_var()
		Rise.swell(0.0, -250.0)
		plan.merge(MapCharts.ReachChart.read_land())
		MapCharts.outpost_sheet = await MapCharts.draw_sheet(plan)
	else:
		await _from_the_town()
	RenderingServer.render_loop_enabled = false
	if MapCharts.outpost_texture:
		MapCharts.outpost_texture.get_image().save_png(out + "/corner_picture.png")
	var layer := CanvasLayer.new()
	layer.layer = 200
	root.add_child(layer)
	var c: Control = MapCharts.InkChart.new()
	layer.add_child(c)
	await process_frame
	c.show_outpost()
	for v in views.split(";"):
		var n := v.get_slice(":", 1).split_floats(",")
		c.look(Vector2(n[0], n[1]), c.size.x / n[2])
		await process_frame
		for i in 2:
			RenderingServer.force_draw(false)
		c._vp.get_texture().get_image().save_png("%s/%s.png" % [out, v.get_slice(":", 0)])
	print("ink_town_shots: done")
	OS.kill(OS.get_process_id())


func _from_the_town() -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	root.get_node("Journey").set("intro_pending", false)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var began := Time.get_ticks_msec()
	while current_scene.find_child("Outpost", true, false) == null or not current_scene.find_child("Outpost", true, false).is_built:
		await process_frame
		if Time.get_ticks_msec() - began > 150000:
			print("FAIL: the town never stood")
			OS.kill(OS.get_process_id())
	RenderingServer.render_loop_enabled = true
	FileAccess.open("user://town_plan.var", FileAccess.WRITE).store_var(MapCharts.ReachChart.read(current_scene.find_child("Outpost", true, false)))
	await MapCharts.capture_outpost(current_scene)
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
