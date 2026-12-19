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
	"violet": [Color(0.12, 0.05, 0.32), Color(0.56, 0.4, 0.96), Color(0.93, 0.86, 1.0)],
	"teal": [Color(0.02, 0.2, 0.24), Color(0.22, 0.78, 0.8), Color(0.84, 1.0, 0.97)],
	"blue": [Color(0.05, 0.16, 0.42), Color(0.3, 0.56, 0.98), Color(0.82, 0.92, 1.0)],
	"rose": [Color(0.3, 0.06, 0.24), Color(0.9, 0.48, 0.86), Color(1.0, 0.88, 0.97)],
	"ice": [Color(0.08, 0.2, 0.34), Color(0.55, 0.78, 0.95), Color(0.92, 0.98, 1.0)],
	"ember": [Color(0.3, 0.05, 0.02), Color(1.0, 0.42, 0.12), Color(1.0, 0.85, 0.55)],
	"obsidian": [Color(0.01, 0.01, 0.015), Color(0.07, 0.055, 0.09), Color(0.52, 0.46, 0.6)],   # use with glow 0.35
}

static var _mats := {}


static func material(palette := "violet", glow := 0.9) -> ShaderMaterial:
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
static func place(parent: Node, xf: Transform3D, height: float, palette := "violet", seed_value := 0, spread := -1.0, glow := 0.9) -> MeshInstance3D:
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
	# Now and then one has broken off and lies in the grass, pointed both ends.
	if rng.randf() < 0.3:
		var a3 := rng.randf() * TAU
		var d := height * rng.randf_range(0.3, 0.5)
		var h := height * rng.randf_range(0.18, 0.32)
		var lie := Basis(Vector3(sin(a3), 0, -cos(a3)), PI * 0.5 - rng.randf_range(0.0, 0.2)) * Basis(Vector3.UP, rng.randf() * TAU)
		m.crystal(Transform3D(b * lie, at + b * Vector3(cos(a3) * d, sink + h * 0.12, sin(a3) * d)), h * 0.17, h, rng.randi_range(5, 7), true)


static func _one(m: Masonry, basis: Basis, at: Vector3, radius: float, length: float) -> void:
	m.crystal(Transform3D(basis, at), radius, length, m.rng.randi_range(5, 7))


static func _lean(rng: RandomNumberGenerator, a: float, amount: float) -> Basis:
	return Basis(Vector3(sin(a), 0, -cos(a)), amount) * Basis(Vector3.UP, rng.randf() * TAU)


static func _mesh(m: Masonry) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_TEX_UV] = m.uv
	arr[Mesh.ARRAY_TEX_UV2] = m.uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Adds one big crystal (with a few small ones at its foot) to a TownMesh,
## standing at `at` and pointing along `dir`. Material key "crystal_<palette>"
## (BeyondMats resolves it to material(palette)), or `key` if given.
static func into_town_mesh(tm: TownMesh, at: Vector3, dir: Vector3, radius: float, length: float, palette: String, seed_value: int, key := "") -> void:
	var m := Masonry.new(seed_value)
	var rng := m.rng
	m.crystal(Transform3D(_lean(rng, 0.0, 0.0), Vector3(0, -length * 0.1, 0)), radius, length, rng.randi_range(5, 7))
	for k in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		var h := length * rng.randf_range(0.12, 0.35)
		m.crystal(Transform3D(_lean(rng, a, rng.randf_range(0.4, 1.0)), Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.7, 1.2) + Vector3(0, -h * 0.1, 0)), h * rng.randf_range(0.14, 0.22), h, rng.randi_range(5, 7))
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
