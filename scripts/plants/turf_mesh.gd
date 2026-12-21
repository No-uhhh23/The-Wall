extends RefCounted
## A square patch of short grass for art/shaders/turf.gdshader and the
## outpost's town_grass.gdshader. Blades are curved and stand on an even
## (R2) spread in order of rank, so any first part of them still covers the
## patch: that is how the shaders thin it out with distance.

## size: metres across. segments: 2 = bent blade (near), 0 = one triangle (far).
static func patch(blades: int, of: int, size: float, hmin: float, hmax: float, segments: int, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()   # x = -1 or 1 on the blade's two edges, 0 at the tip
	var cu := PackedFloat32Array()
	var idx := PackedInt32Array()
	for b in blades:
		var root := Vector3(fposmod(0.5 + b * 0.7548777, 1.0) - 0.5, 0, fposmod(0.5 + b * 0.5698403, 1.0) - 0.5) * size
		root += Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-dir.z, 0, dir.x)
		var h := lerpf(hmin, hmax, pow(rng.randf(), 1.3))
		var bend := rng.randf_range(0.2, 0.75) * h
		var half := rng.randf_range(0.009, 0.015) * (0.7 + h)
		var phase := rng.randf()
		var first := v.size()
		var rows := segments + 1
		for r in rows:
			var t := float(r) / rows
			for s: float in [-1.0, 1.0]:
				v.append(root + Vector3(0, h * t, 0) + dir * bend * t * t)
				n.append(side * s)
				uv.append(Vector2(float(b) / of, t))
				uv2.append(Vector2(s, 0))
				cu.append_array([root.x, root.z, half * (1.0 - t * 0.45), phase])
		v.append(root + Vector3(0, h * (1.0 - bend / h * 0.12), 0) + dir * bend)
		n.append(side)
		uv.append(Vector2(float(b) / of, 1.0))
		uv2.append(Vector2.ZERO)
		cu.append_array([root.x, root.z, 0.0, phase])
		for r in rows - 1:
			var i := first + r * 2
			idx.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
		var l := first + (rows - 1) * 2
		idx.append_array([l, l + 1, l + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = cu
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
