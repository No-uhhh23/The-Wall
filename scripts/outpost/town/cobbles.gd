extends RefCounted
## Real cobblestones. Streets, the plaza and the Lookout are laid with separate
## stones: every one is its own little block with a rounded shoulder, its own
## size, tilt, height and colour, set in earth and moss.
##
## One 8 m patch of stones (it repeats without a seam) is built per kind and cut
## in 4 m squares. The squares are laid wherever the ground's paint says
## "paved"; the shader lifts each stone onto the land, leaves out the stones
## that fall outside the paint and colours each by where it lies, so the
## repeat never shows. Where street and plaza meet there is no line: a band of
## single stones is fitted there once (_band), growing from the one size to the
## other, and the patches leave it free. Past RANGE metres the stones sink away and the painted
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

## Big stones first, then ever smaller ones into the gaps:
## [size against the usual one, tries per usual stone]
const SIZES := [[1.75, 0.10], [1.4, 0.35], [1.1, 1.2], [0.85, 4.0], [0.62, 9.0]]

const BAND_VERSION := 2   # 2: squares hold surface arrays (meshes did not survive the cache)

static var _meshes := {}
static var _joints := {}      # kind -> where the gaps of its patch are, for the grass (_joint_map)
static var _points := {}      # kind -> [points, weights, middles] of its patch


## The carved face of the town's stone, on every paving stone.
static func _dress(mat: ShaderMaterial) -> void:
	for k: String in ["face_relief", "face_paint"]:
		mat.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % k))


## [paint, band, done] of a band being fitted since start_band().
static var _early: Array = []


static func _band_print(paint: PackedByteArray) -> Array:
	return [BAND_VERSION, TownGround.SX, TownGround.SZ, paint]


## On a build from scratch the paving is painted long before the stones are laid:
## fitting the band (seconds) starts on a worker then, instead of keeping the
## loading screen waiting at the end. Kept in user://cache like Pace.cached().
static func start_band(ground: TownGround) -> void:
	var paint := ground.paint.duplicate()
	if OS.get_environment("LOAD_CACHE") != "0" and FileAccess.file_exists(Pace.cache_path("cobbles_band", _band_print(paint))):
		return
	var early := [paint, null, false]
	_early = early
	Pace.background(func() -> void:
		early[1] = _band(paint)
		Pace.cache_store("cobbles_band", _band_print(paint), early[1])
		early[2] = true, "cobbles: band (early)")


