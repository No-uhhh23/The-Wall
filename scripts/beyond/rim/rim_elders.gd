extends Node3D
## The elder caps: fungi as tall as towers on the hilltops of the black headlands. Their gills light the
## slopes below them, so in that endless night there is always a light on the skyline to walk to.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

## [x, z, size, turn, which of KINDS]
const ELDERS := [
	[-4188, -4384, 4.6, 20, 0], [-4284, -3664, 3.8, 200, 1], [-4044, -4600, 4.2, 90, 2], [-4236, -4048, 3.4, 310, 0], [-3852, -4744, 4.4, 45, 1],
	[-2508, -4456, 5.0, 130, 0], [-3420, -4576, 5.4, 240, 2], [-3396, -3760, 5.0, 10, 0], [-4020, -3880, 4.8, 75, 2], [-4020, -4216, 3.2, 160, 1],
	[-3156, -4528, 3.6, 290, 0], [-2892, -3832, 4.4, 220, 1], [-3396, -4000, 4.0, 120, 2], [-3636, -3832, 3.2, 350, 0], [-3540, -4264, 4.0, 60, 0],
	[-3780, -4024, 3.0, 180, 1], [-3804, -4456, 4.6, 30, 2], [-2580, -4144, 4.2, 260, 1], [-2364, -4648, 3.8, 100, 2], [-2316, -4168, 4.6, 330, 0]]
const KINDS := 3
const GROVES := [Vector2(-2925, -4095)]        # these first, then one on every stretch of the lakes' shores
const APART := 165.0


## Nothing else grows where they stand: [middle, radius].
static func taken() -> Array:
	return ELDERS.map(func(e: Array) -> Array: return [Vector2(e[0], e[1]), 2.4 * float(e[2])])


## Where the lesser ones stand together by the water: [middle, ...], each with its light on the ground and on the lake.
static func _shores(gen: BeyondWorldGen) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.assign(GROVES)
	for z in range(-5000, -3500, 30):
		for x in range(-4400, -2230, 30):
			var at := Vector2(x, z)
			var h := gen.height_at(x, z)
			if h < 1.6 or h > 9.0 or BeyondWorldGen.inside(x, z) or gen.biome_at(x, z) != BeyondWorldGen.Biome.NIGHTFOLD or gen.normal_at(x, z).y < 0.93 or not gen.on_land(x, z, 25.0):
				continue
			if out.any(func(o: Vector2) -> bool: return o.distance_to(at) < APART):
				continue
			for k in 8:
				var p := at + Vector2.from_angle(TAU * k / 8.0) * 36.0
				if gen.height_at(p.x, p.y) < -0.5:
					out.append(at)
					break
	return out


## Every grove's fungi: [[middle, kind, [Transform3D]]].
static func _plan(gen: BeyondWorldGen) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var out: Array = []
	for mid in _shores(gen):
		var stand: Array[Transform3D] = []
		for k in rng.randi_range(6, 10):
			var p := mid + Vector2.from_angle(rng.randf() * TAU) * 17.0 * sqrt(rng.randf())
			var size := rng.randf_range(0.45, 1.05) * (1.7 if k == 0 else 1.0) * (1.0 if mid in GROVES else 1.5)      # by the water they are seen from the far shore
			var h := gen.height_at(p.x, p.y)
			if h > 0.7 and stand.all(func(o: Transform3D) -> bool: return Vector2(o.origin.x, o.origin.z).distance_to(p) > 4.2):
				stand.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, h - 0.2 * size, p.y)))
		if stand.size() > 2:
			out.append([mid, rng.randi() % KINDS, stand])
	return out


