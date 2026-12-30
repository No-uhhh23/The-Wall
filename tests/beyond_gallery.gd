extends SceneTree
## Region scenery (BeyondFeatures) and small places (BeyondStructures) stood on
## the real ground of their region, without the rest of the land: under a
## minute, against several for beyond_survey.gd.
##   LOAD_PACE=0 xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/beyond_gallery.gd -- --out=DIR [--only=vent,hoodoo,camp,watchtower:FROSTPEAKS,trail:VALE,stash:roots]

const B := BeyondWorldGen.Biome
const HOME := {"vent": B.ASHEN, "hoodoo": B.BADLANDS, "succulent": B.BADLANDS, "glass": B.SHIMMER, "pool": B.MIREFEN, "ice": B.FROSTPEAKS}
var out := "/tmp/gallery"
var gen := BeyondWorldGen.new()
var terrain := BeyondTerrain.new()
var world := Node3D.new()
var cam := Camera3D.new()


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	gen.load_or_generate()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/lighting/env_beyond_day.tres")
	world.add_child(env)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.directional_shadow_max_distance = 200.0
	world.add_child(sun)
	terrain.material = load("res://art/materials/terrain_beyond.tres")
	world.add_child(terrain)
	await terrain.setup(gen)
	cam.far = 6000.0
	cam.fov = 55.0
	world.add_child(cam)
	cam.current = true
	terrain.viewer = cam
	for o in only:
		var bits := o.split(":")
		if bits[0] == "stash":
			await _stash(bits[1])
		elif bits[0] == "trail":
			await _trail(bits[1] if bits.size() > 1 else "VALE")
		elif HOME.has(bits[0]):
			if bits[0] in ["pool", "ice"]:
				await _pool(bits[0])
			else:
				await _feature(bits[0])
		else:
			await _place(bits[0], bits[1] if bits.size() > 1 else "")
	OS.kill(OS.get_process_id())


## The flattest dry spot well inside a region.
func _flat(b: int, r: float) -> Vector2:
	var best := Vector2.ZERO
	var best_d := INF
	for j in range(-38, 34):
		for i in range(-38, 39):
			var q := Vector2(i, j) * 48.0
			var h := gen.height_at(q.x, q.y)
			if gen.biome_at(q.x, q.y) != b or h < 3.0:
				continue
			var d := 0.0
			for k in 8:
				var o := q + Vector2.from_angle(k * TAU / 8.0) * r
				d = maxf(d, absf(gen.height_at(o.x, o.y) - h) + (0.0 if gen.biome_at(o.x, o.y) == b else 100.0))
			if d < best_d:
				best_d = d
				best = q
	return best


