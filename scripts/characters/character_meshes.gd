class_name CharacterMeshes
extends RefCounted
## Builds the smooth, rounded meshes the characters are made of.
##
## Every shape is a "lathe": a stack of elliptical rings turned around the
## Y axis. Each vertex also stores where it sits on the whole body in the
## rest pose (CUSTOM0.xyz), so the class shaders can paint one continuous
## pattern (scales, veins, seams...) across separate arm, leg and torso parts.

## Builds a mesh from rings listed top to bottom. Each ring is
## Vector4(y, radius_x, radius_z, z_offset). A ring with zero radius becomes
## a single pole vertex. Angle 0 is +Z (the character's back), so an open arc
## from -span to +span leaves the front (-Z) open, which cloaks and hoods use.
## body_xform places the mesh in body space for the CUSTOM0 pattern coords.
static func lathe(rings: Array, segments: int, body_xform := Transform3D.IDENTITY,
		arc_from := -PI, arc_to := PI, closed := true) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var custom := PackedFloat32Array()
	var idx := PackedInt32Array()
	var cols := segments if closed else segments + 1

	# v runs along the profile by arc length so textures do not stretch.
	var lens: Array[float] = [0.0]
	for i in range(1, rings.size()):
		var a: Vector4 = rings[i - 1]
		var b: Vector4 = rings[i]
		lens.append(lens[i - 1] + Vector2(b.x - a.x, b.y - a.y).length())
	var total: float = maxf(lens[lens.size() - 1], 0.00001)

	var row_start: Array[int] = []
	var row_count: Array[int] = []
	for i in rings.size():
		var r: Vector4 = rings[i]
		row_start.append(verts.size())
		var pole := closed and r.y < 0.00001 and r.z < 0.00001
		var n := 1 if pole else cols
		row_count.append(n)
		for j in n:
			var t := float(j) / float(segments)
			var ang := lerpf(arc_from, arc_to, t)
			var p := Vector3(sin(ang) * r.y, r.x, cos(ang) * r.z + r.w)
			verts.append(p)
			uvs.append(Vector2(t, lens[i] / total))
			var bp := body_xform * p
			custom.append_array([bp.x, bp.y, bp.z, 0.0])

	# Rows go downward and the angle grows toward +X; this order makes the
	# outside the front face.
	for i in rings.size() - 1:
		var a0 := row_start[i]
		var b0 := row_start[i + 1]
		var na := row_count[i]
		var nb := row_count[i + 1]
		for j in segments:
			var j1 := (j + 1) % segments if closed else j + 1
			var aj := a0 + (0 if na == 1 else j)
			var aj1 := a0 + (0 if na == 1 else j1)
			var bj := b0 + (0 if nb == 1 else j)
			var bj1 := b0 + (0 if nb == 1 else j1)
			if na != 1:
				idx.append_array([aj, aj1, bj])
			if nb != 1:
				idx.append_array([aj1, bj1, bj])

	return _commit(verts, uvs, custom, idx)


## A rounded limb hanging down from its joint: a sphere of radius r_top at
## y=0, a sphere of radius r_bot at y=-length, smoothly joined.
static func limb_rings(length: float, r_top: float, r_bot: float, depth := 1.0,
		cap_steps := 6, body_steps := 5) -> Array:
	var rings := []
	for k in cap_steps + 1:
		var a := PI * 0.5 * (1.0 - float(k) / cap_steps)
		rings.append(Vector4(sin(a) * r_top, cos(a) * r_top, cos(a) * r_top * depth, 0.0))
	for k in range(1, body_steps):
		var t := float(k) / body_steps
		var r := lerpf(r_top, r_bot, t)
		rings.append(Vector4(-length * t, r, r * depth, 0.0))
	for k in cap_steps + 1:
		var a := PI * 0.5 * float(k) / cap_steps
		rings.append(Vector4(-length - sin(a) * r_bot, cos(a) * r_bot, cos(a) * r_bot * depth, 0.0))
	return rings


## An ellipsoid centred at cy. "egg" > 0 makes the bottom half narrower.
static func ellipsoid_rings(cy: float, rx: float, ry: float, rz: float,
		steps := 14, egg := 0.0, zoff := 0.0) -> Array:
	var rings := []
	for k in steps + 1:
		var a := PI * 0.5 - PI * float(k) / steps
		var s := cos(a)
		var squeeze := 1.0 - egg * clampf(-sin(a), 0.0, 1.0)
		rings.append(Vector4(cy + sin(a) * ry, s * rx * squeeze, s * rz * squeeze, zoff))
	return rings


