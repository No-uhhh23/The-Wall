extends SceneTree
## Renders the title screen at a few moments, mouse positions and sizes to
## user://shots/title_*.png (needs a renderer, not --headless):
##   xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/title_shots.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.size = Vector2i(1920, 1080)
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(3.5).timeout
	await _shot("title_a")
	var bd: TitleBackdrop = current_scene.get_node("Backdrop")
	bd._look = Vector2(0.9, -0.5)
	await create_timer(0.1).timeout
	await _shot("title_right")
	bd._look = Vector2(-0.9, 0.6)
	await create_timer(0.1).timeout
	await _shot("title_left")
	root.size = Vector2i(1680, 1050)
	await create_timer(0.5).timeout
	await _shot("title_16x10")
	root.size = Vector2i(2560, 1080)
	await create_timer(0.5).timeout
	await _shot("title_ultrawide")
	print("RESULT: PASS")
	quit()


func _shot(n: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("user://shots/%s.png" % n)
	print("shot ", n)
