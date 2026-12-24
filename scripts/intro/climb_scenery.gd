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

const ROCK_SHADER := preload("res://scenes/intro/materials/climb_rock.gdshader")
const TURF_SHADER := preload("res://scenes/intro/materials/climb_turf.gdshader")
const FLAG_SHADER := preload("res://scenes/intro/materials/climb_flag.gdshader")
const FALLS_SHADER := preload("res://art/shaders/rim_fall.gdshader")
const Clouds := preload("res://scripts/beyond/rim/rim_clouds.gd")
const PlantField := preload("res://scripts/plants/plant_field.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const TimberBag := preload("res://scripts/intro/timber_bag.gd")

static var _rock_mat: ShaderMaterial
static var _rock_plain: ShaderMaterial
static var _falls := Vector3(9000, 9000, 0)      # the wet places: x of the spring's falls, x of the town's, y of the spring


## Before any of the rock is made: where its water comes down.
static func wet(spring: Vector2, town_x: float) -> void:
	_falls = Vector3(spring.x, town_x, spring.y)
	for m: ShaderMaterial in [_rock_mat, _rock_plain]:
		if m:
			m.set_shader_parameter("falls", _falls)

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
	m.set_shader_parameter("falls", _falls)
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
	await _ledge_beds()
	await _lip()
	await Pace.rest("climb: lip")
	_roots()
	await Pace.rest("climb: roots")
	await _cliff_plants()
	await Pace.rest("climb: cliff plants")
	await _path_greenery()
	await Pace.rest("climb: greenery")
	await _waterfall(t.falls_x, t.falls_top + 0.6, 6.0, true)
	_spring_sill()
	await Pace.rest("climb: falls")
	await _waterfall(t.town_falls_x, -11.0, 9.0)   # above that: stream_lip.gd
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


func _multimesh(mesh: Mesh, xforms: Array, mat: Material, name: String, colors: Array = [], shadows := true, far := 0.0) -> void:
	scatter(root, mesh, xforms, mat, name, colors, shadows, far)


## Many of one thing, in pieces of `CELL` metres: only the pieces in the picture are drawn, and each
## takes the coarser version of the mesh that fits its own distance.
const CELL := 110.0

static func scatter(under: Node3D, mesh: Mesh, xforms: Array, mat: Material, name: String, colors: Array = [], shadows := true, far := 0.0) -> void:
	var cells := {}
	for i in xforms.size():
		var p: Vector3 = xforms[i].origin
		var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL)) if xforms.size() > 12 and far == 0.0 else Vector2i.ZERO
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	for key: Vector2i in cells:
		var which: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.mesh = mesh
		mm.instance_count = which.size()
		for k in which.size():
			mm.set_instance_transform(k, xforms[which[k]])
			if mm.use_colors:
				mm.set_instance_color(k, colors[which[k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = name if cells.size() == 1 else "%s_%d_%d" % [name, key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_end = far
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under.add_child(mmi)


## Lumpy low-poly rock or puff, unit size, into st.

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


## One bed of split sandstone, half its size from the middle outward, its top at y 0 and its foot at
## y -1: broken round in plan, with a softer layer worn back in the middle. 192 triangles.
## `plain`: the same stone with a third of the faces, for far off and for shadows.
func _bed_mesh(seed_value: int, plain := false) -> ArrayMesh:
	const N := 12
	const ROWS := [[0.0, 0.92], [-0.10, 1.0], [-0.42, 0.97], [-0.47, 0.84], [-0.60, 0.88], [-0.66, 0.95], [-0.90, 0.80], [-1.0, 0.60]]
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var far := PackedFloat32Array()
	for k in N:
		far.append(r.randf_range(0.72, 1.0) * (0.8 if r.randf() < 0.2 else 1.0))
	var rows: Array = []
	for row: Array in ROWS:
		var ring := PackedVector3Array()
		for k in N:
			var a := TAU * (k + 0.5) / N
			var square := pow(pow(absf(cos(a)), 4.0) + pow(absf(sin(a)), 4.0), -0.25)
			var out: float = square * far[k] * row[1] + r.randf_range(-0.035, 0.035)
			ring.append(Vector3(cos(a) * out, row[0] + r.randf_range(-0.03, 0.03) * float(row[0] < 0.0), sin(a) * out))
		rows.append(ring)
	if plain:
		rows = [rows[0], rows[2], rows[5], rows[7]]
	var by := 2 if plain else 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for k in range(0, N, by):
		var q := (k + by) % N
		var mid := TAU * (k + 0.5 + 0.5 * by) / N
		var out := Vector3(cos(mid), 0, sin(mid))
		for j in rows.size() - 1:
			t._quad(st, rows[j][k], rows[j][q], rows[j + 1][q], rows[j + 1][k], out)
		t._tri(st, Vector3.ZERO, rows[0][k], rows[0][q], Vector3.UP)
		t._tri(st, Vector3(0, -1, 0), rows[-1][k], rows[-1][q], Vector3.DOWN)
	st.generate_normals()
	return st.commit()


## The road runs on beds of stone that have come away unevenly: seen from below, a ledge is a stair of
## broken layers going back into the dark, and the shoulder under it sticks out bed by bed.
func _ledge_beds() -> void:
	var beds: Array = []
	var plain: Array = []
	for v in 5:
		beds.append(_bed_mesh(900 + v))
		plain.append(_bed_mesh(900 + v, true))
	var mat := rock_material(false)
	for i in t.legs:
		var L: Dictionary = t._legs[i]
		var d: float = L["dir"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_plain := SurfaceTool.new()
		st_plain.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(at: Vector3, size: Vector3, turn: float) -> void:
			var b := Basis(Vector3.UP, turn + rng.randfn(0.0, 0.16)).rotated(Vector3.RIGHT, rng.randfn(0.0, 0.05)).rotated(Vector3.BACK, rng.randfn(0.0, 0.05))
			var v := rng.randi() % 5
			var xf := Transform3D(b * Basis.from_scale(size), at)
			st.append_from(beds[v], 0, xf)
			st_plain.append_from(plain[v], 0, xf)
		# room under the road at (leg i, s) before somebody on the leg below would knock his head
		var room := func(s: float) -> float:
			if i == 0 or s < 0.0 or s > t.leg_length:
				return 99.0
			return t.lane_y(i, s) - t.lane_y(i - 1, t.leg_length - s) - 3.4
		for q in t.ledges[i].size():
			if q == 0 and i > 0:
				continue
			var part: Array = t.ledges[i][q]
			var s: float = part[0] + 0.5
			while s < part[1] - 0.3:
				var x := t.lane_x(i, s)
				var y := t.lane_y(i, s)
				var out := t.lane_outer_d(i, s)
				var inn := t.lane_inner_d(i, s)
				var free: float = room.call(s)
				var low := 0.40 + rng.randf_range(0.0, 0.2)
				var k := 0
				while low < 2.7 and low + 0.6 < free and out - 0.62 * k - 1.0 > inn:
					var h := rng.randf_range(0.32, 0.62)
					put.call(Vector3(x + rng.randfn(0.0, 0.3), y - low, t.cliff_z + out - 0.72 - 0.62 * k + rng.randf_range(-0.25, 0.22)), Vector3(rng.randf_range(0.8, 1.6), h, rng.randf_range(0.65, 1.05)), 0.0)
					low += h * 0.88
					k += 1
				low = 2.6
				while low < 9.0 and low + 0.8 < free:
					var from := t._rock_d(x, y - low)
					# only where the shoulder goes on to both sides, or it would stick out of the end like a shelf
					if from > inn + 0.8 and minf(t._rock_d(x - 1.8, y - low), t._rock_d(x + 1.8, y - low)) > from - 0.7 and rng.randf() < 0.85:
						put.call(Vector3(x + rng.randfn(0.0, 0.5), y - low, t.cliff_z + from - 0.62), Vector3(rng.randf_range(1.0, 2.6), rng.randf_range(0.4, 0.8), rng.randf_range(0.75, 1.1)), 0.0)
					low += rng.randf_range(0.7, 1.3)
				s += rng.randf_range(1.2, 2.1)
				await Pace.rest("climb: beds of a ledge")
			for end: Array in [[part[0], -d], [part[1], d]]:
				if end[0] > 0.1 and end[0] < t.leg_length - 0.1:
					_end_beds(put, Vector3(t.lane_x(i, end[0]), t.lane_y(i, end[0]), 0), end[1], t.lane_inner_d(i, end[0]), t.lane_outer_d(i, end[0]))
		await Pace.rest("climb: beds of a leg")
		# the landings
		var lands: Array = []
		if i == 0:
			lands.append([L["x0"], -d, L["y0"], 15.0])
		if i < t.legs - 1:
			lands.append([L["x0"] + d * t.leg_length, d, L["y1"], 4.8])
		for land: Array in lands:
			var dir: float = land[1]
			var m := 0.6
			while m < land[3]:
				var x: float = land[0] + dir * m
				var inn := t.face_d(x, land[2]) - 0.3
				var out := inn + t._landing_out(x, land[2])
				var low := 0.40 + rng.randf_range(0.0, 0.2)
				var k := 0
				while low < 3.6 and out - 0.75 * k - 1.0 > inn:
					var h := rng.randf_range(0.35, 0.7)
					put.call(Vector3(x + rng.randfn(0.0, 0.3), land[2] - low, t.cliff_z + out - 0.75 - 0.75 * k + rng.randf_range(-0.3, 0.2)), Vector3(rng.randf_range(0.9, 1.7), h, rng.randf_range(0.8, 1.2)), 0.0)
					low += h * 0.85
					k += 1
				low = 2.2
				while low < 11.0:
					var from := t._rock_d(x, land[2] - low)
					if from > inn - 1.0 and rng.randf() < 0.9:
						put.call(Vector3(x + rng.randfn(0.0, 0.4), land[2] - low, t.cliff_z + from - 0.55), Vector3(rng.randf_range(1.0, 2.4), rng.randf_range(0.45, 0.9), rng.randf_range(0.8, 1.3)), 0.0)
					low += rng.randf_range(0.7, 1.2)
				m += rng.randf_range(1.2, 2.0)
				await Pace.rest("climb: beds of a landing")
			var xb: float = land[0] + dir * land[3]
			var deep := t.face_d(xb, land[2]) - 0.3
			_end_beds(put, Vector3(xb, land[2], 0), dir, deep, deep + t._landing_out(xb, land[2]))
			# and its shoulder all round, in beds that face whichever way the rock does there
			for n in 90:
				if n % 15 == 14:
					await Pace.rest("climb: beds of a landing")
				var x: float = lerpf(land[0] - dir * 2.0, xb + dir * 3.5, rng.randf())
				var y: float = land[2] - 2.0 - 11.0 * rng.randf()
				var from := t._rock_d(x, y)
				if from < t.face_d(x, y) + 0.9:
					continue
				var lean := Vector2(t._rock_d(x + 0.6, y) - t._rock_d(x - 0.6, y), 1.2)      # how fast it goes back along the cliff
				var out_n := Vector2(-lean.x, lean.y).normalized()
				if absf(out_n.x) < 0.35 and n % 2:
					continue
				var size := Vector3(rng.randf_range(0.9, 1.9), rng.randf_range(0.4, 0.85), rng.randf_range(0.8, 1.2))
				put.call(Vector3(x - out_n.x * size.z * 0.62, y, t.cliff_z + from - out_n.y * size.z * 0.62), size, atan2(out_n.x, out_n.y))
		var near := _commit(st, mat, "LedgeBeds%d" % i, false)
		near.visibility_range_end = 75.0
		await Pace.rest("climb: beds of a leg")
		var far := _commit(st_plain, mat, "LedgeBedsFar%d" % i, false)
		far.visibility_range_begin = 75.0
		far.visibility_range_end = 300.0
		var shade := far.duplicate() as MeshInstance3D
		shade.name = "LedgeBedsShade%d" % i
		shade.visibility_range_begin = 0.0
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(shade)
		await Pace.rest("climb: beds of a leg")


## The same at the end of a ledge that faces along the cliff, `dir` outward.
func _end_beds(put: Callable, at: Vector3, dir: float, inn: float, out: float) -> void:
	var z := inn + 0.7
	while z < out - 0.2:
		var low := 0.42 + rng.randf_range(0.0, 0.2)
		for k in 4:
			var h := rng.randf_range(0.32, 0.65)
			put.call(Vector3(at.x - dir * (0.55 + 0.62 * k + rng.randf_range(-0.2, 0.25)), at.y - low, t.cliff_z + z + rng.randfn(0.0, 0.2)), Vector3(rng.randf_range(0.7, 1.3), h, rng.randf_range(0.65, 1.0)), PI * 0.5)
			low += h * 0.88
		z += rng.randf_range(1.0, 1.7)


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
	var crags: Array = [[], []]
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
		if not way_in and rng.randf() < 0.10:
			var s := rng.randf_range(0.3, 1.0)
			var y := t.arrival.y - s * rng.randf_range(0.4, 1.6)
			stones[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.4, s * 0.55, s)), Vector3(x, y - 0.2, t.cliff_z + t._rock_d(x, y) - s * 0.55)))
	# Knuckles of harder rock that the edge has worn back from, in threes and fours, outside the town's wall.
	x = -t.rock_half_span + 14.0
	while x < t.rock_half_span - 14.0:
		x += rng.randf_range(12.0, 44.0)
		var high := rng.randf_range(0.5, 1.5)
		for k in rng.randi_range(3, 6):
			var q := x + rng.randfn(0.0, 4.5)
			if absf(q - t.top_point.x) < 11.0 or absf(q - t.town_falls_x) < 13.0:
				continue
			var s := rng.randf_range(1.6, 3.6) * high / (1.0 + 0.25 * k)
			var y := t.arrival.y - s * rng.randf_range(0.10, 0.35)
			crags[k % 2].append(Transform3D(Basis(Vector3.UP, rng.randfn(0.0, 0.35) + (PI if k % 3 == 0 else 0.0)).rotated(Vector3.BACK, rng.randfn(0.0, 0.12)).scaled(Vector3(s * 1.5, s * rng.randf_range(0.7, 1.1), s * 0.7)), Vector3(q, y - 0.3, t.cliff_z + maxf(t._rock_d(q, y - 1.0), 0.0) - s * 0.25)))
	# Here and there whole towers of it are left standing on the edge, outside the town's wall and clear of the
	# Lookout: from the foot of the climb they are what breaks the line of the top.
	for tower: Array in [[-251.0, 8.5], [-232.0, 5.0], [-196.0, 10.5], [-168.0, 6.0], [-146.0, 9.5], [-137.0, 6.0], [-112.0, 5.0], [-95.0, 10.0],
			[-88.0, 5.5], [-50.0, 7.5], [-41.0, 11.0], [-27.0, 5.0], [38.0, 6.0], [71.0, 9.0], [80.0, 5.0], [112.0, 7.0], [158.0, 7.0], [187.0, 11.0], [206.0, 5.5], [243.0, 9.0]]:
		for k in 5:
			var q: float = tower[0] + rng.randfn(0.0, 3.2) * float(k > 0)
			var s: float = tower[1] * [0.62, 0.45, 0.36, 0.24, 0.17][k]
			crags[k % 2].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5) + PI * float(k % 2)).rotated(Vector3.BACK, rng.randfn(0.0, 0.07)).scaled(Vector3(s * 0.85, s * 1.25, s * 0.7)), Vector3(q, t.arrival.y - s * 0.25, t.cliff_z + maxf(t._rock_d(q, t.arrival.y - 1.0), 0.0) - s * 0.35)))
	st.index()
	var turf := rock_material(false).duplicate() as ShaderMaterial
	turf.shader = TURF_SHADER
	_commit(st, turf, "Turf")
	for v in 3:
		_multimesh(BeyondRocks.boulder(340 + v, BeyondRocks.Cut.SLAB, rock_material(false)), stones[v], rock_material(false), "LipStones%d" % v)
	for v in 2:
		_multimesh(BeyondRocks.outcrop(350 + v, rock_material(false)), crags[v], rock_material(false), "Crags%d" % v)