func _snap(name: String, eye: Vector3, at: Vector3) -> void:
	eye.y = maxf(eye.y, gen.height_at(eye.x, eye.z) + 1.2)
	cam.global_position = eye
	cam.look_at(at)
	await terrain.refresh_now(eye)
	for i in 6:
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.9)
	print("saved ", name, " triangles in view ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _feature(what: String) -> void:
	var meshes := []
	var gap := 14.0
	var t0 := Time.get_ticks_usec()
	match what:
		"vent":
			gap = 21.0
			for k in 3: meshes.append(BeyondFeatures.lava_vent(74 + k, BeyondFeatures.material("vent")))
		"hoodoo":
			gap = 12.0
			for k in 5: meshes.append(BeyondFeatures.hoodoo(60 + k, BeyondFeatures.material("hoodoo")))
		"succulent":
			gap = 3.6
			for k in 7: meshes.append(BeyondFeatures.succulent([0, 0, 1, 1, 2, 2, 3][k], 64 + k, BeyondFeatures.material("flesh")))
		"glass":
			gap = 8.0
			for k in 4: meshes.append(BeyondFeatures.glass_tree(76 + k, BeyondFeatures.material("glass_bark"), BeyondFeatures.CrystalCluster.material(["teal", "violet", "blue", "rose"][k], 0.8)))
	print(what, " built in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
	var spot := _flat(HOME[what], gap * 2.0)
	var root3 := Node3D.new()
	world.add_child(root3)
	var n := meshes.size()
	var wide := gap * n
	for i in n:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[i]
		mm.instance_count = 1
		var p := Vector3(spot.x + (i - (n - 1) * 0.5) * gap, 0, spot.y)
		p.y = gen.height_at(p.x, p.z) - 0.05
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_color(0, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		root3.add_child(mi)
		var tris := 0
		for s in (meshes[i] as Mesh).get_surface_count():
			var arr := (meshes[i] as Mesh).surface_get_arrays(s)
			tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
		print(what, " ", i, " triangles ", tris)
	var c := Vector3(spot.x, gen.height_at(spot.x, spot.y), spot.y)
	var tall: float = {"hoodoo": 7.0, "glass": 3.0, "vent": 1.5}.get(what, 1.4)
	await _snap(what + "_row", c + Vector3(wide * 0.1, wide * 0.16 + 1.0, wide * 0.72), c + Vector3.UP * tall)
	var near := Vector3(spot.x - (n - 1) * 0.5 * gap, 0, spot.y)
	near.y = gen.height_at(near.x, near.z)
	await _snap(what + "_near", near + Vector3(gap * 0.3, gap * 0.38 + 0.5, gap * 0.95), near + Vector3.UP * tall)
	root3.queue_free()


func _pool(what: String) -> void:
	for spot: Vector2 in BeyondFeatures.pool_spots(gen, HOME[what], 4):
		var found := BeyondFeatures.pool_near(gen, spot, func(_at: Vector2, _r: float) -> bool: return true)
		if found.is_empty():
			print("no hollow that holds water near ", spot)
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = BeyondFeatures.pool(81, 9.0 * 1.35, BeyondFeatures.material("ice" if what == "ice" else "murk"), null if what == "ice" else BeyondFeatures.material("flesh"))
		mi.position = Vector3(found[0].x, found[2], found[0].y)
		mi.scale = Vector3.ONE * float(found[1]) / 9.0
		world.add_child(mi)
		await _snap("%s_%d_%d" % [what, spot.x, spot.y], mi.position + Vector3(6, 11, 27), mi.position)


func _place(kind: String, region: String) -> void:
	for b: int in BeyondStructures.KINDS:
		if not kind in BeyondStructures.KINDS[b] or (region != "" and B.keys()[b] != region):
			continue
		var st := BeyondStructures.new()
		st.gen = gen
		st.rng.seed = 900 + b * 7 + hash(kind)
		world.add_child(st)
		var spot := _flat(b, float(BeyondStructures.RADIUS[kind]) * 0.8)
		var t0 := Time.get_ticks_usec()
		await st._build_one(spot, b, kind, 0)
		var tris := 0
		for mi in st.find_children("*", "MeshInstance3D", true, false):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				var arr := (mi as MeshInstance3D).mesh.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
		print(kind, " ", B.keys()[b], " built in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms, triangles ", tris)
		var n: Node3D = st.get_child(0)
		var r: float = BeyondStructures.RADIUS[kind]
		for v in 3:
			var a: float = [-0.5, 2.3, 0.4][v]
			var d: float = [1.15, 1.05, 0.5][v] * r
			var eye := n.global_transform * (Vector3(sin(a), 0, -cos(a)) * d)
			eye.y = gen.height_at(eye.x, eye.z) + [4.0, 3.0, 1.8][v]
			await _snap("%s_%s_%d" % [kind, B.keys()[b].to_lower(), v], eye, n.global_position + Vector3.UP * [3.5, 3.5, 2.0][v])
		st.queue_free()
		if region == "":
			break


## Everything BeyondTrailProps sets beside a trail, each on its own spot.
func _trail(region: String) -> void:
	var b: int = B.keys().find(region)
	var spot := _flat(b, 24.0)
	var props: Node3D = load("res://scripts/beyond/beyond_trail_props.gd").new()
	props.gen = gen
	props.set_process(false)
	world.add_child(props)
	var kinds := ["camp", "cart", "wheel", "cairn", "milestone", "pole", "signpost", "bridge", "cairn", "milestone"]
	for k in kinds.size():
		var xz := spot + Vector2(k % 4 - 1.5, k / 4 - 1.0) * 15.0
		props.props.append({"kind": kinds[k], "xz": xz, "yaw": 0.3 * k, "seed": 71 + k * 13, "from": xz + Vector2(0, 7), "to": xz - Vector2(0, 7),
			"arms": [[Vector2(1, 0.2), "Millbrook"], [Vector2(-0.6, 1), "The Elder Tree"], [Vector2(-0.4, -1), "Frozen Falls"]]})
		var t0 := Time.get_ticks_usec()
		var n: Node3D = props._build(k)
		var tris := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				var arr := (mi as MeshInstance3D).mesh.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
		print("trail ", kinds[k], " built in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms, triangles ", tris)
		var r: float = {"camp": 9.0, "bridge": 10.0, "cart": 6.0, "wheel": 4.5}.get(kinds[k], 4.0)
		await _snap("trail_%s_%d_%s" % [region.to_lower(), k, kinds[k]], n.global_position + Vector3(r * 0.55, r * 0.42, -r * 0.85), n.global_position + Vector3.UP * {"pole": 1.6, "signpost": 1.6, "milestone": 0.8, "cairn": 0.7}.get(kinds[k], 0.7))
	props.queue_free()


## A hiding place (HiddenStashes) of this kind on the ground it was given.
func _stash(kind: String) -> void:
	for s: Dictionary in HiddenStashes.spots(gen, []):
		if s.kind != kind:
			continue
		var node := Node3D.new()
		node.position = s.pos
		node.rotation.y = s.yaw
		world.add_child(node)
		var at: Vector3 = await HiddenStashes.raise(node, gen, kind, int(s.region), 99)
		var cache := LootCache.spawn(node, node.global_transform * at, LootTables.theme_of_region(s.region), int(s.tier), s.yaw)
		cache.keep_facing = true
		cache.settle_from = 0.6
		for v: Array in [["front", Vector3(1.6, 1.7, 6.0)], ["side", Vector3(-7.0, 2.4, 1.5)], ["back", Vector3(4.5, 2.2, -9.5)]]:
			var eye: Vector3 = node.transform * (v[1] as Vector3)
			eye.y = maxf(eye.y, gen.height_at(eye.x, eye.z) + 1.5)
			await _snap("stash_%s_%s" % [kind, v[0]], eye, node.transform * Vector3(0, 1.1, -0.8))
		return
