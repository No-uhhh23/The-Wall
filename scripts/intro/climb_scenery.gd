class_name ClimbScenery
extends RefCounted
## Everything around the intro climb that is not the trail itself: boulders
## and outcrops on the cliff, pines and bushes clinging to the shelves, grass
## and wildflowers along the path, two waterfalls, the Warden (a colossal
## hooded statue carved into the cliff beside the bottom camp), prayer flags
## on the hairpins, birds wheeling below and clouds drifting under your feet.
##
## Built once by ClimbTrail.build() into the trail node. Nothing here has
## collision except the Warden's plinth; it is all out of reach of the path.

const Carving := preload("res://scripts/polish/carving.gd")
const ROCK_SHADER := preload("res://scenes/intro/materials/climb_rock.gdshader")
const FLAG_SHADER := preload("res://scenes/intro/materials/climb_flag.gdshader")
const FALLS_SHADER := preload("res://art/shaders/rim_fall.gdshader")
const Clouds := preload("res://scripts/beyond/rim/rim_clouds.gd")
const PlantField := preload("res://scripts/plants/plant_field.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const TimberBag := preload("res://scripts/intro/timber_bag.gd")

static var _rock_mat: ShaderMaterial
static var _rock_plain: ShaderMaterial

var t: ClimbTrail
var root: Node3D
var rng := RandomNumberGenerator.new()


## A material that draws from the photographs of the land (terrain_common).
static func land_material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
	m.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.set_shader_parameter("band_softness", 0.45)      # the photographs' relief would break a hard band into flecks
	m.set_shader_parameter("half_tone", 0.2)
	return m


static func rock_material(vertex_colors := true) -> ShaderMaterial:
	if vertex_colors:
		if _rock_mat == null:
			_rock_mat = land_material(ROCK_SHADER)
		return _rock_mat
	if _rock_plain == null:
		_rock_plain = land_material(ROCK_SHADER)
		_rock_plain.set_shader_parameter("use_vertex_color", false)
	return _rock_plain


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func build(trail: ClimbTrail) -> void:
	t = trail
	rng.seed = t.rock_seed + 77
	root = Node3D.new()
	root.name = "Scenery"
	t.add_child(root)
	await _boulders()
	await Pace.rest("climb: boulders")
	await _lip()
	await Pace.rest("climb: lip")
	_roots()
	await Pace.rest("climb: roots")
	await _cliff_plants()
	await Pace.rest("climb: cliff plants")
	await _path_greenery()
	await Pace.rest("climb: greenery")
	_waterfall(t.falls_x, t.falls_top + 0.6, 2.6)
	await Pace.rest("climb: falls")
	_waterfall(t.town_falls_x, -11.0, 5.5)   # above that: stream_lip.gd
	await Pace.rest("climb: falls")
	_warden()
	await Pace.rest("climb: warden")
	_prayer_flags()
	await Pace.rest("climb: flags")
	_birds()
	_clouds()
	await Pace.rest("climb: flags, birds, clouds")


# ------------------------------------------------------------------ helpers

func _face_point(x: float, y: float) -> Vector3:
	return Vector3(x, y, t.cliff_z + t._rock_d(x, y))


func _face_normal(x: float, y: float) -> Vector3:
	var e := 1.2
	var l := _face_point(x - e, y)
	var r := _face_point(x + e, y)
	var d := _face_point(x, y - e)
	var u := _face_point(x, y + e)
	return (u - d).cross(r - l).normalized() * -1.0


## A clear spot on the cliff (not on or right over the trail).
func _clear(x: float, y: float) -> bool:
	return t._trail_near(x, y) < 0.05 and absf(x - t.statue_x) > 16.0 and absf(x - t.falls_x) > 8.0 and absf(x - t.town_falls_x) > 8.0


func _commit(st: SurfaceTool, mat: Material, name: String, shadows := true) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


func _multimesh(mesh: Mesh, xforms: Array, mat: Material, name: String, colors: Array = [], shadows := true) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


## Lumpy low-poly rock or puff, unit size, into st.
func _blob(st: SurfaceTool, c: Vector3, r: Vector3, lumps: float, seg := 9, rings := 6, flat_under := 1.0) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = seg
	sm.rings = rings
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ph := rng.randf() * 10.0
	var out := PackedVector3Array()
	out.resize(vs.size())
	for i in vs.size():
		var d := vs[i]
		var k := 1.0 + (sin(d.x * 3.1 + ph) * sin(d.y * 2.7 + ph * 1.3) * sin(d.z * 3.3 + ph * 0.7)) * lumps * 2.0
		k += (fposmod(sin(float(i) * 12.9898 + ph) * 43758.5, 1.0) - 0.5) * lumps * 0.5
		var under := flat_under if d.y < 0.0 else 1.0
		out[i] = c + Vector3(d.x * r.x, d.y * r.y * under, d.z * r.z) * k
	for i in range(0, ids.size(), 3):
		for j in [0, 2, 1]:
			st.add_vertex(out[ids[i + j]])


# ------------------------------------------------------------------ rocks

## A block fallen from the cliff: broken off along a few planes, its edges worn
## round, about `size` from the middle outward.
static func broken_rock(s: int, size: Vector3) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919
	var bag = preload("res://scripts/wall/wall_relics.gd").Bag.new(s)
	var cuts: Array[Plane] = []
	for k in 9:
		var n := Vector3(r.randfn(), r.randfn() * 0.8, r.randfn()).normalized()
		cuts.append(Plane(n, r.randf_range(0.62, 0.95)))
	var form := func(d: Vector3) -> float:
		# a soft minimum over the cuts keeps the arrises from being knife edges
		var sum := exp(-9.0 * 1.12)
		for c in cuts:
			var along := d.dot(c.normal)
			if along > 0.05:
				sum += exp(-9.0 * c.d / along)
		var k := -log(sum) / 9.0
		return k * (1.0 + bag.noise.get_noise_3dv(d * 1.7) * 0.16 + bag.noise.get_noise_3dv(d * 5.0) * 0.05)
	var paint := func(_d: Vector3) -> Color:
		return Color(0.1, 0.5, 0.0)
	bag.lump(Vector3.ZERO, Basis.from_scale(size), form, paint, 26, 18)
	return bag.commit(true)


## Blocks that have come to rest: only where the face steps back far enough to hold one, their
## foot well inside it. And beds of harder stone that stand out of the face, long and level.
func _boulders() -> void:
	var mat := rock_material(false)
	var blocks: Array = []
	for v in 5:
		blocks.append(BeyondRocks.boulder(300 + v, BeyondRocks.Cut.SPLIT, mat))
		await Pace.rest("climb: boulders")
	var beds: Array = []
	for v in 3:
		beds.append(BeyondRocks.outcrop(320 + v, mat))
		await Pace.rest("climb: boulders")
	var xf: Array = [[], [], [], [], []]
	var bed_xf: Array = [[], [], []]
	var placed := 0
	var laid := 0
	for tries in 5000:
		if placed >= 90 and laid >= 70:
			break
		if tries % 100 == 0:
			await Pace.rest("climb: boulders")
		# Denser around the trail, where the player looks most.
		var x := rng.randf_range(-260.0, 260.0) if rng.randf() < 0.45 else rng.randf_range(t._x_lo - 70.0, t._x_hi + 70.0)
		var y := rng.randf_range(t._y0 - 62.0, t.arrival.y - 5.0)
		if not _clear(x, y):
			continue
		var n := _face_normal(x, y)
		var s := rng.randf_range(0.7, 2.6) * (1.7 if rng.randf() < 0.12 else 1.0)
		# none may break through the turf up in the town, or sit in its falls
		if y + s * 1.6 > t.arrival.y - 1.0 or absf(x - t.town_falls_x) < 8.0 + s * 1.5:
			continue
		if not (_clear(x - s * 1.8, y) and _clear(x + s * 1.8, y) and _clear(x, y + s * 1.3) and _clear(x, y - s * 1.5)):
			continue   # none leaning into the road
		var p := _face_point(x, y)
		if n.y > 0.42 and placed < 90:
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.9, 1.4), s * rng.randf_range(0.7, 1.0), s))
			xf[placed % 5].append(Transform3D(b, p + Vector3(0, -s * 0.12, -s * 0.35)))
			placed += 1
		elif n.y < 0.30 and laid < 70:
			var b := Basis(Vector3.UP, atan2(n.x, n.z)).scaled(Vector3(s * rng.randf_range(1.6, 3.2), s * 0.55, s * 0.8))
			bed_xf[laid % 3].append(Transform3D(b, p - n * s * 0.45))
			laid += 1
	for v in 5:
		_multimesh(blocks[v], xf[v], mat, "Boulders%d" % v)
	for v in 3:
		_multimesh(beds[v], bed_xf[v], mat, "Beds%d" % v)