# ------------------------------------------------------------------ plants

## Roots that have found their way through a ledge and hang in the air under it, in tangles,
## with a crumb of earth or a stone still held.
func _roots() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 91
	for i in t.legs:
		for part: Array in t.ledges[i]:
			var bag := TimberBag.new()
			bag.rng = dice
			var s: float = part[0] + rng.randf_range(0.3, 1.5)
			while s < part[1]:
				var here := Vector3(t.lane_x(i, s), t.lane_y(i, s), t.cliff_z + t.lane_outer_d(i, s))
				var from := here + t._rim_mid(here) + Vector3(0, -0.1, -0.12)
				for k in rng.randi_range(5, 12):
					var a := from + Vector3(rng.randfn(0.0, 0.35), rng.randf_range(-0.25, 0.1), rng.randf_range(-0.3, 0.05))
					var long := rng.randf_range(0.4, 1.2) * (2.4 if rng.randf() < 0.25 else 1.0)
					var pts := PackedVector3Array([a + Vector3(0, 0.1, -0.35)])
					var out := rng.randf_range(0.03, 0.22)
					for q in 6:
						var f := (q + 1) / 6.0
						pts.append(a + Vector3(sin(f * 5.0 + k) * 0.09 * f + rng.randfn(0.0, 0.025), -long * f * f, out * sqrt(f) + rng.randfn(0.0, 0.02)))
					bag.sway = 0.0
					bag.tube(pts, rng.randf_range(0.014, 0.034) * (1.9 if k == 0 else 1.0), 0.005, 5 if k == 0 else 4, Color(0.20, 0.145, 0.095, 0.8), 0.1)
				s += rng.randf_range(0.7, 3.2)
			bag.commit(root, "Roots", 60.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
			field.add("pine" if rng.randf() < 0.75 else "dead", _windswept(p, rng.randf_range(0.34, 0.72)), Color(0.17, 0.23, 0.13).lerp(Color(0.28, 0.30, 0.15), rng.randf()))
			trees += 1
		var heather := rng.randf() < 0.4
		for k in rng.randi_range(2, 6):
			var q := Vector2(x + rng.randfn(0.0, 1.8), y + rng.randfn(0.0, 0.5))
			if not _clear(q.x, q.y) or _face_normal(q.x, q.y).y < 0.25:
				continue
			var s := rng.randf_range(0.3, 0.85)
			field.add("heather" if heather else "shrub", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _face_point(q.x, q.y) + Vector3(0, -0.12, -0.2)),
				Color(0.30, 0.34, 0.20) if heather else Color(0.24, 0.33, 0.17).lerp(Color(0.42, 0.40, 0.19), rng.randf()))
			low += 1
	# A few on the far side of the Warden, clear of the view from the camp.
	var d0: float = t._legs[0]["dir"]
	# And along the very edge, out over the drop.
	for k in 44:
		var x := rng.randf_range(-262.0, 262.0)
		if absf(x - t.top_point.x) < 13.0 or absf(x - t.town_falls_x) < 13.0:
			continue
		var tree := rng.randf() < 0.45
		field.add("pine" if tree else "shrub", _windswept(Vector3(x, t.arrival.y - (1.6 if tree else 0.7), t.cliff_z + maxf(t._rock_d(x, t.arrival.y - 1.5), 0.0) - 0.1), (rng.randf_range(0.28, 0.5) if absf(x) < 140.0 else rng.randf_range(0.45, 0.95)) if tree else rng.randf_range(0.5, 1.0)), Color(0.24, 0.34, 0.2))
	for k in 3:
		var x := t.statue_x - d0 * (19.0 + k * 3.4)
		var y: float = t._y0 - 3.0 - k * 1.5
		field.add("pine", _windswept(Vector3(x, y, t.cliff_z + t._rock_d(x, y) - 0.4), rng.randf_range(0.5, 0.75)), Color(0.24, 0.34, 0.2))
	# One old tree hangs on beside the way up on two of the legs, where you look at it.
	for i: int in [2, 4]:
		var s: float = t.leg_length - (7.5 if i == 2 else 1.5)
		var at := t.road(i, s)
		at.z = t.cliff_z + t.lane_inner_d(i, s) + 0.2
		field.add("dead" if i == 4 else "pine", _windswept(at, 0.36, 1.3), Color(0.33, 0.27, 0.21) if i == 4 else Color(0.20, 0.25, 0.13))
	# The green shelf beside the spring is where they do best.
	for k in 90:
		var x := t.falls_x - rng.randf_range(5.0, 21.0)
		var y := t.falls_top + rng.randf_range(-9.0, 3.0)
		if _face_normal(x, y).y < 0.42 or t._trail_near(x, y) > 0.05:
			continue
		var heather := sin(x * 0.9) + rng.randfn(0.0, 0.35) > 0.0
		var s := rng.randf_range(0.35, 0.95)
		field.add("heather" if heather else "shrub", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.7, s)), _face_point(x, y) + Vector3(0, -0.1, -0.15)),
			Color(0.30, 0.34, 0.20) if heather else Color(0.24, 0.33, 0.17).lerp(Color(0.42, 0.40, 0.19), rng.randf()))
	var fallen: Array = []
	for k in 60:
		var x := t.falls_x - rng.randf_range(4.0, 24.0)
		var y := t.falls_top + rng.randf_range(-10.0, 3.0)
		var up := _face_normal(x, y).y
		if fallen.size() >= 16 or up < 0.30 or t._trail_near(x, y) > 0.02:
			continue
		var s := rng.randf_range(0.35, 1.0) * (1.7 if k % 7 == 0 else 1.0)
		fallen.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randfn(0.0, 0.2)).scaled(Vector3(s * 1.3, s * 0.8, s)), _face_point(x, y) + Vector3(0, s * 0.25, -0.1)))
	_multimesh(_bed_mesh(911), fallen, rock_material(false), "ShelfStones")
	_ferns(field)
	field.finish()


