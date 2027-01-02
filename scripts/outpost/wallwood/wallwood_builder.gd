class_name WallwoodBuilder
extends RefCounted
## The Wallwood: the forest between the ring road and the Wall that hides the
## 16 shaft mouths. Built in code (called from OutpostBuilder._build_forest).
##
## It changes as you walk north: at the ring road it is a friendly broadleaf
## wood (oaks, pale aspens, ferns, flowers in the light); deeper in, dark
## pines take over; in the last stretch before the Wall the trees are dead and
## black, the undergrowth is moss and glowing fungus, and the light goes cold.
## Every trail has lanterns, edge stones and a cairn where it meets the Wall.
##
## Trees are procedural (curved trunks, branches, clustered canopies), a few
## variants per species, drawn with one MultiMesh per variant. Trunks collide.

const OutpostRock := preload("res://scripts/outpost/outpost_rock.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const P := preload("res://scripts/wall/wall_props.gd")

var half_width := 270.0
var near_z := -196.0       ## forest edge (south)
var wall_z := -300.0       ## the Wall's face
var paths: Array = []      ## PackedVector2Array (x, z) per trail
var clear_paths: Array = [] ## more polylines kept clear of trees (forks, gate forecourts)
var _all_paths: Array = []
var rng := RandomNumberGenerator.new()

var _heath := RandomNumberGenerator.new()
var _chips := RandomNumberGenerator.new()
var _root: Node3D
var _species := {}          # name -> Array of variant meshes
const PlantField := preload("res://scripts/plants/plant_field.gd")
const PLANTS := {"oak": ["oak", "spreading"], "aspen": ["aspen"], "pine": ["spruce", "fir"], "dead": ["dead", "mossy"]}
var _field: PlantField
var _placed := {}           # mesh -> {xf: Array[Transform3D], col: Array[Color]}
var _colliders: Node3D
var _strips := {}
var _mats := {}


func build(parent: Node3D, p_paths: Array, seed_value: int) -> Node3D:
	paths = p_paths
	_all_paths = paths + clear_paths
	rng.seed = seed_value * 13 + 7
	_heath.seed = seed_value + 61
	_chips.seed = seed_value + 83
	_root = Node3D.new()
	_root.name = "Wallwood"
	parent.add_child(_root)
	_colliders = Node3D.new()
	_colliders.name = "TreeColliders"
	_root.add_child(_colliders)
	_field = PlantField.new()
	_field.name = "Plants"
	_field.toon = true
	_field.litter = true
	_field.tree_range = 700.0
	_field.low_range = 110.0
	_field.ground = func(x: float, z: float) -> float: return Rise.north(x, z)
	_root.add_child(_field)
	await _place_trees()
	await _place_undergrowth()
	await _dress_heath()
	await _place_trail_details()
	await _flush()
	await _field.finish()
	return _root


# ---------------------------------------------------------------- materials

func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"bark":
			m = ArtStyle.toon(Color(0.36, 0.26, 0.18), {"paint_strength": 0.22, "paint_scale": 1.4})
		"bark_pale":
			m = ArtStyle.toon(Color(0.78, 0.75, 0.68), {"paint_strength": 0.25, "paint_scale": 2.5})
		"bark_dead":
			m = ArtStyle.toon(Color(0.17, 0.15, 0.16), {"paint_strength": 0.2, "paint_scale": 1.2,
				"shadow_tint": Color(0.25, 0.25, 0.42), "rim_strength": 0.1, "rim_color": Color(0.7, 0.75, 0.95)})
		"leaf":
			m = ArtStyle.foliage(Color.WHITE, Color(1.3, 1.25, 1.0), {"use_vertex_color": true, "canopy_center": Vector3(0, 7.0, 0), "tip_height": 10.0, "sphere_normals": 0.6})
		"leaf_aspen":
			m = ArtStyle.foliage(Color.WHITE, Color(1.3, 1.25, 1.0), {"use_vertex_color": true, "canopy_center": Vector3(0, 9.0, 0), "tip_height": 13.0, "sphere_normals": 0.55})
		"needles":
			m = ArtStyle.foliage(Color.WHITE, Color(1.15, 1.2, 1.05), {"use_vertex_color": true, "canopy_center": Vector3(0, 7.0, 0), "tip_height": 14.0, "sphere_normals": 0.35, "wind_strength": 0.06})
		"fern":
			m = ArtStyle.foliage(Color.WHITE, Color(1.25, 1.25, 1.0), {"use_vertex_color": true, "canopy_center": Vector3(0, -0.5, 0), "tip_height": 1.0, "sphere_normals": 0.5, "wind_strength": 0.25})
		"bush":
			m = ArtStyle.foliage(Color.WHITE, Color(1.25, 1.2, 1.0), {"use_vertex_color": true, "canopy_center": Vector3(0, 0.6, 0), "tip_height": 2.0, "sphere_normals": 0.7})
		"flower":
			m = ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "rim_strength": 0.3})
	_mats[key] = m
	return m