## Turf hangs over the top of the cliff in torn mats, with stones let go here and there:
## without it the whole face ends in a ruler line.
func _lip() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ragged := FastNoiseLite.new()
	ragged.seed = 31
	ragged.frequency = 0.11
	var step := 0.55
	var x := -t.rock_half_span + 4.0
	var last: Array = []
	var stones: Array = [[], [], []]
	while x < t.rock_half_span - 4.0:
		x += step
		var way_in := absf(x - t.top_point.x) < 4.5 or absf(x - t.town_falls_x) < 7.0
		var hang := 0.25 + 2.3 * pow(clampf(ragged.get_noise_1d(x) * 0.9 + 0.42, 0.0, 1.0), 2.0) + 0.5 * absf(ragged.get_noise_1d(x * 9.0 + 300.0))
		var row: Array = []
		if not way_in:
			var top := t.arrival.y + 0.10 + 0.22 * ragged.get_noise_1d(x * 4.0 + 90.0)
			for q: Vector2 in [Vector2(-0.9, 0.0), Vector2(0.0, 0.10), Vector2(0.32, -0.06), Vector2(0.38, -0.35), Vector2(0.22, -1.0)]:
				var y := top + q.y * (hang if q.y < 0.0 else 1.0)
				row.append(Vector3(x, y, t.cliff_z + maxf(t._rock_d(x, minf(y, t.arrival.y)), 0.0) + q.x))
		if not last.is_empty() and not row.is_empty():
			for k in 4:
				for v: Vector3 in [last[k], row[k], last[k + 1], row[k], row[k + 1], last[k + 1]]:
					st.set_color(Color(0.3 + 0.12 * k, 0.5, 0))
					st.add_vertex(v)
		last = row
		if fmod(absf(x), 60.0) < step:
			await Pace.rest("climb: lip")
		if not way_in and rng.randf() < 0.085:
			var s := rng.randf_range(0.35, 1.5)
			var y := t.arrival.y - s * rng.randf_range(0.1, 1.2)
			stones[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.3, s * 0.7, s)), Vector3(x, y - 0.2, t.cliff_z + t._rock_d(x, y) - s * 0.25)))
	# Knuckles of harder rock that the edge has worn back from, in threes and fours, outside the town's wall.
	x = -t.rock_half_span + 14.0
	while x < t.rock_half_span - 14.0:
		x += rng.randf_range(9.0, 34.0)
		for k in rng.randi_range(2, 5):
			var q := x + rng.randfn(0.0, 3.5)
			if absf(q - t.top_point.x) < 11.0 or absf(q - t.town_falls_x) < 13.0:
				continue
			var s := rng.randf_range(0.9, 2.5) / (1.0 + 0.3 * k)
			var y := t.arrival.y - s * rng.randf_range(0.15, 0.5)
			stones[k % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.3, s * rng.randf_range(0.9, 1.5), s * 0.9)), Vector3(q, y - 0.3, t.cliff_z + maxf(t._rock_d(q, y - 1.0), 0.0) + 0.35)))
	st.index()
	var turf := rock_material(false).duplicate() as ShaderMaterial
	turf.set_shader_parameter("turf_mat", 1.0)
	_commit(st, turf, "Turf")
	for v in 3:
		_multimesh(BeyondRocks.boulder(340 + v, BeyondRocks.Cut.SPLIT, rock_material(false)), stones[v], rock_material(false), "LipStones%d" % v)


