extends SceneTree
## Every flower of Lily's garden on a plain bed, in its three grades.
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/flora_shots.gd -- --out=/tmp/flora [--from=/tmp/fl] [--grade=0] kind kind...
## --from: the raw output of tools/garden/flora.py instead of the game's files. Kind "all" = one of each in rows.

const TINT := {"lavender": Color(0.62, 0.50, 0.90), "sage": Color(0.52, 0.42, 0.86), "rosebell": Color(0.90, 0.48, 0.68), "sunpetal": Color(1.0, 0.76, 0.20),
	"moonbell": Color(0.98, 0.97, 0.94), "violet": Color(0.46, 0.28, 0.80), "poppy": Color(0.94, 0.27, 0.12), "flax": Color(0.45, 0.60, 0.97), "delphinium": Color(0.28, 0.36, 0.92),
	"rose": Color(0.98, 0.68, 0.70), "hydrangea": Color(0.55, 0.64, 0.95), "allium": Color(0.66, 0.40, 0.84), "thyme": Color(0.86, 0.58, 0.82), "hosta": Color(0.80, 0.72, 0.94), "ramble": Color(0.99, 0.86, 0.80), "wisteria": Color(0.66, 0.52, 0.94), "fern": Color.WHITE}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"out": "/tmp/flora", "from": "", "grade": "0", "hour": "10"}
	var names: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			names.append(a)
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	WorldTime.frozen = true
	WorldTime.set_time(2, float(args.hour))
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
	ground.material_override = ArtStyle.toon(Color(0.20, 0.15, 0.10))
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 40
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
	var bed := Node3D.new()
	world.add_child(bed)
	for n in names:
		for c in bed.get_children():
			c.free()
		var tall := 0.6
		if n == "all":
			var i := 0
			for k: String in TINT:
				_stand(bed, args, k, i % 3, int(args.grade), Vector3((i % 6 - 2.5) * 0.75, 0, -(i / 6) * 1.1))
				i += 1
			cam.position = Vector3(0, 1.6, 3.9)
			cam.look_at(Vector3(0, 0.35, -0.8))
		else:
			for g in 3:
				var m := _stand(bed, args, n, g, g, Vector3((g - 1) * 0.95, 0, 0))
				tall = maxf(tall, m.end.y)
			cam.position = Vector3(0.0, tall * 0.5 + 0.55, 1.35 + tall * 1.15)
			cam.look_at(Vector3(0, tall * 0.42, 0))
		for i in 3:
			await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, n], 0.92)
	OS.kill(OS.get_process_id())


func _stand(bed: Node3D, args: Dictionary, kind: String, variant: int, grade: int, at: Vector3) -> AABB:
	var book: Resource = load("res://tools/garden/bake_flora.gd").read("%s/%s.flora" % [args.from, kind]) if args.from != "" else load("res://models/garden/flora/%s.res" % kind)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = book.body(variant, grade)
	mm.instance_count = 1
	if kind in ["ramble", "wisteria"]:
		at.y += 0.5
	mm.set_instance_transform(0, Transform3D(Basis(), at))
	mm.set_instance_color(0, Color.WHITE)
	var t: Color = TINT[kind]
	t.a = fposmod(at.x * 0.37, 1.0)
	mm.set_instance_custom_data(0, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/flora.gdshader")
	mi.material_override = mat
	bed.add_child(mi)
	return mm.get_aabb()