# ---------------------------------------------------------------- placing

func _near_path(p: Vector2, clearance: float) -> bool:
	if Rockfall.beside(p.x) > 0.0 and p.y < Rockfall.face(p.x) + clearance + 1.0:      # under the great columns round the fissure
		return true
	if p.y < -300.0 + 92.0 - 0.012 * p.x * p.x and clearance > 0.8:      # nor before the maw: its lowest splinters stand in sight
		return true
	for path in _all_paths:
		var pts: PackedVector2Array = path
		if absf(p.x - pts[0].x) > 25.0:
			continue
		for i in pts.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			if c.distance_to(p) < clearance:
				return true
	return false


func _depth(z: float) -> float:
	return clampf((near_z - z) / (near_z - wall_z), 0.0, 1.0)


func _put(mesh: Mesh, xf: Transform3D, col: Color = Color.WHITE) -> void:
	if not _placed.has(mesh):
		_placed[mesh] = {"xf": [], "col": []}
	_placed[mesh].xf.append(xf)
	_placed[mesh].col.append(col)


func _pick_species(t: float) -> String:
	var r := rng.randf()
	if t < 0.3:
		return "oak" if r < 0.55 else ("aspen" if r < 0.78 else "pine")
	if t < 0.72:
		return "pine" if r < 0.5 else ("oak" if r < 0.85 else ("aspen" if r < 0.95 else "dead"))
	return "pine" if r < 0.45 else ("dead" if r < 0.82 else "oak")


func _place_trees() -> void:
	var trunk_shape := CylinderShape3D.new()
	trunk_shape.radius = 0.55
	trunk_shape.height = 6.0
	var step := 5.0
	var z := near_z - 1.0
	var count := 0
	while z > wall_z + 3.0:
		await Pace.rest("wallwood: trees")
		var x := -half_width + 6.0
		while x < half_width - 6.0:
			var p := Vector2(x + rng.randf_range(-2.2, 2.2), z + rng.randf_range(-2.2, 2.2))
			x += step * rng.randf_range(0.85, 1.2)
			var t := _depth(p.y)
			# carries on from wood_edge.gd, denser all the way to the Wall, with a few glades
			var edge := clampf(0.32 + 0.68 * t / 0.8 + 0.2 * sin(p.x * 0.083 + p.y * 0.05) * sin(p.x * 0.029 + 2.0), 0.15, 1.0)
			var glade := sin(p.x * 0.031) * sin(p.y * 0.057 + 1.3)
			if rng.randf() > edge or glade > 0.82:
				continue
			if _near_path(p, 3.6):
				continue
			var sp := _pick_species(t)
			var names: Array = PLANTS[sp]
			var s := rng.randf_range(0.8, 1.3) * lerpf(0.85, 1.25, sqrt(t))
			# the heath up to the fissure: the wood draws back from it, lower and thinner towards its edge
			var open := Rise.heath(p.x, p.y)
			if open > 0.0:
				if _heath.randf() < open * 1.25:
					continue
				s *= lerpf(1.0, 0.45, open)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s)
			# Foliage tint: fresh and warm at the road, dark and cold by the Wall.
			var col := Color.WHITE
			match sp:
				"oak":
					col = Color(0.42, 0.62, 0.26).lerp(Color(0.24, 0.36, 0.22), t)
					if rng.randf() < 0.12 and t < 0.4:
						col = Color(0.78, 0.55, 0.22)   # an early-autumn tree now and then
				"aspen":
					col = Color(0.62, 0.72, 0.3).lerp(Color(0.5, 0.58, 0.3), t)
				"pine":
					col = Color(0.2, 0.4, 0.26).lerp(Color(0.12, 0.24, 0.2), t)
			col = col.lightened(rng.randf_range(-0.08, 0.1))
			if sp == "dead":
				col = Color(0.16, 0.14, 0.15)
			_field.add(names[rng.randi() % names.size()], Transform3D(b, Vector3(p.x, 0, p.y)), _gloom(col, p).darkened(0.15))
			_solid(trunk_shape, p.x, Vector3(p.x, 3.0, p.y))
			count += 1
		z -= step
	print_verbose("Wallwood: %d trees" % count)