# ------------------------------------------------------------------ plants

## Roots that have found their way through a ledge and hang in the air under it, in tangles,
## with a crumb of earth or a stone still held.
func _roots() -> void:
	var bag := TimberBag.new()
	bag.rng.seed = 91
	for i in t.legs:
		for part: Array in t.ledges[i]:
			var s: float = part[0] + rng.randf_range(0.3, 1.5)
			while s < part[1]:
				var here := Vector3(t.lane_x(i, s), t.lane_y(i, s), t.cliff_z + t.lane_outer_d(i, s))
				var from := here + t._rim_mid(here) + Vector3(0, -0.1, -0.12)
				for k in rng.randi_range(3, 8):
					var a := from + Vector3(rng.randfn(0.0, 0.35), rng.randf_range(-0.25, 0.1), rng.randf_range(-0.3, 0.05))
					var long := rng.randf_range(0.35, 1.0) * (2.2 if rng.randf() < 0.25 else 1.0)
					var pts := PackedVector3Array([a + Vector3(0, 0.1, -0.35)])
					var out := rng.randf_range(0.03, 0.22)
					for q in 6:
						var f := (q + 1) / 6.0
						pts.append(a + Vector3(sin(f * 5.0 + k) * 0.09 * f + rng.randfn(0.0, 0.025), -long * f * f, out * sqrt(f) + rng.randfn(0.0, 0.02)))
					bag.sway = 0.0
					bag.tube(pts, rng.randf_range(0.012, 0.03), 0.004, 4, Color(0.20, 0.145, 0.095, 0.8), 0.1)
				s += rng.randf_range(0.8, 4.5)
	bag.commit(root, "Roots", 70.0)