func _windswept(p: Vector3, s: float, lean := 1.0) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = Basis(Vector3.BACK, rng.randf_range(-0.30, -0.12) * lean) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.22)) * b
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
			var thick := clump.get_noise_2d(s, i * 40.0) + 0.30
			if rng.randf() > thick * 2.6:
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
	# The green shelf beside the spring: thick at its brink, where nobody treads.
	for tries in 1500:
		if tries % 100 == 0:
			await Pace.rest("climb: shelf greenery")
		var at := Vector2(t.falls_x - rng.randf_range(3.5, 26.0), t.falls_top + rng.randf_range(-11.0, 4.0))
		var up := _face_normal(at.x, at.y).y
		if up < 0.34 or t._trail_near(at.x, at.y) > 0.02 or rng.randf() > (0.75 if up < 0.72 else 0.16):
			continue
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.7)), _face_point(at.x, at.y) + Vector3(0, -0.03, -0.05)))
		tuft_col.append(green.call())
	var x := -t.rock_half_span + 6.0
	while x < t.rock_half_span - 6.0:
		x += rng.randf_range(0.2, 0.9) * (3.0 if clump.get_noise_1d(x * 1.5) < -0.05 else 1.0)
		if absf(x - t.top_point.x) > 4.5 and absf(x - t.town_falls_x) > 7.0:
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.7)), Vector3(x, t.arrival.y + 0.05, t.cliff_z + maxf(t._rock_d(x, t.arrival.y), 0.0) + rng.randf_range(-0.5, 0.25))))
			tuft_col.append(green.call())
	var grass := ArtStyle.foliage(Color(0.7, 0.72, 0.66), Color(1.15, 1.1, 0.9), {"use_vertex_color": true, "tip_height": 0.4, "canopy_center": Vector3(0, -2.0, 0), "sphere_normals": 0.6, "wind_strength": 0.14})
	# By the patch: out of the picture, or too far off to be more than a pixel, it isn't drawn.
	var patches := {}
	for k in tufts.size():
		var at: Vector3 = (tufts[k] as Transform3D).origin
		var key := Vector2i(floori(at.x / 30.0), floori(at.y / 20.0))
		if not patches.has(key):
			patches[key] = [[], []]
		patches[key][0].append(tufts[k])
		patches[key][1].append(tuft_col[k])
	var blade := _tuft_mesh()
	for key: Vector2i in patches:
		_multimesh(blade, patches[key][0], grass, "Grass", patches[key][1], false, 95.0)
	herbs.commit(root)


