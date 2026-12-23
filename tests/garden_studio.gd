extends SceneTree
## Lily's garden and fountain court without the town round them: the real
## ground, her house and the light, up in about half a minute.
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/garden_studio.gd -- --out=/tmp/garden [--hours=10,22] [--size=1280x720] name name...
## In Vulkan (true colours): VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json and --rendering-driver vulkan.
## Views are VIEWS below, or --view=name:x,y,z:x,y,z (eye and target in the home's own space, y above the ground).
## --film=name:frames:step  a strip of pictures of one view, `step` seconds apart, someone walking the path with --walk=1.
## Uses the town's cached ground if there is one; set XDG_DATA_HOME to a scratch folder.

const VIEWS := {
	"door": [Vector3(0.0, 1.7, -4.6), Vector3(-7.4, 0.9, -20.0)],
	"path": [Vector3(-2.2, 1.65, -12.5), Vector3(-9.2, 1.1, -24.0)],
	"beds": [Vector3(-5.6, 1.3, -10.0), Vector3(-9.4, 0.2, -15.0)],
	"gate": [Vector3(-7.3, 1.7, -19.0), Vector3(-13.0, 1.5, -31.0)],
	"court": [Vector3(-10.6, 1.75, -25.6), Vector3(-13.2, 1.45, -31.6)],
	"bench": [Vector3(-14.9, 1.35, -36.0), Vector3(-12.6, 1.5, -29.6)],
	"side": [Vector3(-18.4, 1.7, -29.0), Vector3(-12.0, 1.3, -31.6)],
	"over": [Vector3(2.0, 13.0, -40.0), Vector3(-10.0, 0.0, -24.0)],
	"top": [Vector3(-9.0, 36.0, -20.0), Vector3(-9.0, 0.0, -21.0)],
	"far": [Vector3(-10.0, 6.0, -66.0), Vector3(-12.0, 1.0, -31.0)],
	"near": [Vector3(-11.0, 1.6, -28.0), Vector3(-13.0, 0.9, -31.0)],
}

var args := {"out": "/tmp/garden", "hours": "10", "size": "1280x720", "film": "", "walk": "0", "fov": "60"}
var names: Array[String] = []
var views := VIEWS.duplicate()
var home: Node3D
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			var p := a.trim_prefix("--view=").split(":")
			views[p[0]] = [_vec(p[1]), _vec(p[2])]
			names.append(p[0])
		elif a.begins_with("--"):
			var kv := a.trim_prefix("--").split("=", true, 1)
			args[kv[0]] = kv[1]
		else:
			names.append(a)
	_run.call_deferred()


func _vec(s: String) -> Vector3:
	var f := s.split_floats(",")
	return Vector3(f[0], f[1], f[2])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	var size: PackedStringArray = args.size.split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	RenderingServer.render_loop_enabled = false
	var t0 := Time.get_ticks_msec()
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
	var town := await _ground(world)
	print("ground %d ms" % (Time.get_ticks_msec() - t0))
	t0 = Time.get_ticks_msec()
	home = load("res://scripts/housing/apothecary_home.gd").new()      # (not preloaded: the autoloads must be up first)
	world.add_child(home)
	await home.build(town)
	print("home %d ms, %d flowers, %d to pick" % [Time.get_ticks_msec() - t0, home.flora.count, home.herb_spots.size()])
	await town._grow_plants()
	cam = Camera3D.new()
	cam.fov = float(args.fov)
	cam.near = 0.05
	cam.far = 4000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	world.add_child(DayNight.new())
	for i in 3:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		if cl is ClockHud:
			cl.free()
	for h in args.hours.split(","):
		WorldTime.set_time(2, float(h))
		for n: String in (names if not names.is_empty() else ["door", "gate", "court", "over"]):
			if not views.has(n) and n != "butterfly":
				print("no view ", n)
				continue
			await _look(n)
			if args.film != "":
				await _film("%s_%s" % [n, h])
				continue
			_shoot("%s_%s" % [n, h])
			if args.has("cost"):
				_cost()
	OS.kill(OS.get_process_id())


func _look(n: String) -> void:
	if n == "butterfly":             # up close to the first of them
		var life: Node3D = home.court.get_node("GardenLife")
		var at: Vector3 = (life.get_node("Butterflies") as MultiMeshInstance3D).multimesh.get_instance_transform(int(args.get("which", "0"))).origin
		cam.global_position = home.to_global(at + Vector3(0.5, 0.45, 0.8))
		cam.look_at(home.to_global(at))
		cam.make_current()
		for i in 4:
			await process_frame
		return
	var a: Vector3 = views[n][0]
	var b: Vector3 = views[n][1]
	cam.global_position = home.to_global(home._on(a.x, a.z) + Vector3(0, a.y, 0))
	cam.look_at(home.to_global(home._on(b.x, b.z) + Vector3(0, b.y, 0)))
	cam.make_current()
	for i in 4:
		await process_frame


