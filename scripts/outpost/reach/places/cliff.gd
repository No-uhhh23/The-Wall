@tool
extends RefCounted
## What is on the Wall itself beside the town: old galleries cut into its face (the harbour's in the east, tombs in the west),
## waters that fall two hundred metres from it, and the birds that nest there. Built once by Reach, seen from far away.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const FACE := -300.0
## [x, how high, how far the rock stands out there]
const GALLERIES := [[-560.0, 62.0, 10.0], [-880.0, 84.0, 13.0], [-1200.0, 66.0, 9.0], [-1580.0, 78.0, 12.0], [600.0, 74.0, 10.0], [1000.0, 66.0, 11.0], [1400.0, 82.0, 11.0], [1660.0, 60.0, 8.0]]
const FALLS := [[-1080.0, 204.0, 33.0], [-1500.0, 244.0, 36.0], [880.0, 246.0, 37.0], [1290.0, 284.0, 30.0], [1590.0, 222.0, 33.0]]


## A colonnade on its ledge, looking along +z, the rock's face at z 0. Some of it has gone down the cliff.
static func gallery(tm: TownMesh, k: int) -> void:
	var r := J.dice(8800 + k)
	for q in 13:      # the ledge
		Stones.block(tm, Vector3(-22.5 + q * 3.75, -1.2 + r.randfn(0, 0.12), -1.5 + r.randfn(0, 0.4)), Vector3(3.9, 2.4, 10.0), "ancient_cut" if q % 3 else "stone_dark_cut", Vector3(0, r.randfn(0, 2), r.randfn(0, 1)), 4, 0.35)
	var gone := 6 + k % 2
	for e: Vector2 in [Vector2(-21.6, -21.6 + 5.4 * (gone - 1)), Vector2(-21.6 + 5.4 * (gone + 1), 21.6)]:      # the dark behind it; where it has fallen there is only the rock
		if e.y - e.x > 1.0:
			tm.box(Vector3((e.x + e.y) * 0.5, 5.0, 0.4), Vector3(e.y - e.x, 10.0, 0.3), "ancient_dark", Vector3.ZERO, false)
	for q in 9:      # and what is left of it on the ledge
		var s := r.randf_range(0.9, 2.2)
		Stones.block(tm, Vector3(-21.6 + 5.4 * gone + r.randfn(0, 2.6), s * 0.25, 1.6 + r.randfn(0, 1.2)), Vector3(s * 1.3, s * 0.8, s), "ancient_cut", Vector3(r.randfn(0, 15), r.randf() * 180.0, r.randfn(0, 15)), 4, 0.15)
	for q in 9:
		var x := -21.6 + q * 5.4
		var tall := 9.6 if q != gone else 3.4
		for row in (3 if q != gone else 1):
			Stones.block(tm, Vector3(x, 1.6 + row * 3.2, 2.0), Vector3(1.7 - row * 0.1, 3.25, 1.7 - row * 0.1), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.12)
		if q == gone:
			continue
		Stones.block(tm, Vector3(x, tall + 0.4, 2.0), Vector3(2.7, 0.9, 2.6), "ancient_cut", Vector3.ZERO, 4, 0.08)
		if q < 8 and q != gone - 1:
			for s: float in [-1.0, 1.0]:      # a pointed arch between two of them
				Stones.block(tm, Vector3(x + 2.7 + s * 1.35, tall + 1.2, 1.9), Vector3(2.9, 1.2, 2.0), "ancient_cut", Vector3(0, 0, -s * 24.0), 4, 0.08)
			Stones.block(tm, Vector3(x + 2.7, tall + 2.8, 0.6), Vector3(5.5, 1.7, 4.2), "stone_dark_cut" if q % 3 == 0 else "ancient_cut", Vector3(0, r.randfn(0, 1), 0), 4, 0.2)
			if (q + k) % 3 == 0:      # somebody keeps a light there
				tm.box(Vector3(x + 2.7, 2.6, 0.62), Vector3(1.3, 3.4, 0.2), "window", Vector3.ZERO, false)
	for q in 2:      # the colours it flew, or what is left of them
		var x: float = [-13.5, 2.7][q]
		for n in 6:      # torn into ribbons, each as long as the wind has left it
			var long: float = [6.0, 13.5, 9.0, 3.5, 11.0, 5.0][(n + q * 2) % 6]
			var wide: float = [0.5, 0.34, 0.6, 0.45, 0.26, 0.5][n]
			J.cloth(tm, 2, 14, [["cloth_slate", "cloth_moss"], ["cloth_crimson", "cloth_gold"]][k][q], 0, Vector2(wide, long), func(u: float, v: float) -> Vector3:
				var turn := 2.2 * v * sin(n * 1.7 + q) + 0.5 * sin(v * 6.0 + n)
				return Vector3(x - 1.5 + n * 0.58 + (u - 0.5) * wide * cos(turn) * (1.0 - 0.5 * v) + 0.35 * sin(v * 5.0 + n * 2.0) * v, 0.2 - v * long, 4.1 + (u - 0.5) * wide * sin(turn) + 0.5 * sin(v * 4.0 + n) * v), "lrb")
	for q in 34:      # a stair down the face, and where it broke off
		if q in [21, 22, 23]:
			continue
		Stones.block(tm, Vector3(25.0 + q * 1.15, -1.6 - q * 0.62, 1.2 + r.randfn(0, 0.15)), Vector3(1.5, 0.7, 5.5), "ancient_cut", Vector3(0, r.randfn(0, 3), r.randfn(0, 2)), 2, 0.12)


