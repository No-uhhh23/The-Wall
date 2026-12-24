extends RefCounted
## Where the town's stream leaves the plateau: worn rocks in a broken row across
## the lip, the water sliding between them, curling over and falling free until
## the cliff's own falls (ClimbScenery._waterfall) take it further down.
## No class_name on purpose: preload it.

const FALLS := preload("res://scenes/intro/materials/climb_falls.gdshader")

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const HALF := 3.4        # half the width of the water at the lip
const DROP := 17.0       # how far our own sheet reaches


static func build(parent: Node3D, lip: Vector2, water_y: float) -> void:
	var root := Node3D.new()
	root.name = "StreamLip"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 140
	var rock := ClimbScenery.rock_material(false).duplicate() as ShaderMaterial
	rock.set_shader_parameter("tint_shift", 0.12)
	rock.set_shader_parameter("moss_amount", 0.8)
	var shapes: Array[ArrayMesh] = []
	for k in 5:
		shapes.append(ClimbScenery.broken_rock(60 + k, Vector3(1.0, 0.72, 0.85)))
		await Pace.rest("town: lip rocks")
	# [across, along (+ = out over the edge), height of its middle above the water, size]
	var stones := [
		[-5.3, -0.1, -0.75, 1.3], [-3.9, 0.35, -0.35, 1.3], [5.2, -0.1, -0.7, 1.25], [4.0, 0.3, -0.3, 1.25],
		[-1.35, 0.0, -0.22, 0.75], [1.9, 0.1, -0.30, 0.85], [0.35, -0.9, -0.28, 0.5],
		[-4.6, -2.6, -0.12, 0.55], [4.8, -2.4, -0.15, 0.6],
		[-5.0, 0.9, -2.6, 1.9], [4.9, 0.9, -2.9, 2.0], [-2.6, 0.5, -2.2, 1.5], [0.4, 0.4, -2.5, 1.7], [2.8, 0.5, -2.3, 1.5],
		[-4.2, 0.9, -5.6, 2.0], [3.9, 0.9, -5.9, 1.9], [-0.6, 0.3, -5.4, 1.8],
	]
	for k in stones.size():
		var e: Array = stones[k]
		var s: float = e[3]
		var mi := MeshInstance3D.new()
		mi.mesh = shapes[k % 5]
		mi.material_override = rock
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		mi.transform = Transform3D(b.scaled(Vector3(s * rng.randf_range(0.95, 1.2), s, s)), Vector3(lip.x + e[0], water_y + e[2], lip.y + e[1]))
		root.add_child(mi)
	await Pace.rest("town: lip rocks")
	var mat := ShaderMaterial.new()
	mat.shader = FALLS
	mat.set_shader_parameter("speed", 5.0)
	mat.set_shader_parameter("body", 0.52)
	# three sheets: the body of the water, and two thinner ones thrown further
	for layer in 3:
		var mesh := _sheet(rng, layer)
		var mi := MeshInstance3D.new()
		mi.name = "Waterfall%d" % layer
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(lip.x, water_y, lip.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	await Pace.rest("town: waterfall")
	parent.add_child(TownFx.motes(Vector3(lip.x, water_y - 2.0, lip.y + 1.8), 3.0, Color(0.92, 0.97, 1.0), 40))
	parent.add_child(TownFx.motes(Vector3(lip.x, water_y - 11.0, lip.y + 3.0), 4.5, Color(0.92, 0.97, 1.0), 50))


## Water leaving the edge at walking pace and falling freely, gathered into
## strands by the rocks it has passed.
static func _sheet(rng: RandomNumberGenerator, layer: int) -> ArrayMesh:
	const ACROSS := 18
	const DOWN := 26
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var speed := 3.1 + layer * 0.55
	var width := HALF * (1.0 - layer * 0.16)
	var ph := rng.randf() * TAU
	for i in DOWN + 1:
		var f := float(i) / DOWN
		# the first rows slide over the edge, then it drops
		var fall := maxf(f - 0.14, 0.0) / 0.86
		var t := sqrt(2.0 * DROP * fall * fall / 9.8)
		for k in ACROSS + 1:
			var u := float(k) / ACROSS
			var sway := sin(u * 9.0 + ph) * 0.5 + sin(u * 21.0 + ph * 2.0) * 0.25
			var x := (u * 2.0 - 1.0) * width * lerpf(1.0, 0.72, sqrt(fall)) + sway * 0.18 * fall
			var z := lerpf(-1.5, 0.15, minf(f / 0.14, 1.0)) + t * speed * (1.0 + sway * 0.22)
			var y := 0.04 + layer * 0.02 - 4.9 * t * t - 0.10 * smoothstep(0.06, 0.14, f)
			v.append(Vector3(x, y, z))
			n.append(Vector3(0, 1.0 - fall, 0.3 + fall).normalized())
			uv.append(Vector2(u, (f * 1.6 if fall <= 0.0 else 0.22 + 4.9 * t * t)))
			var a: float = smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.72, 1.0, f)) * [0.95, 0.6, 0.4][layer]
			a *= 0.75 + 0.35 * sway
			col.append(Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	for i in DOWN:
		for k in ACROSS:
			var a := i * (ACROSS + 1) + k
			idx.append_array([a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
