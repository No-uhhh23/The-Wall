extends RefCounted
## The old monuments of the land beyond, sculpted in tools/sculpt/monuments.py:
## the crystal Beacon and the rock it broke out of, the Sunscar Arch, the
## Titan's Ribs and the rings of standing stones. BeyondLandmarks calls these.

const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
const Street := preload("res://scripts/outpost/town/street_art.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const SH_MONUMENT := preload("res://art/shaders/monument.gdshader")
const SH_ICE := preload("res://art/shaders/ice_fall.gdshader")
const LAND := "res://art/materials/terrain_beyond.tres"
const DIR := "res://models/beyond/%s.res"

var root: Node3D
var gen: BeyondWorldGen
var _faces := PackedVector3Array()   # collision of every piece, in root's space
static var _rock: ShaderMaterial
static var _bone: ShaderMaterial
static var _looks := {}


func _init(node: Node3D, world: BeyondWorldGen) -> void:
	root = node
	gen = world


## Height of the ground at a spot in root's space.
func _ground(x: float, z: float) -> float:
	var w := root.global_transform * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - root.global_position.y


static func rock_material() -> ShaderMaterial:
	if _rock == null:
		_rock = NatureMats.rock().duplicate()
		_rock.set_shader_parameter("rock_tile", 6.5)
		_rock.set_shader_parameter("detail_end", 130.0)
	BeyondTerrainTex.apply_to(_rock)
	return _rock


## The same rock for pieces that stand together as one cliff.
static func cliff_material() -> ShaderMaterial:
	if not _looks.has("cliff"):
		var m: ShaderMaterial = rock_material().duplicate()
		m.set_shader_parameter("one_rock", true)
		m.set_shader_parameter("cap_amount", 1.0)
		_looks["cliff"] = m
	BeyondTerrainTex.apply_to(_looks["cliff"])
	return _looks["cliff"]


static func bone_material() -> ShaderMaterial:
	if _bone == null:
		_bone = ShaderMaterial.new()
		_bone.shader = preload("res://art/shaders/old_bone.gdshader")
	return _bone


const ROCK := preload("res://art/cave/rock.webp")
const ROCK_RELIEF := preload("res://art/cave/rock_relief.webp")


static func _look(shader: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## The Colossus: the Badlands' own sandstone, sand drifted into its folds.
static func stone_material(crowned := false) -> ShaderMaterial:
	var k := "king" if crowned else "stone"
	if not _looks.has(k):
		_looks[k] = _look(SH_MONUMENT, {"crown": crowned, "rock": 0.85, "rock_paint": ROCK, "rock_relief": ROCK_RELIEF})
	return _looks[k]


## Forged long ago. `dust` is what the land lays on it: ash at the forge, sand by the Colossus.
static func iron_material(dust := Color(0.22, 0.20, 0.20), heat := 0.0) -> ShaderMaterial:
	var k := "iron%s%.2f" % [dust.to_html(), heat]
	if not _looks.has(k):
		_looks[k] = _look(SH_MONUMENT, {"metal": 1.0, "base": Color(0.27, 0.255, 0.245), "band": Color(0.36, 0.215, 0.135),
			"deep": Color(0.045, 0.035, 0.035), "dust": dust, "dust_amount": 0.45, "buried": 1.2, "heat": heat})
	return _looks[k]


static func ice_material() -> ShaderMaterial:
	if not _looks.has("ice"):
		_looks["ice"] = _look(SH_ICE, {})
	return _looks["ice"]


func _piece(what: String, xf: Transform3D, mat: Material, solid := true) -> void:
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = load(DIR % what)
	mi.transform = xf
	mi.material_override = mat
	root.add_child(mi, true)
	if solid:
		_faces.append_array(xf * (load(DIR % (what + "_shape")) as ConcavePolygonShape3D).get_faces())


## Low heaps of the ground itself, drifted against things. Each is [centre, half sizes].
func heaps(all: Array) -> void:
	if not ResourceLoader.exists(LAND):
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	const RINGS := 7
	const ROUND := 20
	for h: Array in all:
		var at: Vector3 = h[0]
		var size: Vector3 = h[1]
		var first := v.size()
		for j in RINGS + 1:
			var t := float(j) / RINGS
			for i in ROUND:
				var a := TAU * i / ROUND
				var edge := 1.0 + 0.16 * sin(a * 2.0 + at.x) + 0.09 * sin(a * 5.0 + at.z)
				var p := Vector3(cos(a) * size.x * t * edge, 0, sin(a) * size.z * t * edge)
				var up := 0.5 + 0.5 * cos(PI * t)   # bell shaped: it runs out flat into the ground
				p.y = _ground(at.x + p.x, at.z + p.z) + size.y * up - 0.12
				v.append(Vector3(at.x + p.x, p.y, at.z + p.z))
				var slope := size.y * 0.5 * PI * sin(PI * t)
				n.append(Vector3(cos(a) * slope / size.x, 1.0, sin(a) * slope / size.z).normalized())
				c.append(Color(0.2, 0.2, 0.2, 1.0))   # the land shader reads white as snow
		for j in RINGS:
			for i in ROUND:
				var a := first + j * ROUND + i
				var b := first + j * ROUND + (i + 1) % ROUND
				idx.append_array([a, a + ROUND, b, b, a + ROUND, b + ROUND])   # seen from above
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Drifts"
	mi.mesh = m
	mi.material_override = load(LAND)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _finish() -> void:
	if _faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.add_child(cs)
	root.add_child(body)


func beacon() -> void:
	# A crystal about 260 m tall: the one thing you can always see.
	await Pace.rest("monument: beacon")
	_piece("mound", Transform3D(Basis().scaled(Vector3(25, 22, 25)), Vector3(0, 1, 0)), rock_material())
	var m := Masonry.new(71)
	await Pace.on_worker(func() -> void:   # pure geometry: off the main thread
		CrystalCluster._grand(m, Transform3D(Basis(), Vector3(0, 0, 0)), 10.5, 268.0, 7)
		for k in 6:
			var a := TAU * k / 6.0 + m.rng.randf_range(-0.3, 0.3)
			var l := m.rng.randf_range(44.0, 112.0)
			CrystalCluster._grand(m, Transform3D(m._lean(a, m.rng.randf_range(0.10, 0.34)), Vector3(cos(a) * 8.0, -2, sin(a) * 8.0)), l * 0.062, l, m.rng.randi_range(5, 7)),
			"monument: beacon crystal", false, root.get_instance_id())
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/crystal.gdshader")
	mat.set_shader_parameter("glow", 1.05)
	mat.set_shader_parameter("deep", Color(0.09, 0.15, 0.22))
	mat.set_shader_parameter("body", Color(0.40, 0.60, 0.74))
	mat.set_shader_parameter("bright", Color(0.90, 0.94, 0.93))
	mat.set_shader_parameter("inner_scale", 0.11)
	mat.set_shader_parameter("tall", 90.0)
	await Pace.rest("monument: beacon")
	m.commit(root, "Crystal", mat)
	await _beacon_foot()
	var core := CylinderShape3D.new()
	core.radius = 10.0
	core.height = 120.0
	var cs := CollisionShape3D.new()
	cs.shape = core
	cs.position.y = 60.0
	await Pace.rest("monument: beacon")
	_finish()
	root.get_node("Solid").add_child(cs)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 40, 0)
	light.light_color = Color(0.78, 0.88, 0.96)
	light.light_energy = 2.4
	light.omni_range = 120.0
	root.add_child(light)


## Where it came up it broke the ground: slabs heaved out all round, rubble run
## down between them, and young crystals pushing up through the cracks.
func _beacon_foot() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 2207
	for k in 19:
		await Pace.rest("monument: beacon foot")
		var a := TAU * (k + dice.randf_range(-0.3, 0.3)) / 19.0
		var r := dice.randf_range(19.5, 25.0)
		var at := Vector3(cos(a) * r, 0, sin(a) * r)
		at.y = _ground(at.x, at.z) - dice.randf_range(0.5, 1.2)
		var l := dice.randf_range(2.6, 6.0)
		var out := Basis(Vector3.UP, -a) * Basis.from_euler(Vector3(dice.randf_range(-0.3, 0.3), 0, -dice.randf_range(0.2, 0.75)))
		_piece(["stone1", "stone3", "stone4"][k % 3], Transform3D(out.scaled_local(Vector3(l * 2.4, l, l * dice.randf_range(2.2, 3.4))), at), cliff_material())
	# rubble: big pieces against the slabs, small ones rolled furthest
	var rubble := BeyondRocks.Shell.new()
	for k in 120:
		var t := pow(dice.randf(), 1.5)
		var a := dice.randf() * TAU
		var r := lerpf(20.0, 40.0, t)
		var s := lerpf(1.3, 0.22, sqrt(t)) * dice.randf_range(0.5, 1.2)
		var at := Vector3(cos(a) * r, 0, sin(a) * r)
		at.y = _ground(at.x, at.z) + s * 0.1
		BeyondRocks._stone(rubble, dice, 3 if s > 0.8 else 2, dice.randi() % 3 as BeyondRocks.Cut, Transform3D(Basis.from_euler(Vector3(dice.randfn(0, 0.3), dice.randf() * TAU, dice.randfn(0, 0.3))).scaled_local(Vector3(s, s * dice.randf_range(0.5, 0.8), s * dice.randf_range(0.7, 1.0))), at))
		if k % 20 == 0:
			await Pace.rest("monument: beacon foot")
	var made: Array = [null]
	await Pace.on_worker(func() -> void: made[0] = rubble.commit(null, true), "monument: rubble lods", false, root.get_instance_id())
	var mi := MeshInstance3D.new()
	mi.name = "Rubble"
	mi.mesh = made[0]
	mi.material_override = BeyondRocks.material("boulder_bare")
	mi.visibility_range_end = 260.0
	root.add_child(mi)
	# young crystals: a few taller than a house against the big one, shoots further out
	var young := Masonry.new(2208)
	for k in 30:
		await Pace.rest("monument: beacon foot")
		var a := dice.randf() * TAU
		var t := pow(dice.randf(), 1.3)
		var r := lerpf(12.0, 33.0, t)
		var at := Vector3(cos(a) * r, 0, sin(a) * r)
		at.y = _ground(at.x, at.z) + (5.0 * smoothstep(20.0, 12.0, r) - 0.1)
		var h := lerpf(15.0, 1.1, sqrt(t)) * dice.randf_range(0.6, 1.2)
		CrystalCluster.grow(young, Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), dice.randf_range(0.0, 0.45)), at), h, dice.randf())
	var crystals := MeshInstance3D.new()
	crystals.name = "YoungCrystals"
	var lods: Array = [null]
	await Pace.on_worker(func() -> void: lods[0] = CrystalCluster._mesh(young), "monument: young crystal lods", false, root.get_instance_id())
	crystals.mesh = lods[0]
	crystals.material_override = CrystalCluster.material("ice", 0.35)
	root.add_child(crystals)
	# pilgrims walk round it
	var ring := PackedVector2Array()
	for k in 25:
		ring.append(Vector2.from_angle(TAU * k / 24.0) * (35.0 + 1.6 * sin(k * TAU / 8.0)))
	root.set_meta("paths", [[ring, 0.5]])


