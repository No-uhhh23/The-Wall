extends SceneTree
## Pictures of the visions (VisionPlay) without the land round them, and what each costs to draw:
##   xvfb-run -a godot --path . --script res://tests/vision_shots.gd -- --out=/tmp/v --at=20:0:3,20:1:4
## Each entry is picture:step:second. With --headless it only times them.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://vision"
	var ending := "dawn"
	var lying := 0
	var at := "20:0:3.4,20:1:1.2,20:1:4,21:0:1,21:0:1.5,21:0:3.5,22:0:2.2,22:0:4.6,22:0:7,23:0:1,23:0:4,23:0:8,24:0:0.8,24:0:3,24:1:1.2,24:1:6,25:0:3,25:1:3.2,25:2:5,26:0:3.6,26:1:2.6,26:1:5.5,26:2:3"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--at="):
			at = a.trim_prefix("--at=")
		if a.begins_with("--ending="):
			ending = a.trim_prefix("--ending=")
		if a.begins_with("--lying="):
			lying = int(a.trim_prefix("--lying="))
	var drawn := DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(out)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var play := EndingPlay.new()
	play.ending = ending
	play.lying = lying
	layer.add_child(play)
	await process_frame
	play.set_process(false)
	play._sheet.set_shader_parameter("dark", 0.0)
	for e in at.split(","):
		var w := e.split(":")
		play.picture = int(w[0])
		play.beat(int(w[1]))
		play.since = float(w[2])
		play.t = play.since + play.step * 6.0
		var best := INF
		for k in 5:
			var from := Time.get_ticks_usec()
			play._redraw()
			await process_frame
			best = minf(best, (Time.get_ticks_usec() - from) / 1000.0)
		print("%s %.1f ms" % [e, best])
		if drawn:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/v_%s_%s_%s.jpg" % [out, w[0], w[1], w[2].replace(".", "")], 0.9)
	print("vision pictures done")
	OS.kill(OS.get_process_id())
