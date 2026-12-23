extends RefCounted
## Cut stone and crystal, piece by piece. Every block is its own rounded body
## (bevelled arrises, slightly uneven faces) with its own colour from
## art/shaders/masonry.gdshader; crystals are irregular six-sided prisms with
## broken tips, for art/shaders/crystal.gdshader. Used by the Shrine of Accord.
##
##   var m := Masonry.new()
##   m.ring(0.6, 0.9, 5.5, 6.3, 26, 0.03)     # a course of curved blocks
##   m.commit(parent, "Wall", material)

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()    # x: 1 on a face, 0 on an arris (or a worn joint)
var uv2 := PackedVector2Array()   # the stone's own number
var rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _id := 0.0


## The material these blocks are made for.
static func stone() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/masonry.gdshader")
	for k: String in ["face_relief", "face_paint"]:
		mat.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % k))
	return mat


func _init(seed_value := 5) -> void:
	rng.seed = seed_value
	_noise.frequency = 1.7
	_noise.fractal_octaves = 2
	_noise.seed = seed_value


## A whole course of `count` curved blocks round the Y axis.
## taper: how far the outer face leans in by the top.
func ring(y0: float, y1: float, r0: float, r1: float, count: int, gap := 0.018, phase := 0.0, bevel := 0.03, taper := 0.0, rough := 0.008) -> void:
	for k in count:
		var a0 := TAU * (k + phase + rng.randf_range(-0.07, 0.07)) / count
		var a1 := TAU * (k + 1 + phase) / count
		var rm := (r0 + r1) * 0.5
		var half := Vector3((a1 - a0) * 0.5 * maxf(rm, r1 * 0.6), (y1 - y0) * 0.5, (r1 - r0) * 0.5)
		var g := gap * 0.5 / maxf(rm, 0.2)
		var am := (a0 + a1) * 0.5
		var lift := rng.randf_range(-0.006, 0.006)
		var map := func(p: Vector3) -> Transform3D:
			var a := am + p.x / half.x * ((a1 - a0) * 0.5 - g)
			var r := rm + p.z - taper * (p.y / half.y * 0.5 + 0.5) * (p.z / half.z * 0.5 + 0.5)
			var rad := Vector3(cos(a), 0, sin(a))
			return Transform3D(Basis(Vector3(-rad.z, 0, rad.x), Vector3.UP, rad), rad * r + Vector3(0, (y0 + y1) * 0.5 + p.y + lift, 0))
		_block(half, minf(bevel, minf(half.y, half.z) * 0.6), maxi(1, int(half.x * 2.0 / 0.28)), rough, map)


## One straight block.
func block(at: Transform3D, size: Vector3, bevel := 0.02, rough := 0.006) -> void:
	_block(size * 0.5, minf(bevel, size[size.min_axis_index()] * 0.4), 1, rough, func(p: Vector3) -> Transform3D: return Transform3D(at.basis, at * p))


func _block(h: Vector3, b: float, along: int, rough: float, map: Callable) -> void:
	_id += 1.0
	var id := Vector2(_id, rng.randf())
	var lines := []
	for ax in 3:
		var l := [-h[ax], -h[ax] + b]
		for k in range(1, along if ax == 0 else 1):
			l.append(lerpf(-h[ax] + b, h[ax] - b, float(k) / along))
		l.append_array([h[ax] - b, h[ax]])
		lines.append(l)
	var inner := h - Vector3.ONE * b
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for side: float in [-1.0, 1.0]:
			var grid := []
			for pu: float in lines[u]:
				var row := []
				for pw: float in lines[w]:
					var p := Vector3.ZERO
					p[ax] = h[ax] * side
					p[u] = pu
					p[w] = pw
					var q := p.clamp(-inner, inner)
					var nn := (p - q).normalized()
					var s := q + nn * b
					var edge := 1.0 if absf(pu) < h[u] - b * 0.5 and absf(pw) < h[w] - b * 0.5 else 0.0
					var t: Transform3D = map.call(s)
					var wn := (t.basis * nn).normalized()
					var at := t.origin + wn * _noise.get_noise_3dv(t.origin * 2.6 + Vector3(_id * 3.7, 0, 0)) * rough * 2.0
					row.append([at, wn, Vector2(edge, 0), id])
				grid.append(row)
			for i in grid.size() - 1:
				for j in grid[i].size() - 1:
					_quad(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])