func arch() -> void:
	await Pace.rest("monument: arch")
	_piece("arch", Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(36, 36, 36)), Vector3.ZERO), rock_material())
	# a lesser arch leaning on its flank, and what fell when the span between them went
	_piece("arch", Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.55) * Basis(Vector3.BACK, 0.10).scaled(Vector3(19, 15, 21)), Vector3(9.0, _ground(9.0, 27.0) - 1.5, 27.0)), rock_material())
	var dice := RandomNumberGenerator.new()
	dice.seed = 901
	for k in 11:
		await Pace.rest("monument: arch rubble")
		var at := Vector3(dice.randfn(3.0, 6.0), 0, 12.0 + dice.randfn(0.0, 7.0))
		var l := dice.randf_range(1.4, 4.2)
		at.y = _ground(at.x, at.z) - l * 0.2
		_piece(["stone1", "stone3", "stone4"][k % 3], Transform3D(Basis.from_euler(Vector3(dice.randf_range(0.9, 1.7), dice.randf() * TAU, dice.randf_range(-0.4, 0.4))).scaled_local(Vector3(l * 2.4, l, l * 2.6)), at), rock_material())
	await Pace.rest("monument: arch")
	_finish()


func ribs() -> void:
	# On its back, half sunk: the spine in the ground, the ribs arching over it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var bone := bone_material()
	for i in 12:
		await Pace.rest("monument: ribs")
		var z := (i - 6) * 9.0
		var size := 1.0 - absf(i - 5.0) / 8.0
		var s := 5.0 + 2.6 * size
		var y := _ground(0, z) - s * 0.10      # the turf has closed over most of the spine
		await Pace.rest("monument: ribs")
		_piece("vertebra", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.12, 0.12))).scaled(Vector3(s, s, 8.0)), Vector3(0, y, z)), bone)
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.06:
				continue
			var r := (26.0 * size + 8.0) * 0.86 * rng.randf_range(0.95, 1.05)
			# the model bows out along -Z; its mirror image makes the left side
			var b := Basis(Vector3.UP, -PI * 0.5).scaled(Vector3(r, r, r))
			b = Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))) * b
			if side < 0.0:
				b = Basis.from_scale(Vector3(-1, 1, 1)) * b
			await Pace.rest("monument: ribs")
			_piece("rib_broken" if rng.randf() < 0.22 else "rib", Transform3D(b, Vector3(side * s * 0.75, y - r * 0.04, z)), bone)
	await Pace.rest("monument: ribs")
	root.set_meta("paths", [[PackedVector2Array([Vector2(0, -37), Vector2(6.5, -30), Vector2(8.0, -14), Vector2(6.0, 4), Vector2(8.5, 22), Vector2(5.0, 42), Vector2(8.0, 58)]), 0.42]])
	_piece("skull", Transform3D(Basis.from_euler(Vector3(-0.05, 0.22, 0.10)).scaled(Vector3(13.5, 13.5, 13.5)), Vector3(0, _ground(0, -70) - 0.6, -70)), bone)
	await Pace.rest("monument: ribs")
	_finish()


