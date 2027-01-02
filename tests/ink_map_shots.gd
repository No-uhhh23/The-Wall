extends SceneTree
## Pictures of the chart of the land beyond alone, without the game round it (about 20 s once the land is in user://):
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --resolution 1600x900 --script res://tests/ink_map_shots.gd -- \
##     --out=DIR [--views=name:x,z,metres across;...]
const Chart := preload("res://scripts/ui/menus/ink_chart.gd")
const VIEWS := "whole:0,-2560,16400;quarter:0,-300,4600;candlewake:150,380,1500;close:150,300,520;closest:270,380,220;frost:-1000,-250,1500;coast:0,-5400,2600;rim:4200,-1400,1500;wall:0,1900,1200"


func _initialize() -> void:
	var out := "/tmp/ink"
	var views := VIEWS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--views="): views = a.trim_prefix("--views=")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	await process_frame
	var t := Time.get_ticks_msec()
	if not FileAccess.file_exists(BeyondWorldGen.cache_path()):
		BeyondWorldGen.new().load_or_generate()
		print("land made in %d ms" % (Time.get_ticks_msec() - t))
	t = Time.get_ticks_msec()
	while MapCharts.beyond() == null:
		await process_frame
	print("chart ready in %d ms" % (Time.get_ticks_msec() - t))
	var c: Control = Chart.new()
	root.add_child(c)
	await process_frame
	MapSeen.all = true      # every drawing, as if all had been found
	t = Time.get_ticks_msec()
	c.show_beyond()
	print("sheet laid out in %d ms" % (Time.get_ticks_msec() - t))
	while c._drawings.any(func(d: Array) -> bool: return d[0].texture == null):
		await process_frame
	for v in views.split(";"):
		var n := v.get_slice(":", 1).split_floats(",")
		c.look(Vector2(n[0], n[1]), c.size.x / n[2])
		await process_frame
		for i in 2:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, v.get_slice(":", 0)])
	OS.kill(OS.get_process_id())