func _cone(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(b + d0 * rb)
		st.add_vertex(b + d1 * rb)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(b + d1 * rb)
		st.add_vertex(a + d1 * ra)


## Mountain pines on the shelves, bent the way the wind has always blown; juniper and heather
## in drifts round them, never a spread.
func _cliff_plants() -> void:
	var field := PlantField.new()
	field.name = "CliffPlants"
	field.toon = true
	field.low_range = 150.0
	root.add_child(field)
	var trees := 0
	var low := 0
	for tries in 9000:
		if trees >= 44 and low >= 260:
			break
		if tries % 100 == 0:
			await Pace.rest("climb: cliff plants")
		var x := rng.randf_range(-265.0, 265.0) if rng.randf() < 0.5 else rng.randf_range(t._x_lo - 80.0, t._x_hi + 80.0)
		var y := rng.randf_range(t._y0 - 55.0, t.arrival.y - 6.0)
		if not _clear(x, y) or _face_normal(x, y).y < 0.3:
			continue
		var p := _face_point(x, y) + Vector3(0, -0.25, -0.4)
		if trees < 44 and _clear(x, y + 4.0) and _clear(x, y + 9.0) and _clear(x - 3.0, y + 3.0) and _clear(x + 3.0, y + 3.0):
			field.add("pine" if rng.randf() < 0.75 else "dead", _windswept(p, rng.randf_range(0.34, 0.72)), Color(0.22, 0.33, 0.20).lerp(Color(0.33, 0.39, 0.20), rng.randf()))
			trees += 1
		var heather := rng.randf() < 0.4
		for k in rng.randi_range(2, 6):
			var q := Vector2(x + rng.randfn(0.0, 1.8), y + rng.randfn(0.0, 0.5))
			if not _clear(q.x, q.y) or _face_normal(q.x, q.y).y < 0.25:
				continue
			var s := rng.randf_range(0.3, 0.85)
			field.add("flower_shrub" if heather else "shrub", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _face_point(q.x, q.y) + Vector3(0, -0.12, -0.2)),
				Color(0.30, 0.34, 0.20) if heather else Color(0.24, 0.33, 0.17).lerp(Color(0.42, 0.40, 0.19), rng.randf()))
			low += 1
	# A few on the far side of the Warden, clear of the view from the camp.
	var d0: float = t._legs[0]["dir"]
	# And along the very edge, out over the drop.
	for k in 26:
		var x := rng.randf_range(-262.0, 262.0)
		if absf(x - t.top_point.x) < 13.0 or absf(x - t.town_falls_x) < 13.0:
			continue
		var tree := rng.randf() < 0.45
		field.add("pine" if tree else "shrub", _windswept(Vector3(x, t.arrival.y - (1.6 if tree else 0.7), t.cliff_z + maxf(t._rock_d(x, t.arrival.y - 1.5), 0.0) - 0.1), rng.randf_range(0.28, 0.5) if tree else rng.randf_range(0.5, 1.0)), Color(0.24, 0.34, 0.2))
	for k in 3:
		var x := t.statue_x - d0 * (19.0 + k * 3.4)
		var y: float = t._y0 - 3.0 - k * 1.5
		field.add("pine", _windswept(Vector3(x, y, t.cliff_z + t._rock_d(x, y) - 0.4), rng.randf_range(0.5, 0.75)), Color(0.24, 0.34, 0.2))
	# One old tree hangs on beside the way up on two of the legs, where you look at it.
	for i: int in [1, 4]:
		var s: float = t.leg_length - 1.5
		var at := t.road(i, s)
		at.z = t.cliff_z + t.lane_inner_d(i, s) + 0.2
		field.add("dead" if i == 4 else "pine", _windswept(at, 0.42), Color(0.27, 0.36, 0.2))
	_ferns(field)
	field.finish()


func _windswept(p: Vector3, s: float) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = Basis(Vector3.BACK, rng.randf_range(-0.34, -0.10)) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.22)) * b
	return Transform3D(b.scaled(Vector3(s * 1.15, s, s * 1.15)), p)


## Where water never lets the rock dry: round the spring's mouth and beside its falls.
func _ferns(field: Node3D) -> void:
	for k in 46:
		var side := -1.0 if k % 2 else 1.0
		var y := t.falls_top + (rng.randf_range(-1.0, 6.5) if k < 18 else -rng.randf_range(2.0, 60.0))
		var x := t.falls_x + side * (rng.randf_range(2.6, 5.2) if k < 18 else rng.randf_range(4.0, 7.5))
		if t._trail_near(x, y) > 0.05:
			continue
		var s := rng.randf_range(0.35, 0.8)
		field.add("fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), _face_point(x, y) + Vector3(0, -0.1, -0.1)), Color(0.22, 0.34, 0.14))


## One tussock: some thirty thin blades, last year's dead ones among them, all leaning a little downwind.
func _tuft_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 30:
		var a := TAU * k / 30.0 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0, sin(a))
		var dead := rng.randf() < 0.3
		var h := rng.randf_range(0.16, 0.44) * (0.8 if dead else 1.0)
		var reach := rng.randf_range(0.06, 0.24) * (1.7 if dead else 1.0)
		var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.0045, 0.0085)
		var base := out * rng.randf_range(0.0, 0.09)
		var knee := base + out * reach * 0.35 + Vector3(0.02, h * 0.62, 0)
		var tip := base + out * reach + Vector3(0.07, h * (0.55 if dead else rng.randf_range(0.8, 1.0)), 0)
		st.set_color(Color(1.35, 1.12, 0.72) if dead else Color(1, 1, 1) * rng.randf_range(0.75, 1.1))
		for v: Vector3 in [base - side, knee - side * 0.8, base + side, base + side, knee - side * 0.8, knee + side * 0.8, knee - side * 0.8, tip, knee + side * 0.8]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Tussocks and small alpine flowers in drifts: at the foot of the rock, round the posts, out on the
