class_name BeyondRocks
extends RefCounted
## Sculpted stone for the land beyond the Wall: loose stones, boulders,
## bedrock outcrops, stone stacks and basalt columns, with their materials.
##
## The stones, ledges and sea stacks are carved beforehand (tools/rocks/carve.py,
## "beyond"; HANDOFF.md "Rocks") and only turned, mirrored and sized here.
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
			m.set_shader_parameter("rock_tile", 2.0)
			m.set_shader_parameter("normal_strength", 1.5)
			m.set_shader_parameter("lift", 1.3)
			m.set_shader_parameter("ground_match", 0.5)
			m.set_shader_parameter("cap_amount", 0.6)
			m.set_shader_parameter("bury_height", 0.45)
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
	_stone(m, rng, 1 if far else 2, cut, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.22), Vector3(0, 0.05, 0)), seed_value)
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
	_stone(m, rng, 3, cut, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), seed_value)
	return m.commit(mat, true)


## Bedrock breaking through a slope, split where it stands: pieces side by side, each a little lower and turned.
static func outcrop(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	_lay(m, _carved()[LEDGE + posmod(seed_value, 4)][0], Transform3D(_turned(rng)), rng.randf())
	m.rim_feet()
	return m.commit(mat, true)


## A weathered sea stack, 30 to 32 m: joints run its whole height, beds of harder rock stand out as ledges,
## corners have come down, with blocks fallen round its foot.
static func stack(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Shell.new()
	_lay(m, _carved()[STACK + posmod(seed_value, 3)][0], Transform3D(_turned(rng)), rng.randf())
	m.rim_feet()
	for k in 5:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.6, 1.5)
		_stone(m, rng, 2, Cut.SPLIT, Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), Vector3(cos(a), 0.05, sin(a)) * rng.randf_range(4.6, 6.0)))
	return m.commit(mat, true)


const PER_LIBRARY := 5      # carved stones of each cut, then four ledges and three stacks
const LEDGE := 15
const STACK := 19
static var _stones := []
static var _stones_lock := Mutex.new()


## All that was carved: for each stone its sizes, coarse to fine, each [corners, normals, depth in a crack, triangles].
static func _carved() -> Array:
	_stones_lock.lock()
	if _stones.is_empty():
		_stones = load("res://scripts/beyond/rocks_beyond.res").get_meta("stones")
	_stones_lock.unlock()
	return _stones


## A quarter turn or none, mirrored or not: eight stones out of one, and each still fills the box it was asked for.
static func _turned(rng: RandomNumberGenerator) -> Basis:
	var q := rng.randi()
	return Basis(Vector3.UP, (q & 3) * PI * 0.5) * Basis.from_scale(Vector3(-1.0 if q & 4 else 1.0, 1.0, 1.0))


static func _lay(m: Shell, size: Array, xf: Transform3D, piece: float) -> void:
	var pts: PackedVector3Array = xf * (size[0] as PackedVector3Array)
	var turn := xf.basis.inverse().transposed()
	var ns := PackedVector3Array()
	ns.resize(pts.size())
	var old: PackedVector3Array = size[1]
	for i in ns.size():
		ns[i] = (turn * old[i]).normalized()
	m.add(pts, size[3], size[2], piece, xf.basis.determinant() < 0.0, ns)


## One stone of radius about 1 around the origin of `xf`; `detail` 1 to 4 is 80, 320, 1280 or 2600 triangles.
## It takes as many numbers from `rng` as when each was cut here, so that all that is laid after it stays where it was.
static func _stone(m: Shell, rng: RandomNumberGenerator, detail: int, cut: Cut, xf: Transform3D, which := -1) -> void:
	var turn := rng.randi()
	var pick := 0
	for k in (9 if cut == Cut.WORN else 13):
		pick += int((rng.randfn() + rng.randfn() + rng.randfn() + 50.0) * 1000.0)
		rng.randf_range(0.62, 0.95)
	var squash := Vector3(rng.randf_range(0.9, 1.25), rng.randf_range(0.75, 0.95), rng.randf_range(0.75, 1.0))
	if cut == Cut.SLAB:
		squash.y = rng.randf_range(0.42, 0.6)
	var b := Basis(Vector3.UP, (turn & 3) * PI * 0.5) * Basis.from_scale(Vector3(-1.0 if turn & 4 else 1.0, 1.0, 1.0))
	if which >= 0:      # those who ask for several want different ones
		pick = which
	_lay(m, _carved()[cut * PER_LIBRARY + pick % PER_LIBRARY][clampi(detail, 1, 4) - 1], xf * Transform3D(Basis.from_scale(squash) * b), rng.randf())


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

	## For a wide piece on a slope: the lowest edge all the way round it, not only its lowest corner.
	func rim_feet() -> void:
		var far := PackedFloat32Array()
		far.resize(12)
		for p in verts:
			var k := int(fposmod(atan2(p.z, p.x), TAU) / TAU * 11.999)
			if p.y < 0.0:
				far[k] = maxf(far[k], Vector2(p.x, p.z).length())
		var low: Array[Vector3] = []
		low.resize(12)
		for p in verts:
			var k := int(fposmod(atan2(p.z, p.x), TAU) / TAU * 11.999)
			if Vector2(p.x, p.z).length() > far[k] * 0.7 and p.y < low[k].y:
				low[k] = p
		for p in low:
			if p.y < 0.0:
				feet.append(p)

	## `own`: normals, when the piece brings them.
	func add(pts: PackedVector3Array, idx: PackedInt32Array, deep: PackedFloat32Array, piece: float, flip: bool, own := PackedVector3Array()) -> void:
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
		if not own.is_empty():
			ns = own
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
