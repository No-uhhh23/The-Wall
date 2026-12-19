extends SceneTree
## Loads every art-style resource and renders the showcase.
## Shaders only really compile with a GPU, so run it WITHOUT --headless:
##   godot --audio-driver Dummy --path . --script res://tests/art_style_test.gd
## Look for "SHADER ERROR" in the output. Screenshots land in user://shots/.

func _initialize() -> void:
	var failed := 0
	for path in _walk("res://art/"):
		if path.ends_with(".gdshader") or path.ends_with(".tres") or path.ends_with(".tscn"):
			var r := load(path)
			if r == null:
				printerr("FAILED to load ", path)
				failed += 1
	print("art_style_test: resources loaded, failures = ", failed)

	var scene: Node = load("res://art/scenes/style_showcase.tscn").instantiate()
	root.add_child(scene)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for i in 60:
		await process_frame
	await _shot("art_showcase")
	var cam: Camera3D = scene.get("_cam")
	cam.position = Vector3(0, 5, 24)
	cam.look_at(Vector3(0, 0.5, 0))
	scene.play_slash()
	# Frames are uncapped in --script mode, so wait real time for the slash peak.
	await create_timer(0.1).timeout
	await _shot("art_closeup_slash")
	quit(1 if failed > 0 else 0)


func _walk(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_walk(dir + d + "/"))
	return out


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name))
