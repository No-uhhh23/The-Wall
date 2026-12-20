extends SceneTree
## Frames of one loading vignette over time, with scripted cursor play, so
## motion can be checked in stills. Writes <out>/<vignette>_<n>.jpg.
##   godot --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 --path . \
##     -s tests/loading_vignette_shots.gd -- <out_dir> <vignette> [frames=4] [step_s=1.5] [drag=x0,y0,x1,y1]
## drag: holds the button and moves from (x0, y0) to (x1, y1), screen fractions, over the run.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var n: String = args[1]
	var frames := int(args[2]) if args.size() > 2 else 4
	var step := float(args[3]) if args.size() > 3 else 1.5
	var drag := PackedFloat32Array()
	if args.size() > 4:
		for v in args[4].split(","):
			drag.append(float(v))
	DirAccess.make_dir_recursive_absolute(out)
	var loading: LoadingScreen = root.get_node("Loading")
	loading._build("res://scenes/main.tscn", {"vignette": n})
	loading._curtain.modulate.a = 1.0
	var v: LoadingVignette = loading._vignette
	for i in 30:
		await process_frame
	var sz := v.size
	if drag.size() == 4:
		var c := InputEventMouseButton.new()
		c.button_index = MOUSE_BUTTON_LEFT
		c.pressed = true
		c.position = sz * Vector2(drag[0], drag[1])
		v._gui_input(c)
	var fps := 30.0
	for f in frames:
		var k := float(f) / maxf(frames - 1, 1)
		for i in int(step * fps):
			await process_frame
			if drag.size() == 4:
				var kk := (float(f) + float(i) / (step * fps)) / maxf(frames - 1, 1)
				var ev := InputEventMouseMotion.new()
				ev.position = sz * Vector2(lerpf(drag[0], drag[2], minf(kk, 1.0)), lerpf(drag[1], drag[3], minf(kk, 1.0)))
				ev.button_mask = MOUSE_BUTTON_MASK_LEFT
				v._gui_input(ev)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_jpg(out.path_join("%s_%d.jpg" % [n, f]), 0.85)
		print("frame ", f, " k ", k)
	quit()
