extends SceneTree
## Fires up close (art/shaders/flame.gdshader, TownProps.fire_bowl), by day and by dusk, a few moments apart.
## Run: xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/fire_shots.gd -- --dir=/tmp/fire


func _initialize() -> void:
	var dir := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(dir)
	for when: String in ["outpost_day", "outpost_night"]:
		var world := Node3D.new()
		root.add_child(world)
		var env := WorldEnvironment.new()
		env.environment = ArtStyle.environment(when)
		world.add_child(env)
		if when == "outpost_day":
			world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
		var tm := TownMesh.new()
		tm.box(Vector3(0, -0.1, 0), Vector3(60, 0.2, 60), "cobble", Vector3.ZERO, false)
		tm.box(Vector3(0, 1.5, -2.5), Vector3(14, 3, 0.5), "stone", Vector3.ZERO, false)
		TownProps.fire_bowl(tm, Vector3(-1.6, 0, 0), 1, func(q: Vector3) -> float: return q.x * 0.0)
		TownProps.fire_bowl(tm, Vector3(0.2, 0, 0), 2)
		TownProps.campfire(tm, Vector3(2.4, 0, 0.3))
		tm.commit(world, "Fires")
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.2, 2.2, 0.5)
		lamp.light_color = Color(1, 0.6, 0.3)
		lamp.omni_range = 9.0
		world.add_child(lamp)
		var cam := Camera3D.new()
		cam.fov = 50.0
		world.add_child(cam)
		cam.make_current()
		ArtStyle.add_post(cam)
		for shot in 3:
			cam.look_at_from_position(Vector3(0.4, 1.9, 5.0) if shot < 2 else Vector3(0.9, 1.75, 2.2), Vector3(0.4, 1.1, 0) if shot < 2 else Vector3(0.2, 1.25, 0))
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%d.png" % [dir, when, shot])
		world.free()
	OS.kill(OS.get_process_id())
