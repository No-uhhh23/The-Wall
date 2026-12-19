extends RefCounted
## Real cobblestones. Streets, the plaza and the Lookout are laid with separate
## stones: every one is its own little block with a rounded shoulder, its own
## size, tilt, height and colour, set in earth and moss.
##
## One 8 m patch of stones (it repeats without a seam) is built per kind and cut
## in 4 m squares. The squares are laid wherever the ground's paint says
## "paved"; the shader lifts each stone onto the land, leaves out the stones
## that fall outside the paint and colours each by where it lies, so the
## repeat never shows. Past RANGE metres the stones sink away and the painted
## pattern on the ground takes over.

const SHADER := preload("res://scenes/outpost/materials/cobbles.gdshader")
const HeartRoots := preload("res://scripts/outpost/town/heart_roots.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const PATCH := 8.0
const CELL := 4.0
const NEAR := 16.0      # full detail out to here
const RANGE := 44.0     # simple stones out to here
## kind: [paint channel, distance between stones, gap, dome]
const KINDS := {"cobble": [1, 0.29, 0.014, 0.018], "flag": [2, 0.56, 0.018, 0.014]}

static var _meshes := {}


static func lay(parent: Node3D, ground: TownGround) -> Node3D:
	var root := Node3D.new()
	root.name = "Cobbles"
	parent.add_child(root)
	var mask := _owner_mask(ground.paint)
	var himg := Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_RF, ground.hgt.to_byte_array())
	var heights := ImageTexture.create_from_image(himg)
	await Pace.rest("cobbles: textures")
	var n := int(CELL)
	for kind: String in KINDS:
		var ch: int = KINDS[kind][0]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("mask_tex", mask)
		mat.set_shader_parameter("height_tex", heights)
		mat.set_shader_parameter("mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ))
		mat.set_shader_parameter("is_flag", ch == 2)
		mat.set_shader_parameter("range_end", RANGE)
		HeartRoots.tell_paving(mat)
		await Pace.on_worker(func() -> void: _parts(kind), "cobbles: stones")   # only this and the gates (long done) use _meshes
		var parts := _parts(kind)
		for cj in range(0, TownGround.SZ, n):
			await Pace.rest("cobbles: lay")
			for ci in range(0, TownGround.SX, n):
				var most := 0
				var lo := 1e9
				var hi := -1e9
				for j in range(cj, mini(cj + n + 1, TownGround.SZ)):
					for i in range(ci, mini(ci + n + 1, TownGround.SX)):
						var k := j * TownGround.SX + i
						most = maxi(most, ground.paint[k * 4 + ch])
						lo = minf(lo, ground.hgt[k])
						hi = maxf(hi, ground.hgt[k])
				if most < 90:
					continue
				var quarter := (ci / n) % 2 + 2 * ((cj / n) % 2)
				for lod in 2:
					var mi := MeshInstance3D.new()
					mi.mesh = parts[lod][quarter]
					mi.material_override = mat
					mi.position = Vector3(TownGround.X0 + ci, lo, TownGround.Z0 + cj)
					mi.custom_aabb = AABB(Vector3(-0.5, -0.3, -0.5), Vector3(CELL + 1.0, hi - lo + 0.6, CELL + 1.0))
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if lod == 0:
						mi.visibility_range_end = NEAR
					else:
						mi.visibility_range_begin = NEAR
						mi.visibility_range_end = RANGE + CELL
					root.add_child(mi)
	return root


## The ground's paint with its first channel swapped for who owns each spot:
## bright = plaza stones, dark = street stones. Where both are painted the
## answer is averaged with its neighbours, so there is always one clean line
## between them for the shader to cut the stones to.
static func _owner_mask(paint: PackedByteArray) -> ImageTexture:
	var w := TownGround.SX
	var out := paint.duplicate()
	var both := PackedInt32Array()
	var n := w * TownGround.SZ
	for k in n:
		var g := paint[k * 4 + 1]
		var b := paint[k * 4 + 2]
		if g > 0 and b > 0:
			both.append(k)
		out[k * 4] = 255 if b > g + 25 else (0 if g > 0 or b > 0 else 128)
	var own := out.duplicate()
	for k in both:
		var sum := 0
		for dz in [-w, 0, w]:
			for dx in [-1, 0, 1]:
				sum += own[clampi(k + dz + dx, 0, n - 1) * 4]
		out[k * 4] = sum / 9
	return ImageTexture.create_from_image(Image.create_from_data(w, TownGround.SZ, false, Image.FORMAT_RGBA8, out))


## One mesh of stones for a gate court: a half disc (rx by rz) in front of z = cz
## and the strip behind it, leaving out the medallion (radius hole_r, hole_z
## further out) and the steps (half width steps). Stone tops lie at 0.115.
static func court(rx: float, rz: float, hole_r: float, hole_z: float, steps: float, cz: float) -> ArrayMesh:
	var key := "court %.2f %.2f %.2f" % [rx, rz, steps]
	if _meshes.has(key):
		return _meshes[key]
	var keep := []
	var base := _patch(0.5, 77)
	for tx in range(-2, 2):
		for tz in range(0, 2):
			for p0: PackedVector2Array in base:
				var c := Vector2.ZERO
				for p in p0:
					c += p
				c = c / maxi(p0.size(), 1) + Vector2(tx, tz) * PATCH
				var e := Vector2(c.x / rx, maxf(c.y - cz, 0.0) / rz).length()
				if e > 0.97 or c.y < 0.35 or c.distance_to(Vector2(0, cz + hole_z)) < hole_r - 0.2 or (absf(c.x) < steps + 0.2 and c.y < 1.85):
					continue
				var moved := PackedVector2Array()
				for p in p0:
					moved.append(p + Vector2(tx, tz) * PATCH)
				keep.append(moved)
	_meshes[key] = _build(keep, [0, 0.5, 0.02, 0.012], true, true)[0]
	return _meshes[key]


## [near meshes, far meshes], four 4 m squares each.
static func _parts(kind: String) -> Array:
	if not _meshes.has(kind):
		var cells := _patch(KINDS[kind][1], hash(kind))
		_meshes[kind] = [_build(cells, KINDS[kind], true), _build(cells, KINDS[kind], false)]
	return _meshes[kind]


## Fits stones together without overlaps: [centre, outline] for one patch that
## tiles. Bigger stones push their neighbours back, so sizes vary.
static func _patch(step: float, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(round(PATCH / step))
	var s := PATCH / n
	var pts := PackedVector2Array()
	var weight := PackedFloat32Array()
	for j in n:
		for i in n:
			# loose courses: rows shifted by half a stone, then knocked about
			pts.append(Vector2(i + 0.5 * (j % 2) + rng.randf_range(0.08, 0.92), j + rng.randf_range(0.18, 0.82)) * s)
			weight.append(rng.randf_range(-0.14, 0.14) * s * s)
	# Once round to find each stone's middle, then again from there: that
	# takes the slivers and spikes out and leaves the sizes uneven.
	var mid := PackedVector2Array()
	for poly: PackedVector2Array in _cells(pts, weight, n):
		var c := Vector2.ZERO
		for p in poly:
			c += p
		mid.append(c / maxi(poly.size(), 1))
	for k in pts.size():
		if mid[k] != Vector2.ZERO:
			pts[k] = pts[k].lerp(mid[k], 0.75)
	return _cells(pts, weight, n)


static func _cells(pts: PackedVector2Array, weight: PackedFloat32Array, n: int) -> Array:
	var s := PATCH / n
	var out := []
	for j in n:
		for i in n:
			var id := j * n + i
			var c := pts[id]
			var poly := PackedVector2Array([c + Vector2(-s, -s) * 2.0, c + Vector2(s, -s) * 2.0, c + Vector2(s, s) * 2.0, c + Vector2(-s, s) * 2.0])
			for dj in range(-3, 4):
				for di in range(-3, 4):
					if di == 0 and dj == 0:
						continue
					var ii := i + di
					var jj := j + dj
					var other := posmod(jj, n) * n + posmod(ii, n)
					var q := pts[other] + Vector2(floorf(float(ii) / n), floorf(float(jj) / n)) * PATCH
					var d := q - c
					var m := (d.length_squared() + weight[id] - weight[other]) * 0.5
					poly = _clip(poly, c, d, m)
			out.append(poly)
	return out


static func _clip(poly: PackedVector2Array, c: Vector2, d: Vector2, m: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var da := (a - c).dot(d) - m
		var db := (b - c).dot(d) - m
		if da <= 0.0:
			out.append(a)
		if (da < 0.0) != (db < 0.0) and not is_equal_approx(da, db):
			out.append(a.lerp(b, da / (da - db)))
	return out


static func _build(polys: Array, kind: Array, fine: bool, one := false) -> Array:
	var gap: float = kind[2]
	var dome: float = kind[3]
	var st := []
	for q in 4:
		st.append([PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()])
	for p0: PackedVector2Array in polys:
		if p0.size() < 3:
			continue
		var c := Vector2.ZERO
		for p in p0:
			c += p
		c /= p0.size()
		var r := 0.0
		for p in p0:
			r += p.distance_to(c)
		r /= p0.size()
		if r < gap * 2.0:
			continue
		# corners worn round
		var ring := PackedVector2Array()
		var cut := 0.22 if fine else 0.0
		for k in p0.size():
			var a := p0[k]
			if fine:
				ring.append(a.lerp(p0[posmod(k - 1, p0.size())], cut))
				ring.append(a.lerp(p0[(k + 1) % p0.size()], cut))
			elif a.distance_to(p0[posmod(k - 1, p0.size())]) > r * 0.25:
				ring.append(a)
		if ring.size() < 3:
			continue
		# which 4 m square it belongs to (by its centre, wrapped into the patch)
		var w := Vector2(fposmod(c.x, PATCH), fposmod(c.y, PATCH))
		var quarter := int(w.x / CELL) % 2 + 2 * (int(w.y / CELL) % 2)
		if one:
			w = c
			quarter = 0
		var shift := Vector2.ZERO if one else w - c - Vector2(floorf(w.x / CELL), floorf(w.y / CELL)) * CELL
		var cc := c + shift
		var g: Array = st[quarter]
		var base: int = g[0].size()
		# rings from the bottom up: [scale toward the middle, height, up-ness of the normal, height mark]
		var k0 := 1.0 - gap * 0.5 / r
		var rings := [[k0, -0.10, 0.0, 0.0], [k0 * 0.985, -0.022, 0.45, 0.45], [k0 * 0.84, -0.002, 0.93, 0.85]] if fine \
				else [[k0, -0.07, 0.1, 0.1], [k0 * 0.92, -0.004, 0.8, 0.8]]
		var count := ring.size()
		for ri: Array in rings:
			for p in ring:
				var v := cc + (p - c) * float(ri[0])
				var o := (p - c).normalized()
				g[0].append(Vector3(v.x, ri[1], v.y))
				var up: float = ri[2]
				g[1].append(Vector3(o.x * (1.0 - up), maxf(up, 0.05), o.y * (1.0 - up)).normalized())
				g[2].append(Vector2(ri[3], r))
				g[3].append(cc)
		g[0].append(Vector3(cc.x, dome, cc.y))
		g[1].append(Vector3.UP)
		g[2].append(Vector2(1.0, r))
		g[3].append(cc)
		for a in rings.size() - 1:
			for k in count:
				var k2 := (k + 1) % count
				var i0 := base + a * count + k
				var i1 := base + a * count + k2
				g[4].append_array([i0, i1, i0 + count, i1, i1 + count, i0 + count])
		var top := base + (rings.size() - 1) * count
		for k in count:
			g[4].append_array([top + k, top + (k + 1) % count, top + count])
	var out := []
	for g: Array in st:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_TEX_UV] = g[2]
		arr[Mesh.ARRAY_TEX_UV2] = g[3]
		arr[Mesh.ARRAY_INDEX] = g[4]
		var mesh := ArrayMesh.new()
		if g[0].is_empty():
			break
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(mesh)
	return out
