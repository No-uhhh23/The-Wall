extends RefCounted
## CrystalCluster: crystal clusters (druses) for the land beyond: every one different. A main
## crystal (five to seven uneven sides, an off-centre or broken tip), a random
## number of shorter ones leaning away from it, a ring of small ones round the
## foot, sometimes a second tall one or a fallen, double-ended crystal lying
## beside it. Built from Masonry.crystal (irregular prisms, facet UVs for
## art/shaders/crystal.gdshader: bright edges, veils inside that slide as you
## move, glow from within).
##
##   var mesh := CrystalCluster.build(seed, 9.0)          # an ArrayMesh, origin at the foot
##   mesh.surface_set_material(0, CrystalCluster.material("violet"))
##   CrystalCluster.place(parent, xf, 6.0, "teal", seed)  # a MeshInstance3D

const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const SHADER := preload("res://art/shaders/crystal.gdshader")

## deep (in the core), body, bright (edges, veils, tips)
const PALETTES := {
	"violet": [Color(0.10, 0.06, 0.16), Color(0.55, 0.45, 0.70), Color(0.93, 0.88, 0.95)],
	"teal": [Color(0.05, 0.13, 0.14), Color(0.38, 0.62, 0.60), Color(0.88, 0.97, 0.92)],
	"blue": [Color(0.08, 0.13, 0.22), Color(0.40, 0.49, 0.62), Color(0.85, 0.89, 0.92)],
	"rose": [Color(0.18, 0.08, 0.13), Color(0.64, 0.48, 0.53), Color(0.93, 0.87, 0.87)],
	"ice": [Color(0.25, 0.38, 0.46), Color(0.66, 0.78, 0.85), Color(0.95, 0.98, 0.99)],
	"ember": [Color(0.22, 0.05, 0.02), Color(0.74, 0.35, 0.15), Color(0.95, 0.80, 0.55)],
	"obsidian": [Color(0.01, 0.01, 0.015), Color(0.07, 0.055, 0.09), Color(0.52, 0.46, 0.6)],   # use with glow 0.35
}

const GRAND := 2.4   # metres: longer crystals get grown, stepped faces

static var _mats := {}


static func material(palette := "violet", glow := 0.6) -> ShaderMaterial:
	var key := "%s:%s" % [palette, glow]
	if _mats.has(key):
		return _mats[key]
	var p: Array = PALETTES.get(palette, PALETTES.violet)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("deep", p[0])
	m.set_shader_parameter("body", p[1])
	m.set_shader_parameter("bright", p[2])
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("faceted", true)
	_mats[key] = m
	return m


## One whole cluster as a mesh (no material). `height` is the main crystal.
## `spread` 0..1: 0 = a single tight spike with a few small ones, 1 = a wide
## druse.
static func build(seed_value: int, height: float, spread := -1.0) -> ArrayMesh:
	var m := Masonry.new(seed_value)
	grow(m, Transform3D.IDENTITY, height, spread)
	return _mesh(m)


