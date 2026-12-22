extends RefCounted
## A block of cut stone you can look at from a hand's breadth away: rounded
## arrises and a skin fine enough for ancient_stone.gdshader to press the
## carving into it for real (instance parameter "sculpted"). Chips and sag are
## made there too, from the block's own seed, so equal blocks share one mesh.
##
##   Block.mesh(Vector3(1.9, 7.8, 2.2), 0.06, Vector2(1.5, 2.1))
##
## UV: metres, stretched a little so every face holds whole panels.
## UV2.x: metres to the nearest edge of the face.

const ROUND := 0.07
static var _cache := {}
static var _lock := Mutex.new()


## taper: share of its width the block has lost at the top (the sign says on
## which side).
static func mesh(size: Vector3, step: float, panel := Vector2.ZERO, taper := 0.0) -> ArrayMesh:
	var key := "%.2v/%.2f/%.2v/%.2f" % [size, step, panel, taper]
	_lock.lock()
	var got: ArrayMesh = _cache.get(key)
	_lock.unlock()
	if got:
		return got
	var h := size * 0.5
	var r := minf(ROUND, minf(h.x, minf(h.y, h.z)) * 0.45)
	var inner := h - Vector3.ONE * r
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	# [out, along, up]
	var faces := [[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]
	for f in 6:
		var out: Vector3 = faces[f][0]
		var du: Vector3 = faces[f][1]
		var dv: Vector3 = faces[f][2]
		var hu := absf(h.dot(du))
		var hv := absf(h.dot(dv))
		var us := _lines(hu, r, step)
		var vs := _lines(hv, r, step)
		var ku := 1.0
		var kv := 1.0
		if panel.x > 0.0:
			ku = maxf(1.0, roundf(2.0 * hu / panel.x)) * panel.x / (2.0 * hu)
			kv = maxf(1.0, roundf(2.0 * hv / panel.y)) * panel.y / (2.0 * hv)
		var first := v.size()
		for b in vs:
			for a in us:
				var p := out * absf(h.dot(out)) + du * a + dv * b
				var c := p.clamp(-inner, inner)
				var d := (p - c).normalized()
				var q := c + d * r
				if taper != 0.0:
					var t := absf(taper) * (q.y + h.y) / size.y
					q.x = (q.x + h.x * signf(taper)) * (1.0 - t) - h.x * signf(taper)
				v.append(q)
				n.append(d)
				uv.append(Vector2((a + hu) * ku + f * 7.0 * (panel.x if panel.x > 0.0 else 1.0), (b + hv) * kv))
				uv2.append(Vector2(minf(hu - absf(a), hv - absf(b)), 0.0))
		var w := us.size()
		for j in vs.size() - 1:
			for i in w - 1:
				var k := first + j * w + i
				idx.append_array([k, k + w, k + 1, k + 1, k + w, k + w + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := _with_levels(arr, step)
	_lock.lock()
	_cache[key] = m
	_lock.unlock()
	return m


## Coarser versions for farther away. The shader cuts chips and signs into the
## skin, which the simplifier can't know, so a coarser skin also has to wait
## until a quarter of its own grid is smaller than a pixel.
static func _with_levels(arr: Array, step: float) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var full: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var lods := {}
	var last := 0.0
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if idx.is_empty():
			continue
		last = maxf(maxf(im.get_surface_lod_size(0, i), 0.25 * step * sqrt(float(full) / idx.size())), last + 0.0001)
		lods[last] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m


## Grid lines across a face: close together where the arris turns.
static func _lines(half: float, r: float, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([-half, -half + r * 0.3, -half + r * 0.65])
	var n := maxi(1, ceili((half - r) * 2.0 / step))
	for i in n + 1:
		out.append(lerpf(-half + r, half - r, float(i) / n))
	out.append_array([half - r * 0.65, half - r * 0.3, half])
	return out


# ---------------------------------------------------------------- heads and boulders

const Relics := preload("res://scripts/wall/wall_relics.gd")

## A weathered stone head, face toward +z, about 1 high (scale it).
static func head() -> ArrayMesh:
	if _cache.has("head"):
		return _cache["head"]
	var bag := Relics.Bag.new(3)
	var bump := func(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
		return exp(-pow((x - cx) / rx, 2.0) - pow((y - cy) / ry, 2.0))
	var form := func(d: Vector3) -> float:
		var x := absf(d.x)
		var y := d.y
		var front := smoothstep(0.05, 0.55, d.z)
		var k := 1.0 - 0.16 * smoothstep(-0.1, -0.9, y) * (1.0 - front)          # nape
		k -= 0.10 * smoothstep(0.35, 0.8, x) * smoothstep(0.1, -0.5, y)           # cheeks fall away to the jaw
		k += front * 0.10 * bump.call(x, y, 0.16, 0.30, 0.26, 0.085)              # brow
		k -= front * 0.13 * bump.call(x, y, 0.25, 0.13, 0.13, 0.085)              # eye sockets
		k += front * 0.05 * bump.call(x, y, 0.25, 0.12, 0.075, 0.04)              # lids
		k += front * 0.20 * bump.call(x, y, 0.0, -0.04, 0.06 + 0.07 * clampf(0.15 - y, 0.0, 0.3), 0.15)  # nose
		k += front * 0.06 * bump.call(x, y, 0.42, -0.08, 0.13, 0.10)              # cheekbones
		k += front * 0.05 * bump.call(x, y, 0.0, -0.36, 0.17, 0.07)               # lips
		k -= front * 0.07 * bump.call(x, y, 0.0, -0.37, 0.19, 0.016)              # the line between them
		k += front * 0.09 * bump.call(x, y, 0.0, -0.62, 0.19, 0.13)               # chin
		var n: float = bag.noise.get_noise_3dv(d * 2.0)
		return k * (1.0 + n * 0.035 + bag.noise.get_noise_3dv(d * 6.0) * 0.014)
	var white := func(_d: Vector3) -> Color:
		return Color.WHITE
	# the poles lie left and right, so the fine rings run down the face
	var b := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))
	bag.lump(Vector3.ZERO, b, func(d: Vector3) -> float: return form.call(b * d), white, 56, 40)
	for i in bag.v.size():
		bag.v[i] *= Vector3(0.46, 0.56, 0.5)
	_cache["head"] = bag.commit(true)
	return _cache["head"]


## The guardians' robe, feet at the origin, 5.3 high: cut in deep folds that
## gather at the belt and break over the plinth.
static func robe() -> ArrayMesh:
	if _cache.has("robe"):
		return _cache["robe"]
	var bag := Relics.Bag.new(8)
	var prof: Array[Vector2] = [Vector2(1.28, 0.0), Vector2(1.24, 0.12), Vector2(1.12, 0.7), Vector2(1.0, 1.5), Vector2(0.88, 2.5), Vector2(0.80, 3.2), Vector2(0.80, 3.5),
		Vector2(0.95, 4.1), Vector2(1.06, 4.6), Vector2(1.0, 4.88), Vector2(0.66, 5.12), Vector2(0.36, 5.28), Vector2(0.28, 5.32)]
	var pts := PackedVector3Array()
	for i in 45:
		pts.append(Vector3(0, 5.32 * i / 44.0, 0))
	var form := func(f: float, a: float) -> Vector3:
		var y := f * 5.32
		var r := 0.3
		for i in prof.size() - 1:
			if y >= prof[i].y and y <= prof[i + 1].y + 0.001:
				r = lerpf(prof[i].x, prof[i + 1].x, smoothstep(prof[i].y, prof[i + 1].y, y))
		var skirt := 1.0 - smoothstep(2.6, 3.3, y)
		var drift: float = bag.ring(a, y * 0.22, 0.7) * 1.6
		var fold := absf(sin(a * 6.5 + drift + 0.6))               # sharp valleys, round backs
		r += (pow(fold, 0.55) - 0.75) * 0.34 * skirt * (1.0 - 0.35 * f)
		# the cloth over the chest hangs from both shoulders
		var chest := smoothstep(3.5, 3.9, y) * (1.0 - smoothstep(4.5, 4.9, y)) * maxf(sin(a), 0.0)
		r += sin((y + absf(cos(a)) * -1.1) * 15.0) * 0.022 * chest
		r *= 1.0 + bag.ring(a, y * 0.9, 1.4, 9.0) * 0.03
		return Vector3(r, r * 0.78, 0.0)
	# (the sweep's up axis is -z for a curve that climbs: fold angles only)
	bag.sweep(pts, 66, form, func(_t: float, _a: float) -> Color: return Color.WHITE)
	_cache["robe"] = bag.commit(true)
	return _cache["robe"]


## Grey mossy rock that stretches over nothing: boulders of the Wallwood.
static func mossy_rock() -> ShaderMaterial:
	if not _cache.has("moss"):
		var m := ShaderMaterial.new()
		m.shader = load("res://scenes/wall/materials/ancient_stone.gdshader")
		for k: Array in [["style", 3], ["base_color", Color(0.46, 0.44, 0.42)], ["pigment_amount", 0.0], ["moss_amount", 0.62], ["lichen_amount", 0.45],
				["crack_amount", 0.55], ["streak_amount", 0.3], ["relief", 1.6]]:
			m.set_shader_parameter(k[0], k[1])
		_cache["moss"] = m
	return _cache["moss"]


## Broken boulders, about 1 from the middle outward, and their hulls.
static func boulder(i: int) -> ArrayMesh:
	var key := "rock%d" % (i % 5)
	if not _cache.has(key):
		_cache[key] = preload("res://scripts/intro/climb_scenery.gd").broken_rock(40 + i % 5, Vector3.ONE)
	return _cache[key]


static func hull(m: Mesh, xf: Transform3D) -> ConvexPolygonShape3D:
	var pts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for i in range(0, pts.size(), 9):
		out.append(xf * pts[i])
	var s := ConvexPolygonShape3D.new()
	s.points = out
	return s