func setup(on: BeyondRimLand) -> void:
	var meshes: Array = []
	var shapes: Array = []
	await Pace.on_worker(func() -> void:
		for k in KINDS:
			var mesh := GreatFungus.family(731 + k * 5, null, 48, 1)
			meshes.append(mesh)
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(GreatFungus.family(731 + k * 5, null, 12, 1).get_faces())
			shapes.append(shape), "rim: elder caps")
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.add_to_group("great_rocks")
	add_child(body)
	var halo := _halo()
	for e: Array in ELDERS:
		if not is_inside_tree():
			return
		var kind: int = e[4]
		var size: float = e[2]
		var glow: Color = GreatFungus.GLOWS[kind]
		var low := INF
		for k in 8:
			var p := Vector2(e[0], e[1]) + Vector2.from_angle(TAU * k / 8.0) * 1.1 * size
			low = minf(low, on.gen.height_at(p.x, p.y))
		var mi := MeshInstance3D.new()
		mi.name = "Elder_%d" % get_child_count()
		mi.mesh = meshes[kind]
		mi.material_override = GreatFungus.material(glow, 1.5)
		mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[3]))).scaled(Vector3.ONE * size), Vector3(e[0], low, e[1]))
		mi.layers = GreatFungus.LAYER
		add_child(mi)
		var cs := CollisionShape3D.new()
		var faces: PackedVector3Array = (shapes[kind] as ConcavePolygonShape3D).get_faces()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(Transform3D(mi.basis, Vector3.ZERO) * faces)
		cs.shape = shape
		cs.position = mi.position
		body.add_child(cs)
		var under := mi.position + Vector3.UP * 5.2 * size
		var lamp := OmniLight3D.new()
		lamp.light_color = glow
		lamp.light_energy = 85.0
		lamp.light_cull_mask = 0xFFFFF & ~GreatFungus.LAYER          # they carry their own light already
		lamp.light_specular = 0.1
		lamp.omni_range = 17.0 * size
		lamp.omni_attenuation = 1.0
		lamp.position = under
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 700.0
		lamp.distance_fade_length = 300.0
		add_child(lamp)
		var air := MeshInstance3D.new()       # the damp air round it, lit
		air.mesh = halo
		air.set_instance_shader_parameter("tint", glow)
		air.position = under
		air.scale = Vector3.ONE * size
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(air)
		await Pace.rest("rim: elder cap")


	var plan := [[]]
	await Pace.on_worker(func() -> void: plan[0] = _plan(on.gen), "rim: groves")
	var lights := FungusLight.new()
	add_child(lights)
	for g: Array in plan[0]:
		if not is_inside_tree():
			return
		_grove(g, body, lights, halo)
		await Pace.rest("rim: grove")


func _grove(g: Array, body: StaticBody3D, lights: FungusLight, halo: Mesh) -> void:
	var mid: Vector2 = g[0]
	var kind: int = g[1]
	var stand: Array[Transform3D] = g[2]
	var glow: Color = GreatFungus.GLOWS[kind]
	var here := stand[0].origin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = GreatFungus.family(301 + kind + 3 * (hash(mid) % 2), GreatFungus.material(glow, 1.25))
	mm.instance_count = stand.size()
	for k in stand.size():
		var size := stand[k].basis.x.length()
		mm.set_instance_transform(k, Transform3D(stand[k].basis, stand[k].origin - here))
		lights.add(stand[k].origin, size, glow)
		var stem := CylinderShape3D.new()
		stem.radius = 0.6 * size
		stem.height = 6.0 * size
		var cs := CollisionShape3D.new()
		cs.shape = stem
		cs.position = stand[k].origin + Vector3.UP * 3.0 * size
		body.add_child(cs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = here
	mi.layers = GreatFungus.LAYER
	mi.visibility_range_end = 1400.0
	add_child(mi)
	var lamp := OmniLight3D.new()      # seen from over the water: the shore under them is lit, and the lake before it
	lamp.light_color = glow
	lamp.light_energy = 55.0
	lamp.light_cull_mask = 0xFFFFF & ~GreatFungus.LAYER
	lamp.omni_range = 46.0
	lamp.omni_attenuation = 0.9
	lamp.position = Vector3(mid.x, here.y + 11.0, mid.y)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 650.0
	lamp.distance_fade_length = 200.0
	add_child(lamp)
	var air := MeshInstance3D.new()
	air.mesh = halo
	air.set_instance_shader_parameter("tint", glow)
	air.position = Vector3(mid.x, here.y + 5.0, mid.y)
	air.scale = Vector3.ONE * 1.5
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(air)


func _halo() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(20, 20)
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/elder_halo.gdshader")
	q.material = m
	return q
