extends Node3D
## The cloud sea under the rim of the world.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


const SLICES := 12


## What cloud and mist share: the sculpted shapes and the drifting noise.
static func puff_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/cloud_puff.gdshader")
	m.set_shader_parameter("puff_tex", load("res://art/textures/clouds/puffs.png"))
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	return m


## Cards for cloud_puff.gdshader. Each spot: x, y, z, width, height, shape, seed, density.
static func puffs(spots: Array[PackedFloat32Array], m: ShaderMaterial, reach: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = spots.size()
	var box := AABB()
	for k in spots.size():
		var s := spots[k]
		var at := Vector3(s[0], s[1], s[2])
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s[3], s[4], s[3])), at))
		mm.set_instance_custom_data(k, Color(s[5], s[6], s[7], 0.0))
		var r := maxf(s[3], s[4]) * 0.7 + reach
		var one := AABB(at - Vector3.ONE * r, Vector3.ONE * r * 2.0)
		box = one if k == 0 else box.merge(one)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = box
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	await _make_clouds()


## The mountain stands in cloud: a ring of it from under the rim to past the horizon,
## in slices so that what is behind you is not drawn. Clouds stand up out of it, higher far off.
func _make_clouds() -> void:
	const ACROSS := 80            # corners along a slice's arc, about 32 m apart at the rim
	var made: Array = []
	var heaps: Array = []
	var r_ := rim
	await Pace.on_worker(func() -> void:
		var rings := PackedFloat32Array()
		var r := 3900.0
		while r < 24000.0:
			rings.append(r)
			r += lerpf(34.0, 1500.0, pow(clampf((r - 6000.0) / 12000.0, 0.0, 1.0), 1.2))
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for slice in SLICES:
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var idx := PackedInt32Array()
			for j in rings.size():
				for k in ACROSS + 1:
					var a := TAU * (slice + float(k) / ACROSS) / SLICES
					verts.append(Vector3(cos(a), 0, sin(a)) * rings[j])
					norms.append(Vector3.UP)
			for j in rings.size() - 1:
				for k in ACROSS:
					var a := j * (ACROSS + 1) + k
					var b := a + ACROSS + 1
					idx.append_array([a, a + 1, b, a + 1, b + 1, b])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_INDEX] = idx
			made.append(arr)
			var spots: Array[PackedFloat32Array] = []
			for k in 46:
				# a few giants far off, middling ones before them, small ones along the rim
				var out := rng.randf()
				var far := lerpf(8500.0, 17000.0, out) if k < 5 else (lerpf(6200.0, 10000.0, out) if k < 13 else lerpf(4700.0, 7400.0, out))
				var a := TAU * (slice + rng.randf()) / SLICES
				var wide := (lerpf(2200.0, 6000.0, pow(rng.randf(), 1.5)) if k < 5
						else (rng.randf_range(600.0, 1900.0) if k < 13 else rng.randf_range(260.0, 800.0)))
				var p := Vector2(cos(a) * far, sin(a) * far - BeyondWorldGen.HALF)
				if far < 6600.0 and r_.inside_by(p.x, p.y) > -120.0 - wide * 0.5:
					continue
				var tall := wide * rng.randf_range(0.55, 1.0)
				spots.append(PackedFloat32Array([p.x, BeyondRim.CLOUDS + 10.0 + tall * 0.22, p.y, wide, tall, rng.randi() % 4, rng.randf(), 1.0]))
			var mid := Vector2(0, -BeyondWorldGen.HALF)      # the farthest first: near ones are laid over them
			spots.sort_custom(func(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
				return Vector2(a[0], a[2]).distance_squared_to(mid) > Vector2(b[0], b[2]).distance_squared_to(mid))
			heaps.append(spots), "rim: cloud")
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/cloud_sea.gdshader")
	m.set_shader_parameter("heap_tex", load("res://art/textures/clouds/heap.png"))
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.render_priority = -1        # over the falls' feet, under what stands in it
	var pm := puff_material()
	for slice in SLICES:
		if not is_inside_tree():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Clouds_%d" % slice
		mi.mesh = BeyondTerrain._mesh(made[slice])
		mi.position = Vector3(0, BeyondRim.CLOUDS, -BeyondWorldGen.HALF)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 260.0
		mi.material_override = m
		add_child(mi)
		await Pace.rest("rim: cloud")
		var up := puffs(heaps[slice], pm, 0.0)
		up.name = "Heads_%d" % slice
		add_child(up)
		await Pace.rest("rim: cloud heads")
