class_name BeyondRocks
extends RefCounted
## Sculpted stone for the land beyond the Wall: loose stones, boulders,
## bedrock outcrops, stone stacks and basalt columns, with their materials.
##
## A stone is a sphere cut down by random fracture planes (so it has broad
## faces and worn edges, like rock that split), then roughened by noise.
## Normals are weighted by face area: broad faces stay flat and only the
## narrow worn edges bend, which keeps a low triangle count looking sculpted.
##
## Every mesh carries UV.x = how deep in a crack or joint a vertex lies and
## UV.y = a random number for its piece; rock_prop_pbr reads both when
## `piece_uv` is on. Local +Y points out of the ground.

## worn: rounded by water and moss. split: angular and freshly broken.
## slab: flat flakes of layered rock.
enum Cut { WORN, SPLIT, SLAB }

const B := BeyondWorldGen.Biome
## Which cuts lie around in each region.
const CUTS := {
	B.VALE: [Cut.WORN, Cut.SPLIT],
	B.DEEPWOOD: [Cut.WORN],
	B.FROSTPEAKS: [Cut.SPLIT, Cut.SLAB],
	B.BADLANDS: [Cut.SLAB, Cut.SPLIT],
	B.MIREFEN: [Cut.WORN],
	B.ASHEN: [Cut.SPLIT],
	B.SHIMMER: [Cut.SPLIT, Cut.SLAB],
	B.HIGHLANDS: [Cut.SLAB, Cut.WORN],
	B.EVERFALL: [Cut.WORN, Cut.SPLIT],
	B.SALTMIRROR: [Cut.SPLIT, Cut.SLAB],
	B.NIGHTFOLD: [Cut.SPLIT, Cut.WORN],
	B.SHORE: [Cut.SLAB, Cut.WORN],
}
## Sculpts of each cut; a mesh list is ordered cut by cut.
const PER_CUT := 3
const PEBBLES := 5      # loose stones have more

static var _spheres := {}   # subdivisions -> [directions, triangle indices]
static var _spheres_lock := Mutex.new()      # stones are cut on workers too
static var _mats := {}


## Index into a list of Cut x PER_CUT meshes, from any whole number.
static func variant_for(biome: int, n: int) -> int:
	var cuts: Array = CUTS[biome]
	return int(cuts[n % cuts.size()]) * PER_CUT + (n / cuts.size()) % PER_CUT


## The same for the loose stones: `patch` picks the cut (stones of one spill are of one rock), `n` the sculpt.
static func pebble_for(biome: int, patch: int, n: int) -> int:
	var cuts: Array = CUTS[biome]
	return int(cuts[patch % cuts.size()]) * PEBBLES + posmod(n, PEBBLES)


# --- Materials ---------------------------------------------------------------

## How far a rock must come down so that every piece of it is in the ground. `ground`: height at (x, z), both in the space of `xf`.
static func hang(mesh: Mesh, xf: Transform3D, ground: Callable) -> float:
	var down := 0.0
	for p: Vector3 in mesh.get_meta("feet", PackedVector3Array()):
		var w := xf * p
		down = maxf(down, w.y + 0.05 - float(ground.call(w.x, w.z)))
	return down


## "pebble", "boulder" or "basalt": the photo rock at the right scale for each.
## With "_bare" behind it, no soil heaped round its foot: for a mesh of many stones, or one on
## a slope, whose own ground line is a stripe in mid air.
static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		_mats[kind] = NatureMats.rock().duplicate()
	var m: ShaderMaterial = _mats[kind]
	BeyondTerrainTex.apply_to(m)   # picks up a biome map baked later
	m.set_shader_parameter("piece_uv", true)
	m.set_shader_parameter("own_up", true)
	match kind.trim_suffix("_bare"):
		"pebble":
			m.set_shader_parameter("rock_tile", 1.3)
			m.set_shader_parameter("ground_match", 0.65)
			m.set_shader_parameter("bury_height", 0.07)
			m.set_shader_parameter("damp_height", 0.1)
			m.set_shader_parameter("cap_amount", 0.35)
			m.set_shader_parameter("detail_end", 40.0)
			m.set_shader_parameter("instance_tint", 0.6)
		"boulder":
			m.set_shader_parameter("rock_tile", 3.2)
			m.set_shader_parameter("ground_match", 0.35)
			m.set_shader_parameter("cap_amount", 0.5)
			m.set_shader_parameter("bury_height", 0.35)
			m.set_shader_parameter("instance_tint", 0.1)
		"salt":      # chimneys and broken plates of the pan
			m.set_shader_parameter("rock_tile", 3.6)
			m.set_shader_parameter("normal_strength", 1.4)
			m.set_shader_parameter("ground_match", 0.75)
			m.set_shader_parameter("lift", 1.75)
			m.set_shader_parameter("cap_amount", 0.6)
			m.set_shader_parameter("bury_height", 0.7)
			m.set_shader_parameter("one_rock", true)
			m.set_shader_parameter("instance_tint", 0.55)      # the rose and grey of its bands
		"basalt":
			m.set_shader_parameter("rock_tile", 2.6)
			m.set_shader_parameter("normal_strength", 1.5)
			m.set_shader_parameter("ground_match", 0.5)
			m.set_shader_parameter("bury_height", 0.12)
			m.set_shader_parameter("cap_amount", 0.5)
			m.set_shader_parameter("lift", 1.7)
			m.set_shader_parameter("one_rock", true)
			m.set_shader_parameter("instance_tint", 0.9)   # cooled to grey by BeyondScatter's colour
	if kind.ends_with("_bare"):
		m.set_shader_parameter("bury_height", 0.0)
		m.set_shader_parameter("damp_height", 0.01)
	return m


