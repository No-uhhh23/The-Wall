extends SceneTree
## The Wall's back face, seen from the land beyond. Needs a renderer.
##   godot --audio-driver Dummy --path . --script res://tests/wall_back_shots.gd -- --no-mobs [--night]
## Saves wall_back_*.jpg to --out= (user://shots).

func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	WorldTime.set_time(2, 23.0 if "--night" in OS.get_cmdline_user_args() else 13.0)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	var wall: TheWall = scene.get_node_or_null("WallBack")
	if wall == null:
		push_error("FAIL: no WallBack in the land beyond"); quit(1); return
	wall.finish_now()
	scene.player.visible = false
	scene.player.get_node("PlayerController").set_physics_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.far = 8000.0
	cam.fov = 70.0
	scene.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(out)
	var gen: BeyondWorldGen = scene.gen
	var views := {
		"near": [Vector2(447, 1700), Vector3(447, 500, 2048)],
		"mid": [Vector2(-300, 1100), Vector3(-200, 600, 2048)],
		"far": [Vector2(600, 300), Vector3(400, 500, 2048)],
		"foot": [Vector2(219, 1206), Vector3(150, 420, 2048)],
		"across": [Vector2(109, -1498), Vector3(200, 500, 2048)],
	}
	var suffix := "_night" if "--night" in OS.get_cmdline_user_args() else ""
	for v in views:
		var xz: Vector2 = views[v][0]
		cam.global_position = Vector3(xz.x, gen.height_at(xz.x, xz.y) + (45.0 if v in ["near", "mid", "far"] else 2.0), xz.y)
		cam.look_at(views[v][1])
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(cam.global_position)
		for i in 20:
			await process_frame
		wall.sync_with_scene()
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/wall_back_%s%s.jpg" % [out, v, suffix], 0.92)
		print("saved ", v)
	OS.kill(OS.get_process_id())
