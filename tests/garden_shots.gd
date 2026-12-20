extends SceneTree
## Renders of Lily's walled garden (pebble path, dug mounds, dressed walls).
##   xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/garden_shots.gd -- <out dir>
## Writes the save slot: run it with APPDATA / XDG_DATA_HOME pointed at a scratch folder.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/shots"
	await process_frame
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	var main: Node = null
	for i in 6000:
		await process_frame
		if current_scene and current_scene.name == "Main" and current_scene.get("is_built"):
			main = current_scene
			break
	var home: Node3D = main.get_node("ApothecaryHome")
	var p: Node3D = main.player
	p.global_position = home.to_global(Vector3(-4, 0.5, -14))
	var clock = root.get_node_or_null("GameClock")
	if clock and clock.has_method("set_time"):
		clock.set_time(10.0)
	for cl in main.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 55
	for shot: Array in [["beds", Vector3(-4.0, 1.1, -9.0), Vector3(-5.0, 0.1, -13.5)]] if OS.get_environment("ONE") != "" else [["path", Vector3(0.4, 1.6, -5.2), Vector3(-0.3, 0.0, -14.0)],
			["beds", Vector3(-4.0, 1.1, -9.0), Vector3(-5.0, 0.1, -13.5)],
			["wall", Vector3(-6.0, 1.5, -15.0), Vector3(-11.8, 0.6, -18.0)],
			["over", Vector3(5.5, 6.5, -24.5), Vector3(-4.0, 0.0, -12.0)],
			["soil", Vector3(-3.0, 0.9, -11.6), Vector3(-3.6, 0.0, -12.6)], ["turf", Vector3(-1.5, 1.3, -4.6), Vector3(-6.0, 0.0, -5.5)]]:
		var a: Vector3 = shot[1]
		var b: Vector3 = shot[2]
		var at: Vector3 = home.to_global(home._on(a.x, a.z) + Vector3(0, a.y, 0))
		var to: Vector3 = home.to_global(home._on(b.x, b.z) + Vector3(0, b.y, 0))
		cam.global_position = at
		cam.look_at(to)
		cam.make_current()
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_jpg("%s/garden_%s.jpg" % [out, shot[0]], 0.9)
	quit()