# ---------------------------------------------------------------- water

## Water off the cliff at x from y_top down, followed as it would really go (as rim_falls.gd does for
## the great ones): out from the lip, free where the face hangs back, breaking white on every shelf,
## spray where it breaks. `w` metres wide at the lip. It never comes through a bridge: at each
## crossing it stays behind the road.
const TICK := 0.055
const STRIPS := 13

func _waterfall(x: float, y_top: float, w: float, spring := false) -> void:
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
			# the spring runs out over its sill first; the town's stream has done that already
			var sill := t.cliff_z + t._rock_d(p.x, y_top - 2.2) + 0.45 + 0.35 * pull.get_noise_1d(c * 3.0 + 40.0) if spring else p.z
			if spring:
				p = Vector3(x + u * w * 0.34, y_top + 0.16 * u * u + 0.14 * pull.get_noise_1d(c * 4.0 + 200.0), t.cliff_z + t.vista_d(p.x, p.y) + 1.3)
			var v := Vector3(u * 0.55 + 0.35 * pull.get_noise_1d(c * 5.0 + 9.0), -0.6, 2.2 + 1.0 * pull.get_noise_1d(c * 2.0) + 0.6 * cos(u * PI * 0.5) + layer * 0.5)
			var air := 0.0
			var foam := 0.3
			var strip: Array = []
			for k in 260:
				strip.append([p + Vector3(0, 0, 0.35 * layer), k * TICK, air, foam, smoothstep(0.0, 12.0 if spring else 3.0, float(k)) * smoothstep(y_bot, y_bot + 22.0, p.y)])
				if p.y < y_bot:
					break
				if p.z < sill and p.y > y_top - 0.6:
					p += Vector3(0, -0.012, 1.7 * TICK)
					air = 0.0
					continue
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
					v.x += (pull.get_noise_2d(p.x * 0.5, p.y * 0.4) * 1.5 + u * 1.1) * hard
					foam = maxf(foam, hard)
					air = maxf(air - 0.25 * hard, 0.2)
				p.z = minf(p.z, maxf(front.call(p.y), t.cliff_z + t.vista_d(p.x, p.y) + 0.4))
			strips.append(strip)
			await Pace.rest("climb: falls, a strand")
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c in STRIPS:
			for q: Array in strips[c]:
				# The body wanders in its bed, and spreads the further it has come.
				var down: float = y_top - q[0].y
				var mid := 0.30 * pull.get_noise_1d(down * 0.22 + 70.0) * smoothstep(0.0, 12.0, down)
				var half := 0.60 + 0.20 * pull.get_noise_1d(down * 0.31 + 140.0) + 0.25 * smoothstep(20.0, 90.0, down)
				var side := (float(c) / (STRIPS - 1) - 0.5) * 2.0
				# each side comes and goes by itself, in tongues a few metres long
				half *= 1.0 + smoothstep(1.0, 7.0, down) * (0.75 * pull.get_noise_2d(signf(side) * 31.0, down * 1.1) + 0.45 * pull.get_noise_2d(signf(side) * 77.0, down * 3.4))
				var inside: float = (1.0 - absf(side - mid) / maxf(half, 0.2)) * 1.7 * minf(1.0, minf(c, STRIPS - 1 - c) / 2.0)
				st.set_color(Color(q[2], q[3], clampf(inside, 0.0, 1.0), q[4]))
				st.set_uv(Vector2(float(c) / (STRIPS - 1) * w * 4.0, float(q[1]) * 1.3))      # its strands are finer than a river's
				st.set_normal(Vector3(0.0, 0.25, 0.97))
				# and it falls in folds, so that from beside it too its outline comes and goes
				var fold := (0.45 + 1.0 * pull.get_noise_2d(c * 0.9 + layer * 50.0, down * 0.4)) * smoothstep(1.0, 9.0, down)
				var at_v: Vector3 = q[0]
				at_v.z = maxf(at_v.z, minf(at_v.z + maxf(fold, 0.0) * 1.1, front.call(at_v.y)))
				at_v.x += side * w * 0.22 * (pull.get_noise_2d(signf(side) * 55.0, down * 0.6) + 0.5 * pull.get_noise_2d(signf(side) * 91.0, down * 1.7)) * smoothstep(1.0, 8.0, down)
				st.add_vertex(at_v)
			await Pace.rest("climb: falls, a strand")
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
		mat.set_shader_parameter("folds", 1.0)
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