## Something to bump into, kept in bodies of 40 m of the wood each.
## Toward the great maw every leaf is duller and darker, as the grass is (tp_sombre in turf_paint).
static func _gloom(c: Color, p: Vector2) -> Color:
	var k := smoothstep(-172.0, -226.0, p.y) * (1.0 - smoothstep(150.0, 420.0, absf(p.x)))
	var g := c.r * 0.3 + c.g * 0.6 + c.b * 0.1
	return c.lerp(c.lerp(Color(g * 0.88, g, g * 0.92), 0.5) * 0.6, k)


func _solid(shape: Shape3D, x: float, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	var strip := int(floor(x / 40.0))
	if not _strips.has(strip):
		var body := StaticBody3D.new()
		body.name = "Strip%d" % (strip + 10)
		_colliders.add_child(body)
		_strips[strip] = body
	(_strips[strip] as StaticBody3D).add_child(cs)


func _place_undergrowth() -> void:
	var rocks: Array[ArrayMesh] = []
	for k in 5:
		rocks.append(OutpostRock.great([1, 3, 5, 7, 2][k]))
	await Pace.rest("wallwood: rock mesh")
	var shroom := _mushroom_mesh(true)
	var shroom_red := _mushroom_mesh(false)
	var flowers := _flower_meshes()
	for k in 24:
		rng.randf()      # (dice a flower mesh used to take: without them everything in the wood would stand elsewhere)
	var log_mesh := _log_mesh()
	var z := near_z
	while z > wall_z + 2.0:
		await Pace.rest("wallwood: undergrowth")
		var x := -half_width + 4.0
		while x < half_width - 4.0:
			var p := Vector2(x + rng.randf_range(-1.5, 1.5), z + rng.randf_range(-1.5, 1.5))
			x += rng.randf_range(1.8, 3.2)
			var t := _depth(p.y)
			if rng.randf() > lerpf(0.24, 1.0, smoothstep(0.0, 0.7, t)) or _near_path(p, 2.2):
				continue
			var r := rng.randf()
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			var pos := Vector3(p.x, 0, p.y)
			var lie := Basis(Vector3.RIGHT, Rise.lean(p.y))      # logs and rocks lie along the hill
			var open := Rise.heath(p.x, p.y)
			if r >= 0.44 and r < 0.6025 and open > 0.2 and _heath.randf() < open * 3.0:
				continue      # (boulders, toadstools and logs belong to the wood: the heath has its own, _dress_heath)
			if r < 0.44 and _heath.randf() < open * 1.1:
				continue      # (nor a fern here and a fern there: they stand in drifts)
			if r < 0.34:
				var c := Color(0.42, 0.6, 0.26).lerp(Color(0.22, 0.38, 0.24), t).lightened(rng.randf_range(-0.1, 0.1))
				_field.add("fern", Transform3D(b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.4)), pos), _gloom(c, p))
			elif r < 0.44:
				var c := Color(0.36, 0.52, 0.24).lerp(Color(0.2, 0.32, 0.22), t)
				var low := lerpf(1.0, 0.6, open)
				_field.add("flower_shrub" if rng.randf() < 0.25 * (1.0 - t) else "shrub", Transform3D(b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.6) * low), pos), _gloom(c, p))
			elif r < 0.475:
				var big := rng.randf_range(0.5, 2.2)
				var rock := rocks[rng.randi() % 5]
				var at := Transform3D(lie * b * Basis.from_scale(Vector3(1.0, 0.72, 0.85) * big), pos + Vector3(0, big * 0.18, 0))
				at.origin.y = big * 0.02
				_put(rock, at)
				_crumbs(p, big)
				if big > 0.75:
					_solid(OutpostRock.hull(rock, at.basis), p.x, at.origin)
			elif r < 0.53 and t > 0.55:
				# Glowing fungus in the dark near the Wall.
				var c := Color(0.3, 0.95, 0.85) if rng.randf() < 0.7 else Color(0.7, 0.45, 1.0)
				_put(shroom, Transform3D(b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.5)), pos), c)
			elif r < 0.56 and t < 0.5:
				_put(shroom_red, Transform3D(b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 1.1)), pos), Color(1, 1, 1))
			elif r < 0.62 and t < 0.35:
				# a glade keeps to one kind, with a stranger now and then; seedlings stand round the first
				var own := rng.randi() % 4
				var kind := (absi(floori(p.x / 13.0 + 0.4 * sin(p.y * 0.3)) * 5 + floori(p.y / 11.0) * 3) + (own if own == 3 else 0)) % flowers.size()
				for k in 2 + own:
					var o := Vector3(cos(k * 2.4 + p.x), 0, sin(k * 2.4 + p.x)) * 0.38 * sqrt(k)
					var s := (1.35 - 0.16 * k) * (0.9 + 0.25 * sin(p.y * 7.0 + k))
					_put(flowers[kind], Transform3D(b.rotated(Vector3.UP, k * 1.9).scaled(Vector3.ONE * s), pos + o), Color.WHITE.darkened(0.05 * k))
			elif r < 0.6025:
				_put(log_mesh, Transform3D(lie * b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.4)), pos))
		z -= rng.randf_range(1.8, 3.2)


