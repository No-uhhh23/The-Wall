extends SceneTree
## Every kind of sign on a bare plain, in half a minute: close, askew, and from
## 30 and 60 m, by day, dusk and night.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 1920x1080 --path . --script res://tests/sign_gallery.gd -- --out=<dir>

const Carving := preload("res://scripts/polish/carving.gd")
const TownBuilding := preload("res://scripts/outpost/town/town_building.gd")
const HOURS := {"day": [Color(1.0, 0.95, 0.85), 1.3, Color(0.55, 0.65, 0.8), 0.7], "dusk": [Color(1.0, 0.6, 0.4), 0.5, Color(0.45, 0.4, 0.55), 0.45],
	"night": [Color(0.5, 0.6, 1.0), 0.12, Color(0.16, 0.2, 0.36), 0.4]}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.msaa_3d = Viewport.MSAA_4X
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var x := -4.2
	for text: String in ["Grey Goose\nbows & crossbows", "Emberforge\nblades & hammers forged", "The Last Hearth\ninn & lodging", "The Stash House\nleave what you can't lose"]:
		Carving.board(world, Transform3D(Basis(), Vector3(x, 3.1, 0)), TownBuilding.SIGN, TownBuilding._lines(text), true, "wood", "sign_slab")
		x += 2.5
	var tm := TownMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	TownProps.MarketStall._sign_slab(tm, "relics", rng)
	var stall := Node3D.new()
	stall.position = Vector3(-3.4, -1.9, -1.62)
	world.add_child(stall)
	tm.commit(stall, "Slab")
	TownProps.MarketStall.sign_words(stall, Vector3.ZERO, 0.0, "Relics & Curios", "relics")
	Carving.post(world, Vector3(0, 0, 0), 0.0, "The Lookout")
	Carving.board(world, Transform3D(Basis(), Vector3(3.3, 1.5, 0)), Vector3(2.1, 0.66, 0.09), "The Outpost\nwelcome, climber")
	Carving.board(world, Transform3D(Basis(), Vector3(3.3, 0.7, 0)), Vector3(1.0, 0.36, 0.05), "Ring for the smith", false, "wood", "sign_slab_dark", 24.0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.37, 0.3)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	for h: String in HOURS:
		var l: Array = HOURS[h]
		sun.light_color = l[0]
		sun.light_energy = l[1]
		env.environment.background_color = l[2]
		env.environment.ambient_light_color = l[2]
		env.environment.ambient_light_energy = l[3]
		var views := {"all": [Vector3(0, 2.3, 7.6), Vector3(0, 2.0, 0), 50.0], "30m": [Vector3(0, 1.7, 30), Vector3(0, 2.3, 0), 65.0], "60m": [Vector3(0, 1.7, 60), Vector3(0, 2.3, 0), 65.0]}
		if h == "day":
			views["close"] = [Vector3(-4.2, 2.9, 2.0), Vector3(-4.2, 3.1, 0), 50.0]
			views["askew"] = [Vector3(-2.6, 2.0, 1.5), Vector3(-4.2, 3.1, 0), 50.0]
			views["small"] = [Vector3(1.0, 1.4, 3.0), Vector3(1.4, 1.4, 0), 65.0]
			views["back"] = [Vector3(0, 2.3, -7.6), Vector3(0, 2.0, 0), 50.0]
		for v: String in views:
			cam.global_position = views[v][0]
			cam.look_at(views[v][1])
			cam.fov = views[v][2]
			for i in 3:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/signs_%s_%s.jpg" % [out, h, v], 0.92)
	print("done")
	OS.kill(OS.get_process_id())