## What the spring pours over: a worn bed of stone across the mouth, with blocks at either side that
## the water has not shifted yet.
func _spring_sill() -> void:
	var xf: Array = []
	var y: float = t.falls_top + 0.6
	for k in 5:
		var x := t.falls_x + (k - 2) * 1.25 + rng.randfn(0.0, 0.12)
		var edge := t.cliff_z + t._rock_d(x, y - 2.2)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randfn(0.0, 0.25)).scaled(Vector3(rng.randf_range(0.85, 1.1), rng.randf_range(0.5, 0.9), rng.randf_range(1.1, 1.5))), Vector3(x, y - 0.10 - 0.07 * (2 - absi(k - 2)) + 0.05, edge - 0.75 + rng.randf_range(-0.2, 0.2))))
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var x: float = t.falls_x + side * (1.75 + 0.6 * k)
			var s: float = [0.95, 0.75, 0.6][k]
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.BACK, side * rng.randf_range(0.05, 0.2)).scaled(Vector3(s, s * 0.9, s * 1.1)), Vector3(x, y + 0.55 - 0.1 * k, t.cliff_z + t._rock_d(x, y - 2.2) - 1.0 - 0.7 * k + rng.randf_range(-0.2, 0.3))))
	# two that part it right at the lip
	for part: Array in [[-0.55, 0.42], [0.80, 0.30]]:
		var x: float = t.falls_x + part[0]
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.BACK, 0.2).scaled(Vector3(part[1], part[1] * 1.3, part[1] * 1.2)), Vector3(x, y + part[1] * 0.75, t.cliff_z + t._rock_d(x, y - 2.2) - 0.05)))
	# and the broken stones of the hollow's rim, over and beside it
	for k in 19:
		var a := PI * (k + rng.randf_range(-0.3, 0.3)) / 18.0
		var r := rng.randf_range(4.1, 5.3)
		var x := t.falls_x + cos(a) * r / 0.85
		var up := t.falls_top + 1.0 + sin(a) * r / 1.05
		var s := rng.randf_range(0.7, 1.5)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randfn(0.0, 0.5)).rotated(Vector3.BACK, rng.randfn(0.0, 0.18)).scaled(Vector3(s * 1.4, s * rng.randf_range(0.5, 0.9), s)), Vector3(x, up, t.cliff_z + t._rock_d(x, up) - s * 0.45)))
	_multimesh(_bed_mesh(921), xf, rock_material(false), "SpringSill")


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
	# Two fires that somebody still climbs up to feed: iron baskets on three legs, split logs, real flame.
	var tm := TownMesh.new()
	for sgn: float in [-1.0, 1.0]:
		var bp := o + Vector3(sgn * 10.2, 2.7, 7.6)
		for k in 3:
			var a := TAU * k / 3.0 + 0.5
			tm.tube([bp + Vector3(cos(a) * 0.85, -0.05, sin(a) * 0.85), bp + Vector3(cos(a) * 0.30, 0.95, sin(a) * 0.30), bp + Vector3(cos(a) * 0.62, 1.75, sin(a) * 0.62)], [0.07, 0.055, 0.06], "iron", 7)
		for ring: Vector2 in [Vector2(1.18, 0.42), Vector2(1.62, 0.72), Vector2(2.10, 0.98)]:
			var pts: Array = []
			var thick: Array = []
			for k in 21:
				pts.append(bp + Vector3(cos(TAU * k / 20.0) * ring.y, ring.x, sin(TAU * k / 20.0) * ring.y))
				thick.append(0.045)
			tm.tube(pts, thick, "iron", 6)
		for k in 12:
			var a := TAU * k / 12.0
			tm.tube([bp + Vector3(cos(a) * 0.15, 1.02, sin(a) * 0.15), bp + Vector3(cos(a) * 0.44, 1.18, sin(a) * 0.44), bp + Vector3(cos(a) * 0.74, 1.62, sin(a) * 0.74), bp + Vector3(cos(a) * 1.0, 2.10, sin(a) * 1.0), bp + Vector3(cos(a) * 1.12, 2.34, sin(a) * 1.12)], [0.03, 0.035, 0.035, 0.03, 0.012], "iron", 5)
		for k in 6:
			var a := TAU * k / 6.0 + 0.3
			tm.tube([bp + Vector3(cos(a) * 0.55, 1.50 + 0.09 * (k % 3), sin(a) * 0.55), bp + Vector3(-cos(a) * 0.25, 2.05 + 0.1 * (k % 2), -sin(a) * 0.25)], [0.13, 0.10], "log", 8)
		for k in 5:
			var a := TAU * k / 5.0
			tm.flame(bp + Vector3(cos(a) * 0.30, 1.75, sin(a) * 0.30), 1.05, 1.5 + 0.35 * (k % 3))
		at.add_child(TownFx.motes(bp + Vector3(0, 3.2, 0), 0.8, Color(1.0, 0.6, 0.25), 18))
		var fl := OmniLight3D.new()
		fl.position = bp + Vector3(0, 3.0, 0.5)
		fl.light_color = Color(1.0, 0.6, 0.3)
		fl.light_energy = 2.2
		fl.omni_range = 16.0
		at.add_child(fl)
	tm.commit(at, "Braziers")
	var plinth := StaticBody3D.new()
	plinth.name = "WardenPlinth"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(24, 7, 15)
	cs.shape = bs
	cs.position = o + Vector3(0, -0.7, 1.7)
	plinth.add_child(cs)
	at.add_child(plinth)
	# The same sign as on every waymark below him, as wide as a door, cut where the plinth has been
	# polished by hands: people touch it before they go up.
	var signs := ClimbTrail.Wayside.road_sign(Vector2(0.0, 0.35), 1.75)
	signs.append(PackedVector2Array([Vector2(-1.35, 0.28), Vector2(-1.35, 2.30)]))
	signs.append(PackedVector2Array([Vector2(1.35, 0.28), Vector2(1.35, 2.30)]))
	var img := ClimbTrail.Wayside.cut_picture(Vector2(3.6, 2.7), signs, 0.12, 140.0)
	img.generate_mipmaps()
	var cut := rock_material(true).duplicate() as ShaderMaterial
	cut.set_shader_parameter("carved", true)
	cut.set_shader_parameter("cut_tex", ImageTexture.create_from_image(img))
	cut.set_shader_parameter("moss_amount", 0.5)
	var stone := MeshInstance3D.new()
	stone.name = "WardenSign"
	stone.mesh = ClimbTrail.Wayside.standing_stone(Vector3(3.6, 2.7, 0.8), 33, 0.5)
	stone.material_override = cut
	stone.transform = Transform3D(Basis(Vector3.RIGHT, -0.12), o + Vector3(0, -0.6, 9.1))
	at.add_child(stone)