## The open heath: rock breaking through the turf in a few places, all of it leaning one way, with heather, fern
## and small stones about it; bushes and flowers in drifts; and what has fallen from the Wall along its foot.
func _dress_heath() -> void:
	var shapes: Dictionary = await Rockfall.shapes()      # the Wall's own stone
	var rocks: Array[ArrayMesh] = []
	for k in 5:
		rocks.append(shapes.great[1 + 2 * k] if k < 4 else shapes.great[0])
	var flowers := _flower_meshes()
	var crops: Array[Vector2] = []
	for tries in 260:
		var p := Vector2(_heath.randf_range(-46.0, 46.0), _heath.randf_range(-284.0, -201.0))
		if crops.size() >= 15 or absf(p.x) < 5.0 or Rise.heath(p.x, p.y) < 0.12 or _near_path(p, 5.5) or crops.any(func(q: Vector2) -> bool: return q.distance_to(p) < 12.0):
			continue
		crops.append(p)
		await Pace.rest("wallwood: heath")
		var great := _heath.randf_range(0.55, 1.0) * lerpf(0.7, 1.15, smoothstep(5.0, 26.0, absf(p.x)))
		var along := 0.5 + 0.35 * sin(p.x * 0.05)      # the ledge runs this way everywhere, more or less
		var run := Vector2.from_angle(along)
		for k in _heath.randi_range(4, 7):      # one great back of stone, and what has split from it on either hand
			var far := 0.0 if k == 0 else (1.0 if k % 2 else -1.0) * _heath.randf_range(0.5, 1.7)
			var q := p + run * far * great * 1.7 + run.orthogonal() * (0.0 if k == 0 else _heath.randf_range(-1.3, 1.3)) * great
			var big := great * (_heath.randf_range(1.7, 2.3) if k == 0 else _heath.randf_range(0.45, 1.35))
			_rock(rocks[_heath.randi() % 5], q, Basis(Vector3.UP, -along + _heath.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _heath.randf_range(-0.34, -0.1)) * Basis.from_scale(Vector3(_heath.randf_range(1.1, 1.5), _heath.randf_range(0.6, 0.95), 0.9) * big), big * _heath.randf_range(-0.28, -0.08))
		for k in _heath.randi_range(6, 11):      # small stones, more of them down the hill
			var q := p + Vector2(_heath.randfn(0.0, 2.4), _heath.randfn(1.6, 2.2)) * great
			_rock(rocks[_heath.randi() % 5], q, Basis(Vector3.UP, _heath.randf() * TAU) * Basis.from_scale(Vector3(1.0, 0.65, 0.85) * _heath.randf_range(0.12, 0.4)), 0.0)
		for k in _heath.randi_range(7, 12):
			var q := p + Vector2.from_angle(_heath.randf() * TAU) * _heath.randf_range(1.0, 3.8) * great
			_low(["fern", "heather", "heather", "shrub"][_heath.randi() % 4], q, _heath.randf_range(0.45, 0.95))
	# drifts, thick in the middle and frayed at the edge, with open turf between: heather, bracken, thorn, flowers
	for k in 58:
		var c := Vector2(_heath.randf_range(-46.0, 46.0), _heath.randf_range(-288.0, -198.0))
		if Rise.heath(c.x, c.y) < 0.1:
			continue
		await Pace.rest("wallwood: heath")
		var wide := _heath.randf_range(1.6, 4.2)
		var turn := _heath.randf() * PI
		var sort := k % 4
		for i in int(wide * (13.0 if sort == 0 else 8.0)):
			var o := Vector2(_heath.randfn(0.0, 1.0), _heath.randfn(0.0, 0.5))
			if i % 4 == 0:
				o *= _heath.randf_range(1.3, 2.6)      # stragglers
			var q := c + o.rotated(turn) * wide
			var s := lerpf(1.25, 0.4, minf(o.length() * 0.45, 1.0)) * _heath.randf_range(0.65, 1.2)
			if _near_path(q, 1.9):
				continue
			match sort:
				0, 1:
					_low("heather" if i % 6 else ["shrub", "fern"][i % 2], q, s * 0.85)
				2:
					_low("fern" if i % 13 else "flower_shrub", q, s)
				3:
					var kind: int = [5, 4, 0, 5, 1, 3][(k / 4) % 6]
					for n in 2:
						var p := q + Vector2(_heath.randfn(0.0, 0.5), _heath.randfn(0.0, 0.5))
						_put(flowers[kind], Transform3D(Basis(Vector3.UP, _heath.randf() * TAU) * Basis.from_scale(Vector3.ONE * s * 1.05), Vector3(p.x, 0, p.y)), Color.WHITE.darkened(_heath.randf() * 0.15))
	# stones that came down long ago, all over it, deep in the grass
	var at := Vector2.ZERO
	var reach := 1.0
	for k in 230:
		if k % 10 == 0:      # in trains, each from a bigger one, with clear turf between
			at = Vector2(_heath.randf_range(-46.0, 46.0), _heath.randf_range(-290.0, -200.0))
			reach = _heath.randf_range(1.0, 3.2)
		var q := at + Vector2(_heath.randfn(0.0, 0.7), absf(_heath.randfn(0.0, 1.5))) * reach
		if Rise.heath(q.x, q.y) > 0.15 and not _near_path(q, 2.2):
			_rock(rocks[k % 5], q, Basis(Vector3.UP, _heath.randf() * TAU) * Basis.from_scale(Vector3(1.0, 0.6, 0.85) * (_heath.randf_range(0.7, 1.2) if k % 10 == 0 else 0.45 * pow(_heath.randf(), 2.0)) + Vector3.ONE * 0.1), -0.04)
	# (what lies along the Wall's foot: Rockfall, laid by OutpostBuilder)


