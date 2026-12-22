extends SceneTree

const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
## A quick look at every BeyondShapes mesh in a row, on a plain floor.
##   godot --rendering-driver opengl3 --path . --script res://tests/beyond_shapes_shots.gd -- [out.png]

func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	var out := "user://beyond_shapes.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.6, 0.72, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.6, 0.7)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.5, 0.45, 0.4)
	floor_mi.material_override = fm
	w.add_child(floor_mi)
	var vc := StandardMaterial3D.new()
	vc.vertex_color_use_as_albedo = true
	vc.vertex_color_is_srgb = true
	vc.roughness = 0.9
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.5, 0.15)
	glow.emission_enabled = true
	glow.emission = Color(1, 0.45, 0.1)
	glow.emission_energy_multiplier = 3.0
	var crystal := CrystalCluster.material("teal")
	var meshes := [
		[BeyondShapes.hoodoo(1, vc), Vector3(-36, 0, 0)],
		[BeyondShapes.hoodoo(2, vc), Vector3(-28, 0, -6)],
		[BeyondShapes.stone_stack(3, vc), Vector3(-18, 0, -14)],
		[BeyondShapes.basalt(4, vc), Vector3(-8, 0, 0)],
		[BeyondShapes.lava_vent(5, vc, glow), Vector3(4, 0, 2)],
		[load("res://models/remains/giant_spine.res"), Vector3(20, 0, -4)],
		[BeyondShapes.glass_tree(7, vc, crystal), Vector3(-2, 0, 14)],
		[BeyondShapes.glass_tree(8, vc, crystal), Vector3(-10, 0, 12)],
		[BeyondShapes.succulent(0, 9, vc), Vector3(6, 0, 14)],
		[BeyondShapes.succulent(1, 10, vc), Vector3(9, 0, 16)],
		[BeyondShapes.succulent(2, 11, vc), Vector3(12, 0, 15)],
	]
	for m in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.position = m[1]
		w.add_child(mi)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 14, 44)
	cam.look_at(Vector3(-4, 5, 0))
	cam.current = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	cam.position = Vector3(8, 4, 26)
	cam.look_at(Vector3(4, 2, 12))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.replace(".png", "_near.png"))
	print("saved ", out)
	quit()