# --- Stones --------------------------------------------------------------------

## A loose stone about 0.4 m across, sunk into the ground, with a few chips of
## the same rock beside it. `far` is the plain version for a distance.
static func pebble(seed_value: int, cut: Cut, mat: Material, far := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	_stone(m, rng, 1 if far else 2, cut, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.22), Vector3(0, 0.05, 0)))
	if not far:
		for k in rng.randi_range(3, 5):
			var a := rng.randf() * TAU
			var s := rng.randf_range(0.025, 0.065)
			var at := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.24, 0.5) + Vector3.UP * s * 0.2
			_stone(m, rng, 1, cut, Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), at))
	return m.commit(mat)


## A boulder of radius about 1, its lower third under the ground.
static func boulder(seed_value: int, cut: Cut, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	_stone(m, rng, 3, cut, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
	return m.commit(mat, true)


## Bedrock breaking through a slope: split blocks that lean the same way.
static func outcrop(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	var dip := Basis(Vector3.FORWARD, rng.randf_range(0.15, 0.4)) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
	var at := Vector3.ZERO
	for k in rng.randi_range(3, 5):
		var s := rng.randf_range(0.75, 1.3) * (1.0 if k < 2 else 0.6)
		var b := dip * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
		_stone(m, rng, 2, Cut.SLAB if k % 2 else Cut.SPLIT,
			Transform3D(b.scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), at + Vector3.UP * (0.15 + s * 0.2)))
		var a := rng.randf() * TAU
		at = Vector3(cos(a) * 1.15, rng.randf_range(-0.1, 0.2), sin(a) * 1.0)
	return m.commit(mat, true)


## A weathered sea-stack of layered rock, 26-34 m: beds of harder rock stand
## out as ledges, softer ones are worn back, split by upright cracks, with
## blocks fallen round its foot.
static func stack(seed_value: int, mat: Material) -> ArrayMesh:
	const SIDES := 26
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.22
	var h := rng.randf_range(26.0, 33.0)
	var faces: Array[Vector2] = []   # upright faces: [angle, distance]
	for k in 7:
		faces.append(Vector2((k + rng.randf_range(-0.3, 0.3)) * TAU / 7.0, rng.randf_range(0.78, 1.0)))
	# Rows: two close together at each bed's edge make the ledge.
	var rows: Array = []   # [y, radius factor, depth]
	var y := -2.0
	while y < h:
		var thick := rng.randf_range(0.8, 3.4)
		var hard := rng.randf_range(0.72, 1.16)
		if y + thick > h - 0.8:      # the last bed ends at the top, or its rows would fold back down
			thick = h - y
		var top := y + thick
		rows.append([y + 0.06, hard * 0.97, 0.5])
		rows.append([y + thick * 0.2, hard, 0.0])
		if thick > 1.8:
			rows.append([y + thick * 0.55, hard * rng.randf_range(0.95, 1.02), 0.0])
		rows.append([top - thick * 0.12, hard * 0.99, 0.0])
		rows.append([top, hard * 0.9, 0.35])
		y = top + 0.02
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	var lean := Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
	var tilt := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
	for row: Array in rows:
		var t := clampf(float(row[0]) / h, 0.0, 1.0)
		var girth := (lerpf(4.9, 1.8, pow(t, 0.7)) + 2.4 * pow(1.0 - t, 7.0)) * float(row[1])
		for k in SIDES:
			var a := k * TAU / SIDES
			var sum := 0.0
			for f in faces.size():
				var worn := faces[f].y * (1.0 + 0.16 * noise.get_noise_2d(f * 50.0, float(row[0]) * 1.4))
				var c := cos(a - faces[f].x) / worn
				if c > 0.0:
					sum += pow(c, 14.0)
			var r := pow(sum, -1.0 / 14.0)
			var at := Vector3(cos(a) * 4.0, float(row[0]), sin(a) * 4.0)
			var crack := smoothstep(0.42, 0.62, absf(noise.get_noise_3d(at.x * 1.7, at.y * 0.25, at.z * 1.7)) * 1.6)
			r *= 1.0 + 0.2 * noise.get_noise_3dv(at) + 0.08 * noise.get_noise_3dv(at * 3.1) - 0.12 * crack
			var p := Vector3(cos(a), 0.0, sin(a)) * girth * r
			p.y = float(row[0]) + 0.25 * noise.get_noise_2d(a * 3.0, float(row[0]) * 9.0) + (p.x * tilt.x + p.z * tilt.y) * smoothstep(0.75, 1.0, t)
			pts.append(p + lean * t * t)
			deep.append(maxf(crack, float(row[2]) * 0.6))
	pts.append(lean + Vector3.UP * (h + 0.5))
	deep.append(0.0)
	var idx := PackedInt32Array()
	for i in rows.size() - 1:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			idx.append_array(PackedInt32Array([a, b, b + SIDES, a, b + SIDES, a + SIDES]))
	for k in SIDES:
		idx.append_array(PackedInt32Array([(rows.size() - 1) * SIDES + k, (rows.size() - 1) * SIDES + (k + 1) % SIDES, pts.size() - 1]))
	m.add(pts, idx, deep, rng.randf(), false)
	for k in 5:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.6, 1.5)
		_stone(m, rng, 2, Cut.SPLIT, Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), Vector3(cos(a), 0.05, sin(a)) * rng.randf_range(4.6, 6.0)))
	return m.commit(mat, true)


