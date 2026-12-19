extends SceneTree
## Headless check for the photo-textured terrain: arrays load with 15
## layers, the material points at them, and the biome map bakes.

func _init() -> void:
	var ok := true
	var mat := load("res://art/materials/terrain_beyond.tres") as ShaderMaterial
	var alb = mat.get_shader_parameter("albedo_height")
	var nrm = mat.get_shader_parameter("normal_rough")
	for t in [alb, nrm]:
		if not (t is TextureLayered) or t.get_layers() != 15 or t.get_width() != 1024:
			push_error("terrain array wrong: %s %d %d" % [t, t.get_layers(), t.get_width()]); ok = false
		else:
			print("array ok: ", t.resource_path, " layers=", t.get_layers(), " format=", t.get_format())
	var gen := BeyondWorldGen.new()
	var t0 := Time.get_ticks_msec()
	gen.load_or_generate()
	print("world ready in ", Time.get_ticks_msec() - t0, " ms")
	t0 = Time.get_ticks_msec()
	BeyondTerrainTex.apply(mat, gen)
	print("biome map baked in ", Time.get_ticks_msec() - t0, " ms")
	var ba = mat.get_shader_parameter("biome_a")
	if not (ba is ImageTexture) or not mat.get_shader_parameter("has_biome_map"):
		push_error("biome map missing"); ok = false
	else:
		var img: Image = ba.get_image()
		print("biome map ", img.get_size())
	if not (mat.get_shader_parameter("noise_tex") is ImageTexture):
		push_error("noise texture missing"); ok = false
	# Trees and rocks (NatureMats).
	if not NatureMats.available():
		push_error("nature textures missing"); ok = false
	for m in [NatureMats.bark("oak"), NatureMats.bark("pine"), NatureMats.bark("dead"),
			NatureMats.leaves("broadleaf"), NatureMats.leaves("needles"), NatureMats.leaves("shrub")]:
		var t = m.get_shader_parameter("albedo_height")
		if not (t is TextureLayered) or t.get_layers() != 4:
			push_error("nature array wrong on %s" % m); ok = false
	var rock := NatureMats.rock()
	if not rock.get_shader_parameter("has_biome_map") or not (rock.get_shader_parameter("noise_tex") is ImageTexture):
		push_error("rock material lacks biome map / noise"); ok = false
	print("nature materials ok")
	var water := load("res://art/materials/water_lake.tres") as ShaderMaterial
	if water == null or not water.shader.resource_path.ends_with("water_pbr.gdshader"):
		push_error("water material wrong"); ok = false
	ok = _check_rock(mat, gen) and ok
	print("TERRAIN_TEX_TEST ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


## The "no boxes on cliffs" work: shaders parse (the headless renderer checks
## Godot's shader language: a broken shader has no uniforms), far hills get the
## land's real slopes, and the ridge rock is sound.
func _check_rock(mat: ShaderMaterial, gen: BeyondWorldGen) -> bool:
	var ok := true
	for spec in [["res://art/shaders/terrain_pbr.gdshader", "land_normal"],
			["res://art/shaders/rock_prop_pbr.gdshader", "noise_tex"],
			["res://scenes/wall/materials/wall_rock.gdshader", "noise_tex"],
			["res://scenes/intro/materials/climb_rock.gdshader", "noise_tex"],
			["res://scenes/vista/materials/vista_terrain.gdshader", "detail_noise"]]:
		var names := []
		for u in (load(spec[0]) as Shader).get_shader_uniform_list():
			names.append(u.name)
		if not spec[1] in names:
			push_error("shader does not parse: %s" % spec[0]); ok = false
	for m: ShaderMaterial in [TheWall.rock_material(), ClimbScenery.rock_material(), ClimbScenery.rock_material(false)]:
		if not (m.get_shader_parameter("noise_tex") is Texture2D):
			push_error("rock material without noise"); ok = false
	# Baked slopes, decoded as terrain_pbr does, against the height grid.
	var t0 := Time.get_ticks_msec()
	BeyondTerrainTex.apply_land_normal(mat, gen)
	print("land normals baked in ", Time.get_ticks_msec() - t0, " ms")
	var img: Image = (mat.get_shader_parameter("land_normal") as Texture2D).get_image()
	var n := BeyondWorldGen.SIZE
	var worst := 0.0
	for i in 2000:
		var x := (i * 7919) % (n - 1)
		var z := (i * 104729) % (n - 1)
		var c := img.get_pixel(x, z)
		var got := Vector3(c.r * 2.0 - 1.0, c.b * 2.0 - 1.0, -(c.g * 2.0 - 1.0))
		var h := gen.heights[z * n + x]
		var want := Vector3(h - gen.heights[z * n + x + 1], 4.0, h - gen.heights[(z + 1) * n + x]).normalized()
		worst = maxf(worst, got.distance_to(want))
	print("land normal worst error ", worst)
	if worst > 0.03:
		push_error("land normals do not match the heights"); ok = false
	# Chunks mark themselves as land (alpha < 0.75) and still sit on the grid.
	var terrain := BeyondTerrain.new()
	terrain.gen = gen
	var arr := terrain.build_chunk_mesh(10, 12, 8).surface_get_arrays(0)
	for c: Color in arr[Mesh.ARRAY_COLOR]:
		if c.a > 0.6:
			push_error("land vertex without the land mark"); ok = false
			break
	for v: Vector3 in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).slice(0, 25):
		if absf(v.y - gen.height_at(v.x, v.z)) > 0.01:
			push_error("chunk off the height grid"); ok = false
			break
	terrain.free()
	# Ridge rock: closed size, outward normals.
	t0 = Time.get_ticks_usec()
	var size := Vector3(62, 150, 66)
	var crag := WallProps.crag_mesh(size, 5, 0.2).surface_get_arrays(0)
	print("ridge rock: ", crag[Mesh.ARRAY_VERTEX].size(), " verts in ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
	var inward := 0
	var bounds := AABB()
	for i in crag[Mesh.ARRAY_VERTEX].size():
		var v: Vector3 = crag[Mesh.ARRAY_VERTEX][i]
		bounds = bounds.expand(v)
		if (v / size).dot(crag[Mesh.ARRAY_NORMAL][i]) < -0.05:
			inward += 1
	print("ridge bounds ", bounds.size, " inward normals ", inward)
	if inward > crag[Mesh.ARRAY_VERTEX].size() / 20 or bounds.size.x > size.x * 1.25 or bounds.size.y < size.y * 0.7:
		push_error("ridge rock malformed"); ok = false
	var old := WallProps.rock_mesh(size, 5, 0.2).get_aabb()
	print("old rock_mesh bounds ", old.size)
	return ok