## Draws from the landmarks' own dice in the old order, so the isles built after
## it stay where they were.
func circle(dice: RandomNumberGenerator, watchers := false) -> void:
	var count := dice.randi_range(7, 11)
	var r := dice.randf_range(12.0, 18.0)
	var rock := rock_material()
	var tm := TownMesh.new()
	var tops := []
	for i in count:
		await Pace.rest("monument: circle")
		var a := i * TAU / count
		var h := dice.randf_range(5.0, 9.0)
		var at := Vector3(cos(a), 0, sin(a)) * r
		var inward := Basis.looking_at(-at.normalized())
		var kind := "stone%d" % ((i * 3 + count) % 5)
		if dice.randf() < 0.2:
			# this one fell outward, long ago
			var flat := inward * Basis(Vector3.RIGHT, PI * 0.5 - 0.06)
			await Pace.rest("monument: circle")
			_piece(kind, Transform3D(flat.scaled(Vector3.ONE * h), at + Vector3(0, _ground(at.x, at.z) + h * 0.05, 0)), rock)
			continue
		var tilt := Basis.from_euler(Vector3(dice.randf_range(-0.08, 0.08), 0, dice.randf_range(-0.08, 0.08)))
		await Pace.rest("monument: circle")
		_piece(kind, Transform3D((tilt * inward).scaled(Vector3(h * 1.15, h, h * 1.15)), at + Vector3(0, _ground(at.x, at.z), 0)), rock)
		var up := (tilt * inward).y
		var face_at := at + Vector3(0, _ground(at.x, at.z), 0) + up * h * 0.80 - at.normalized() * h * 0.10
		if watchers:      # each has a face, worn nearly smooth, eyes shut, turned to the middle
			tm.push(Transform3D(tilt * Basis.looking_at(at.normalized()), face_at))
			Carved.face(tm, h * 0.135, 0.35 + 0.5 * absf(sin(i * 2.7)), 400 + i, 0.55)      # (big as a cart, but rain has had the fine lines)
			tm.pop()
		else:
			tops.append([a, at + Vector3(0, _ground(at.x, at.z), 0) + up * h * 0.72 - at.normalized() * h * 0.12])
	# the Old Circle is still kept: ropes of straw and rag from stone to stone, one long since down
	for i in tops.size() - 1:
		if tops[i + 1][0] - tops[i][0] > TAU / count * 1.3 or i == 2:
			continue
		Street.string_over(tm, tops[i][1], tops[i + 1][1], 1 + i * 3, 1.5)
	# offerings on the table
	var gift := _ground(0, 0) + 1.55
	for k in 6:
		tm.lathe(Vector3(-0.9 + k * 0.42, gift, -0.5 - 0.3 * sin(k * 2.0)), [Vector2(0.07, 0), Vector2(0.06, 0.04), Vector2(0.05, 0.1 + 0.05 * (k % 3)), Vector2(0, 0.1 + 0.05 * (k % 3))], 7, "wax")
	BeyondMats.commit(tm, root, "Kept")
	# a ring trodden inside the stones, a way out to the trail, a bare patch by the table
	var ring := PackedVector2Array()
	for k in 17:
		ring.append(Vector2.from_angle(TAU * k / 16.0) * r * 0.66)
	root.set_meta("paths", [[ring, 0.62], [PackedVector2Array([Vector2(0, -r * 0.66), Vector2(0.8, -r - 1.0), Vector2(0, -22.0)]), 0.55],
		[PackedVector2Array([Vector2(-r * 0.6, 1.0), Vector2(-2.6, 1.6), Vector2(2.4, 2.2)]), 0.5]])
	# the table in the middle, on two low stones
	var g := _ground(0, 0)
	await Pace.rest("monument: circle")
	_piece("stone3", Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(8.0, 4.6, 5.0)), Vector3(0.8, g + 1.15, -1.8)), rock)
	for k in 2:
		await Pace.rest("monument: circle")
		await Pace.rest("monument: circle")
		_piece("stone4", Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(6.5, 0.85, 3.5)), Vector3(0.1 + k * 0.1, g, -1.1 + k * 2.1)), rock)
	await Pace.rest("monument: circle")
	_finish()
