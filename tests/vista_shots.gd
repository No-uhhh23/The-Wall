extends SceneTree
## Renders the cliff vista from the cliff edge on a stand-in plateau.
## Run: godot --audio-driver Dummy --path . --script res://tests/vista_shots.gd [-- --main]
## Saves PNGs to user://shots/vista_*.png.
## With --main it loads res://scenes/main.tscn instead of the stand-in
## (use once the vista is instanced there).

var cam: Camera3D

func _initialize() -> void:
	var use_main := "--main" in OS.get_cmdline_user_args()
	var world: Node3D
	if use_main:
		world = load("res://scenes/main.tscn").instantiate()
	else:
		world = _standin()
	root.add_child(world)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 2000.0
	world.add_child(cam)
	cam.current = true
	var vistas := world.find_children("*", "Node3D", true, false).filter(func(n): return n is CliffVista)
	var vista: CliffVista = vistas[0] if vistas.size() > 0 else null
	if vista == null:
		push_error("no CliffVista in scene"); quit(1); return
	var t0 := Time.get_ticks_msec()
	while not vista.is_built():
		await process_frame
	print("vista built in %d ms" % (Time.get_ticks_msec() - t0))
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--hide="):
			for nm in a.substr(7).split(","):
				var n := vista.find_child(nm, true, false)
				if n: n.visible = false
		if a.begins_with("--set="):
			var kv := a.substr(6).split("=")
			vista.set(kv[0], str_to_var(kv[1]))
		if a == "--nofog":
			var we: WorldEnvironment = world.find_children("*", "WorldEnvironment", true, false)[0]
			we.environment.fog_enabled = false
	vista._sync_with_scene()
	for i in 30:
		await process_frame
	DirAccess.make_dir_recursive_absolute("user://shots")
	var eye := Vector3(0, 1.7, 39.0)
	var shots := {
		"forward": [0.0, -12.0], "left": [-60.0, -10.0], "right": [60.0, -10.0],
		"down": [10.0, -40.0], "far_left": [-100.0, -8.0], "far_right": [105.0, -8.0],
	}
	for name in shots:
		var yaw: float = shots[name][0]
		var pitch: float = shots[name][1]
		cam.make_current()
		cam.global_position = eye
		cam.rotation = Vector3(deg_to_rad(pitch), deg_to_rad(-yaw) + PI, 0)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/vista_%s.png" % name
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()


func _standin() -> Node3D:
	var w := Node3D.new()
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_outpost_day.tres")
	w.add_child(we)
	w.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := CSGBox3D.new()
	ground.size = Vector3(540, 300, 340)
	ground.position = Vector3(0, -150, 40 - 170)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.42, 0.25)
	ground.material = gm
	w.add_child(ground)
	var vista: Node3D = load("res://scenes/vista/cliff_vista.tscn").instantiate()
	vista.position = Vector3(0, 0, 40)
	w.add_child(vista)
	return w