func _quad(a: Array, b: Array, c: Array, d: Array) -> void:
	_tri(a, b, c)
	_tri(a, c, d)


func _tri(a: Array, b: Array, c: Array) -> void:
	var pa: Vector3 = a[0]
	var face: Vector3 = (b[0] - pa).cross(c[0] - pa)
	if face.length_squared() < 1e-12:
		return
	var order := [a, b, c] if face.dot(a[1] + b[1] + c[1]) < 0.0 else [a, c, b]
	for p: Array in order:
		v.append(p[0])
		n.append(p[1])
		uv.append(p[2])
		uv2.append(p[3])


## Turned and carved work (a bowl, a moulding): profile of [radius, height,
## flute depth]; flutes lobes run round it.
func turned(profile: Array, sides: int, flutes: int) -> void:
	_id += 1.0
	var id := Vector2(_id, 0.5)
	var at := func(k: int, i: int) -> Vector3:
		var p: Array = profile[clampi(k, 0, profile.size() - 1)]
		var a := TAU * i / sides
		var r: float = p[0] * (1.0 + p[2] * (absf(cos(a * flutes * 0.5)) - 0.7))
		return Vector3(cos(a) * r, p[1], sin(a) * r)
	var out := []
	for k in profile.size() - 1:
		# each band gets its own normals, so the mouldings keep crisp edges
		var rows := []
		for kk in [k, k + 1]:
			var row := []
			for i in sides + 1:
				var along: Vector3 = at.call(k + 1, i) - at.call(k, i)
				var round_: Vector3 = at.call(kk, i + 1) - at.call(kk, i - 1)
				if round_.length() < 0.001:
					round_ = Vector3(-sin(TAU * i / sides), 0, cos(TAU * i / sides))
				var groove: float = absf(cos(TAU * i / sides * flutes * 0.5)) if profile[kk][2] > 0.0 else 1.0
				row.append([at.call(kk, i), along.cross(round_).normalized(), Vector2(0.4 + 0.6 * smoothstep(0.0, 0.5, groove), 0), id])
			rows.append(row)
		out.append(rows)
	for rows: Array in out:
		for i in sides:
			_quad(rows[0][i], rows[1][i], rows[1][i + 1], rows[0][i + 1])


## A rough boulder.
func rock(at: Vector3, r: Vector3) -> void:
	_id += 1.0
	var id := Vector2(_id, rng.randf())
	var rows := []
	for j in 9:
		var row := []
		for i in 15:
			var a := TAU * (i % 14) / 14.0
			var e := PI * (float(j) / 8.0 - 0.5)
			var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			var k := 1.0 + 0.55 * _noise.get_noise_3dv(d * 1.1 + Vector3(_id * 5.1, 0, 0))
			# split faces: push the lumps toward a few flat planes
			for f in 5:
				var pn := Vector3(sin(f * 2.4 + _id), 0.35 * cos(f * 1.7), cos(f * 2.4 + _id)).normalized()
				k = minf(k, 0.86 / maxf(d.dot(pn), 0.01))
			row.append([at + d * r * k, (d / r).normalized(), Vector2(0.8, 0), id])
		rows.append(row)
	for j in 8:
		for i in 14:
			_quad(rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])


