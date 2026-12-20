extends SceneTree
## The HUD bars in every state, large.
##   godot --audio-driver Dummy --path . --script res://tests/bars_shots.gd -- --out=<dir> [--bg=<picture>]

func _initialize() -> void:
	var out := "user://shots"
	var bg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--bg="):
			bg = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	if bg != "":
		var back := TextureRect.new()
		back.texture = ImageTexture.create_from_image(Image.load_from_file(bg))
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		root.add_child(back)
	var B = load("res://scripts/ui/vital_bar.gd")
	var all := []
	for col in 4:       # full, just hit, healing, nearly dead
		var y := 20.0
		for d: Array in [[Color(0.74, 0.10, 0.13), 350, 36, 21, true, 4.0, 3.2], [Color(0.86, 0.60, 0.16), 276, 26, 15, true, 4.0, 2.7],
				[Color(0.10, 0.56, 0.60), 238, 24, 13, true, 4.0, 2.5], [Color(0.74, 0.10, 0.13), 400, 22, 17, false, 4.0, 3.0], [Color(0.80, 0.66, 0.38), 278, 15, 11, false, 10.0, 2.3]]:
			var b = B.new()
			b.setup(d[0], d[1], d[2], d[3], d[4], d[5], d[6])
			b.warn_below = 0.3 if d[3] == 21 else 0.0
			b.size = b.custom_minimum_size
			var k := 1.85
			b.scale = Vector2(k, k)
			b.position = Vector2(20 + (col % 2) * 780 + (18 - d[2] * 0.5 if d[4] else 0.0) * k, y + (col / 2) * 290)
			root.add_child(b)
			b.value = [1.0, 0.9, 0.35, 0.5][col]
			all.append([b, col])
			y += (d[2] + (0 if d[4] else 4)) * k
	for i in 30:
		await process_frame
	for e in all:
		e[0].value = [1.0, 0.55, 0.8, 0.16][e[1]]
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 230:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bars.png")
	quit()