static func lay(parent: Node3D, ground: TownGround) -> Node3D:
	var root := Node3D.new()
	root.name = "Cobbles"
	parent.add_child(root)
	var mask := _owner_mask(ground.paint)
	var himg := Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_RF, ground.hgt.to_byte_array())
	var heights := ImageTexture.create_from_image(himg)
	await Pace.rest("cobbles: textures")
	# The band takes seconds to fit: read back from user://cache while the
	# paving it is fitted to stays the same (bump BAND_VERSION when _band changes).
	var paint := ground.paint
	var band: Dictionary
	if _early.size() == 3 and _early[0] == paint:   # started by start_band() at the top of the build
		var early := _early
		_early = []
		while not early[2]:
			await (Engine.get_main_loop() as SceneTree).process_frame
		band = early[1]
		Pace.mark("cobbles: band (started early)")
	else:
		band = await Pace.cached("cobbles_band", _band_print(paint), func() -> Dictionary: return _band(paint), "cobbles: band")
	var band_tex := ImageTexture.create_from_image(Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_R8, band.mask))
	var n := int(CELL)
	for kind: String in KINDS:
		var ch: int = KINDS[kind][0]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		_dress(mat)
		mat.set_shader_parameter("mask_tex", mask)
		mat.set_shader_parameter("height_tex", heights)
		mat.set_shader_parameter("mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ))
		mat.set_shader_parameter("is_flag", ch == 2)
		mat.set_shader_parameter("range_end", RANGE)
		mat.set_shader_parameter("band_tex", band_tex)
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
	var mix := ShaderMaterial.new()
	mix.shader = SHADER
	_dress(mix)
	for e: Array in [["mask_tex", mask], ["height_tex", heights], ["band_tex", band_tex], ["in_band", true], ["range_end", RANGE],
			["mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ)]]:
		mix.set_shader_parameter(e[0], e[1])
	HeartRoots.tell_paving(mix)
	for e: Array in band.squares:
		var o: Vector2i = e[0]
		var lo := 1e9
		var hi := -1e9
		for j in range(maxi(o.y - 1, 0), mini(o.y + int(BAND_CELL) + 2, TownGround.SZ)):
			for i in range(maxi(o.x - 1, 0), mini(o.x + int(BAND_CELL) + 2, TownGround.SX)):
				lo = minf(lo, ground.hgt[j * TownGround.SX + i])
				hi = maxf(hi, ground.hgt[j * TownGround.SX + i])
		for lod in 2:
			var arr: Array = e[1 + lod]
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mix
			mi.position = Vector3(TownGround.X0 + o.x, lo, TownGround.Z0 + o.y)
			mi.custom_aabb = AABB(Vector3(-0.8, -0.3, -0.8), Vector3(BAND_CELL + 1.6, hi - lo + 0.6, BAND_CELL + 1.6))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lod == 0:
				mi.visibility_range_end = NEAR
			else:
				mi.visibility_range_begin = NEAR
				mi.visibility_range_end = RANGE + CELL
			root.add_child(mi)
		await Pace.rest("cobbles: band")
	_tell_grass(parent, band_tex)
	return root


## The grass stands in the gaps between the stones (town_grass.gdshader).
static func _tell_grass(town: Node3D, band_tex: Texture2D) -> void:
	var both := Image.create_empty(JOINTS * 2, JOINTS, false, Image.FORMAT_RGBAH)
	both.blit_rect(_joints.cobble, Rect2i(0, 0, JOINTS, JOINTS), Vector2i.ZERO)
	both.blit_rect(_joints.flag, Rect2i(0, 0, JOINTS, JOINTS), Vector2i(JOINTS, 0))
	var tex := ImageTexture.create_from_image(both)
	var told := {}
	for of: Node in town.find_children("*Grass", "", true, false):
		for g: Node in [of] + of.get_children():
			var mesh: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
			var mat := (mesh.surface_get_material(0) if mesh else null) as ShaderMaterial
			if mat and not told.has(mat):
				told[mat] = true
				mat.set_shader_parameter("joint_tex", tex)
				mat.set_shader_parameter("band_tex", band_tex)
				mat.set_shader_parameter("stones", true)


const JOINTS := 160      # 5 cm a dot

## For every dot of a patch: the way to the nearest gap between stones (wide corners first), and to the middle of its stone.
static func _joint_map(polys: Array) -> Image:
	var data := PackedFloat32Array()
	data.resize(JOINTS * JOINTS * 4)
	var dot := PATCH / JOINTS
	for poly: PackedVector2Array in polys:
		if poly.size() < 3:
			continue
		var c := Vector2.ZERO
		var lo := poly[0]
		var hi := poly[0]
		for p in poly:
			c += p
			lo = lo.min(p)
			hi = hi.max(p)
		c /= poly.size()
		for j in range(floori(lo.y / dot), ceili(hi.y / dot)):
			for i in range(floori(lo.x / dot), ceili(hi.x / dot)):
				var q := Vector2(i + 0.5, j + 0.5) * dot
				if not Geometry2D.is_point_in_polygon(q, poly):
					continue
				var best := 1e9
				var to := Vector2.ZERO
				for k in poly.size():
					var on := Geometry2D.get_closest_point_to_segment(q, poly[k], poly[(k + 1) % poly.size()])
					var d := q.distance_squared_to(on)
					if d < best:
						best = d
						to = on
					d = q.distance_squared_to(poly[k]) * 0.5
					if d < best:
						best = d
						to = poly[k]
				var at := (posmod(j, JOINTS) * JOINTS + posmod(i, JOINTS)) * 4
				data[at] = to.x - q.x
				data[at + 1] = to.y - q.y
				data[at + 2] = c.x - q.x
				data[at + 3] = c.y - q.y
	var out := Image.create_from_data(JOINTS, JOINTS, false, Image.FORMAT_RGBAF, data.to_byte_array())
	out.convert(Image.FORMAT_RGBAH)
	return out


const BAND_CELL := 4.0

## The band between small and big stones: {mask: 255 in every ground cell (1 m)
## the patches must leave free, squares: [[corner cell, near mesh, far mesh]]}.
static func _band(paint: PackedByteArray) -> Dictionary:
	var w := TownGround.SX
	var h := TownGround.SZ
	# how much of the paving round each spot is big stones, 0..1
	var big := PackedFloat32Array()
	var paved := PackedFloat32Array()
	big.resize(w * h)
	paved.resize(w * h)
	var any := PackedInt32Array()
	for k in w * h:
		var g := paint[k * 4 + 1]
		var b := paint[k * 4 + 2]
		if g > 0 or b > 0:
			any.append(k)
			paved[k] = 1.0
			big[k] = 1.0 if b > g + 25 else 0.0
	for step: int in [1, w, 1, w]:
		big = _blur(big, step)
		paved = _blur(paved, step)
	var inside := {}         # cell -> share of big stones
	for k in any:
		for dz in [-w, 0, w]:
			for dx in [-1, 0, 1]:
				var q: int = k + dz + dx
				if q < 0 or q >= w * h or inside.has(q) or paved[q] <= 0.0:
					continue
				var s := big[q] / paved[q]
				if s > 0.02 and s < 0.98:
					inside[q] = s
	var mask := PackedByteArray()
	mask.resize(w * h)
	var ring := {}
	for k: int in inside:
		mask[k] = 255
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				var q: int = k + dz * w + dx
				if q >= 0 and q < w * h and not inside.has(q):
					ring[q] = mini(ring.get(q, 9), maxi(absi(dx), absi(dz)))
	# the patches' own stones round it stay where they are
	var pts := PackedVector2Array()
	var weight := PackedFloat32Array()
	var mine := PackedByteArray()        # 1 = we draw it
	var grid := {}
	for kind: String in KINDS:
		_parts(kind)
	for k: int in ring:
		var ours: bool = ring[k] == 1
		if ours:
			mask[k] = 255
		var i: int = k % w
		var j: int = k / w
		var kind := "flag" if big[k] > paved[k] * 0.5 else "cobble"
		var src: Array = _points[kind]
		for id: int in (src[3] as Dictionary).get(Vector2i(posmod(i, int(PATCH)), posmod(j, int(PATCH))), []):
			var mid: Vector2 = src[2][id]
			# which repeat of the patch puts its middle in this cell
			var tile := Vector2(roundf((i - mid.x) / PATCH), roundf((j - mid.y) / PATCH)) * PATCH
			_put(grid, pts, src[0][id] + tile)
			weight.append(src[1][id])
			mine.append(1 if ours else 0)
	# new ones into the band, big ones first
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var cells := inside.keys()
	for size: Array in SIZES:
		for k: int in cells:
			var at := Vector2(k % w, k / w)
			var step := lerpf(KINDS.cobble[1], KINDS.flag[1], smoothstep(0.0, 1.0, inside[k]))
			var tries := float(size[1]) / (step * step)
			for n in int(tries) + (1 if rng.randf() < fposmod(tries, 1.0) else 0):
				var r := step * 0.5 * float(size[0]) * rng.randf_range(0.88, 1.12)
				var p := at + Vector2(rng.randf() - 0.5, rng.randf() - 0.5)
				if _fits(grid, pts, weight, p, r):
					_put(grid, pts, p)
					weight.append(r * r)
					mine.append(1)
	var squares := {}
	for id in pts.size():
		if mine[id] == 0:
			continue
		var poly := _cell(grid, pts, weight, id)
		if poly.size() < 3:
			continue
		var key := Vector2i((pts[id] / BAND_CELL).floor())
		var o := Vector2(key) * BAND_CELL
		for v in poly.size():
			poly[v] -= o
		if not squares.has(key):
			squares[key] = []
		(squares[key] as Array).append(poly)
	var out := []
	for key: Vector2i in squares:
		var one := [0, 0.4, 0.016, 0.016]
		var near := _build(squares[key], one, true, true)
		var far := _build(squares[key], one, false, true)
		if near.size() > 0 and far.size() > 0:
			# Plain arrays, not meshes: this goes through var_to_bytes into
			# user://cache, which drops objects (the plaza lost its band stones).
			out.append([key * int(BAND_CELL), (near[0] as ArrayMesh).surface_get_arrays(0), (far[0] as ArrayMesh).surface_get_arrays(0)])
	return {"mask": mask, "squares": out}


static func _blur(a: PackedFloat32Array, step: int) -> PackedFloat32Array:
	const R := 2
	var n := a.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		var sum := 0.0
		for d in range(-R, R + 1):
			var q := k + d * step
			if q >= 0 and q < n:
				sum += a[q]
		out[k] = sum
	return out


## ---- fitting stones of every size together ----

const GRID := 0.6

static func _put(grid: Dictionary, pts: PackedVector2Array, p: Vector2) -> void:
	var key := Vector2i((p / GRID).floor())
	if not grid.has(key):
		grid[key] = PackedInt32Array()
	grid[key].append(pts.size())
	pts.append(p)


static func _fits(grid: Dictionary, pts: PackedVector2Array, weight: PackedFloat32Array, p: Vector2, r: float) -> bool:
	var key := Vector2i((p / GRID).floor())
	for dj in range(-2, 3):
		for di in range(-2, 3):
			var near: Variant = grid.get(key + Vector2i(di, dj))
			if near == null:
				continue
			for id: int in near:
				var apart := (r + sqrt(maxf(weight[id], 0.0))) * 0.94
				if pts[id].distance_squared_to(p) < apart * apart:
					return false
	return true


## The outline of stone `id`: what is nearer to it than to its neighbours,
## big stones reaching further (a power diagram).
static func _cell(grid: Dictionary, pts: PackedVector2Array, weight: PackedFloat32Array, id: int) -> PackedVector2Array:
	var c := pts[id]
	var key := Vector2i((c / GRID).floor())
	var near := []
	for dj in range(-3, 4):
		for di in range(-3, 4):
			var ids: Variant = grid.get(key + Vector2i(di, dj))
			if ids == null:
				continue
			for other: int in ids:
				if other != id:
					near.append(Vector2(pts[other].distance_squared_to(c), other))
	near.sort()
	var poly := PackedVector2Array([c + Vector2(-0.8, -0.8), c + Vector2(0.8, -0.8), c + Vector2(0.8, 0.8), c + Vector2(-0.8, 0.8)])
	for e: Vector2 in near:
		var far := 0.0
		for v in poly:
			far = maxf(far, v.distance_squared_to(c))
		if e.x > 4.0 * far + 0.25:
			break
		var other := int(e.y)
		poly = _clip(poly, c, pts[other] - c, (e.x + weight[id] - weight[other]) * 0.5)
		if poly.size() < 3:
			break
	return poly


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
		var cells := _patch(KINDS[kind][1], hash(kind), kind)
		_joints[kind] = _joint_map(cells)
		_meshes[kind] = [_build(cells, KINDS[kind], true), _build(cells, KINDS[kind], false)]
	return _meshes[kind]


## One patch of outlines that tiles, stones of every size fitted together.
## With `keep` its points are kept for the band.
static func _patch(step: float, seed_value: int, keep := "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector2Array()
	var weight := PackedFloat32Array()
	var grid := {}
	# every stone goes in with its copies past the patch's edges
	const RIM := 1.9
	var own := PackedInt32Array()
	var usual := PATCH * PATCH / (step * step)
	for size: Array in SIZES:
		for n in int(usual * float(size[1])):
			var p := Vector2(rng.randf(), rng.randf()) * PATCH
			# here and there the stones run larger or smaller
			var drift := 1.0 + 0.16 * sin(p.x * TAU / PATCH + 1.3 * sin(p.y * TAU / PATCH)) * cos(p.y * TAU / PATCH * 2.0 + 0.7)
			var r := step * 0.5 * float(size[0]) * rng.randf_range(0.88, 1.12) * drift
			if not _fits(grid, pts, weight, p, r):
				continue
			own.append(pts.size())
			for tx in [0, -1, 1]:
				for tz in [0, -1, 1]:
					var q := p + Vector2(tx, tz) * PATCH
					if q.x > -RIM and q.y > -RIM and q.x < PATCH + RIM and q.y < PATCH + RIM:
						_put(grid, pts, q)
						weight.append(r * r)
	var out := []
	var kept := [PackedVector2Array(), PackedFloat32Array(), PackedVector2Array(), {}]
	for id in own:
		var poly := _cell(grid, pts, weight, id)
		out.append(poly)
		if keep != "" and poly.size() >= 3:
			var c := Vector2.ZERO
			for p in poly:
				c += p
			c /= poly.size()
			# by the ground cell (1 m, centred on whole metres) its middle lies in
			var home := Vector2i(posmod(int(floorf(c.x + 0.5)), int(PATCH)), posmod(int(floorf(c.y + 0.5)), int(PATCH)))
			if not kept[3].has(home):
				kept[3][home] = []
			kept[3][home].append(kept[0].size())
			kept[0].append(pts[id])
			kept[1].append(weight[id])
			kept[2].append(c)
	if keep != "":
		_points[keep] = kept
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