## Builds a cluster into a MeshInstance3D under parent at xf.
static func place(parent: Node, xf: Transform3D, height: float, palette := "violet", seed_value := 0, spread := -1.0, glow := 0.6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Crystals"
	mi.mesh = build(seed_value, height, spread)
	mi.material_override = material(palette, glow)
	mi.transform = xf
	parent.add_child(mi)
	return mi


## Adds a randomized cluster to Masonry m, standing at xf (+Y up).
static func grow(m: Masonry, xf: Transform3D, height: float, spread := -1.0) -> void:
	var rng := m.rng
	if spread < 0.0:
		spread = rng.randf()
	var sink := height * 0.06
	var at := xf * Vector3(0, -sink, 0)
	var b := xf.basis
	var main_lean := rng.randf_range(0.0, 0.28)
	var main_a := rng.randf() * TAU
	var r_main := height * rng.randf_range(0.1, 0.16)
	_one(m, b * _lean(rng, main_a, main_lean), at, r_main, height)
	# Sometimes a second tall one grows right against it.
	if rng.randf() < 0.35:
		var a := main_a + PI + rng.randf_range(-0.8, 0.8)
		var h := height * rng.randf_range(0.65, 0.9)
		_one(m, b * _lean(rng, a, rng.randf_range(0.18, 0.4)), at + b * Vector3(cos(a), 0, sin(a)) * r_main * 0.9, h * rng.randf_range(0.11, 0.15), h)
	# Shorter ones leaning away, more and further out in a wide druse.
	var n := rng.randi_range(2, 4) + int(round(spread * rng.randf_range(2.0, 6.0)))
	var a := rng.randf() * TAU
	for k in n:
		a += TAU / n + rng.randf_range(-0.5, 0.5)
		var d := height * rng.randf_range(0.04, 0.1 + 0.14 * spread)
		var h := height * rng.randf_range(0.22, 0.7) * (1.0 - 0.3 * d / height)
		var lean := clampf(0.2 + d / height * 2.6 + rng.randf_range(-0.1, 0.25), 0.15, 1.1)
		_one(m, b * _lean(rng, a, lean), at + b * Vector3(cos(a), 0, sin(a)) * d, h * rng.randf_range(0.1, 0.2), h)
	# Small ones scattered round the foot.
	var small := rng.randi_range(4, 11)
	for k in small:
		var a2 := rng.randf() * TAU
		var d := height * rng.randf_range(0.1, 0.18 + 0.2 * spread)
		var h := height * rng.randf_range(0.06, 0.2)
		_one(m, b * _lean(rng, a2, rng.randf_range(0.5, 1.2)), at + b * Vector3(cos(a2), 0, sin(a2)) * d, h * rng.randf_range(0.16, 0.26), h)
	# Round a big one the ground is full of shoots and splinters, thick against
	# its foot and thinning out from there.
	if height >= GRAND:
		for k in rng.randi_range(14, 24):
			var a2 := rng.randf() * TAU
			var d := height * (0.12 + 0.4 * pow(rng.randf(), 1.7))
			var h := minf(height * rng.randf_range(0.025, 0.085), 0.7) * (1.0 - 0.5 * d / height)
			m.crystal(Transform3D(b * _lean(rng, a2, rng.randf_range(0.1, 1.3)), at + b * Vector3(cos(a2) * d, sink * 0.8 - h * 0.15, sin(a2) * d)), h * rng.randf_range(0.14, 0.24), h, rng.randi_range(4, 6))
	# Now and then one has broken off and lies in the grass, pointed both ends.
	if rng.randf() < 0.3:
		var a3 := rng.randf() * TAU
		var d := height * rng.randf_range(0.3, 0.5)
		var h := height * rng.randf_range(0.18, 0.32)
		var lie := Basis(Vector3(sin(a3), 0, -cos(a3)), PI * 0.5 - rng.randf_range(0.0, 0.2)) * Basis(Vector3.UP, rng.randf() * TAU)
		m.crystal(Transform3D(b * lie, at + b * Vector3(cos(a3) * d, sink + h * 0.12, sin(a3) * d)), h * 0.17, h, rng.randi_range(5, 7), true)


static func _one(m: Masonry, basis: Basis, at: Vector3, radius: float, length: float, snapped := false) -> void:
	if length < GRAND:
		m.crystal(Transform3D(basis, at), radius, length, m.rng.randi_range(5, 7))
	else:
		_grand(m, Transform3D(basis, at), radius, length, m.rng.randi_range(5, 7), snapped)


## A crystal big enough to walk up to. Its faces are not planes: each is grown
## together from strips that stop at their own heights, so it is ribbed and
## stepped, and the tip ends in a chisel edge or a break instead of a point.
## snapped: it lies on the ground, so its foot is a broken face and not open.
static func _grand(m: Masonry, xf: Transform3D, radius: float, length: float, sides: int, snapped := false) -> void:
	var rng := m.rng
	m._id += 1.0
	var id := Vector2(m._id, rng.randf())
	var ring := []
	var shoulder := []
	for k in sides:
		var a := TAU * (k + rng.randf_range(-0.24, 0.24)) / sides
		ring.append(Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.76, 1.14))
		shoulder.append(length * rng.randf_range(0.62, 0.86))
	var ridge := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * radius * rng.randf_range(0.08, 0.4)
	var off := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) * radius
	var tips := [off + ridge + Vector3(0, length, 0), off - ridge + Vector3(0, length * rng.randf_range(0.9, 0.99), 0)]
	for k in sides:
		var p0: Vector3 = ring[k]
		var p1: Vector3 = ring[(k + 1) % sides]
		var h0: float = shoulder[k]
		var h1: float = shoulder[(k + 1) % sides]
		var inward := -(p0 + p1).normalized()
		var us := _cuts(rng, rng.randi_range(2, 3))
		var vs := _cuts(rng, rng.randi_range(2, 4))
		# how far each patch of the face lies back: more the higher it is
		var back := []
		for i in us.size() - 1:
			var d := rng.randf_range(0.0, 0.05)
			var col := []
			for j in vs.size() - 1:
				col.append(d * radius)
				d += rng.randf_range(0.0, 0.09) if rng.randf() < 0.65 else 0.0
			back.append(col)
		var cols := [[0.0, -1]]
		for i in us.size() - 1:
			cols.append([lerpf(us[i], us[i + 1], 0.05), i])
			cols.append([lerpf(us[i], us[i + 1], 0.95), i])
		cols.append([1.0, -1])
		var rows := []
		for j in vs.size() - 1:
			rows.append([lerpf(vs[j], vs[j + 1], 0.0 if j == 0 else 0.03), j])
			rows.append([lerpf(vs[j], vs[j + 1], 1.0 if j == vs.size() - 2 else 0.97), j])
		var grid := []
		for c: Array in cols:
			var line := []
			var side := cols.find(c)
			for r: Array in rows:
				var u: float = c[0]
				var v: float = r[0]
				# beside an edge a deep patch starts further in, or two of them would
				# meet behind the edge and turn it inside out
				if side == 1 or side == cols.size() - 2:
					var off_edge := minf(float(back[c[1]][r[1]]) / maxf(p0.distance_to(p1), 0.001) / 0.7, 0.42)
					u = maxf(u, off_edge) if side == 1 else minf(u, 1.0 - off_edge)
				# strips end on a slant, never on one level line
				var slant := (0.0 if r == rows[0] or r == rows[-1] else sin(u * 5.0 + float(r[1]) * 2.3 + float(k)) * 0.035)
				var y := lerpf(h0, h1, u) * (v + slant)
				var p := p0.lerp(p1, u) * lerpf(0.84, 1.0, v + slant)      # (by its height, so two faces share their edge)
				if int(c[1]) >= 0:
					p += inward * minf(float(back[c[1]][r[1]]), p0.distance_to(p1) * 0.29)
				p.y = y
				line.append([xf * p, Vector2(u, y / length)])
			grid.append(line)
		for i in cols.size() - 1:
			for j in rows.size() - 1:
				_face4(m, grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1], id)
			if snapped:
				_face3(m, grid[i + 1][0], grid[i][0], [xf * (off + Vector3(0, radius * 0.3, 0)), Vector2(0.5, 0.1)], id)
		# the face above the shoulder runs to whichever end of the ridge is nearer
		var t: Vector3 = tips[0] if (p0 + p1).dot(ridge) > 0.0 else tips[1]
		var top := cols.size() - 1
		for i in top:
			_face3(m, grid[i][-1], grid[i + 1][-1], [xf * t, Vector2(0.5, 1.0)], id)
		var next: Vector3 = tips[0] if (p1 + (ring[(k + 2) % sides] as Vector3)).dot(ridge) > 0.0 else tips[1]
		if next != t:
			_face3(m, grid[top][-1], [xf * next, Vector2(0.5, 1.0)], [xf * t, Vector2(0.5, 1.0)], id)