## A rock well down in the turf.
func _rock(mesh: Mesh, p: Vector2, b: Basis, up: float) -> void:
	var at := Transform3D(b, Vector3(p.x, up, p.y))
	if b.get_scale().x < 0.42:      # a small one: the same stone with fewer sides
		var small: Array = Rockfall.known().small
		_put(small[int(absf(p.x * 7.0)) % small.size()], at.scaled_local(Vector3.ONE * 4.0))
		return
	_put(mesh, at)
	if b.get_scale().x > 0.8:
		_solid(OutpostRock.hull(mesh, b), p.x, at.origin)
	_crumbs(p, b.get_scale().x)


## What has split off a rock and lies round its foot, most of it downhill; the turf wears thin there (LitterMap).
func _crumbs(p: Vector2, big: float) -> void:
	LitterMap.stone(Vector3(p.x, 0, p.y), big * 0.95)
	for k in int(4.0 + 7.0 * big):
		var a := _chips.randf() * TAU
		var far := big * _chips.randf_range(0.75, 1.15) + absf(_chips.randfn(0.0, 0.35))
		var q := p + Vector2(cos(a), sin(a) + 0.25) * far
		if _near_path(q, 1.5):
			continue
		var s := lerpf(0.10, 0.95, pow(_chips.randf(), 2.6)) * minf(1.0, 0.55 + 0.4 * big)
		_put(OutpostRock.small(_chips.randi()), Transform3D(Basis(Vector3.UP, _chips.randf() * TAU) * Basis(Vector3.RIGHT, _chips.randfn(0.0, 0.3)) * Basis.from_scale(Vector3(1.15, 0.8, 1.0) * s), Vector3(q.x, -0.03 * s, q.y)))