## Quad a-b-c-d counter-clockwise seen from outside.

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


## A buzzard a metre across, flying along -Z: a round body, pale head and yellow bill, a barred tail,
## wings brown above and cream below with dark tips spread like fingers.
func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const BACK := Color(0.105, 0.060, 0.032, 0.0)
	const BELLY := Color(0.34, 0.245, 0.150, 0.0)
	const DARK := Color(0.035, 0.022, 0.015, 1.0)
	const CREAM := Color(0.46, 0.37, 0.25, 1.0)
	var body := [[-0.315, 0.0, -0.012], [-0.285, 0.013, 0.0], [-0.262, 0.032, 0.006], [-0.215, 0.041, 0.008], [-0.165, 0.040, 0.002], [-0.06, 0.066, -0.006], [0.05, 0.062, -0.006], [0.15, 0.036, 0.0], [0.24, 0.012, 0.004]]
	var ring := func(k: int, a: float) -> Vector3:
		return Vector3(cos(a) * body[k][1], body[k][2] + sin(a) * body[k][1] * 0.92, body[k][0])
	for k in body.size() - 1:
		for q in 8:
			var a := TAU * q / 8.0
			var b := TAU * (q + 1) / 8.0
			for v: Array in [[k, a], [k, b], [k + 1, a], [k, b], [k + 1, b], [k + 1, a]]:
				var z: float = body[v[0]][0]
				var col := BACK.lerp(BELLY, smoothstep(0.25, -0.45, sin(v[1])))
				if z < -0.27:
					col = Color(0.55, 0.36, 0.05, 0.0)
				elif z < -0.18:
					col = col.lerp(Color(0.30, 0.21, 0.13, 0.0), 0.7)
				st.set_color(col)
				st.set_normal(Vector3(cos(v[1]), sin(v[1]), 0.0))
				st.add_vertex(ring.call(v[0], v[1]))
	# Each feathered surface twice, a finger's breadth apart: brown above, pale below.
	var web := func(p: Array, top: Array, under: Array) -> void:
		for layer in 2:
			var up := Vector3(0, 0.006 if layer == 0 else -0.008, 0)
			for j: int in [0, 1, 2, 1, 3, 2]:
				st.set_color((top if layer == 0 else under)[j])
				st.set_normal(Vector3.UP if layer == 0 else Vector3.DOWN)
				st.add_vertex((p[j] as Vector3) + up)
	for q in 6:       # the tail, a fan of six
		var a := (q - 3) / 3.0 * 0.42
		var b := (q - 2) / 3.0 * 0.42
		for j in 3:
			var r0 := 0.05 + 0.17 * j / 3.0
			var r1 := 0.05 + 0.17 * (j + 1) / 3.0
			var c := Color(0.30, 0.20, 0.12, 1.0) if j != 2 else DARK
			web.call([Vector3(sin(a) * r0, 0, 0.15 + cos(a) * r0), Vector3(sin(b) * r0, 0, 0.15 + cos(b) * r0), Vector3(sin(a) * r1, 0, 0.15 + cos(a) * r1), Vector3(sin(b) * r1, 0, 0.15 + cos(b) * r1)], [c, c, c, c], [c * 1.3, c * 1.3, c * 1.2, c * 1.2])
	var wing := [[0.035, -0.12, 0.10], [0.15, -0.155, 0.13], [0.27, -0.165, 0.125], [0.38, -0.135, 0.10], [0.46, -0.095, 0.065]]      # x, front edge, back edge
	for side: float in [-1.0, 1.0]:
		for k in wing.size() - 1:
			for j in 4:
				var p: Array = []
				var over: Array = []
				var under: Array = []
				for v: Array in [[k, j], [k + 1, j], [k, j + 1], [k + 1, j + 1]]:
					var w: Array = wing[v[0]]
					var f: float = v[1] / 4.0
					p.append(Vector3(side * w[0], 0.014 * sin(PI * minf(f * 1.4, 1.0)), lerpf(w[1], w[2], f)))
					over.append(BACK.lerp(DARK, smoothstep(0.55, 1.0, f)) + Color(0.03, 0.02, 0.012, 1.0) * float(v[1] % 2))
					under.append(DARK if f > 0.9 else CREAM.lerp(Color(0.16, 0.10, 0.06, 1.0), 0.75 if v[1] == 1 or v[0] == 4 else 0.12 * v[1]))
				web.call(p, over, under)
		for k in 5:      # fingers
			var z := -0.085 + 0.034 * k
			var a := -0.42 + 0.27 * k
			var root_ := Vector3(side * 0.455, 0, z)
			var tip := root_ + Vector3(side * cos(a), 0, sin(a)) * (0.15 - 0.012 * absf(k - 1.0))
			web.call([root_ + Vector3(0, 0, -0.015), root_ + Vector3(0, 0, 0.018), tip + Vector3(0, 0, -0.005), tip + Vector3(0, 0, 0.006)], [DARK, DARK, DARK, DARK], [CREAM * 0.55, CREAM * 0.55, DARK, DARK])
	return st.commit()


func _birds() -> void:
	var mid := (t._x_lo + t._x_hi) * 0.5
	var mesh := _bird_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/intro/materials/climb_bird.gdshader")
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
