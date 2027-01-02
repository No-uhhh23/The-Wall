extends SceneTree
## Grass, flowers, ferns and loose stones of the land beyond in the renderer players use, without the trees,
## the Wall and the far land: a minute in the cloud, a few seconds more a picture. For the whole view: air_shots.gd.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/cover_shots.gd -- --out=/tmp/cover [--hour=11] [--v=name,x,z,up,yaw,pitch ...]
## --lands=0,3,5 instead of views: a spot in each of these lands with its boulders and a ledge laid out before the eye.

class Land extends Node3D:
	var gen; var player; var terrain; var ready_to_play := true

const VIEWS := ["gate,-1022,418,1.8,-90,-14", "rise,-990,408,1.8,-120,-16", "meadow,-960,470,1.8,-160,-14", "field,-985,560,1.8,30,-12",
	"down,-960,480,4,0,-52", "stones,-930,405,1.8,-60,-22"]


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var out := "/tmp/cover"
	var hour := 11.0
	var views := []
	var lands := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--hour="): hour = float(a.substr(7))
		if a.begins_with("--v="): views.append(a.substr(4))
		if a.begins_with("--lands="): lands = Array(a.substr(8).split(","))
	if views.is_empty() and lands.is_empty():
		views = VIEWS
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	root.disable_3d = true
	var land := Land.new()
	land.name = "Beyond"
	land.gen = BeyondWorldGen.new()
	land.gen.load_or_generate()
	var dice := RandomNumberGenerator.new()
	for l: String in lands:
		dice.seed = 5 + int(l)
		for k in 200000:
			var x := dice.randf_range(-3000.0, 3000.0)
			var z := dice.randf_range(-3000.0, 3000.0)
			if land.gen.biome_at(x, z) == int(l) and land.gen.height_at(x, z) > 5.0 and land.gen.normal_at(x, z).y > 0.96 and land.gen.normal_at(x, z - 9.0).y > 0.95 and land.gen.biome_at(x, z - 12.0) == int(l) and BeyondWorldGen.inside(x, z):
				views.append("land%s,%f,%f,1.8,0,-13" % [l, x, z])
				_stones(land, int(l), x, z - 9.0)
				break
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	we.environment.ssao_enabled = false
	land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var p := Node3D.new()
	land.player = p
	land.add_child(p)
	root.add_child(land)
	current_scene = land
	var t := BeyondTerrain.new()
	t.material = load("res://art/materials/terrain_beyond.tres")
	t.viewer = p
	land.add_child(t)
	land.terrain = t
	await t.setup(land.gen)
	DayNight.attach(land)
	BeyondRocks.material("boulder")      # knows the land's map only now
	var trails: GDScript = load("res://scripts/beyond/beyond_trails.gd")
	var known: Dictionary = trails.load_stored()
	trails._mask = trails._stored_mask(known)
	t.material.set_shader_parameter("trail_mask", ImageTexture.create_from_image(Image.create_from_data(trails.MASK_N, trails.MASK_NZ, false, Image.FORMAT_RG8, trails._mask)))
	t.material.set_shader_parameter("trail_strength", 1.0)
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 70.0
	land.add_child(cam)
	cam.make_current()
	var cover: BeyondGroundCover
	for v: String in views:
		var s := v.split(",")
		var at := Vector2(float(s[1]), float(s[2]))
		p.position = Vector3(at.x, land.gen.height_at(at.x, at.y), at.y)
		await t.refresh_now(p.position)
		var t0 := Time.get_ticks_usec()
		if cover == null:
			cover = BeyondGroundCover.attach(land)
			while cover._refreshing > 0 or cover._cells.is_empty():
				await process_frame
		else:
			await cover.refresh_now()
		var took := Time.get_ticks_usec() - t0
		WorldTime.set_time(5, hour)
		cam.position = p.position + Vector3(0, float(s[3]), 0)
		cam.rotation_degrees = Vector3(float(s[5]), float(s[4]), 0)
		root.disable_3d = false
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		for i in (14 if lands.is_empty() else 6):
			await process_frame
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s[0]], 0.92)
		if not lands.is_empty():
			root.disable_3d = true
			continue
		var with := [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		cover.visible = false
		for i in 3:
			await process_frame
		var bare := [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
		cover.visible = true
		print("COVER %s  %d draws  %d triangles  cells %d ms" % [s[0], with[0] - bare[0], with[1] - bare[1], took / 1000])
		root.disable_3d = true
	OS.kill(OS.get_process_id())


func _stones(land: Land, biome: int, x: float, z: float) -> void:
	var g := func(a: float, b: float) -> float: return land.gen.height_at(a, b)
	var spots := [[-4.5, 1.5, 1.0], [-1.6, 3.0, 0.6], [1.2, 1.0, 1.3], [3.6, 3.2, 0.45], [5.5, -1.0, 1.1], [-2.5, -3.5, 1.5], [2.2, 4.6, 0.3], [2.0, -5.0, 1.2]]
	for k in spots.size():
		var s: Array = spots[k]
		var mi := MeshInstance3D.new()
		var cut := BeyondRocks.variant_for(biome, k * 7 + 3)
		mi.mesh = BeyondRocks.outcrop(180 + biome, BeyondRocks.material("boulder")) if k == 7 else BeyondRocks.boulder(140 + cut / 3 * 10 + cut % 3, cut / 3, BeyondRocks.material("boulder"))
		var n: Vector3 = land.gen.normal_at(x + s[0], z + s[1])
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, k * 2.1) * Basis.from_scale(Vector3.ONE * s[2]), Vector3(x + s[0], g.call(x + s[0], z + s[1]), z + s[1]))
		mi.position.y -= BeyondRocks.hang(mi.mesh, mi.transform, g)
		land.add_child(mi)
