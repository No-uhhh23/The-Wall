extends SceneTree
## fabrics.py's raw tiles -> res://models/people/fabrics.res (Images in meta "layers", as patterns.res),
## already in the graphics card's own format, so nothing is worked out while the game loads.

func _initialize() -> void:
	var raw := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	var n := 512 * 512 * 4
	var layers: Array[Image] = []
	for i in raw.size() / n:
		var im := Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, raw.slice(i * n, (i + 1) * n))
		im.generate_mipmaps()
		var err := im.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)
		if err != OK:
			push_error("fabrics: " + error_string(err))
		layers.append(im)
	var tex := Resource.new()
	tex.set_meta("layers", layers)
	print("fabrics ", layers.size(), " format ", layers[0].get_format(), " ", error_string(ResourceSaver.save(tex, "res://models/people/fabrics.res", ResourceSaver.FLAG_COMPRESS)))
	OS.kill(OS.get_process_id())   # quit() waits for the loading thread