## shelves. Bare trodden stretches between them.
func _path_greenery() -> void:
	var tufts: Array = []
	var tuft_col: Array = []
	var herbs := Herbs.new()
	var clump := FastNoiseLite.new()
	clump.seed = 77
	clump.frequency = 0.16
	var green := func() -> Color: return Color(0.24, 0.31, 0.12).lerp(Color(0.45, 0.42, 0.20), rng.randf())
	var petals := [Color(0.90, 0.88, 0.80), Color(0.86, 0.68, 0.24), Color(0.52, 0.40, 0.72), Color(0.40, 0.48, 0.80)]
	for i in t.legs:
		await Pace.rest("climb: greenery leg")
		var s := 0.5
		while s < t.leg_length:
			s += rng.randf_range(0.10, 0.22)
			if (i > 0 and s < 12.0) or not t.crossing_at(i, s).is_empty() or not t.crossing_at(i, s - 0.5).is_empty() or not t.crossing_at(i, s + 0.5).is_empty():
				continue
			var thick := clump.get_noise_2d(s, i * 40.0) + 0.12
			if rng.randf() > thick * 3.2:
				continue
			var outer := clump.get_noise_2d(s * 1.7, i * 40.0 + 500.0) > 0.12
			var z: float = t.lane_outer_d(i, s) - rng.randf_range(0.05, 0.42) if outer else t.lane_inner_d(i, s) + absf(rng.randfn(0.0, 0.34)) + 0.12
			var at := Vector3(t.lane_x(i, s), t.lane_y(i, s) - 0.02, t.cliff_z + z)
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * rng.randf_range(0.45, 1.05)), at))
			tuft_col.append(green.call())
			if rng.randf() < 0.10:
				var kind: String = ["bells", "daisy", "spikes", "meadow"][(i + int(s / 14.0)) % 4]
				var tint: Color = petals[(i + int(s / 9.0)) % petals.size()]
				for k in rng.randi_range(1, 3):
					herbs.add(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.35, 0.6)), at + Vector3(rng.randfn(0, 0.2), 0, rng.randfn(0, 0.12))), tint)
	# Shelves on the cliff, and the brink of the town.
	for tries in 7000:
		if tries % 100 == 0:
			await Pace.rest("climb: shelf greenery")
		var x := rng.randf_range(t._x_lo - 90.0, t._x_hi + 90.0) if rng.randf() < 0.7 else rng.randf_range(-260.0, 260.0)
		var y := rng.randf_range(t._y0 - 40.0, t.arrival.y - 4.0)
		if t._trail_near(x, y) > 0.05 or _face_normal(x, y).y < 0.45:
			continue
		for k in 5:
			var q := Vector3(x + rng.randfn(0.0, 0.8), y, 0)
			q.z = t.cliff_z + t._rock_d(q.x, q.y) - 0.1
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * rng.randf_range(0.9, 2.0)), q))
			tuft_col.append(green.call())
	var x := -t.rock_half_span + 6.0
	while x < t.rock_half_span - 6.0:
		x += rng.randf_range(0.2, 0.9) * (3.0 if clump.get_noise_1d(x * 1.5) < -0.05 else 1.0)
		if absf(x - t.top_point.x) > 4.5 and absf(x - t.town_falls_x) > 7.0:
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.7)), Vector3(x, t.arrival.y + 0.05, t.cliff_z + maxf(t._rock_d(x, t.arrival.y), 0.0) + rng.randf_range(-0.5, 0.25))))
			tuft_col.append(green.call())
	var grass := ArtStyle.foliage(Color(0.7, 0.72, 0.66), Color(1.15, 1.1, 0.9), {"use_vertex_color": true, "tip_height": 0.4, "canopy_center": Vector3(0, -2.0, 0), "sphere_normals": 0.6, "wind_strength": 0.14})
	_multimesh(_tuft_mesh(), tufts, grass, "Grass", tuft_col, false)
	herbs.commit(root)


# ---------------------------------------------------------------- water

## Water off the cliff at x from y_top down, followed as it would really go (as rim_falls.gd does for
## the great ones): out from the lip, free where the face hangs back, breaking white on every shelf,
## spray where it breaks. `w` metres wide at the lip. It never comes through a bridge: at each
## crossing it stays behind the road.
const TICK := 0.055
const STRIPS := 13

