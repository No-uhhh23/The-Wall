extends SceneTree
## The gates beyond the Wall (BeyondArch), each on its own ground of the real land, without the rest of it: quick pictures.
##   LOAD_PACE=0 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/far_gate_shots.gd -- --out=<dir> [--gates=glasswind_steppe,...|all] [--views=front,left,near,up] [--hours=12] [--size=1280x720] [--seal=1] [--frames=24]

const VIEWS := {"front": [Vector3(3, 2.4, 30), Vector3(0, 8, 0)], "left": [Vector3(-17, 2.2, 20), Vector3(1, 7, 0)], "near": [Vector3(-2.5, 1.8, 9), Vector3(-7, 4.2, -1)],
	"right": [Vector3(3.0, 1.8, 7.5), Vector3(7, 4.2, -1)], "name": [Vector3(0, 1.8, 13), Vector3(0, 13.5, 0)], "rim": [Vector3(9, 2.0, 14), Vector3(15, 9, -2)], "far": [Vector3(14, 5, 75), Vector3(0, 12, 0)], "way": [Vector3(0.5, 1.8, 3), Vector3(-0.8, 2.6, -10)]}
var args := {"out": "/tmp/fargates", "gates": "glasswind_steppe", "views": "front,near", "hours": "12", "size": "1280x720"}
var land: Node3D
var cam := Camera3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_go.call_deferred()


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	var px: PackedStringArray = args.size.split("x")
	root.size = Vector2i(int(px[0]), int(px[1]))
	RenderingServer.render_loop_enabled = false
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\n"
	s.reload()
	land = s.new()
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	land.gen = gen
	land.player = Node3D.new()
	land.add_child(land.player)
	root.add_child(land)
	current_scene = land
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var mat: ShaderMaterial = load("res://art/materials/terrain_beyond.tres")
	BeyondTerrainTex.bake(gen)
	BeyondTerrainTex.apply_to(mat)
	await BeyondTerrainTex.apply_land_normal(mat, gen)
	WorldTime.set_time(5, 12.0)
	WorldTime.frozen = true
	DayNight.attach(land)
	cam.far = 3000.0
	cam.fov = 60.0
	land.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	var gates: PackedStringArray = args.gates.split(",") if args.gates != "all" else PackedStringArray(BeyondTravel.SPAWNS.keys())
	for g in gates:
		await _one(StringName(g), gen, mat)
	OS.kill(OS.get_process_id())


func _one(spawn: StringName, gen: BeyondWorldGen, mat: ShaderMaterial) -> void:
	var t0 := Time.get_ticks_msec()
	var here := Node3D.new()
	land.add_child(here)
	var m := Marker3D.new()
	m.position = gen.arrivals[spawn][0]
	m.rotation.y = gen.arrivals[spawn][1]
	here.add_child(m)
	_ground(here, gen, m.position, mat)
	var arch := BeyondArch.new()
	arch.position = Vector3(0, 0, BeyondWorldGen.GATE_BACK)
	arch.rotation.y = PI
	m.add_child(arch)
	await arch.build(spawn, gen, mat)
	var tris := 0
	for mi: MeshInstance3D in arch.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_array_index_len(i) if mi.mesh.surface_get_array_index_len(i) > 0 else mi.mesh.surface_get_array_len(i)) / 3
	print("GATE %s built in %d ms, %d k triangles" % [spawn, Time.get_ticks_msec() - t0, tris / 1000])
	if args.has("seal"):
		var seal := GateSeal.new()
		seal.position = Vector3(0, 0, -1.6)
		arch.add_child(seal)
		seal.build(10.5, 13.4, ShaftGate.STYLES[ShaftGate.region_for_spawn(spawn)].glow, true)
	land.player.global_position = m.global_position
	for hour: String in args.hours.split(","):
		WorldTime.set_time(5, float(hour))
		for v: String in args.views.split(","):
			cam.global_position = arch.to_global(VIEWS[v][0])
			cam.global_position.y = maxf(cam.global_position.y, gen.height_at(cam.global_position.x, cam.global_position.z) + 1.7)
			cam.look_at(arch.to_global(VIEWS[v][1]))
			for i in 6:
				await process_frame
				if i > 3:
					RenderingServer.force_draw(false)
			for c in root.find_children("*", "CanvasLayer", true, false):
				(c as CanvasLayer).visible = false
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%s%s.jpg" % [args.out, spawn, v, "" if hour == "12" else "_" + hour], 0.92)
			print("SAVED %s %s" % [spawn, v])
			# --frames=24 (with --fixed-fps 30): frames in a row; the eye moves 2 mm to and fro, so that faces lying in each other flip
			var held := cam.global_position
			for k in int(args.get("frames", "0")):
				cam.global_position = held + Vector3(0.002, 0.001, 0.002) * (k % 2)
				await process_frame
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_png("%s/%s_%s_f%02d.png" % [args.out, spawn, v, k])
			cam.global_position = held
	here.queue_free()


## The land 160 m about it, as BeyondTerrain draws it.
func _ground(here: Node3D, gen: BeyondWorldGen, at: Vector3, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 110
	for j in N + 1:
		for i in N + 1:
			var x := at.x + (i - N / 2) * 3.0
			var z := at.z + (j - N / 2) * 3.0
			var g: Color = gen.sample(x, z)[2]
			var c := g.srgb_to_linear()
			c.a = minf(g.r, minf(g.g, g.b)) * 0.5
			st.set_color(c)
			st.add_vertex(Vector3(x, gen.drawn_height_at(x, z), z))
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for q: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	here.add_child(mi)
