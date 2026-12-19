class_name MountMesh
extends RefCounted
## Smooth organic shapes for the mounts (MountRig): swept tubes with
## elliptical cross-sections and painted vertex colours, flat feathers and
## leaves, and wing membranes. Everything is generated in code, like the
## characters (CharacterMeshes) and monsters (MobRig), but from curves instead
## of stacked primitives, so bodies read as one continuous animal.
##
## Winding follows CharacterMeshes.lathe, so the outside faces the camera and
## the outline pass (inverted hull) works.


## A tube along `pts` (Vector3), with cross-section half sizes `rad`
## (Vector2: x = to the side, y = "up", which follows `up_hint`).
## `cols` (Color per point, optional) is written as vertex colour; `paint`
## (Callable(pos: Vector3, along: float, around: float, base: Color) -> Color)
## may vary it per vertex (bellies, dapples, stripes). Ends are domed shut.
static func tube(pts: Array, rad: Array, seg := 16, cols: Array = [], up_hint := Vector3.UP,
		paint: Callable = Callable(), steps := 4, cap := true) -> ArrayMesh:
	var P := _smooth3(pts, steps)
	var R := _smooth2(rad, steps)
	var C: Array = []
	if cols.size() == pts.size():
		C = _smooth_col(cols, steps)
	var n := P.size()
	# Tangents and parallel-transported frames.
	var T: Array[Vector3] = []
	for i in n:
		var a: Vector3 = P[maxi(i - 1, 0)]
		var b: Vector3 = P[mini(i + 1, n - 1)]
		var t := b - a
		T.append(t.normalized() if t.length() > 0.00001 else Vector3.FORWARD)
	var N: Array[Vector3] = []
	var up := up_hint - T[0] * up_hint.dot(T[0])
	if up.length() < 0.01:
		up = Vector3.BACK - T[0] * Vector3.BACK.dot(T[0])
	N.append(up.normalized())
	for i in range(1, n):
		var prev: Vector3 = N[i - 1]
		var v := prev - T[i] * prev.dot(T[i])
		N.append(v.normalized() if v.length() > 0.0001 else prev)

	# Rings, plus domed caps.
	var rings: Array = []   # [centre, S, N, rx, ry, color, along]
	var total := 0.0
	var along: Array[float] = [0.0]
	for i in range(1, n):
		total += (P[i] - P[i - 1]).length()
		along.append(total)
	var col0: Color = C[0] if not C.is_empty() else Color.WHITE
	var col1: Color = C[n - 1] if not C.is_empty() else Color.WHITE
	var r0: Vector2 = R[0]
	var r1: Vector2 = R[n - 1]
	if cap:
		for k in range(3, 0, -1):
			var a := float(k) / 3.0 * PI * 0.5
			var s := T[0].cross(N[0]).normalized()
			rings.append([P[0] - T[0] * sin(a) * minf(r0.x, r0.y) * 0.9, s, N[0], r0.x * cos(a), r0.y * cos(a), col0, 0.0])
	for i in n:
		var s := T[i].cross(N[i]).normalized()
		var r: Vector2 = R[i]
		rings.append([P[i], s, N[i], r.x, r.y, C[i] if not C.is_empty() else Color.WHITE, along[i] / maxf(total, 0.0001)])
	if cap:
		for k in range(1, 4):
			var a := float(k) / 3.0 * PI * 0.5
			var s := T[n - 1].cross(N[n - 1]).normalized()
			rings.append([P[n - 1] + T[n - 1] * sin(a) * minf(r1.x, r1.y) * 0.9, s, N[n - 1], r1.x * cos(a), r1.y * cos(a), col1, 1.0])

	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for ri in rings.size():
		var r: Array = rings[ri]
		for j in seg:
			var ang := TAU * j / seg
			var p: Vector3 = r[0] + (r[1] as Vector3) * cos(ang) * float(r[3]) + (r[2] as Vector3) * sin(ang) * float(r[4])
			verts.append(p)
			var c: Color = r[5]
			if paint.is_valid():
				c = paint.call(p, float(r[6]), ang, c)
			colors.append(c)
			uvs.append(Vector2(float(j) / seg, float(r[6])))
	for ri in rings.size() - 1:
		var a0 := ri * seg
		var b0 := (ri + 1) * seg
		for j in seg:
			var j1 := (j + 1) % seg
			idx.append_array([a0 + j, a0 + j1, b0 + j])
			idx.append_array([a0 + j1, b0 + j1, b0 + j])
	return _commit(verts, colors, uvs, idx)


## A flat, slightly cupped feather or leaf from `root` along `dir`, `width`
## wide, curving toward `bend` (a direction). Two-sided material wanted.
static func feather(length: float, width: float, curl := 0.15, tip_round := 0.5) -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var rows := 7
	for i in rows + 1:
		var t := float(i) / rows
		# Lancet outline: narrow at the quill, widest at 40%, rounded tip.
		var w := width * (sin(PI * pow(t, 0.75)) * (1.0 - t * (1.0 - tip_round) * 0.6) + 0.04)
		var z := length * t
		var y := curl * length * t * t
		for k in 3:
			var x := (float(k) - 1.0) * w * 0.5
			var cup := -absf(x) * 0.25
			verts.append(Vector3(x, y + cup, z))
			colors.append(Color(1, 1, 1).darkened(0.25 * (1.0 - t)))
			uvs.append(Vector2(float(k) / 2.0, t))
	for i in rows:
		for k in 2:
			var a := i * 3 + k
			idx.append_array([a, a + 1, a + 3])
			idx.append_array([a + 1, a + 4, a + 3])
	return _commit(verts, colors, uvs, idx)