## One stone of radius about 1 around the origin of `xf`.
static func _stone(m: Shell, rng: RandomNumberGenerator, detail: int, cut: Cut, xf: Transform3D) -> void:
	var sphere := _sphere(detail)
	var dirs: PackedVector3Array = sphere[0]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	var planes: Array[Vector4] = []
	for k in (9 if cut == Cut.WORN else 13):
		var n := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		planes.append(Vector4(n.x, n.y, n.z, rng.randf_range(0.62, 0.95)))
	var squash := Vector3(rng.randf_range(0.9, 1.25), rng.randf_range(0.75, 0.95), rng.randf_range(0.75, 1.0))
	if cut == Cut.SLAB:
		squash.y = rng.randf_range(0.42, 0.6)
		planes.append(Vector4(0.05, 1.0, 0.03, 0.72))
	# How tightly the faces meet: high = sharp edges, low = worn round.
	var hard := 7.0 if cut == Cut.WORN else 20.0
	var rough := 0.16 if cut == Cut.WORN else 0.1
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	for d in dirs:
		var sum := pow(0.8, hard)
		for p in planes:
			var c := (d.x * p.x + d.y * p.y + d.z * p.z) / p.w
			if c > 0.0:
				sum += pow(c, hard)
		var r := pow(sum, -1.0 / hard)
		var bump := noise.get_noise_3dv(d * 1.6) + 0.45 * noise.get_noise_3dv(d * 4.5)
		r *= 1.0 + bump * rough
		pts.append(xf * (d * r * squash))
		deep.append(clampf(-bump * 0.9, 0.0, 1.0))
	m.add(pts, sphere[1], deep, rng.randf(), xf.basis.determinant() < 0.0)


## A sphere of near-equal triangles: [directions, indices] (320 at detail 2).
static func _sphere(detail: int) -> Array:
	_spheres_lock.lock()
	if not _spheres.has(detail):
		_spheres[detail] = _split_sphere(detail)
	var out: Array = _spheres[detail]
	_spheres_lock.unlock()
	return out


