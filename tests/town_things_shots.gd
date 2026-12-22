extends SceneTree
## Pictures of the things and creatures in the town stories, in daylight.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --audio-driver Dummy --script res://tests/town_things_shots.gd -- out_dir name [name ...]
## Each name gives <out_dir>/<name>.png, seen from the front right and back left.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 3:
		await process_frame
	var args := OS.get_cmdline_user_args()
	var creature: GDScript = load("res://scripts/quests/towns/town_creature.gd")
	var props: GDScript = load("res://scripts/quests/quest_props.gd")
	root.size = Vector2i(1000, 560)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	root.add_child(env)
	root.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var cam := Camera3D.new()
	cam.fov = 32.0
	root.add_child(cam)
	cam.make_current()
	for name: String in args.slice(1):
		var both: Array = []
		var living := name in ["hark", "tideshark", "copier", "tideray"]
		var box: AABB
		for k in 2:
			var n: Node3D = creature.create(name) if living else props.make(name, 3)
			root.add_child(n)
			box = (load("res://models/quest/%s.res" % name) as ArrayMesh).get_aabb()
			var w := maxf(box.size.x, box.size.z) * 0.62
			n.global_position = Vector3(-w if k == 0 else w, 0, 0)
			n.rotation.y = (PI + 0.4 if k == 0 else 0.6) if name.begins_with("drift") else (PI + 0.6 if k == 0 else 0.6)
			if name in ["child_chair", "name_candle", "soot_wall"]:
				n.rotation.y = PI + 0.5 if k == 0 else 0.4
			both.append(n)
		var r := box.size.length()
		cam.position = Vector3(0, box.get_center().y + r * 0.35, r * 1.9)
		cam.look_at(Vector3(0, box.get_center().y, 0))
		if name == "hark":
			cam.position = Vector3(0, 9.0, 24.0)
			cam.look_at(Vector3(0, 7.6, 0))
		for i in 3:
			await process_frame
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], name])
		print("SHOT ", name)
		for n in both:
			n.queue_free()
		await process_frame
	OS.kill(OS.get_process_id())