## A membrane through a fan of points around `origin` (wing skin).
static func membrane(origin: Vector3, rim: Array, sag := 0.08) -> ArrayMesh:
	var verts := PackedVector3Array([origin])
	var colors := PackedColorArray([Color.WHITE])
	var uvs := PackedVector2Array([Vector2(0.5, 0)])
	var idx := PackedInt32Array()
	# Each rim edge gets a mid point pulled toward the origin (the scalloped
	# trailing edge of a bat wing).
	var pts: Array = []
	for i in rim.size():
		pts.append(rim[i])
		if i < rim.size() - 1:
			var m: Vector3 = (rim[i] + rim[i + 1]) * 0.5
			pts.append(m.lerp(origin, 0.22) + Vector3(0, -sag, 0))
	for i in pts.size():
		verts.append(pts[i])
		colors.append(Color(1, 1, 1).darkened(0.15 if i % 2 == 1 else 0.0))
		uvs.append(Vector2(float(i) / pts.size(), 1))
	for i in range(1, pts.size()):
		idx.append_array([0, i, i + 1])
	return _commit(verts, colors, uvs, idx)


## A cone-like horn or claw that curves: a tube along a bent path.
static func horn(length: float, base_r: float, bend: Vector3, cols := [Color.WHITE, Color.WHITE], seg := 10) -> ArrayMesh:
	var pts := []
	var rad := []
	var c := []
	var k := 5
	for i in k + 1:
		var t := float(i) / k
		pts.append(Vector3(0, length * t, 0) + bend * t * t)
		var r := base_r * (1.0 - t * 0.92)
		rad.append(Vector2(r, r))
		c.append((cols[0] as Color).lerp(cols[1], t))
	return tube(pts, rad, seg, c, Vector3.BACK, Callable(), 3, true)


## A spiral horn (rams), starting at the origin, curling outward along +x.
static func spiral(turns: float, r0: float, r1: float, base_r: float, side: float, cols := [Color.WHITE, Color.WHITE]) -> ArrayMesh:
	var pts := []
	var rad := []
	var c := []
	var k := 16
	for i in k + 1:
		var t := float(i) / k
		var a := t * turns * TAU
		var r := lerpf(r0, r1, t)
		# Up and back first, then round, down and forward, drifting outward.
		pts.append(Vector3(side * (t * 0.22 + 0.02), sin(a) * r, cos(a) * r - r0) )
		var w := base_r * (1.0 - t * 0.78)
		rad.append(Vector2(w, w * 0.85))
		c.append((cols[0] as Color).lerp(cols[1], t))
	return tube(pts, rad, 12, c, Vector3(side, 0, 0), Callable(), 2, true)


# ----------------------------------------------------------------- helpers

static func _commit(verts: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var nrm := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		normals[a] += nrm
		normals[b] += nrm
		normals[c] += nrm
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


static func _smooth3(pts: Array, steps: int) -> Array:
	if pts.size() < 3 or steps <= 1:
		return pts.duplicate()
	var out := []
	var n := pts.size()
	for i in n - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		for s in steps:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(s) / steps))
	out.append(pts[n - 1])
	return out


static func _smooth2(v: Array, steps: int) -> Array:
	if v.size() < 3 or steps <= 1:
		return v.duplicate()
	var out := []
	var n := v.size()
	for i in n - 1:
		var p0: Vector2 = v[maxi(i - 1, 0)]
		var p1: Vector2 = v[i]
		var p2: Vector2 = v[i + 1]
		var p3: Vector2 = v[mini(i + 2, n - 1)]
		for s in steps:
			var q := p1.cubic_interpolate(p2, p0, p3, float(s) / steps)
			out.append(Vector2(maxf(q.x, 0.002), maxf(q.y, 0.002)))
	out.append(v[n - 1])
	return out


static func _smooth_col(c: Array, steps: int) -> Array:
	if c.size() < 2 or steps <= 1:
		return c.duplicate()
	var out := []
	for i in c.size() - 1:
		for s in steps:
			out.append((c[i] as Color).lerp(c[i + 1], float(s) / steps))
	out.append(c[c.size() - 1])
	return out


## Cheap value noise for coat patterns (dapples, blotches), 0..1.
static func noise3(p: Vector3, scale: float, seed_v: int = 0) -> float:
	var q := p * scale + Vector3(seed_v * 1.7, seed_v * 3.1, seed_v * 0.7)
	var i := q.floor()
	var f := q - i
	f = f * f * (Vector3.ONE * 3.0 - f * 2.0)
	var acc := 0.0
	for dx in 2:
		for dy in 2:
			for dz in 2:
				var h := _hash(i + Vector3(dx, dy, dz))
				var w := (f.x if dx == 1 else 1.0 - f.x) * (f.y if dy == 1 else 1.0 - f.y) * (f.z if dz == 1 else 1.0 - f.z)
				acc += h * w
	return acc


static func _hash(p: Vector3) -> float:
	var h := sin(p.x * 127.1 + p.y * 311.7 + p.z * 74.7) * 43758.5453
	return h - floorf(h)
