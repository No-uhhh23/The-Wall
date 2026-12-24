extends SceneTree
## Pictures of what the tour points at: the boot, the leaning crystal, the stone at the Wall gate, the
## keys behind Ilsabet. The town in OpenGL (its greens come out dark there), about a minute and a half:
##   LOAD_PACE=0 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path . --script res://tests/tour_shots.gd -- --out=/tmp/tour

var _out := "user://tour"
var _only := ""
var _cam := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _shot(title: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if _only != "" and not title.begins_with(_only):
		return
	_cam.fov = fov
	_cam.look_at_from_position(from, to)
	for k in 2:
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, title], 0.92)
	var props := current_scene.get_node("TourProps") as Node3D
	if props.visible and not title.begins_with("shard"):      # the same place without them
		props.visible = false
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_before.jpg" % [_out, title], 0.92)
		props.visible = true
	print("saved ", title)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	SaveGame.new_game("metal", "female")
	SaveGame.intro_done = true
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	while current_scene == null or not current_scene.get("is_built"):
		await process_frame
	var main := current_scene
	while main.get_node_or_null("TourProps") == null or main.get_node_or_null("TourProps/KeyWall") == null:
		await create_timer(0.3).timeout
	for v in main.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for c in main.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	main.add_child(_cam)
	_cam.far = 6000.0
	_cam.current = true
	var props = main.get_node("TourProps")
	var hosts = main.get_node("OutpostHosts")
	var boot: Vector3 = props.boot_at
	var road: Vector3 = hosts.spot("TourMarket")
	var out := ((road - boot) * Vector3(1, 0, 1)).normalized()
	await _shot("boot", boot + out * 1.3 + Vector3(0, 0.55, 0), boot + Vector3(0, 0.12, 0), 50.0)
	await _shot("boot_road", boot + out * 4.5 + Vector3(0, 0.9, 0), boot + Vector3(0, 0.5, 0), 60.0)
	var gate: Vector3 = hosts.spot("TourWallGate")
	if props.stone_at.is_finite():
		var stone: Vector3 = props.stone_at
		await _shot("stone", stone + Vector3(signf(gate.x - stone.x) * 2.6, 1.7, 2.8), stone + Vector3(0, 0.8, 0), 60.0)
		await _shot("stone_gate", gate + Vector3(signf(gate.x - stone.x) * 3.0, 2.0, 9.0), stone.lerp(gate, 0.5) + Vector3(0, 1.4, 0), 65.0)
	else:
		print("NO ROOM for the stone at ", gate)
	var keys: Node3D = props.get_node("KeyWall")
	(keys.get_node("YourKey") as Node3D).visible = true
	await _shot("keys", keys.to_global(Vector3(0.1, 0.05, 1.5)), keys.global_position, 55.0)
	await _shot("keys_bar", keys.to_global(Vector3(-0.7, 0.05, 4.2)), keys.global_position - Vector3(0, 0.3, 0), 55.0)
	var heart: Node3D = main.find_child("ShrineCrystal", true, false)
	var here: Vector3 = hosts.spot("TourShrine") + Vector3(0, 1.8, 0)
	await _shot("shard_before", here, heart.global_position + Vector3(0, -1.0, 0), 55.0)
	props.lean(heart, here - heart.global_position, 1.0)
	await _shot("shard_leans", here, heart.global_position + Vector3(0, -1.0, 0), 55.0)
	var to := ((here - heart.global_position) * Vector3(1, 0, 1)).normalized()
	var flank := heart.global_position + to * 5.0 + to.cross(Vector3.UP) * 9.0 - Vector3(0, 1.5, 0)
	await _shot("shard_leans_side", flank, heart.global_position, 55.0)
	props.lean(heart, to, 0.0)
	await _shot("shard_before_side", flank, heart.global_position, 55.0)
	OS.kill(OS.get_process_id())
