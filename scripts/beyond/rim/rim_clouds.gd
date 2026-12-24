extends Node3D
## The cloud sea under the rim of the world.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	await _make_clouds()


## The mountain stands in cloud: a ring of it from under the rim to past the horizon,
## in slices so that what is behind you is not drawn.
func _make_clouds() -> void:
	const SLICES := 12
	const ACROSS := 56            # corners along a slice's arc, about 45 m apart at the rim
	var made: Array = []
	await Pace.on_worker(func() -> void:
		var rings := PackedFloat32Array()
		var r := 3900.0
		while r < 12500.0:
			rings.append(r)
			r += lerpf(48.0, 700.0, pow(clampf((r - 6000.0) / 5500.0, 0.0, 1.0), 1.3))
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
			made.append(arr), "rim: cloud")
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/cloud_sea.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	for arr: Array in made:
		if not is_inside_tree():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Clouds_%d" % get_child_count()
		mi.mesh = BeyondTerrain._mesh(arr)
		mi.position = Vector3(0, BeyondRim.CLOUDS, -BeyondWorldGen.HALF)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 260.0
		mi.material_override = m
		add_child(mi)
		await Pace.rest("rim: cloud")
