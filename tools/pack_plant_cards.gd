extends SceneTree
## Packs <work>/cards.bin (tools/gen_plant_cards.py) into res://art/textures/plants/plant_cards.res:
## one BC3 image per layer, mips included, no import step needed.
## Run: godot --headless --path . --script res://tools/pack_plant_cards.gd -- --in=<work>/cards.bin

func _initialize() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			path = a.trim_prefix("--in=")
	var data := FileAccess.get_file_as_bytes(path)
	var one := 1398100   # 512 x 512 RGBA8 with mips
	var images: Array[Image] = []
	for i in data.size() / one:
		var img := Image.create_from_data(512, 512, true, Image.FORMAT_RGBA8, data.slice(i * one, (i + 1) * one))
		var err := img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
		print("layer ", i, " compress=", err, " format=", img.get_format(), " mips=", img.has_mipmaps())
		images.append(img)
	var res := Resource.new()
	res.set_script(load("res://scripts/plants/plant_cards.gd"))
	res.images = images
	print("saved ", ResourceSaver.save(res, "res://art/textures/plants/plant_cards.res", ResourceSaver.FLAG_COMPRESS))
	quit()
