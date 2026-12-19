extends SceneTree
## Opens the main scene, waits, and saves screenshots to user://shots/.
## Run: godot --audio-driver Dummy --path . --script res://tests/screenshot.gd

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for i in 90:
		await process_frame
	await _shot("spawn")
	var ctl = main.get_node("Player/PlayerController")
	ctl._yaw = PI  # look back toward the cliff
	ctl._pitch = -0.15
	for i in 20:
		await process_frame
	await _shot("cliff")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name))