static func _split_sphere(detail: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := PackedVector3Array()
	for p: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		v.append(p.normalized())
	# Clockwise from outside, as Godot draws front faces.
	var idx := PackedInt32Array([0, 5, 11, 0, 1, 5, 0, 7, 1, 0, 10, 7, 0, 11, 10, 1, 9, 5, 5, 4, 11, 11, 2, 10, 10, 6, 7, 7, 8, 1,
		3, 4, 9, 3, 2, 4, 3, 6, 2, 3, 8, 6, 3, 9, 8, 4, 5, 9, 2, 11, 4, 6, 10, 2, 8, 7, 6, 9, 1, 8])
	for step in detail:
		var mids := {}
		var next := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			var c := [idx[i], idx[i + 1], idx[i + 2]]
			var e: Array[int] = []
			for k in 3:
				var a: int = c[k]
				var b: int = c[(k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				e.append(mids[key])
			next.append_array(PackedInt32Array([c[0], e[0], e[2], e[0], c[1], e[1], e[2], e[1], c[2], e[0], e[1], e[2]]))
		idx = next
	return [v, idx]


# --- Basalt --------------------------------------------------------------------

## A stand of basalt columns breaking out of the ground. The columns are the
## cells of a jittered grid, so neighbours share their faces the way cooling
## lava cracks; each is split into drums with chipped corners and a broken
## top, and a few drums have tumbled to the foot. Only the parts that show
## above the neighbours are built.
static func basalt(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pitch := rng.randf_range(0.92, 1.2)
	var radius := rng.randf_range(3.0, 4.4)
	var tall := rng.randf_range(4.0, 8.5)
	var lean := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 0.45)
	var pts := {}      # Vector2i -> centre
	var heights := {}  # Vector2i -> height, columns that exist only
	for j in range(-7, 8):
		for i in range(-7, 8):
			var at := Vector2(i + (j & 1) * 0.5, j * 0.866) * pitch
			at += Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)) * pitch
			var key := Vector2i(i, j)
			pts[key] = at
			var reach := rng.randf_range(0.82, 1.1)
			var drop := rng.randf_range(0.55, 1.08)
			var extra := rng.randf_range(0.1, 0.7)
			if at.length() > radius * reach:
				continue
			var off := (at / radius - lean).length()
			heights[key] = tall * pow(clampf(1.0 - off * 0.62, 0.04, 1.0), 0.7) * drop + extra
	var m := Shell.new()
	for key: Vector2i in heights:
		var here: Vector2 = pts[key]
		var cell := PackedVector2Array([Vector2(-1, -1) * pitch, Vector2(1, -1) * pitch, Vector2(1, 1) * pitch, Vector2(-1, 1) * pitch])
		var low: float = heights[key]
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var nb := key + Vector2i(di, dj)
				if nb == key or not pts.has(nb):
					continue
				var to: Vector2 = pts[nb] - here
				var before := cell
				cell = _clip(cell, to.normalized(), to.length() * 0.5)
				if cell != before:
					low = minf(low, heights.get(nb, -1.0))
		_column(m, rng, cell, Transform3D(Basis.IDENTITY, Vector3(here.x, 0.0, here.y)), maxf(low - 0.4, -1.4) if low > 0.0 else -5.5, heights[key], false, low <= 0.0)   # the outer ones root deep: slopes fall away
	# Fallen drums, half sunk.
	for k in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var cell := PackedVector2Array()
		var r := pitch * 0.5
		for c in 6:
			cell.append(Vector2.from_angle((c + rng.randf_range(-0.2, 0.2)) * TAU / 6.0) * r)
		var lie := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.25, 0.25))
		var at := Vector3(cos(a), 0.0, sin(a)) * (radius + rng.randf_range(0.3, 1.3)) + Vector3.UP * r * 0.25
		_column(m, rng, cell, Transform3D(lie, at), -rng.randf_range(0.4, 0.8), rng.randf_range(0.3, 0.9), true)
	return m.commit(mat, true)