func _waterfall(x: float, y_top: float, w: float) -> void:
	var y_bot: float = t._y0 - 66.0
	var front := func(y: float) -> float:      # how far out it may come here
		var most := INF
		for i in t.legs:
			var s: float = (x - t._legs[i]["x0"]) * t._legs[i]["dir"]
			if s > 0.0 and s < t.leg_length:
				var way := t.road(i, s)
				most = minf(most, way.z - 2.3 + maxf(0.0, absf(y - way.y + 1.0) - 3.5) * 0.45)
		return most
	var pull := FastNoiseLite.new()
	pull.seed = int(x) + 5
	pull.frequency = 0.3
	var spots: Array[PackedFloat32Array] = []
	for layer in 2:
		var strips: Array = []
		for c in STRIPS:
			var u := (float(c) / (STRIPS - 1) - 0.5) * 2.0
			var p := Vector3(x + u * w * 0.5, y_top, 0.0)
			p.z = t.cliff_z + t._rock_d(p.x, p.y) + 0.15
			var v := Vector3(u * 0.35, -0.6, 2.2 + 1.0 * pull.get_noise_1d(c * 2.0) + 0.6 * cos(u * PI * 0.5) + layer * 0.5)
			var air := 0.0
			var foam := 0.3
			var strip: Array = []
			for k in 260:
				strip.append([p + Vector3(0, 0, 0.35 * layer), k * TICK, air, foam, smoothstep(0.0, 3.0, float(k)) * smoothstep(y_bot, y_bot + 22.0, p.y)])
				if p.y < y_bot:
					break
				v.y -= 9.8 * TICK
				v *= 0.985                  # it is thin: the air holds it to some twenty metres a second
				p += v * TICK
				var wall := t.cliff_z + t._rock_d(p.x, p.y) + 0.25
				air = minf(air + TICK / 2.4, 1.0)
				foam = move_toward(foam, 0.15, 0.01)
				if p.z < wall:
					var hard := clampf((wall - p.z) / TICK / 9.0, 0.0, 1.0)
					if hard > 0.35 and layer == 0 and c % 4 == 0:
						spots.append(PackedFloat32Array([p.x, p.y, wall + 0.8, 0, 0, 0, 0, hard]))
					p.z = wall
					v.z = maxf(v.z, 0.0) + hard * 1.8 + 0.5
					v.y *= 1.0 - 0.45 * hard
					v.x += pull.get_noise_2d(p.x, p.y) * 1.6 * hard
					foam = maxf(foam, hard)
					air = maxf(air - 0.25 * hard, 0.2)
				p.z = minf(p.z, maxf(front.call(p.y), t.cliff_z + t.vista_d(p.x, p.y) + 0.4))
			strips.append(strip)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in STRIPS:
			for q: Array in strips[c]:
				var inside: float = minf(c, STRIPS - 1 - c) / 3.0
				st.set_color(Color(q[2], q[3], clampf(inside, 0.0, 1.0), q[4]))
				st.set_uv(Vector2(float(c) / (STRIPS - 1) * w * 4.0, float(q[1]) * 1.3))      # its strands are finer than a river's
				st.set_normal(Vector3(0.0, 0.25, 0.97))
				st.add_vertex(q[0])
		var at := 0
		for c in STRIPS - 1:
			var n0: int = strips[c].size()
			for k in mini(n0, strips[c + 1].size()) - 1:
				var a := at + k
				var b := at + n0 + k
				for i: int in [a, b, a + 1, b, b + 1, a + 1]:
					st.add_index(i)
			at += n0
		var mat := ShaderMaterial.new()
		mat.shader = FALLS_SHADER
		mat.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		mat.set_shader_parameter("veil", float(layer))
		mat.render_priority = layer
		var mi := MeshInstance3D.new()
		mi.name = ["Falls", "FallsVeil"][layer]
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# Spray where it breaks, hardest first.
	spots.sort_custom(func(a: PackedFloat32Array, b: PackedFloat32Array) -> bool: return a[7] > b[7])
	spots.resize(mini(spots.size(), 22))
	for k in spots.size():
		var size := rng.randf_range(3.5, 7.5) * (0.6 + 0.6 * spots[k][7])
		spots[k] = PackedFloat32Array([spots[k][0], spots[k][1], spots[k][2], size, size * 0.9, k % 4, rng.randf(), 0.34 * spots[k][7]])
	if not spots.is_empty():
		var m := Clouds.puff_material()
		m.set_shader_parameter("life", 5.0)
		m.set_shader_parameter("wind", Vector3(2.4, -1.5, 2.8))
		m.set_shader_parameter("near", Vector2(2.0, 7.0))
		m.set_shader_parameter("soft", 1.6)
		m.set_shader_parameter("bow", 0.05)
		var mi := Clouds.puffs(spots, m, 6.0)
		mi.name = "Spray"
		mi.visibility_range_end = 260.0
		root.add_child(mi)


# --------------------------------------------------------------- the Warden

## A colossal cloaked keeper of the road, carved out of the cliff itself: hood,
## old bearded face looking down at whoever comes up, both hands on a great
## sword. Sculpted in tools/sculpt/monuments.py (warden, warden_head,
## warden_arch; one unit = WARDEN_SIZE metres), wears the cliff's own bands.
## The climb starts at its feet and the switchbacks rise past its face.
const WARDEN_SIZE := 10.0
const WARDEN_HEAD := Vector3(0, 3.76, 0.0)

