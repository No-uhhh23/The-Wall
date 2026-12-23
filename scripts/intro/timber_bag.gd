extends RefCounted
## Collects rough timber and rope for one mesh drawn with climb_timber.gdshader:
## planks with worn edges, crooked poles, twisted rope. Set `sway` (metres the
## point may swing) and `phase` before adding pieces that hang in the wind.

const SHADER := preload("res://scenes/intro/materials/climb_timber.gdshader")

static var _mat: ShaderMaterial

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var phase := 0.0
var sway := 0.0
var rng := RandomNumberGenerator.new()


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	return _mat


func _put(p: Vector3, nrm: Vector3, u: Vector2, col: Color) -> int:
	v.append(p)
	n.append(nrm)
	uv.append(u)
	uv2.append(Vector2(sway, phase))
	c.append(col)
	return v.size() - 1


## Two triangles, facing `out` whichever way the corners run.
func _face(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, out: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, col: Color) -> void:
	var nrm := (cc - a).cross(d - b).normalized()
	if nrm.dot(out) < 0.0:
		nrm = -nrm
	var i := _put(a, nrm, ua, col)
	_put(b, nrm, ub, col)
	_put(cc, nrm, uc, col)
	_put(d, nrm, ud, col)
	if (cc - a).cross(b - a).dot(nrm) > 0.0:
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	else:
		idx.append_array([i, i + 2, i + 1, i, i + 3, i + 2])


## A split board: `axis` along its length, `up` its upper side. Both ends are
## ragged, the upper edges worn round, and it bows a little.
func plank(mid: Vector3, axis: Vector3, up: Vector3, size: Vector3, col: Color) -> void:
	var side := axis.cross(up).normalized()
	var seed_uv := Vector2(rng.randf() * 60.0, rng.randf() * 60.0)
	var bow := rng.randf_range(-0.02, 0.025)
	var l := size.x * 0.5
	var th := size.y
	var w := size.z * 0.5
	var e := minf(w * 0.22, 0.03)
	# outline across the board, going round
	var ring := [Vector2(-w, 0), Vector2(-w, th - e), Vector2(-w + e, th), Vector2(w - e, th), Vector2(w, th - e), Vector2(w, 0)]
	var stations := [-l - rng.randf_range(0.0, 0.07), -l * 0.3, l * 0.35, l + rng.randf_range(0.0, 0.07)]
	var rows: Array = []
	for s: float in stations:
		var row := PackedVector3Array()
		var pinch := rng.randf_range(0.90, 1.04)
		var shift := rng.randf_range(-0.012, 0.012)
		for q: Vector2 in ring:
			row.append(mid + axis * (s + rng.randf_range(-0.012, 0.012)) + side * (q.x * pinch + shift) + up * (q.y - th + bow * (1.0 - pow(s / l, 2.0))))
		rows.append(row)
	for r in 3:
		for k in 6:
			var k1 := (k + 1) % 6
			var q0: Vector2 = ring[k]
			var q1: Vector2 = ring[k1]
			var out := (side * (q0.x + q1.x) + up * ((q0.y + q1.y) - th)).normalized()
			var u0: float = stations[r] + seed_uv.x
			var u1: float = stations[r + 1] + seed_uv.x
			var v0 := q0.x + q0.y + seed_uv.y
			var v1 := v0 + q0.distance_to(q1)
			_face(rows[r][k], rows[r][k1], rows[r + 1][k1], rows[r + 1][k], out,
				Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), col)
	for r in [0, 3]:
		var out: Vector3 = axis * (-1.0 if r == 0 else 1.0)
		var dark := Color(col.r * 0.75, col.g * 0.72, col.b * 0.7, col.a)
		for tri in [[0, 1, 4, 5], [1, 2, 3, 4]]:
			var z := seed_uv
			_face(rows[r][tri[0]], rows[r][tri[1]], rows[r][tri[2]], rows[r][tri[3]], out, z, z + Vector2(0, 0.1), z + Vector2(0.03, 0.1), z + Vector2(0.03, 0), dark)


## A round length of something along `pts`. rope: colour alpha 0.
func tube(pts: PackedVector3Array, r0: float, r1: float, sides: int, col: Color, lumps := 0.0, caps := false, sways: PackedFloat32Array = []) -> void:
	var m := pts.size()
	if m < 2:
		return
	var along := rng.randf() * 40.0
	var across := rng.randf() * 40.0
	var first := v.size()
	var u := Vector3.ZERO
	var keep := sway
	for k in m:
		if not sways.is_empty():
			sway = sways[k]
		var dir := (pts[mini(k + 1, m - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if u == Vector3.ZERO:
			u = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.UP).normalized()
		u = (u - dir * u.dot(dir)).normalized()
		var w := dir.cross(u)
		var r := lerpf(r0, r1, float(k) / (m - 1))
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
		for j in sides + 1:
			var a := TAU * (j % sides) / sides
			var nrm := u * cos(a) + w * sin(a)
			var rr := r * (1.0 + lumps * sin(a * 2.0 + k * 1.7 + across) + lumps * 0.6 * sin(a * 3.0 - k * 2.3))
			_put(pts[k] + nrm * rr, nrm, Vector2(along, across + float(j) / sides * (TAU * r if col.a > 0.5 else 1.0)), col)
	sway = keep
	var row := sides + 1
	for k in m - 1:
		for j in sides:
			var a := first + k * row + j
			idx.append_array([a, a + row, a + 1, a + 1, a + row, a + row + 1])
	if caps:
		for end in [0, m - 1]:
			var out := (pts[0] - pts[1] if end == 0 else pts[m - 1] - pts[m - 2]).normalized()
			var ctr := _put(pts[end] + out * r1 * 0.15, out, Vector2(along, across), Color(col.r * 1.15, col.g * 1.12, col.b * 1.05, col.a))
			for j in sides:
				var p0 := v[first + end * row + j]
				var p1 := v[first + end * row + j + 1]
				var i0 := _put(p0, out, Vector2(along, across + 0.05), col)
				var i1 := _put(p1, out, Vector2(along + 0.05, across), col)
				idx.append_array([ctr, i1, i0] if (p0 - v[ctr]).cross(p1 - v[ctr]).dot(out) > 0.0 else [ctr, i0, i1])


## A crooked pole: bows a little, thinner at the far end.
func pole(a: Vector3, b: Vector3, r: float, col: Color, taper := 0.82) -> void:
	var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * a.distance_to(b) * 0.018
	tube(PackedVector3Array([a, a.lerp(b, 0.35) + off, a.lerp(b, 0.7) + off * 0.8, b]), r, r * taper, 8, col, 0.05, true)


## Rope from a to b, hanging `sag` below the straight line.
func rope(a: Vector3, b: Vector3, sag: float, r: float, col: Color, steps := 6) -> void:
	var pts := PackedVector3Array()
	for k in steps + 1:
		var t := float(k) / steps
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	tube(pts, r, r, 5, col)


## A few turns of rope round a post where something is tied to it.
func lash(at: Vector3, axis: Vector3, r: float, col: Color, turns := 3) -> void:
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var w := axis.cross(u)
	var pts := PackedVector3Array()
	var steps := turns * 7
	for k in steps + 1:
		var a := TAU * k / 7.0
		pts.append(at + (u * cos(a) + w * sin(a)) * (r + 0.008) + axis * (float(k) / steps - 0.5) * turns * 0.034)
	tube(pts, 0.019, 0.019, 4, col)


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func commit(parent: Node3D, name: String, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh()
	mi.material_override = material()
	if far > 0.0:
		mi.visibility_range_end = far
	parent.add_child(mi)
	return mi