## Smooths a coarse list of control rings with Catmull-Rom so silhouettes
## (torso, hood) come out soft instead of faceted.
static func smooth_rings(ctrl: Array, steps := 4) -> Array:
	var out := []
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector4 = ctrl[maxi(i - 1, 0)]
		var p1: Vector4 = ctrl[i]
		var p2: Vector4 = ctrl[i + 1]
		var p3: Vector4 = ctrl[mini(i + 2, n - 1)]
		for s in steps:
			var t := float(s) / steps
			var v := _catmull(p0, p1, p2, p3, t)
			# Keep the poles exact so the shape closes.
			if s == 0:
				v = p1
			out.append(Vector4(v.x, maxf(v.y, 0.0), maxf(v.z, 0.0), v.w))
	out.append(ctrl[n - 1])
	return out


## A curtain of cloth: u goes around the back from -span to +span, v goes
## from the shoulders (0) to the hem (1). Shape keys:
## top_y, length, top_rx, top_rz, flare_x, flare_z, span, folds, fold_amp,
## z_off, cols, rows, shoulder (0..1 how far the top curls in toward the neck),
## fold_phase, fold_abs (folds all bulge outward, for wing membranes), gather (seed:
## folds of uneven width and depth, round ridges and narrow valleys, as heavy cloth hangs).
## CUSTOM0.w is 1 in the valleys.
static func cloak_sheet(p: Dictionary) -> ArrayMesh:
	var cols: int = p.get("cols", 40)
	var rows: int = p.get("rows", 36)
	var top_y: float = p.get("top_y", 0.25)
	var length: float = p.get("length", 1.2)
	var top_rx: float = p.get("top_rx", 0.27)
	var top_rz: float = p.get("top_rz", 0.15)
	var flare_x: float = p.get("flare_x", 0.12)
	var flare_z: float = p.get("flare_z", 0.3)
	var span: float = p.get("span", 2.4)
	var folds: float = p.get("folds", 7.0)
	var fold_amp: float = p.get("fold_amp", 0.03)
	var z_off: float = p.get("z_off", 0.01)
	var shoulder: float = p.get("shoulder", 0.12)
	var fold_phase: float = p.get("fold_phase", 0.0)
	var fold_abs: bool = p.get("fold_abs", false)

	var gather: int = p.get("gather", 0)
	var edges := PackedFloat32Array([0.0])
	var deeps := PackedFloat32Array()
	if gather:
		var rng := RandomNumberGenerator.new()
		rng.seed = gather
		for k in int(folds):
			edges.append(edges[k] + rng.randf_range(0.55, 1.5))
			deeps.append(rng.randf_range(0.5, 1.0))

	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var custom := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i in rows + 1:
		var v := float(i) / rows
		var y := top_y - length * v
		var rf := 1.0
		if v < shoulder:
			# Curl the top in and up over the shoulders toward the neck.
			var k := v / shoulder
			rf = lerpf(0.5, 1.0, sin(k * PI * 0.5))
			y = top_y + 0.07 * cos(k * PI * 0.5) - length * v
		var drop := pow(v, 0.85)
		var rx := (top_rx + flare_x * drop) * rf
		var rz := (top_rz + flare_z * drop) * rf
		for j in cols + 1:
			var u := float(j) / cols
			var ang := lerpf(-span, span, u)
			var wave := sin(ang * folds + fold_phase)
			if fold_abs:
				wave = absf(wave)
			var valley := 0.0
			if gather:
				var at := u * edges[-1]
				var k := clampi(edges.bsearch(at, false) - 1, 0, deeps.size() - 1)
				var f := (at - edges[k]) / (edges[k + 1] - edges[k])
				var h := sqrt(pow(sin(f * PI), 2.0) + 0.03) - 0.17
				wave = h * deeps[k] * 2.0 - 0.9
				valley = clampf(1.0 - h * 1.5, 0.0, 1.0) * deeps[k] * smoothstep(0.03, 0.55, v)
			var fold := fold_amp * wave * smoothstep(0.05, 0.5, v)
			# Edges at the front fall straight; the back flares most.
			var back := cos(ang) * 0.5 + 0.5
			var pos := Vector3(sin(ang) * (rx + fold), y, cos(ang) * (rz + fold) * lerpf(0.75, 1.0, back) + z_off)
			verts.append(pos)
			uvs.append(Vector2(u, v))
			custom.append_array([pos.x, pos.y, pos.z, valley])
	for i in rows:
		for j in cols:
			var a := i * (cols + 1) + j
			var b := a + cols + 1
			idx.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _commit(verts, uvs, custom, idx)


static func _commit(verts: PackedVector3Array, uvs: PackedVector2Array,
		custom: PackedFloat32Array, idx: PackedInt32Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		# Area weighted face normal, pointing outward.
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_CUSTOM0] = custom
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return mesh


static func _catmull(p0: Vector4, p1: Vector4, p2: Vector4, p3: Vector4, t: float) -> Vector4:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 \
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
