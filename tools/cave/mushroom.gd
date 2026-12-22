extends RefCounted
## The one glowing mushroom of the cave (models/cave/mushroom.res): a round
## cap with a rolled rim, gills under it running into the stem, a stem with a
## swollen foot. 1 m tall, 0.42 m from middle to rim; every copy is bent and
## squashed in art/shaders/cave_mushroom.gdshader, which also draws gills and spots.
## UV.x: 0 stem, 0.5 top of the cap, 1 gills. UV.y: way along the part.
## Three levels of detail over the same points: 1/1, 1/2, 1/4 of the sides.

const SIDES := 32
const W := 0.42


static func make() -> ArrayMesh:
	# rings of (radius, height, part, along); the cap and the gills share no points, so the rim stays crisp
	var top: Array = []
	for i in 9:            # crown to rim, a soft dome with a slight brow
		var a := i / 8.0 * PI * 0.5
		top.append([W * sin(a), 1.0 + W * (0.70 * pow(cos(a), 1.15) - 0.06), 0.5, i / 8.0])
	top.append([W * 0.975, 1.0 - W * 0.115, 0.5, 1.0])      # the rim rolls in
	top.append([W * 0.92, 1.0 - W * 0.125, 0.5, 1.0])
	var under: Array = []
	for i in 5:            # rim to stem, arching up and running down onto it
		var u := i / 4.0
		under.append([lerpf(W * 0.92, W * 0.15, u), 1.0 + W * (-0.125 + 0.26 * sin(u * PI * 0.62) - 0.10 * u * u), 1.0, u])
	var stem: Array = []
	for i in 9:            # up into the gills, past their end, so nothing gapes
		var u := i / 8.0
		stem.append([W * (0.125 + 0.13 * pow(1.0 - u, 3.0) + 0.05 * pow(u, 6.0)), u * (1.0 + W * 0.06), 0.0, u])
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var lods: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for part: Array in [[top, true], [under, false], [stem, false]]:
		var rings: Array = part[0]
		var at := pos.size()
		for r: Array in rings:
			for s in SIDES:
				var t := s * TAU / SIDES
				pos.append(Vector3(cos(t) * r[0], r[1], sin(t) * r[0]))
				uv.append(Vector2(r[2], r[3]))
		for l in 3:
			var hop := 1 << l
			var rows: Array = range(0, rings.size(), hop)
			if rows[-1] != rings.size() - 1:
				rows.append(rings.size() - 1)
			var wide := hop if part[0] != stem else hop * 2      # (a thin stem needs fewer sides)
			for k in rows.size() - 1:
				for s in range(0, SIDES, wide):
					var a: int = at + rows[k] * SIDES + s
					var b: int = at + rows[k] * SIDES + (s + wide) % SIDES
					var c: int = at + rows[k + 1] * SIDES + s
					var d: int = at + rows[k + 1] * SIDES + (s + wide) % SIDES
					# (clockwise seen from outside; the stem's rings climb, the cap's fall)
					if part[0] == stem:
						lods[l].append_array([a, b, c, b, d, c])
					else:
						lods[l].append_array([a, c, b, b, c, d])
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	var ids: PackedInt32Array = lods[0]
	var full: PackedInt32Array = ids
	for i in range(0, full.size(), 3):
		var n := (pos[full[i + 2]] - pos[full[i]]).cross(pos[full[i + 1]] - pos[full[i]])
		for j in 3:
			nor[full[i + j]] += n
	# points that share a place (the crown, the sides the stem skips) share a normal
	var sum := {}
	for i in pos.size():
		var key := Vector3i((pos[i] * 5000.0).round()) if uv[i].x == 0.5 else Vector3i(i, -1, 0)
		sum[key] = sum.get(key, Vector3.ZERO) + nor[i]
	for i in pos.size():
		var key := Vector3i((pos[i] * 5000.0).round()) if uv[i].x == 0.5 else Vector3i(i, -1, 0)
		var n: Vector3 = sum[key]
		if n.length_squared() < 1e-12 or uv[i].x == 0.0:
			n = Vector3(pos[i].x, 0.0, pos[i].z)
		nor[i] = n.normalized()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = lods[0]
	var m := ArrayMesh.new()
	# (how far each level strays from round, in metres for a common 0.35 m one)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {0.003: lods[1], 0.012: lods[2]})
	m.custom_aabb = AABB(Vector3(-0.7, -0.1, -0.7), Vector3(1.4, 1.6, 1.4))
	print("mushroom: %d, %d, %d triangles" % [lods[0].size() / 3, lods[1].size() / 3, lods[2].size() / 3])
	return m