## A strip of `frames` pictures of one view, a tenth of a second between them (run with
## --fixed-fps 10), somebody walking from --walk=x,z to x,z (home space) at 3 m/s.
func _film(n: String) -> void:
	var who := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	who.add_child(shape)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.22
	cm.height = 1.7
	mi.mesh = cm
	mi.position.y = 0.85
	mi.material_override = ArtStyle.toon(Color(0.75, 0.62, 0.5))
	who.add_child(mi)
	who.add_to_group("damageable")
	home.get_parent().add_child(who)
	var ends: PackedStringArray = args.walk.split(":")
	var a := ends[0].split_floats(",")
	var b := ends[1].split_floats(",")
	var from := Vector2(a[0], a[1])
	var to := Vector2(b[0], b[1])
	who.global_position = home.to_global(home._on(from.x, from.y))
	for i in 10:
		await process_frame
	for i in int(args.film):
		var t := minf(i * 0.1 * 3.0 / from.distance_to(to), 1.0)
		var p := from.lerp(to, t)
		who.global_position = home.to_global(home._on(p.x, p.y))
		await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [args.out, n, i], 0.92)
	who.queue_free()


## What each part of the garden adds to this view.
func _cost() -> void:
	var parts := {"flowers": [], "their shadows": [], "the court with its trees": [home.court], "trees": [], "fountain": [home.court.fountain], "garden life": [home.court.get_node("GardenLife")]}
	for c in home.court.get_children():
		if not c.name in ["Fountain", "GardenLife", "Pebbles", "Soil", "Gate", "Bench", "Lamp", "LampGlass"] and not String(c.name).begins_with("Slab") and c is Node3D and c.find_children("*", "GeometryInstance3D", true, false).size() + int(c is GeometryInstance3D) > 0:
			parts["trees"].append(c)
	for c in home.flora.get_children():
		parts["their shadows" if c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else "flowers"].append(c)
	for i in 3:
		var g := []
		for c in home.flora.get_children():
			if c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and c.multimesh.mesh.get_faces().size() / 3 > [2000, 390, 0][i] and c.multimesh.mesh.get_faces().size() / 3 <= [99999, 2000, 390][i]:
				g.append(c)
		parts["grade %d" % i] = g
	var draws := func() -> Array:
		RenderingServer.force_draw(false)
		return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6]
	var all: Array = draws.call()
	for k: String in parts:
		for c: Node3D in parts[k]:
			c.visible = false
		var less: Array = draws.call()
		print("   %s: %d draws, %.2fM" % [k, all[0] - less[0], all[1] - less[1]])
		for c: Node3D in parts[k]:
			c.visible = true


func _shoot(n: String) -> void:
	var t := Time.get_ticks_msec()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, n], 0.93)
	print("%s: %d draws, %.2fM triangles, %d ms" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Time.get_ticks_msec() - t])


## A town of nothing but its ground round the garden, its grass there and the shell of the shop.
func _ground(world: Node3D) -> Node3D:
	var town: Node3D = load("res://scripts/outpost/town/town_builder.gd").new()
	town.name = "Town"
	world.add_child(town)
	town._rng.seed = town.town_seed
	town.ground = TownGround.new(town.town_seed)
	town._define_roads()
	town._define_stream()
	var specs: Array = town._building_specs()
	town._claim_footprints(specs)
	town._outgrow(specs)
	town._plan_stalls()
	town._map_ways(specs)
	var path := "user://studio_ground_%s.bin" % FileAccess.get_md5("res://scripts/outpost/town/town_builder.gd").substr(0, 10)
	if not town.ground.load_grids(path):
		await town._stamp_all(specs)
		town.ground.finish()
		town.ground.save_grids(path)
	var g := Node3D.new()
	town.add_child(g)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scenes/outpost/materials/town_ground.gdshader")
	mat.set_shader_parameter("mask_tex", town.ground.paint_texture())
	mat.set_shader_parameter("mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ))
	var c := TownGround.CHUNK
	for j in range(0, TownGround.SZ - 1, c):
		for i in range(0, TownGround.SX - 1, c):
			var at := Vector2(TownGround.X0 + i + c * 0.5, TownGround.Z0 + j + c * 0.5)
			if at.distance_to(Vector2(-35, -58)) < 75.0:
				var mi := MeshInstance3D.new()
				mi.mesh = town.ground._chunk_mesh(i, j, mini(i + c, TownGround.SX - 1), mini(j + c, TownGround.SZ - 1), mat)
				g.add_child(mi)
	for s: Dictionary in specs:
		if s.name == "Apothecary":
			await TownBuilding.build(town, s)
	return town
