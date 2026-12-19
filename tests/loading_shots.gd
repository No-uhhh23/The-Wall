extends SceneTree
## Renders every loading vignette with its overlay, after a little simulated
## play (cursor moves, a click). Writes PNGs to the folder given after "--".
##   godot --audio-driver Dummy --path . -s tests/loading_shots.gd -- <out_dir> [vignette ...]

var out := "user://loading_shots"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var names: Array = LoadingScreen.VIGNETTES
	if args.size() > 1:
		names = args.slice(1)
	var loading: LoadingScreen = root.get_node("Loading")
	for n in names:
		loading._build("res://scenes/main.tscn", {"vignette": n, "spawn": &"frostpeak_ledge"})
		loading._curtain.modulate.a = 1.0
		loading._hint_label.modulate.a = 0.85
		loading._progress = 0.55
		var v: LoadingVignette = loading._vignette
		var sz := v.size
		for i in 40:
			await process_frame
			var mp := sz * Vector2(0.3 + 0.4 * i / 40.0, 0.45 + 0.1 * sin(i * 0.3))
			var ev := InputEventMouseMotion.new()
			ev.position = mp
			ev.relative = Vector2(8, 2)
			v._gui_input(ev)
			if i == 20 or i == 30:
				var c := InputEventMouseButton.new()
				c.button_index = MOUSE_BUTTON_LEFT
				c.pressed = true
				c.position = mp + Vector2(0, sz.y * 0.25)
				v._gui_input(c)
				c = c.duplicate()
				c.pressed = false
				v._gui_input(c)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_jpg(out.path_join(n + ".jpg"), 0.88)
		print("shot ", n)
		loading._curtain.free()
		loading._curtain = null
	quit()