## The part of a convex outline where p.dot(n) <= d.
static func _clip(poly: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var da := a.dot(n) - d
		var db := b.dot(n) - d
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## One column with outline `cell` from y0 to y1, in drums.
static func _column(m: Shell, rng: RandomNumberGenerator, cell: PackedVector2Array, xf: Transform3D, y0: float, y1: float, closed := false, outer := true) -> void:
	# Worn corners: each corner becomes two points. Tiny edges are dropped first.
	var corners := PackedVector2Array()
	for k in cell.size():
		if cell[k].distance_to(cell[(k + 1) % cell.size()]) > 0.12:
			corners.append(cell[k])
	if corners.size() < 3:
		return
	var ring := PackedVector2Array()
	var n := corners.size()
	for k in n:
		var c := corners[k]
		ring.append(c.move_toward(corners[(k + n - 1) % n], 0.06))
		ring.append(c.move_toward(corners[(k + 1) % n], 0.06))
	var sides := ring.size()
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	# [y, scale, depth in the joint]
	var rows: Array = [[y0, 0.965, 0.0]]
	var y := y0 + rng.randf_range(0.8, 2.4)
	while y < y1 - 0.45:
		rows.append([y - 0.07, 0.965, 0.0])
		rows.append([y, 0.9, 1.0])
		rows.append([y + 0.07, 0.965, 0.0])
		y += rng.randf_range(1.0, 3.0)
	rows.append([y1 - 0.09, 0.96, 0.0])
	rows.append([y1, 0.86, 0.0])
	var tilt := Vector2(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.28, 0.28))
	var shift := Vector2.ZERO
	for i in rows.size():
		var row: Array = rows[i]
		var top := i >= rows.size() - 2
		if float(row[2]) > 0.5:   # the next drum sits a little off the last
			shift = Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))
		var by_joint := i > 0 and not float(row[2]) > 0.5
		var k := 0
		while k < sides:
			# Both points of a corner chip away together.
			var chip := rng.randf_range(0.08, 0.26) if by_joint and rng.randf() < (0.4 if top else 0.22) else 0.0
			for e in 2:
				var p := ring[k + e] * (float(row[1]) - chip * 0.6) + shift
				var yy: float = row[0]
				if top:
					yy += p.x * tilt.x + p.y * tilt.y - chip * 0.7
				pts.append(xf * Vector3(p.x, yy, p.y))
				deep.append(maxf(float(row[2]), chip * 1.5))
			k += 2
	# The broken face: a shallow dish with a rough floor.
	for k in sides:
		var p := ring[k] * 0.45 + shift
		pts.append(xf * Vector3(p.x, y1 + p.x * tilt.x + p.y * tilt.y + rng.randf_range(-0.07, 0.03), p.y))
		deep.append(0.15)
	pts.append(xf * Vector3(shift.x, y1 - rng.randf_range(0.0, 0.08), shift.y))
	deep.append(0.2)
	var idx := PackedInt32Array()
	for i in rows.size():
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			idx.append_array(PackedInt32Array([a, b, b + sides, a, b + sides, a + sides]))
	var last := rows.size() * sides
	for k in sides:
		idx.append_array(PackedInt32Array([last + k, last + (k + 1) % sides, last + sides]))
	if closed:   # a tumbled drum shows its underside
		pts.append(xf * Vector3(0, y0 + rng.randf_range(0.02, 0.1), 0))
		deep.append(0.2)
		for k in sides:
			idx.append_array(PackedInt32Array([(k + 1) % sides, k, pts.size() - 1]))
	var had := m.feet.size()
	m.add(pts, idx, deep, rng.randf(), false)
	if not outer:      # its foot hides behind the columns round it
		m.feet.resize(had)


# --- Mesh building -------------------------------------------------------------

## Collects closed pieces and commits them as one surface.
class Shell:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	## The lowest edge of every piece that goes into the ground: BeyondScatter lets the
	## whole thing down until all of them are under it. Kept on the mesh as "feet".
	var feet := PackedVector3Array()

	func add(pts: PackedVector3Array, idx: PackedInt32Array, deep: PackedFloat32Array, piece: float, flip: bool) -> void:
		var base := verts.size()
		var ns := PackedVector3Array()
		ns.resize(pts.size())
		for i in range(0, idx.size(), 3):
			var a := idx[i]
			var b := idx[i + 2 if flip else i + 1]
			var c := idx[i + 1 if flip else i + 2]
			var cr := (pts[c] - pts[a]).cross(pts[b] - pts[a])
			cr *= cr.length()   # broad faces win over narrow worn edges
			ns[a] += cr
			ns[b] += cr
			ns[c] += cr
			indices.append(base + a)
			indices.append(base + b)
			indices.append(base + c)
		for i in pts.size():
			normals.append(ns[i].normalized() if ns[i].length_squared() > 0.0 else Vector3.UP)
			uvs.append(Vector2(deep[i], piece))
		verts.append_array(pts)
		var low := INF
		var high := -INF
		for p in pts:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		if low < 0.0:
			for p in pts:
				if p.y < low + 0.02 * (high - low):
					feet.append(p)

	## `lods` adds coarser versions the engine swaps in with distance.
	func commit(mat: Material, lods := false) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var out: ArrayMesh
		if lods:
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			im.generate_lods(60.0, 25.0, [])
			out = im.get_mesh()
		else:
			out = ArrayMesh.new()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(0, mat)
		out.set_meta("feet", feet)
		return out
