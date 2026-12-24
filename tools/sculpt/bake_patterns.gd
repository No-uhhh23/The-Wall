extends SceneTree
## patterns.py's raw tiles -> res://models/people/patterns.res (sixteen Images in meta "layers").

func _initialize() -> void:
	var raw := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	var n := 512 * 512 * 2
	var layers: Array[Image] = []
	for i in raw.size() / n:
		var im := Image.create_from_data(512, 512, false, Image.FORMAT_RG8, raw.slice(i * n, (i + 1) * n))
		im.generate_mipmaps()
		layers.append(im)
	# The pictures, not a texture: without a renderer a texture saves empty.
	# CharacterMaterials.finery() stacks them when the game starts.
	var tex := Resource.new()
	tex.set_meta("layers", layers)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/people"))
	print("patterns ", layers.size(), " ", error_string(ResourceSaver.save(tex, "res://models/people/patterns.res", ResourceSaver.FLAG_COMPRESS)))
	quit()
