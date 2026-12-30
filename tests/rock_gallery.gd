extends SceneTree
## Every BeyondRocks mesh on a bare test floor, without building the land
## (seconds, not minutes; wears the Vale's rock because no biome map is baked).
## Run: xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/rock_gallery.gd -- [--out=DIR]


const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")


func _initialize() -> void:
	var out := "/tmp/rocks"
	var only := PackedStringArray()   # --only=crystal,mushroom
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	root.size = Vector2i(1600, 900)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	floor_mesh.mesh = plane
	floor_mesh.material_override = ArtStyle.toon(Color(0.3, 0.27, 0.24))
	world.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 50.0
	world.add_child(cam)
	cam.current = true
	var rows := {"pebble": [], "boulder": [], "outcrop": [], "stack": [], "basalt": []}
	for cut in BeyondRocks.Cut.size():
		for k in BeyondRocks.PEBBLES:
			rows.pebble.append(BeyondRocks.pebble(500 + cut * 10 + k, cut, BeyondRocks.material("pebble")))
			if k < BeyondRocks.PER_CUT:
				rows.boulder.append(BeyondRocks.boulder(140 + cut * 10 + k, cut, BeyondRocks.material("boulder")))
	for k in 4:
		rows.outcrop.append(BeyondRocks.outcrop(180 + k, BeyondRocks.material("boulder")))
	for k in 3:
		rows.stack.append(BeyondRocks.stack(15 + k, BeyondRocks.material("boulder")))
	for k in 5:
		rows.basalt.append(BeyondRocks.basalt(71 + k, BeyondRocks.material("basalt")))
	rows.crystal = []
	for k in 10:
		var druse := CrystalCluster.build(7301 + k * 17, 9.0, [0.15, 0.55, 0.95][k % 3])
		druse.surface_set_material(0, CrystalCluster.material(["violet", "teal", "blue", "ice", "obsidian"][k % 5], 0.35 if k % 5 == 4 else 0.9))
		rows.crystal.append(druse)
	rows.mushroom = []
	var plant := BeyondFeatures.material("flesh")
	var rng := RandomNumberGenerator.new()
	for k in 10:
		rows.mushroom.append(BeyondGroundCover._mushrooms(rng, plant, k % 3 == 1))
	rows.flower = []
	for item: int in BeyondGroundCover.FLOWERS:
		for k in BeyondGroundCover.FLOWERS[item].size():
			var f: Array = BeyondGroundCover.FLOWERS[item][k]
			rows.flower.append(preload("res://scripts/plants/plant_mesh.gd").ground_from(load("res://scripts/plants/herbs.gd").dyed(f[0], k + item, f[1], plant), true))
	rows.tall = []
	for kind: String in BeyondGroundCover.TALL:
		rows.tall.append(preload("res://scripts/plants/plant_mesh.gd").ground_from(BeyondGroundCover._tall_grass(rng, kind, plant), true))
	for kind: String in ["dock", "nettle"]:
		rows.tall.append(preload("res://scripts/plants/plant_mesh.gd").ground_from(load("res://scripts/plants/herbs.gd").dyed(kind, 0, Color.WHITE, plant), true))
	var gap := {"tall": 0.9, "flower": 0.7, "crystal": 11.0, "mushroom": 0.7, "pebble": 1.0, "boulder": 3.0, "outcrop": 5.0, "stack": 14.0, "basalt": 11.0}
	for kind: String in rows:
		if not only.is_empty() and not only.has(kind):
			continue
		var holder := Node3D.new()
		world.add_child(holder)
		var list: Array = rows[kind]
		var g: float = gap[kind]
		for i in list.size():
			var mi := MeshInstance3D.new()
			mi.mesh = list[i]
			var per := 6 if kind == "flower" else 5
			mi.position = Vector3((i % per - (mini(per, list.size()) - 1) * 0.5) * g, 0, -(i / per) * g)
			holder.add_child(mi)
			print(kind, " ", i, " triangles ", (list[i] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3)
		var d := g * (1.9 if kind != "stack" else 2.6)
		cam.position = Vector3(0, d * 0.5 if kind != "stack" else 10.0, d * 1.3)
		cam.look_at(Vector3(0, g * (0.15 if kind != "stack" else 0.9), -g * 0.3))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/gallery_%s.png" % [out, kind])
		holder.queue_free()
	OS.kill(OS.get_process_id())
