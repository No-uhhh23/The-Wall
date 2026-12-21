extends SceneTree
## Renders the monster gallery to images (needs a renderer, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/mob_shots.gd
## Saves user://shots/mob_<id>.png (each monster in its idle pose and in the
## held pose of its first attack) and user://shots/mob_lineup.png.

var gallery: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	gallery = load("res://scenes/mobs/mob_gallery.tscn").instantiate()
	root.add_child(gallery)
	current_scene = gallery
	await _frames(20)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var mobs: Array = gallery.mobs
	for i in mobs.size():
		var m: Mob = mobs[i]
		if only != "" and not String(m.mob_id) in only.split(","):
			continue
		gallery.focus = i
		gallery._dist = 1.2 + m.collision_size().y * 1.6 + m.collision_size().x * 1.6
		gallery._yaw = PI - 0.65
		gallery._pitch = -0.2
		gallery._cam_target = gallery._focus_point()
		await _frames(12)
		var idle := await _grab()
		m.preview_attack(0)
		var a: Dictionary = m.def.attacks[0]
		await _wait(a.windup + a.strike + a.hold * 0.5)
		var pose := await _grab()
		await _wait(a.recover + a.hold * 0.5 + 0.2)
		var img := Image.create(idle.get_width() * 2, idle.get_height(), false, idle.get_format())
		img.blit_rect(idle, Rect2i(Vector2i.ZERO, idle.get_size()), Vector2i.ZERO)
		img.blit_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), Vector2i(idle.get_width(), 0))
		img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_png("user://shots/mob_%s.png" % m.mob_id)
		print("shot ", m.mob_id)
	if only == "":
		gallery.focus = 0
		gallery._cam_target = Vector3(0, 2, -14)
		gallery._yaw = 0.0
		gallery._pitch = -0.32
		gallery._dist = 52.0
		gallery.set_process(false)
		var cam: Camera3D = gallery._cam
		cam.global_position = Vector3(0, 2, -14) + Vector3(0, sin(0.32), cos(0.32)) * 52.0
		cam.look_at(Vector3(0, 2, -14))
		await _frames(10)
		var lineup := await _grab()
		lineup.save_png("user://shots/mob_lineup.png")
		print("shot lineup")
	print("user dir: ", OS.get_user_data_dir())
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