static func build(reach: Reach, side: float) -> void:
	var made: Array = []
	var k := int(side > 0.0)
	await Reach.Pace.on_worker(func() -> void:
		var tm := TownMesh.new()
		gallery(tm, k)
		made.append(tm)
		made.append(_bird()), "reach: galleries")
	if not reach.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "Cliff" + ("East" if k else "West")
	reach.add_child(root)
	# cut from the Wall's own rock, so it wears and takes the light as that does (the masonry of the town turned pale blue here)
	var skins := {"ancient_dark": TheWall.rock_material(Color(0.055, 0.050, 0.050)), "ancient_cut": TheWall.rock_material(Color(0.36, 0.335, 0.31)), "stone_dark_cut": TheWall.rock_material(Color(0.27, 0.25, 0.24))}
	var mesh := ArrayMesh.new()
	var cut: TownMesh = made[0]
	for key: String in cut._surfaces:
		if key == "canvas":      # a hundred years of weather: what is left of its colour
			var left := PackedColorArray()
			for c: Color in cut._surfaces[key].c:
				left.append(Color(c.r, c.g, c.b).lerp(Color(0.30, 0.20, 0.11), 0.7) * 0.34)
			cut._add_surface(mesh, key, cut._surfaces[key], left)
			var rag := StandardMaterial3D.new()
			rag.vertex_color_use_as_albedo = true
			rag.roughness = 1.0
			rag.metallic_specular = 0.0
			rag.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.surface_set_material(mesh.get_surface_count() - 1, rag)
			continue
		cut._add_surface(mesh, key, cut._surfaces[key])
		if skins.has(key):
			mesh.surface_set_material(mesh.get_surface_count() - 1, skins[key])
	for g: Array in GALLERIES:
		if g[0] * side > 0.0:
			var mi := MeshInstance3D.new()
			mi.name = "Gallery"
			mi.mesh = mesh
			mi.position = Vector3(g[0], g[1], FACE + float(g[2]) - 0.5)
			mi.scale = Vector3.ONE * 1.6
			mi.visibility_range_end = 900.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi, true)
	var water := ShaderMaterial.new()
	water.shader = preload("res://art/shaders/long_falls.gdshader")
	var spray := water.duplicate() as ShaderMaterial
	spray.set_shader_parameter("spray", 1.0)
	for f: Array in FALLS:
		if f[0] * side < 0.0:
			continue
		var z: float = FACE + f[2]
		var ground := ReachShape.ground(f[0], z)
		var tall: float = f[1] - ground
		for q in 2:
			var sheet := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(15.0 - q * 6.0, tall + 6.0)
			quad.subdivide_depth = 24
			quad.subdivide_width = 3
			sheet.name = "Falls"
			sheet.mesh = quad
			sheet.position = Vector3(f[0] + q * 2.5, ground + tall * 0.5 - 1.0, z + 0.5 + q * 1.6)
			sheet.material_override = water
			sheet.visibility_range_end = 1100.0
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sheet, true)
		for q in 2:
			var puff := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(58.0 - q * 20.0, 34.0 - q * 12.0)
			puff.name = "Spray"
			puff.mesh = quad
			puff.position = Vector3(f[0], ground + 11.0 - q * 4.0, z + 4.0 + q * 6.0)
			puff.material_override = spray
			puff.visibility_range_end = 1100.0
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(puff, true)
	var r := RandomNumberGenerator.new()
	r.seed = 77 + k
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = made[1]
	mm.instance_count = 44
	for i in 44:      # four companies of them, each round a gallery
		var g: Array = GALLERIES[k * 4 + i / 11]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(g[0] + r.randfn(0, 14), g[1] + r.randf_range(-26, 26), FACE + 62.0 + r.randfn(0, 10))))
		var way := 1.0 if i % 11 < 8 else -1.0
		mm.set_instance_custom_data(i, Color(r.randf_range(14, 44), way * r.randf_range(0.16, 0.30), r.randf() * TAU, r.randf_range(1.0, 1.7)))
	var birds := MultiMeshInstance3D.new()
	birds.name = "Birds"
	birds.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://scenes/wall/materials/wall_crow.gdshader")
	m.set_shader_parameter("body_color", Color(0.86, 0.87, 0.88))
	birds.material_override = m
	birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	birds.custom_aabb = AABB(Vector3(minf(side * 500.0, side * 1760.0), 0, -330), Vector3(1260, 190, 180))
	root.add_child(birds)


## A gull, head to -z, a metre and a half from tip to tip.
static func _bird() -> ArrayMesh:
	var v := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		v.append_array([Vector3(0, 0, -0.42), Vector3(s * 0.09, 0.02, 0.0), Vector3(0, 0.07, 0.0), Vector3(0, 0.07, 0.0), Vector3(s * 0.09, 0.02, 0.0), Vector3(0, 0, 0.5)])
		v.append_array([Vector3(0, 0.03, -0.14), Vector3(s * 0.4, 0.05, -0.2), Vector3(0, 0.03, 0.12), Vector3(s * 0.4, 0.05, -0.2), Vector3(s * 0.38, 0.05, 0.05), Vector3(0, 0.03, 0.12)])
		v.append_array([Vector3(s * 0.4, 0.05, -0.2), Vector3(s * 0.95, 0.0, 0.08), Vector3(s * 0.38, 0.05, 0.05)])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
