extends "res://tests/cast_shots.gd"
## Grain in shadows: a stone figure and a dressed person with the sun behind them, a wall and a roof,
## drawn as players see it (Vulkan, FSR 2, the finishing pass and the town's sun). About a minute:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x960x24" godot --rendering-driver vulkan \
##     --audio-driver Dummy --path . --resolution 1280x960 --script res://tests/clean_shots.gd -- --out=/tmp/clean
##   --lines=0     strength of the ink lines (0: people lose theirs too)
##   --sun=x,y,z   the way the light travels
##   --scale=0.5   share of the height that is really drawn (1: all of it)

const Stones := preload("res://scripts/outpost/town/stones.gd")


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	root.size = Vector2i(1280, 960)
	RenderingServer.render_loop_enabled = false
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("outpost_day")
	world.add_child(we)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	sun.directional_shadow_max_distance = 200.0
	# high and a little behind the figures: light just grazes what faces the camera
	var way := String(opt.get("sun", "0.5,-0.85,0.12")).split_floats(",")
	sun.global_transform.basis = Basis.looking_at(Vector3(way[0], way[1], way[2]).normalized())
	var tm := TownMesh.new()
	var m := "ancient_statue"
	tm.quad(Vector3(-30, 0, 30), Vector3(30, 0, 30), Vector3(30, 0, -30), Vector3(-30, 0, -30), "cobble")
	# a tall figure with a cloak, arms folded on a sword
	tm.tube([Vector3(0, 0, 0), Vector3(0, 1.6, 0), Vector3(0, 3.0, 0), Vector3(0, 3.7, 0)], [0.85, 0.7, 0.62, 0.4], m, 20)
	tm.blob(Vector3(0, 4.2, 0), Vector3(0.42, 0.55, 0.42), m, 22, 14)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(s * 0.55, 3.5, 0), Vector3(s * 0.95, 2.9, 0.2), Vector3(s * 0.1, 3.1, 0.75)], [0.24, 0.22, 0.17], m, 14)
	tm.quad(Vector3(-7, 0, -4), Vector3(-1.6, 0, -4), Vector3(-1.6, 4, -4), Vector3(-7, 4, -4), "stone_warm")
	tm.quad(Vector3(1.6, 0, -4), Vector3(7, 0, -4), Vector3(7, 4, -4), Vector3(1.6, 4, -4), "plaster")
	tm.quad(Vector3(-7.4, 3.8, -3.4), Vector3(7.4, 3.8, -3.4), Vector3(7.4, 6.4, -6), Vector3(-7.4, 6.4, -6), "shingle_red")
	tm.commit(world, "Things")
	var who: Array = await _person("garb:metal:male".split(":"))
	(who[0] as Node3D).position = Vector3(-1.9, 0, 1.6)
	var cam := Camera3D.new()
	cam.fov = 65.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	if opt.has("lines"):
		(cam.get_node("PainterlyPost") as MeshInstance3D).mesh.material.set_shader_parameter("line_strength", float(opt.lines))
		if float(opt.lines) == 0.0:
			_no_ink(who[0])
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	root.scaling_3d_scale = float(opt.get("scale", "0.5"))
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	for v: Array in [["shade", Vector3(-1.2, 1.3, 5.2), Vector3(-0.5, 2.6, 0)], ["figure", Vector3(-1.4, 1.5, 3.9), Vector3(-1.9, 1.2, 1.6)],
			["bust", Vector3(0.4, 2.6, 2.8), Vector3(0, 3.6, 0)], ["sunny", Vector3(-3.5, 1.7, -3.0), Vector3(-0.6, 2.2, 1.0)]]:
		cam.global_position = v[1]
		cam.look_at(v[2])
		await process_frame
		for i in 10:       # FSR 2 gathers its picture over some frames
			RenderingServer.force_draw(false, 0.016)
		root.get_texture().get_image().save_png("%s/%s.png" % [opt.out, v[0]])
		print("saved ", v[0])
	OS.kill(OS.get_process_id())


func _no_ink(n: Node) -> void:
	for g: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var mats: Array = [g.material_override]
		if g.mesh:
			for i in g.mesh.get_surface_count():
				mats.append(g.get_active_material(i))
		for m: Material in mats:
			while m:
				var next := m.next_pass as ShaderMaterial
				if next and next.shader.resource_path.contains("outline"):
					m.next_pass = next.next_pass
				else:
					m = next