func _low(kind: String, p: Vector2, s: float) -> void:
	if _near_path(p, 2.3):
		return
	var c := (Color(0.36, 0.50, 0.24) if kind != "heather" else Color(0.44, 0.44, 0.28)).lightened(_heath.randf_range(-0.1, 0.12))
	_field.add(kind, Transform3D(Basis(Vector3.UP, _heath.randf() * TAU) * Basis.from_scale(Vector3(1.0, 0.85, 1.0) * s), Vector3(p.x, 0, p.y)), c)


## A lumpy low-poly blob added to `st` (mushroom caps, petals).
func _puff(st: SurfaceTool, c: Vector3, r: Vector3, lumps: float = 0.22) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ph := rng.randf() * 10.0
	var out := PackedVector3Array()
	out.resize(vs.size())
	for i in vs.size():
		var d := vs[i]
		var k := 1.0 + (sin(d.x * 3.1 + ph) * sin(d.y * 2.7 + ph * 1.3) * sin(d.z * 3.3 + ph * 0.7)) * lumps * 2.0
		# flatter underside, like a real canopy
		var under := 0.75 if d.y < 0.0 else 1.0
		out[i] = c + Vector3(d.x * r.x, d.y * r.y * under, d.z * r.z) * k
	for i in range(0, ids.size(), 3):
		for j in [0, 2, 1]:
			var v := out[ids[i + j]]
			st.set_normal((v - c).normalized())
			st.add_vertex(v)


func _mushroom_mesh(glow: bool) -> ArrayMesh:
	var tm := TownMesh.new()
	for k in rng.randi_range(4, 6):
		var o := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		TownProps.mushroom(tm, o, rng.randf_range(0.12, 0.38), rng, glow)
	return _take_mesh(tm)


## What a TownMesh holds as one mesh, for the MultiMeshes here.
func _take_mesh(tm: TownMesh) -> ArrayMesh:
	var holder := Node3D.new()
	var mi := tm.commit(holder, "Model")
	var m := mi.mesh as ArrayMesh
	holder.free()
	return m


## Flowers that like a light wood: foxglove, bluebell, wood anemone, campion, cow parsley, primrose.
func _flower_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for f: Array in [["spire", Color(0.78, 0.36, 0.66)], ["bells", Color(0.50, 0.48, 0.95)], ["carpet", Color(0.90, 0.90, 0.88)],
			["globe", Color(0.90, 0.42, 0.58)], ["umbel", Color(0.88, 0.88, 0.80)], ["meadow", Color(0.96, 0.88, 0.45)]]:
		out.append(preload("res://scripts/plants/herbs.gd").dyed(f[0], 1, f[1], _mat("flower")))
	return out


func _log_mesh() -> ArrayMesh:
	var pts := P.bezier(Vector3(-2.2, 0.3, 0), Vector3(0, 0.45, 0.3), Vector3(2.4, 0.28, -0.1), 14)
	var m := P.tubes_mesh([[pts, P.taper(pts.size(), 0.38, 0.3)]], "", 18)
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://art/shaders/fallen_log.gdshader")
	m.surface_set_material(0, lm)
	return m


# ---------------------------------------------------------------- trails

