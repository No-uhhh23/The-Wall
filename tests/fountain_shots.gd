extends SceneTree
## Lily's fountain alone on a plain floor, for looking at the carving and the water.
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/fountain_shots.gd -- --out=/tmp/f [--from=/tmp/garden_bake] [--hours=10] whole near bowl crown basin
## --from: the sculptor's raw output (tools/garden/fountain.py) instead of the game's files.

const VIEWS := {
	"whole": [Vector3(3.4, 1.7, 5.6), Vector3(0, 1.45, 0)],
	"back": [Vector3(-4.6, 1.7, -4.6), Vector3(0, 1.45, 0)],
	"near": [Vector3(1.6, 1.7, 3.6), Vector3(0.1, 1.25, 0)],
	"bowl": [Vector3(1.0, 2.35, 2.3), Vector3(0, 1.75, 0)],
	"crown": [Vector3(0.7, 3.05, 1.5), Vector3(0, 2.8, 0)],
	"basin": [Vector3(1.0, 1.25, 4.6), Vector3(0.35, 0.35, 2.9)],
	"rim": [Vector3(0.6, 1.3, 3.6), Vector3(0.3, 0.5, 2.7)],
	"crane": [Vector3(3.3, 1.5, 2.2), Vector3(1.25, 0.95, 0.45)],
	"crane2": [Vector3(-2.6, 1.6, 2.9), Vector3(-1.0, 0.95, 0.9)],
	"crane3": [Vector3(-0.6, 1.5, -3.6), Vector3(-0.2, 0.95, -1.3)],
	"down": [Vector3(1.8, 5.0, 2.6), Vector3(0, 0.6, 0)],
	# --sheet=court: the gate, a bench, a lamp and the stepping stones
	"gate": [Vector3(0.9, 1.7, -2.2), Vector3(0, 1.35, -6)],
	"gate_near": [Vector3(-0.3, 1.8, -4.6), Vector3(-0.75, 2.45, -6)],
	"foot": [Vector3(-0.4, 1.2, -4.7), Vector3(-1.4, 0.5, -6)],
	"bench": [Vector3(2.2, 1.6, 0.9), Vector3(4.2, 0.55, 0)],
	"bench_near": [Vector3(3.2, 1.35, 1.0), Vector3(4.4, 0.6, 0.5)],
	"bench_back": [Vector3(6.4, 1.4, 1.4), Vector3(4.3, 0.55, 0)],
	"lamp": [Vector3(1.1, 1.5, 1.3), Vector3(0, 0.95, 0)],
	"stones": [Vector3(0.0, 1.5, 4.4), Vector3(0, 0.0, 3)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"out": "/tmp/f", "from": "", "hours": "10", "size": "1280x720", "fov": "50", "sheet": "fountain"}
	var names: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			names.append(a)
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	RenderingServer.render_loop_enabled = false
	WorldTime.frozen = true
	WorldTime.set_time(2, float(args.hours.get_slice(",", 0)))
	var world := Node3D.new()
	world.name = "Main"
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun: Node = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.name = "Sun"
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = ArtStyle.toon(Color(0.42, 0.44, 0.30))
	world.add_child(ground)
	if args.from != "":
		_raw(world, args.from, args.sheet)
	else:
		preload("res://scripts/plants/plant_motion.gd").ensure(world)      # the garden's clock
		var f: Node3D = load("res://scripts/housing/garden/fountain.gd").new()
		world.add_child(f)
		await f.build()
	var cam := Camera3D.new()
	cam.fov = float(args.fov)
	cam.near = 0.05
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	world.add_child(DayNight.new())
	for i in 3:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		if cl is ClockHud:
			cl.free()
		else:
			cl.visible = false
	for h: String in args.hours.split(","):
		WorldTime.set_time(2, float(h))
		if world.has_node("Fountain"):
			world.get_node("Fountain").set_night(WorldTime.night_amount(float(h)))
		for n in names:
			cam.global_position = VIEWS[n][0]
			cam.look_at(VIEWS[n][1])
			for i in 4:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args.out, n, h], 0.93)
			print("%s_%s: %d draws, %.2fM triangles" % [n, h, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	OS.kill(OS.get_process_id())


func _raw(world: Node3D, from: String, sheet: String) -> void:
	var got: Dictionary = load("res://tools/garden/bake.gd").read("%s/%s.bin" % [from, sheet])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/garden_marble.gdshader")
	for part: String in ["normal", "mask"]:
		var im := Image.load_from_file("%s/%s_%s.webp" % [from, sheet, part])
		im.generate_mipmaps()
		mat.set_shader_parameter(part + "_tex", ImageTexture.create_from_image(im))
	mat.set_shader_parameter("water_y", 0.44)
	mat.set_shader_parameter("ground_y", 0.0)
	for n: String in got:
		for k in (4 if n == "basin" else 1):
			var mi := MeshInstance3D.new()
			mi.mesh = got[n]
			mi.rotation.y = -k * PI / 2.0
			mi.position = {"gate": Vector3(0, 0, -6), "slab0": Vector3(-1.3, 0, 3), "slab1": Vector3(0, 0, 3), "slab2": Vector3(1.3, 0, 3)}.get(n, Vector3.ZERO)
			mi.material_override = mat
			world.add_child(mi)
	if sheet != "fountain":
		return
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.62
	disc.bottom_radius = 2.62
	disc.height = 0.01
	water.mesh = disc
	water.position.y = 0.435
	water.material_override = ArtStyle.toon(Color(0.2, 0.45, 0.5))
	world.add_child(water)
