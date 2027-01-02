extends SceneTree
## Every window of the town's houses seen from inside its room, each house alone, and what its sill meets.
## Run: LOAD_PACE=0 godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/window_shots.gd [-- LastHearthInn,Scribe --out=DIR --most=3]
## --most: windows a floor. <name>_<floor>_<k>.jpg. Needs a renderer.

var cam: Camera3D
var out := "user://shots"


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var only: Array = []
	var most := 99
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--most="):
			most = int(a.trim_prefix("--most="))
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	root.size = Vector2i(800, 600)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	cam = Camera3D.new()
	cam.near = 0.05
	cam.fov = 70
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	var town := TownBuilder.new()
	town._define_roads()
	town._rng.seed = town.town_seed
	for s: Dictionary in town._building_specs():
		if s.name in TownBuilder.GONE or (not only.is_empty() and not (String(s.name) in only)):
			continue
		var d := s.duplicate()
		d.pos = Vector3.ZERO
		d.yaw = 0.0
		var b := TownBuilding.new()
		await b._build(world, d)
		var floors := {0: b.inner_windows}
		if not s.get("round", false):
			floors.merge(b.upper_windows)
		for f: int in floors:
			var n := 0
			for e: Array in floors[f]:
				if e.size() < 5:
					continue
				var t: Transform3D = (e[0] as Transform3D) * Transform3D(Basis(Vector3.UP, PI), Vector3(e[1], e[2], -b.T))
				print("%s %d/%d  %s  sill %.3f over the floor  w %.2f h %.2f" % [s.name, f, n, s.get("kind", "home"), t.origin.y - float(e[4]) * 0.5 - b.floor_y(f), e[3], e[4]])
				if n < most:
					var side := -1.0 if n % 2 else 1.0
					cam.look_at_from_position(t * Vector3(0.75 * side, 0.3, 1.25), t * Vector3(-0.1 * side, -0.38, 0.1))
					await process_frame
					RenderingServer.force_draw(false)
					RenderingServer.force_draw(false)
					root.get_texture().get_image().save_jpg("%s/%s_%d_%d.jpg" % [out, s.name, f, n], 0.9)
				n += 1
		b.node.free()
	town.free()
	OS.kill(OS.get_process_id())
