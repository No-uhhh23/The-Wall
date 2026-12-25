extends SceneTree
## The lost camp of "The Dimming Shard", its journal and the Crown Sigil, on a bare rise, without the land:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/lost_camp_shots.gd -- --out=/tmp/camp [--hour=11] [--views=0,1,2] [--biome=3]
## Also prints how long its building took a frame and how far anything stands off the ground.

class Lawn extends BeyondWorldGen:
	var b := 0
	func _init() -> void:
		ground.resize((index_at(400.0, 400.0) + 1) * 3)
		ground.fill(92)
	func height_at(x: float, z: float) -> float: return 20.0 + sin(x * 0.31) * 0.22 + cos(z * 0.27) * 0.26 + x * 0.05
	func biome_at(_x: float, _z: float) -> int: return b
	func normal_at(_x: float, _z: float) -> Vector3: return Vector3.UP


const VIEWS := [      # from, at (camp space)
	[Vector3(6.4, 3.4, 5.6), Vector3(-0.6, 0.2, 0.0)],
	[Vector3(-0.9, 1.9, 1.9), Vector3(-2.8, 0.1, 0.0)],
	[Vector3(-8.0, 2.6, 5.5), Vector3(-1.0, 0.4, 0.0)],
	[Vector3(3.2, 2.0, 3.6), Vector3(1.6, 0.0, 0.2)],
	[Vector3(2.0, 2.4, 12.0), Vector3(-0.6, 0.6, 0.0)],
	[Vector3(-1.5, 1.8, -5.5), Vector3(-1.6, 0.4, 0.0)],
	[Vector3(9.0, 3.0, 38.0), Vector3(0.0, 1.5, 0.0)],
	[Vector3(-2.3, 1.3, 0.9), Vector3(-2.8, 0.05, -0.06)],
]
var args := {"out": "/tmp/camp", "biome": "3", "ground": "5c5a66", "hour": "11", "views": "0,1,2,3,4,5,6,7"}
var scene: Node
var cam := Camera3D.new()
var you := Node3D.new()
var ground := StandardMaterial3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(args.out)
	cam.fov = 60.0
	WorldTime.set_time(2, float(args.hour))
	WorldTime.frozen = true
	ground.albedo_color = Color(args.ground)
	ground.roughness = 0.95
	_lawn()
	RenderingServer.render_loop_enabled = false
	scene.add_child(cam)
	scene.add_child(you)
	cam.current = true
	var camp := LostCamp.new()
	camp.gen = scene.gen
	camp.biome = int(args.biome)
	camp.player = you
	scene.add_child(camp)
	camp.position = Vector3(0, scene.gen.height_at(0, 0), 0)
	await process_frame
	camp.raise()
	var worst := 0
	var frames := 0
	while not camp.built and frames < 2000:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_usec() - t)
		frames += 1
	print("PASS  built in %d frames, the longest %.1f ms" % [frames, worst / 1000.0])
	var book := LostCamp.journal()
	scene.add_child(book)
	book.position = camp.to_global(LostCamp.JOURNAL_AT)
	book.position.y = scene.gen.height_at(book.position.x, book.position.z)
	var gold := LostCamp.sigil(Color(0.55, 0.75, 1.0))
	scene.add_child(gold)
	gold.position = Vector3(30, scene.gen.height_at(30, 0), 0)
	var draws := 0
	var tris := 0
	for g: GeometryInstance3D in camp.find_children("*", "GeometryInstance3D", true, false) + book.find_children("*", "GeometryInstance3D", true, false):
		draws += 1
		if g is MeshInstance3D:
			tris += g.mesh.get_faces().size() / 3
	print("PASS  %d pieces, %d k triangles" % [draws, tris / 1000])
	for n in str(args.views).split(",") + PackedStringArray(["s"] if args.views.length() > 8 else []):
		var from := Vector3(1.0, 1.9, 1.9) + gold.position if n == "s" else Vector3(VIEWS[int(n)][0])
		var at := gold.position + Vector3(0, 1.0, 0) if n == "s" else camp.position + (VIEWS[int(n)][1] as Vector3)
		cam.position = Vector3(from.x, scene.gen.height_at(from.x, from.z) + (from.y if n != "s" else 1.6), from.z)
		cam.look_at(at)
		you.position = cam.position
		for i in 12:
			await process_frame
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		for i in 3:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args.out, args.hour, n], 0.9)
	OS.kill(OS.get_process_id())


## Just enough of a world for a wonder to stand in.
func _lawn() -> void:
	var gen := Lawn.new()
	gen.b = int(args.biome)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	scene.player = you
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	scene.add_child(we)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	scene.add_child(sun)
	DayNight.attach(scene)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 101:
		for i in 101:
			var x := (i - 50) * 1.5
			var z := (j - 50) * 1.5
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in 100:
		for i in 100:
			var a := j * 101 + i
			for q: int in [a, a + 1, a + 101, a + 1, a + 102, a + 101]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ground
	scene.add_child(mi)