## One crystal, root at xf's origin, growing up its Y. UV.x runs across each
## facet (0 and 1 are its edges), UV.y from root (0) to tip (1).
func crystal(xf: Transform3D, radius: float, length: float, sides := 6, double := false) -> void:
	_id += 1.0
	var id := Vector2(_id, rng.randf())
	var ang := []
	var rad := []
	var shoulder := []
	var foot := []
	for k in sides:
		ang.append(TAU * (k + rng.randf_range(-0.22, 0.22)) / sides)
		rad.append(radius * rng.randf_range(0.78, 1.12))
		shoulder.append(length * rng.randf_range(0.6, 0.86))
		foot.append(length * (rng.randf_range(0.2, 0.36) if double else 0.0))
	var tip := xf * Vector3(radius * rng.randf_range(-0.35, 0.35), length, radius * rng.randf_range(-0.35, 0.35))
	var root := xf * Vector3(0, 0, 0)
	var mid := xf * Vector3(0, length * 0.5, 0)
	for k in sides:
		var k2 := (k + 1) % sides
		var d0 := Vector3(cos(ang[k]), 0, sin(ang[k])) * float(rad[k])
		var d1 := Vector3(cos(ang[k2]), 0, sin(ang[k2])) * float(rad[k2])
		var a := xf * (d0 * (1.0 if double else 0.82) + Vector3(0, foot[k], 0))
		var b := xf * (d1 * (1.0 if double else 0.82) + Vector3(0, foot[k2], 0))
		var c := xf * (d1 + Vector3(0, shoulder[k2], 0))
		var d := xf * (d0 + Vector3(0, shoulder[k], 0))
		var ha: float = foot[k] / length
		var hb: float = foot[k2] / length
		var hc: float = shoulder[k2] / length
		var hd: float = shoulder[k] / length
		_facet([a, b, c], [Vector2(0, ha), Vector2(1, hb), Vector2(1, hc)], mid, id)
		_facet([a, c, d], [Vector2(0, ha), Vector2(1, hc), Vector2(0, hd)], mid, id)
		_facet([d, c, tip], [Vector2(0, hd), Vector2(1, hc), Vector2(0.5, 1)], mid, id)
		if double or length > 0.6:      # a big one leans off its bed, and its foot shows
			_facet([a, b, root], [Vector2(0, ha), Vector2(1, hb), Vector2(0.5, 0)], mid, id)


func _facet(p: Array, t: Array, mid: Vector3, id: Vector2) -> void:
	var p0: Vector3 = p[0]
	var nn: Vector3 = (p[1] - p0).cross(p[2] - p0).normalized()
	if nn.dot((p[0] + p[1] + p[2]) / 3.0 - mid) < 0.0:
		nn = -nn
	_tri([p[0], nn, t[0], id], [p[1], nn, t[1], id], [p[2], nn, t[2], id])


## A druse: one tall crystal, a few shorter ones leaning away, and small ones
## round the foot.
func cluster(at: Vector3, height: float) -> void:
	crystal(Transform3D(_lean(0.0, 0.1), at), height * 0.135, height)
	var a := rng.randf() * TAU
	for k in 4:
		a += TAU / 4.0 + rng.randf_range(-0.4, 0.4)
		var h := height * rng.randf_range(0.42, 0.72)
		crystal(Transform3D(_lean(a, rng.randf_range(0.3, 0.6)), at + Vector3(cos(a), 0, sin(a)) * height * 0.1), h * rng.randf_range(0.13, 0.18), h)
	for k in 8:
		a += TAU / 8.0 + rng.randf_range(-0.3, 0.3)
		var h := height * rng.randf_range(0.14, 0.32)
		crystal(Transform3D(_lean(a, rng.randf_range(0.5, 1.05)), at + Vector3(cos(a), -0.02, sin(a)) * height * rng.randf_range(0.14, 0.22)), h * 0.2, h)


func _lean(a: float, amount: float) -> Basis:
	return Basis(Vector3(sin(a), 0, -cos(a)), amount) * Basis(Vector3.UP, rng.randf() * TAU)


func commit(parent: Node, name: String, mat: Material, shadows := true) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
