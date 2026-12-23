extends SceneTree
## Does FirstSight keep the game from stopping when something is drawn for the first time?
## Shows kinds of drawing from first_sight.json in front of a camera, one every few frames, and
## reports the longest frames. Needs the real renderer (not headless, not opengl3).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --audio-driver Dummy \
##       --resolution 160x90 --script res://tests/first_sight_test.gd -- [--without] [--every=6] [--wait=40]
## --every=6: every sixth kind. --wait: most seconds the background work gets before the show.

func _opt(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _made(k: int) -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var fs: FirstSight = root.get_node("Essentials/FirstSight")
	var some := []
	var all := FirstSight.kinds()
	for i in range(0, all.size(), int(_opt("every", "6"))):
		some.append(all[i])
	fs._todo = [] if "--without" in OS.get_cmdline_user_args() else some.duplicate()
	for c in fs.get_children():
		c.free()
	fs.laid = 0
	fs.set_process(true)
	var stage := Node3D.new()
	stage.scene_file_path = FirstSight.TITLE[0]      # it works only while the title is up
	root.add_child(stage)
	current_scene = stage
	var env := WorldEnvironment.new()
	env.environment = load("res://art/lighting/env_beyond_day.tres")
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 20, 0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.position.z = 3.0
	stage.add_child(cam)
	var materials := []
	for k: Dictionary in some:      # the game has loaded every shader by then, too
		if k.has("shader"):
			materials.append(load(k.shader))
	var t0 := Time.get_ticks_msec()
	var worst_wait := 0
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - t0 < int(_opt("wait", "40")) * 1000 and (fs.is_processing() or "--without" in OS.get_cmdline_user_args()):
		await process_frame
		var now := Time.get_ticks_usec()
		worst_wait = maxi(worst_wait, now - last)
		last = now
	print("WAITED %.0f s: " % ((Time.get_ticks_msec() - t0) / 1000.0), "%d specks laid, longest frame meanwhile %.0f ms, pipelines ahead %d" % [fs.laid, worst_wait / 1000.0, _made(1) + _made(2)])
	var times := []
	var draw0 := _made(3)
	var surf0 := _made(1) + _made(2)
	for k: Dictionary in some:
		var n := FirstSight.speck(k)
		if n == null:
			continue
		for g: Node in [n] + n.get_children():
			if g is GeometryInstance3D:
				g.visibility_range_end = 0.0
			if g is GPUParticles3D or g is CPUParticles3D:
				g.emitting = true
		n.scale = Vector3.ONE * 100.0
		stage.add_child(n)
		var most := 0
		last = Time.get_ticks_usec()
		for i in 4:
			await process_frame
			var now := Time.get_ticks_usec()
			most = maxi(most, now - last)
			last = now
		times.append([most / 1000.0, String(k.get("shader", "standard")).get_file(), k.how])
		n.queue_free()
	times.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0.0
	for t: Array in times:
		sum += t[0]
	print("SHOWN %s: %d kinds, longest frame %.0f ms, median %.0f ms, all together %.1f s; pipelines made on the spot %d, waited for %d" % [
		"WITHOUT" if "--without" in OS.get_cmdline_user_args() else "with", times.size(), times[0][0], times[times.size() / 2][0], sum / 1000.0, _made(1) + _made(2) - surf0, _made(3) - draw0])
	for t: Array in times.slice(0, 6):
		print("   %.0f ms %s %s" % t)
	OS.kill(OS.get_process_id())
