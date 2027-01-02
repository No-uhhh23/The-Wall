extends SceneTree
## One picture of many creatures' feet, each in its own little window.
##   OUT=<folder> godot --audio-driver Dummy --path . --resolution 1500x900 --script res://tests/feet_shots.gd -- id[,id..] [foot|hand|whole|head]
## Needs a renderer. Writes <OUT>/feet_<view>.jpg, four across, in the order asked.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var ids := args[0].split(",")
	var view := args[1] if args.size() > 1 else "foot"
	var size := Vector2i(root.size.x / 4, root.size.x / 5)
	var sheet := Image.create(size.x * 4, size.y * ceili(ids.size() / 4.0), false, Image.FORMAT_RGB8)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.46, 0.55)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 2.2, 0)
	sun.light_color = Color(1, 0.93, 0.82)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(60, 60)
	ground.material_override = ArtStyle.toon(Color(0.30, 0.32, 0.25))
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	for n in ids.size():
		var id := StringName(ids[n])
		var def: Dictionary = MobCatalog.get_def(id) if MobCatalog.has(id) else preload("res://scripts/mounts/mount_bodies.gd").get_def(id)
		var r := MobRig.new()
		world.add_child(r)
		r.setup(def)
		r.set_process(false)
		cam.position = Vector3(0, 2, 6)
		for i in 60:
			r._process(0.03)
		r.sculpt.follow(true)
		var s: float = def.size
		var box: Array = [Vector3(0, s, 0), s]
		var legs: Array = r.sculpt.info.get("legs", [])
		var tip := ""
		for k: String in r.pivots:
			if view == "hand" and k == "hand_r" or view == "head" and k == "head" or view == "foot" and k == "talon_r":
				tip = k
		if view == "foot" and tip == "" and not legs.is_empty():
			tip = legs[1][2] if legs[1][2] is String else ""
		var at: Vector3 = (r.pivots[tip] as Node3D).global_position if tip != "" else Vector3(0, s * 0.8, 0)
		if view == "foot" and tip.begins_with("talon") == false:
			at = at * Vector3(1, 0, 1) + Vector3(0, 0.06 * s, -0.10 * s)
		var far := s * ({"foot": 1.25, "hand": 1.3, "head": 2.0}.get(view, 7.0) as float)
		cam.position = at + (Vector3(0.75, 0.55, -0.8) if view != "whole" else Vector3(0.75, 0.28, -0.8)).normalized() * far
		cam.look_at(at)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var w := int(im.get_height() * 1.25)
		im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
		im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i(n % 4, n / 4) * size)
		r.queue_free()
		await process_frame
	sheet.save_jpg("%s/feet_%s.jpg" % [OS.get_environment("OUT"), view], 0.9)
	OS.kill(OS.get_process_id())
