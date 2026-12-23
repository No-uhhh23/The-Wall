extends SceneTree
## Big contact sheet of the loading-screen birds: rows = kind and heading,
## columns = one wingbeat, last column = gliding. Also prints the cost.
##   godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1800x1200 --path . \
##     -s tests/bird_shadow_shots.gd -- <out.png>

const Birds := preload("res://scripts/ui/loading/bird_shadows.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.70, 0.75, 0.86)
	bg.size = Vector2(1800, 1200)
	root.add_child(bg)
	var kinds := [Birds.new(Birds.CRANE), Birds.new(Birds.VULTURE)]
	for ink in kinds:
		bg.add_child(ink)
		while not ink._ready_to_draw:      # the game sets its birds anew every frame, here it is done once
			await process_frame
		ink.begin(Color(0.1, 0.1, 0.17), Color(0.66, 0.7, 0.82))
	for r in 6:
		for c in 9:
			kinds[r / 3].add(Vector2(95 + c * 130, 80 + r * 122), 58.0, [0.0, 0.5, -0.5, 0.0, 1.2, 2.6][r], 0.0,
					0.0 if r < 3 else 0.34, c * TAU / 8.0, 0.0 if c == 8 else 1.0)
	for i in 60:
		await process_frame
		for ink in kinds:
			ink.flush()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	var t0 := Time.get_ticks_usec()
	for i in 200:
		if i % 50 == 0:
			kinds[0].begin(Color.BLACK, Color.WHITE)
		kinds[0].add(Vector2.ZERO, 30.0, 0.3, 0.0, 0.0, i, 1.0)
	print("us per bird: ", (Time.get_ticks_usec() - t0) / 200.0)
	OS.kill(OS.get_process_id())
