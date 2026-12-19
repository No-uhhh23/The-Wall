extends SceneTree
## Needs a renderer (headless saves an empty texture):
## godot --path . --audio-driver Dummy --windowed --position 12000,12000 --script res://tools/sculpt/bake_storm_noise.gd -- <out.bin of storm_noise.py>

func _initialize() -> void:
	var raw := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	var levels: Array[Image] = []
	for z in 64:
		levels.append(Image.create_from_data(64, 64, false, Image.FORMAT_RG8, raw.slice(z * 8192, (z + 1) * 8192)))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RG8, 64, 64, 64, false, levels)
	print("saved: ", ResourceSaver.save(tex, "res://scenes/wall/materials/storm_noise.res", ResourceSaver.FLAG_COMPRESS))
	quit()