func _warden() -> void:
	# He has turned a little towards the camp, where people come up the road.
	var at := Node3D.new()
	at.name = "TheWarden"
	at.position = Vector3(t.statue_x, t.statue_base, t.cliff_z + t.NICHE_FOOT)   # the plinth's foot
	root.add_child(at)
	at.rotation.y = 0.22 * t._legs[0]["dir"]
	var o := Vector3.ZERO
	var mat := rock_material(true).duplicate() as ShaderMaterial
	mat.set_shader_parameter("color_is_openness", true)
	mat.set_shader_parameter("streaks", 0.8)
	mat.set_shader_parameter("moss_amount", 0.7)
	for piece: Array in [["warden", Vector3.ZERO, 1.0], ["warden_head", WARDEN_HEAD, 0.41], ["warden_arch", Vector3.ZERO, 1.0]]:
		var mi := MeshInstance3D.new()
		mi.name = (piece[0] as String).to_pascal_case()
		mi.mesh = load("res://models/beyond/%s.res" % piece[0])
		mi.material_override = mat
		# sculpts look along -Z; the Warden looks out over the drop, +Z
		mi.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * WARDEN_SIZE * piece[2]), o + piece[1] * WARDEN_SIZE)
		at.add_child(mi)
		if piece[0] == "warden_arch":
			mi.rotation.y = PI - at.rotation.y
	# Braziers burning on the plinth's front corners.
	for sgn in [-1.0, 1.0]:
		var bp := o + Vector3(sgn * 10.2, 2.7, 7.6)
		var bst := SurfaceTool.new()
		bst.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cone(bst, bp, bp + Vector3(0, 1.4, 0), 0.35, 0.25, 8)
		_cone(bst, bp + Vector3(0, 1.36, 0), bp + Vector3(0, 1.4, 0), 0.2, 0.5, 10)
		_cone(bst, bp + Vector3(0, 1.4, 0), bp + Vector3(0, 2.1, 0), 0.5, 1.0, 10)
		_cone(bst, bp + Vector3(0, 2.1, 0), bp + Vector3(0, 2.0, 0), 1.0, 0.0, 10)
		_commit(bst, ArtStyle.toon(Color(0.22, 0.2, 0.2), {"specular_strength": 0.5}), "Brazier").reparent(at, false)
		var fire := SurfaceTool.new()
		fire.begin(Mesh.PRIMITIVE_TRIANGLES)
		_blob(fire, bp + Vector3(0, 2.4, 0), Vector3(0.7, 0.9, 0.7), 0.15, 8, 5)
		_commit(fire, ArtStyle.glow(Color(1.0, 0.55, 0.2), 6.0), "BrazierFire", false).reparent(at, false)
		at.add_child(TownFx.motes(bp + Vector3(0, 3.2, 0), 0.8, Color(1.0, 0.6, 0.25), 24))
		var fl := OmniLight3D.new()
		fl.position = bp + Vector3(0, 3.0, 0.5)
		fl.light_color = Color(1.0, 0.6, 0.3)
		fl.light_energy = 2.2
		fl.omni_range = 16.0
		at.add_child(fl)
	var plinth := StaticBody3D.new()
	plinth.name = "WardenPlinth"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(24, 7, 15)
	cs.shape = bs
	cs.position = o + Vector3(0, -0.7, 1.7)
	plinth.add_child(cs)
	at.add_child(plinth)
	Carving.board(at, Transform3D(Basis(Vector3.RIGHT, -0.12), o + Vector3(0, 0.3, 9.0)), Vector3(6.4, 1.5, 0.4),
		"The Warden\nwho kept the road before the outpost", false, "slab", "stone_dark", 120.0)


