extends SceneTree
## The Wall's back face, seen from the land beyond. Needs a renderer.
##   godot --audio-driver Dummy --path . --script res://tests/wall_back_shots.gd -- --no-mobs [--night]
## Saves user://shots/wall_back_*.png.

func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	var wall: TheWall = scene.get_node_or_null("WallBack")
	if wall == null:
		push_error("FAIL: no WallBack in the land beyond"); quit(1); return
	wall.finish_now()
	if "--night" in OS.get_cmdline_user_args():
		TheWall.apply_night_preview(scene)
	scene.player.visible = false
	scene.player.get_node("PlayerController").set_physics_process(false)
	var hud := scene.get_node_or_null("HUD")
	if hud:
		hud.visible = false
	var cam := Camera3D.new()
	cam.far = 8000.0
	cam.fov = 70.0
	scene.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute("user://shots")
	var gen: BeyondWorldGen = scene.gen
	var views := {
		"near": [Vector2(447, 1700), Vector3(447, 500, 2048)],
		"mid": [Vector2(-300, 1100), Vector3(-200, 600, 2048)],
		"far": [Vector2(600, 300), Vector3(400, 500, 2048)],
	}
	var suffix := "_night" if "--night" in OS.get_cmdline_user_args() else ""
	for v in views:
		var xz: Vector2 = views[v][0]
		cam.global_position = Vector3(xz.x, gen.height_at(xz.x, xz.y) + 45.0, xz.y)
		cam.look_at(views[v][1])
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(cam.global_position)
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://shots/wall_back_%s%s.png" % [v, suffix])
		print("saved ", v)
	quit()