## Lanterns on posts along every trail, stones lining the edges, and a cairn
## with a lantern where the trail reaches the Wall.
func _place_trail_details() -> void:
	# Three saplings, so no two neighbours along a trail are the same.
	var lamps: Array[ArrayMesh] = []
	var hangs: Array[Vector3] = []
	var lamp_rng := RandomNumberGenerator.new()
	for k in 3:
		lamp_rng.seed = 40 + k
		var tm := TownMesh.new()
		hangs.append(TownProps.trail_lamp(tm, lamp_rng))
		lamps.append(_take_mesh(tm))
		await Pace.rest("wallwood: lamp model")
	var lamp_i := 0
	var stone: ArrayMesh = (await Rockfall.shapes()).great[7]
	for ti in paths.size():
		await Pace.rest("wallwood: trail details")
		var pts: PackedVector2Array = paths[ti]
		# Walk the trail, dropping things at intervals.
		var dist := 0.0
		var next_lamp := 10.0
		var next_stone := 0.0
		var side := 1.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			var dir := (b - a) / maxf(seg, 0.001)
			var nrm := Vector2(-dir.y, dir.x)
			var s := 0.0
			while s < seg:
				var p := a + dir * s
				var t := _depth(p.y)
				if dist + s >= next_stone and p.y < near_z - 6.0 and p.y > wall_z + 14.0:
					next_stone = dist + s + rng.randf_range(1.6, 3.0)
					for sd: float in [-1.0, 1.0]:
						if rng.randf() < 0.55:
							var q := p + nrm * sd * rng.randf_range(2.0, 2.6)
							var own := absf(sin(p.x * 3.1 + p.y * 1.7 + sd))      # few alike, and gaps between
							_put(stone, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(0.36, 0.24, 0.31) * rng.randf_range(0.6, 1.3) * lerpf(0.35, 1.7, own * own)), Vector3(q.x, 0.0, q.y) + Vector3(nrm.x, 0, nrm.y) * sd * own * 0.9))
				if dist + s >= next_lamp and p.y < near_z - 8.0 and p.y > wall_z + 16.0:
					next_lamp = dist + s + 21.0
					side = -side
					var q := p + nrm * side * 2.8
					var yaw := atan2(-nrm.x * side, -nrm.y * side)
					var xf := Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), Vector3(q.x, 0, q.y))
					lamp_i += 1
					_put(lamps[lamp_i % 3], xf)
					var hang := xf * hangs[lamp_i % 3]
					# Real light only on some lamps, warmer near the road,
					# fewer and dimmer near the Wall.
					if rng.randf() < lerpf(0.5, 0.25, t):
						var l := OmniLight3D.new()
						l.position = hang + Vector3(0, -0.2, 0)
						l.light_color = Color(1.0, 0.7, 0.4)
						l.light_energy = lerpf(1.4, 0.8, t)
						l.omni_range = 9.0
						l.shadow_enabled = false
						_root.add_child(l)
				s += 1.0
			dist += seg
		# (The shaft gate has its own braziers and forecourt: no cairn here.)


## One MultiMesh per kind and square of the wood, so the sun's shadow and the
## camera only take the squares they see. Small things are not drawn from far off
## and cast no shadow.
const SQUARE := 45.0

func _flush() -> void:
	var i := 0
	for mesh: Mesh in _placed:
		var d: Dictionary = _placed[mesh]
		var squares := {}
		for k in (d.xf as Array).size():
			var o: Vector3 = (d.xf[k] as Transform3D).origin
			var key := Vector2i(floori(o.x / SQUARE), floori(o.z / SQUARE))
			if not squares.has(key):
				squares[key] = []
			squares[key].append(k)
		var size := mesh.get_aabb().size
		var tall := maxf(size.y, maxf(size.x, size.z))
		for key: Vector2i in squares:
			await Pace.rest("wallwood: set")
			var list: Array = squares[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			var rock := mesh.surface_get_material(0) == OutpostRock.loose()
			var half := size.x * 0.4
			mm.use_custom_data = rock
			mm.mesh = mesh
			mm.instance_count = list.size()
			for k in list.size():
				mm.set_instance_transform(k, d.xf[list[k]])
				mm.set_instance_color(k, d.col[list[k]])
				if rock:
					var o: Vector3 = (d.xf[list[k]] as Transform3D).origin
					mm.set_instance_custom_data(k, OutpostRock.seat(o.y, Rise.slope(o.x, o.z), half * (d.xf[list[k]] as Transform3D).basis.x.length()))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Set%02d_%d_%d" % [i, key.x, key.y]
			mmi.multimesh = mm
			mmi.visibility_range_end = 80.0 if tall < 0.7 else (150.0 if tall < 2.6 else 240.0)
			if tall < 0.7:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(mmi)
		i += 1