func _box(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var p := [c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	for f in [[4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6], [0, 4, 7, 3], [7, 6, 2, 3], [0, 1, 5, 4]]:
		_q(st, p[f[0]], p[f[1]], p[f[2]], p[f[3]])


## Quad a-b-c-d counter-clockwise seen from outside.
func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)


# ---------------------------------------------------------------- flags

## Cloths for the people who went up, tied where each bend turns: hand's-breadth squares at uneven
## distances on a hemp cord, no two dyed alike.
func _prayer_flags() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [Color(0.30, 0.055, 0.045), Color(0.42, 0.25, 0.06), Color(0.07, 0.14, 0.20), Color(0.44, 0.40, 0.31), Color(0.13, 0.19, 0.09), Color(0.20, 0.09, 0.13)]
	var line := TimberBag.new()
	var strings: Array = []
	for i in t.legs - 1:
		var L: Dictionary = t._legs[i]
		var xe: float = L["x0"] + L["dir"] * (t.leg_length + 2.6)
		var y1: float = L["y1"]
		var lamp := Vector3(xe, y1 + 2.5, t.cliff_z + t.face_d(xe, y1) + 0.6)
		var xr: float = xe - L["dir"] * 9.0
		var anchor := Vector3(xr, y1 + 9.0, t.cliff_z + t.face_d(xr, y1 + 9.0) + 0.2)
		strings.append([lamp + Vector3(0, 0.3, 0), anchor])
	# Over the camp at the bottom.
	var d0: float = t._legs[0]["dir"]
	var cx: float = t.start_point.x
	strings.append([Vector3(cx - d0 * 6.0, t._y0 + 5.0, t.cliff_z + t.face_d(cx - d0 * 6.0, t._y0 + 5.0) + 0.2),
		Vector3(cx + d0 * 4.0, t._y0 + 4.2, t.cliff_z + t.face_d(cx + d0 * 4.0, t._y0 + 4.2) + 0.2)])
	for s: Array in strings:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var long := a.distance_to(b)
		var sag := long * 0.10
		var on := func(f: float) -> Vector3: return a.lerp(b, f) + Vector3(0, -sag * 4.0 * f * (1.0 - f), 0)
		line.rope(a, b, sag, 0.014, ClimbCourse.ROPE, 14)
		var m := 0.5
		while m < long - 0.6:
			var wide := rng.randf_range(0.26, 0.42)
			var deep := wide * rng.randf_range(0.95, 1.5)
			var p0: Vector3 = on.call(m / long)
			var p1: Vector3 = on.call((m + wide) / long)
			m += wide + (rng.randf_range(0.02, 0.10) if rng.randf() < 0.8 else rng.randf_range(0.4, 0.9))     # some have blown away
			var c: Color = cols[rng.randi() % cols.size()] * rng.randf_range(0.8, 1.35)
			c.a = rng.randf()
			var tilt := (p1 - p0).normalized() * rng.randf_range(-0.05, 0.05)
			for r in 5:
				for q: Vector2 in [Vector2(0, r), Vector2(1, r), Vector2(1, r + 1), Vector2(0, r), Vector2(1, r + 1), Vector2(0, r + 1)]:
					var v := q.y / 5.0
					st.set_color(c)
					st.set_uv(Vector2(q.x, v))
					st.add_vertex(p0.lerp(p1, q.x) + Vector3(0, -deep * v, 0) + tilt * v)
	var cloth := ShaderMaterial.new()
	cloth.shader = FLAG_SHADER
	cloth.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	_commit(st, cloth, "PrayerFlags").visibility_range_end = 170.0
	line.commit(root, "FlagLines", 120.0)


# ---------------------------------------------------------------- birds

class Flock extends Node3D:
	var speed := 0.12

	func _process(delta: float) -> void:
		rotate_y(speed * delta)


func _birds() -> void:
	var mid := (t._x_lo + t._x_hi) * 0.5
	var mesh: Mesh = load("res://models/beyond/wonder_crow_fly.res")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/wonder_wings.gdshader")
	for f in [[Vector3(mid - 10.0, t._y0 + 34.0, t.cliff_z + 55.0), 30.0, 7, 0.16],
			[Vector3(mid + 70.0, t._y0 - 18.0, t.cliff_z + 120.0), 55.0, 9, -0.09],
			[Vector3(t.falls_x, t.falls_top - 30.0, t.cliff_z + 40.0), 20.0, 5, 0.22],
			[Vector3(mid - 120.0, t._y0 + 70.0, t.cliff_z + 90.0), 40.0, 6, 0.12]]:
		var flock := Flock.new()
		flock.name = "Birds"
		flock.position = f[0]
		flock.speed = f[3]
		flock.rotation.y = rng.randf() * TAU
		root.add_child(flock)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = f[2]
		for k in f[2]:
			var a := rng.randf() * TAU
			var r: float = f[1] * rng.randf_range(0.8, 1.15)
			var pos := Vector3(cos(a) * r, rng.randf_range(-3.0, 3.0), sin(a) * r)
			# Face along the circle (direction of travel for +Y spin is -tangent).
			var fwd := Vector3(-sin(a), 0, cos(a)) * (-1.0 if f[3] > 0.0 else 1.0)
			var b := Basis.looking_at(fwd, Vector3.UP).rotated(fwd, 0.25 * signf(f[3])).scaled(Vector3.ONE * rng.randf_range(1.5, 2.1))
			mm.set_instance_transform(k, Transform3D(b, pos))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flock.add_child(mmi)


# ---------------------------------------------------------------- clouds

## Clouds of the same make as those under the rim of the world: a sea of them below the camp, a few
## strays hanging off the face halfway up.
func _clouds() -> void:
	var mid := (t._x_lo + t._x_hi) * 0.5
	var spots: Array[PackedFloat32Array] = []
	for k in 30:
		var size := rng.randf_range(70.0, 150.0)
		var bank := k / 30.0
		spots.append(PackedFloat32Array([mid + rng.randf_range(-300.0, 300.0), t._y0 - rng.randf_range(38.0, 74.0), t.cliff_z + 45.0 + 190.0 * bank, size, size * rng.randf_range(0.34, 0.5), k % 4, rng.randf(), rng.randf_range(0.6, 0.95)]))
	var m := Clouds.puff_material()
	m.set_shader_parameter("near", Vector2(20.0, 60.0))
	m.set_shader_parameter("soft", 26.0)
	var sea := Clouds.puffs(spots, m, 10.0)
	sea.name = "CloudSea"
	root.add_child(sea)
	spots = []
	for k in 9:
		var x := mid + rng.randf_range(-190.0, 190.0)
		var y: float = rng.randf_range(t._y0 + 4.0, t.arrival.y - 34.0)
		if absf(x - t.statue_x) < 45.0:
			continue
		var size := rng.randf_range(24.0, 44.0)
		spots.append(PackedFloat32Array([x, y, t.cliff_z + t._rock_d(x, y) + rng.randf_range(24.0, 48.0), size, size * 0.4, k % 4, rng.randf(), rng.randf_range(0.25, 0.45)]))
	var w := m.duplicate() as ShaderMaterial
	w.set_shader_parameter("soft", 9.0)
	w.set_shader_parameter("near", Vector2(14.0, 40.0))
	var strays := Clouds.puffs(spots, w, 6.0)
	strays.name = "StrayClouds"
	root.add_child(strays)