static func _cuts(rng: RandomNumberGenerator, n: int) -> Array:
	var out := [0.0]
	for k in range(1, n):
		out.append((k + rng.randf_range(-0.3, 0.3)) / n)
	out.append(1.0)
	return out


static func _face4(m: Masonry, a: Array, b: Array, c: Array, d: Array, id: Vector2) -> void:
	_face3(m, a, b, c, id)
	_face3(m, a, c, d, id)


static func _face3(m: Masonry, a: Array, b: Array, c: Array, id: Vector2) -> void:
	var nn: Vector3 = ((c[0] as Vector3) - a[0]).cross((b[0] as Vector3) - a[0])
	if nn.length_squared() < 1e-9:
		return
	nn = nn.normalized()
	m._tri([a[0], nn, a[1], id], [b[0], nn, b[1], id], [c[0], nn, c[1], id])


static func _lean(rng: RandomNumberGenerator, a: float, amount: float) -> Basis:
	return Basis(Vector3(sin(a), 0, -cos(a)), amount) * Basis(Vector3.UP, rng.randf() * TAU)


static func _mesh(m: Masonry) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_TEX_UV] = m.uv
	arr[Mesh.ARRAY_TEX_UV2] = m.uv2
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()


## Adds one big crystal (with a few small ones at its foot) to a TownMesh,
## standing at `at` and pointing along `dir`. Material key "crystal_<palette>"
## (BeyondMats resolves it to material(palette)), or `key` if given.
static func into_town_mesh(tm: TownMesh, at: Vector3, dir: Vector3, radius: float, length: float, palette: String, seed_value: int, key := "", snapped := false) -> void:
	var m := Masonry.new(seed_value)
	var rng := m.rng
	_one(m, _lean(rng, 0.0, 0.0), Vector3(0, -length * 0.1, 0), radius, length, snapped)
	for k in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		var h := length * rng.randf_range(0.12, 0.35)
		_one(m, _lean(rng, a, rng.randf_range(0.4, 1.0)), Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.7, 1.2) + Vector3(0, -h * 0.1, 0), h * rng.randf_range(0.14, 0.22), h)
	if key == "":
		key = "crystal_" + palette
	tm.push(Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at))
	for i in range(0, m.v.size(), 3):
		tm.tri(m.v[i], m.v[i + 1], m.v[i + 2], key, [m.uv[i], m.uv[i + 1], m.uv[i + 2]], [m.n[i], m.n[i + 1], m.n[i + 2]])
	tm.pop()


## Palette for an old material key ("prism", "prism_teal", "ice_block", ...).
static func palette_for(mat: String) -> String:
	match mat:
		"prism_teal":
			return "teal"
		"ice_block", "ice", "crystal":
			return "ice"
		"lava", "ember_seam":
			return "ember"
	return "violet"
