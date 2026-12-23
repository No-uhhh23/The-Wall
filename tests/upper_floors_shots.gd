extends SceneTree
## Pictures of every upper floor in the town, each building alone. Needs a renderer.
## Run: LOAD_PACE=0 godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/upper_floors_shots.gd [-- Bakery,Scribe --out=DIR]
## <name>_g the ground floor from the door, _s the stair from its foot, _<floor>a from the head of the stair, _<floor>b back toward it.

const Stairs := preload("res://scripts/outpost/town/town_stairs.gd")
var cam: Camera3D
var out := "user://shots"


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	cam = Camera3D.new()
	cam.near = 0.05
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
		if s.has("rooms") or s.name in TownBuilder.GONE or int(s.get("floors", 1)) < 2 or (not only.is_empty() and not (String(s.name) in only)):
			continue
		var d := s.duplicate()
		d.pos = Vector3.ZERO
		d.yaw = 0.0
		var b := TownBuilding.new()
		var t0 := Time.get_ticks_msec()
		await b._build(world, d)
		var ms := Time.get_ticks_msec() - t0
		var line := "%s  %d ms " % [s.name, ms]
		for part in ["Mesh", "MeshInside", "MeshInsideGoods", "MeshUpper", "MeshUpperGoods"]:
			var mi := b.node.get_node_or_null(part) as MeshInstance3D
			if mi:
				var tris := 0
				for i in mi.mesh.get_surface_count():
					tris += mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size() / 3
				line += " %s %d tris %d draws," % [part, tris, mi.mesh.get_surface_count()]
		print(line, " %d lights" % b.lights.size())
		await process_frame
		var eye := Vector3(0, 1.68, 0)
		await _shot(s.name + "_g", Vector3(b.door_x, 1.72, b.hd - 0.55), Vector3(b.door_x * 0.4, 1.3, -b.hd))
		var way: Array = Stairs.path(b, b.flights[0])
		await _shot(s.name + "_s", way[0] + eye + (way[0] - way[1]).normalized() * 0.5, way[mini(4, way.size() - 1)] + Vector3(0, 0.9, 0))
		for f in range(1, b.floors):
			var p: Array = Stairs.path(b, b.flights[f - 1])
			var top: Vector3 = p[-1] + eye
			var mid := Vector3(0, top.y - 0.7, b.hd * 0.3)
			await _shot("%s_%da" % [s.name, f], top, mid)
			var far := Vector3(-signf(top.x) * (b.hw - 0.9), top.y, b.hd - 0.6)
			if b._turret_at.z > 0.0 and signf(b._turret_at.x) == signf(far.x):
				far.x = -far.x
			if s.get("round", false):
				far = Vector3(sin(deg_to_rad(20.0)), 0, cos(deg_to_rad(20.0))) * (b.hw - 0.8) + Vector3(0, top.y, 0)
			await _shot("%s_%db" % [s.name, f], far, Vector3(-far.x * 0.2, top.y - 0.8, -b.hd * 0.7))
		b.node.free()
	town.free()
	OS.kill(OS.get_process_id())


func _shot(name: String, from: Vector3, to: Vector3) -> void:
	cam.fov = 78
	cam.look_at_from_position(from, to)
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.9)
