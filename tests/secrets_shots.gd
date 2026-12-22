extends SceneTree
## Pictures of every hidden place: outside and inside. Saved to
## user://shots/secrets/. Needs a renderer:
##   godot --audio-driver Dummy --path . --rendering-driver opengl3 --script res://tests/secrets_shots.gd -- --no-mobs [--only=id] [--outpost]

func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	var only := ""
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute("user://shots/secrets")
	var secrets: Node = root.get_node("Secrets")
	var outpost := "--outpost" in args
	var scene: Node = load("res://scenes/main.tscn" if outpost else "res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	if outpost:
		for i in 30:
			await process_frame
	else:
		await scene.world_ready
	for i in 5:
		await process_frame
	var player: Node3D = secrets.player_body()
	if player:
		var ctl := player.get_node_or_null("PlayerController")
		if ctl:
			ctl.set_physics_process(false)
			ctl.set_process(false)
		player.visible = false
	for c in scene.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	if not outpost:
		scene.terrain.viewer = cam
	for p: SecretPlace in secrets.places:
		if only != "" and not (String(p.def.id) in only.split(",")):
			continue
		var views := []
		match String(p.def.form):
			"grotto":
				views = [["out", Vector3(9, 6, 22), Vector3(0, 2.5, 4)], ["front", Vector3(-1.5, 4.0, 19), Vector3(0, 4.0, 8)], ["in", Vector3(0.0, 1.9, 4.0), Vector3(0, 1.3, -6.5)], ["back", Vector3(-3.4, 1.8, -6.0), Vector3(1.5, 1.8, 2.0)]]
			"vault":
				views = [["out", Vector3(12, 7, 26), Vector3(0, 3.5, 6)], ["front", Vector3(2.5, 2.6, 20), Vector3(0, 3.0, 10)], ["in", Vector3(0.0, 2.2, 5.5), Vector3(0, 1.4, -8)]]
			"ring":
				views = [["out", Vector3(14, 9, 20), Vector3(0, 0.5, 0)], ["near", Vector3(4, 2.4, 9), Vector3(-1, 1.0, -2)]]
			"spire":
				views = [["out", Vector3(16, 9, 22), Vector3(0, 10, 0)], ["top", Vector3(6, 24, 6), Vector3(0, 20, 0)]]
			"buried":
				views = [["out", Vector3(3.2, 2.2, 4.6), Vector3(0, 0.4, 0)]]
			"shelf":
				views = [["out", Vector3(-12, -4, 26), Vector3(-6, -6, 0)], ["top", Vector3(-6, 3, -8), Vector3(-6, -3, 4)], ["ledge", Vector3(-5, -7.5, 4), Vector3(4, -9, 1)]]
			"crack":
				views = [["out", Vector3(5, 3.5, 13), Vector3(0, 2.5, -1)], ["in", Vector3(0.2, 1.7, 2.6), Vector3(0, 1.3, -3)]]
			"moonstone":
				views = [["out", Vector3(1.5, 2.0, 4.0), Vector3(0, 0.6, 0)]]
		for v in views:
			var xf := p.global_transform
			cam.global_position = xf * (v[1] as Vector3)
			if not outpost and v[0] in ["out"]:
				cam.global_position.y = maxf(cam.global_position.y, scene.gen.height_at(cam.global_position.x, cam.global_position.z) + 2.0)
			cam.look_at(xf * (v[2] as Vector3))
			if not outpost:
				scene.terrain.refresh_now(cam.global_position)
			for i in 6:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			var path := "user://shots/secrets/%s_%s.png" % [p.def.id, v[0]]
			root.get_texture().get_image().save_png(path)
			print("saved ", path)
	OS.kill(OS.get_process_id())
