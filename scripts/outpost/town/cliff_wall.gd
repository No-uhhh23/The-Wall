extends RefCounted
## The old drystone wall along the cliff, the Lookout's parapet, the steps where
## the climb comes over the lip, and the cairns beside them.
##
## Every stone is laid by itself: two leaning faces with broken joints, through
## stones, and a row of copes on edge. The wall wanders, leans, sinks in places
## and has fallen in others, where its stones lie in the grass. They are drawn
## in MultiMeshes by 24 m stretches with three levels of detail; the shapes come
## from stones.gd and the look from art/shaders/drystone.gdshader.
## Collision stays a plain box 1.4 m high all along, also where the wall has
## fallen: nobody walks off the cliff by accident. Nor may it look as if they
## could: every opening is closed by cliff_guard.gd (gate, hurdles, water gate).

const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pottery := preload("res://scripts/outpost/town/pottery.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Guard := preload("res://scripts/outpost/town/cliff_guard.gd")
const Z := 38.6
const ARRIVAL := -70.0
const LOOKOUT := 8.0
## stretches of wall between the gaps: the arrival trail, the Lookout, the falls
const RUNS := [[-262.0, -72.6], [-67.4, -8.2], [8.2, 135.5], [144.5, 262.0]]
const CHUNK := 24.0
const NEAR := 26.0       # [near, mid, far] drawn out to here
const MID := 72.0
const FAR := 420.0
const SHAPES_NEAR := {"field": 4, "flat": 2, "cope": 3, "round": 2}

var rng := RandomNumberGenerator.new()
var root: Node3D
var fallen: Array = []    # middle of every collapsed place (pots and plants go near)
var _gone: Array = []     # the same as [middle x, half width]
var _broken := [Vector3.ZERO, Vector3.ZERO]      # both ends of the gap in the Lookout's parapet
var _chunks := {}         # chunk -> kind -> [[Transform3D, Color], ...]
var _noise := FastNoiseLite.new()


## height: Callable(x, z) -> ground height.
func build(town: Node3D, tm: TownMesh, height: Callable) -> void:
	rng.seed = 3861
	_noise.seed = 12
	_noise.frequency = 0.045
	root = Node3D.new()
	root.name = "CliffWall"
	town.add_child(root)
	for r in RUNS:
		await _run(r[0], r[1], tm, height)
	await _parapet(tm)
	await _pots(tm, height)
	await Pace.rest("cliff wall: lookout")
	_arrival(tm)
	_lip()
	await _guard(town, height)
	root.set_meta("fallen", fallen)
	await _commit()


## The edge itself: great bed stones the turf has let go of, jutting out over
## nothing, so the plateau ends in rock and not in a straight cut.
func _lip() -> void:
	for row in 3:
		var x := -268.0 + row * 0.9
		while x < 268.0:
			var long := rng.randf_range(1.3, 3.4)
			var mx := x + long * 0.5
			x += long * rng.randf_range(0.82, 1.0) + (rng.randf_range(1.0, 5.0) if rng.randf() < 0.13 + row * 0.12 else 0.0)
			if absf(mx - 140.0) < 5.5 or absf(mx - ARRIVAL) < 2.8:      # the falls, the climb
				continue
			var tall := rng.randf_range(0.55, 1.05)
			var out := 0.35 * _noise.get_noise_2d(mx * 2.0, 140.0 + row * 20.0)
			_stone("field" if rng.randf() < 0.75 else "flat", Vector3(mx, -0.24 - tall * 0.5 - row * 0.92 + rng.randf_range(-0.12, 0.08), 39.85 + out + row * 0.12),
				Vector3(long * 1.1, tall * 1.15, rng.randf_range(1.1, 2.2)), Vector3(rng.randfn(4.0, 5.0), rng.randfn(0, 9.0), rng.randfn(-3.0, 4.0)),
				clampf(0.72 - row * 0.2 + rng.randf_range(-0.2, 0.2), 0.0, 1.0), 0.5, 0.25)


## What closes the openings. It draws from dice of its own, so the wall itself
## stays stone for stone as it was.
func _guard(town: Node3D, height: Callable) -> void:
	var tm := TownMesh.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 7038
	Guard.gateway(town, root, tm, Vector3(ARRIVAL, 0, Z - 0.1), dice)
	await Pace.rest("cliff wall: gate")
	for g in _gone:
		Guard.mend(tm, g[0], g[1], Z - 0.62, height)
		await Pace.rest("cliff wall: hurdles")
	Guard.water_gate(tm, 135.2, 144.8, Z - 0.5, TownGround.WATER_Y, height)
	Guard.rails(tm, _broken[0], _broken[1])
	tm.commit_in_squares(root, "Guard", 48.0, Guard.SEE)
	# townspeople can jump: they are kept in by something higher than the wall
	Guard.fence_off(root, [[-268.0, ARRIVAL - 1.6, Z - 0.2, Z + 0.2], [ARRIVAL + 1.6, -7.8, Z - 0.2, Z + 0.2], [7.8, 268.0, Z - 0.2, Z + 0.2],
		[-8.0, 8.0, 40.8, 41.2], [-8.2, -7.8, Z, 41.0], [7.8, 8.2, Z, 41.0]])
	await Pace.rest("cliff wall: guard")


# ---------------------------------------------------------------- the wall

func _middle(x: float) -> float:
	return Z + _noise.get_noise_2d(x, 0.0) * 0.45


func _run(x0: float, x1: float, tm: TownMesh, height: Callable) -> void:
	var s := BoxShape3D.new()
	s.size = Vector3(x1 - x0, 1.4, 0.8)
	tm.add_shape(s, Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 0.7, Z)))
	# where it has come down: [middle, half width, what is left standing]
	var gone: Array = []
	var g := x0 + rng.randf_range(9.0, 16.0)
	while g < x1 - 5.0:
		gone.append([g, rng.randf_range(0.9, 2.1), rng.randf_range(0.12, 0.5)])
		fallen.append(Vector3(g, 0, Z))
		_gone.append([g, float(gone[-1][1]) * 1.1])
		g += rng.randf_range(15.0, 34.0)
	var top := func(x: float) -> float:
		var h := 0.92 + _noise.get_noise_2d(x * 1.7, 50.0) * 0.34
		for q in gone:
			var d := absf(x - float(q[0])) / float(q[1])
			h = lerpf(float(q[2]), h, smoothstep(0.45, 1.25, d))
		return h
	var lean := func(x: float) -> float: return _noise.get_noise_2d(x * 0.8, 90.0) * 0.34
	# two faces, course by course
	for face: float in [-1.0, 1.0]:
		var y := -0.06
		var course := 0
		while y < 1.25:
			await Pace.rest("cliff wall: course")
			var ch := 0.25 - course * 0.018 + rng.randf_range(-0.02, 0.03)
			var x := x0 + (0.0 if course % 2 else -0.2)
			while x < x1 - 0.08:
				var l := rng.randf_range(0.30, 0.62) if rng.randf() < 0.75 else rng.randf_range(0.18, 0.3)
				if x < x0 + 0.1 or x + l > x1 - 0.3:
					l = 0.55                     # big ones close the ends
				var mx := clampf(x + l * 0.5, x0 + 0.2, x1 - 0.2)
				x += l
				var t: float = top.call(mx)
				var yy := y + sin(mx * 0.9 + course) * 0.03
				if yy + ch * 0.6 > t or rng.randf() < 0.018:
					continue
				var h := ch * rng.randf_range(0.94, 1.12)
				var deep := rng.randf_range(0.30, 0.40)
				var through := face < 0.0 and course == 2 and rng.randf() < 0.22
				var z := face * (0.235 - yy * 0.07) + rng.randf_range(-0.035, 0.035)
				if through:
					deep = 0.86
					z = 0.0
				var loose := 1.0 + 2.2 * smoothstep(0.3, 0.0, t - yy - ch)     # the top of a break sits crooked
				_stone("field" if h > 0.17 or rng.randf() < 0.6 else "flat", Vector3(mx, yy + ch * 0.5, _middle(mx) + z + lean.call(mx) * yy),
					Vector3(l * 1.07, h * 1.10, deep), Vector3(rng.randfn(0, 2.5), rng.randfn(0, 3.5), rng.randfn(0, 2.2)) * loose,
					0.46 - yy * 0.22 + rng.randf_range(-0.14, 0.14), clampf(0.9 - yy * 0.5, 0.2, 1.0))
			y += ch * 0.95
			course += 1
	# copes on edge, all leaning one way like books; some are lost
	var x := x0 + 0.1
	while x < x1 - 0.1:
		var w := rng.randf_range(0.15, 0.27)
		var t: float = top.call(x)
		if t > 0.72 and rng.randf() > 0.05:
			var h := rng.randf_range(0.26, 0.38)
			_stone("cope", Vector3(x + w * 0.5, t + h * 0.32, _middle(x) + lean.call(x) * t + rng.randf_range(-0.03, 0.03)), Vector3(w * 1.12, h, rng.randf_range(0.42, 0.58)),
				Vector3(rng.randfn(0, 4.0), rng.randfn(0, 5.0), -13.0 + rng.randfn(0, 6.0)), 0.36 + rng.randf_range(-0.2, 0.25), 0.1)
		x += w
	# what fell lies where it rolled, mostly on the town side
	for q in gone:
		await Pace.rest("cliff wall: fallen")
		for k in int(9 + float(q[1]) * 7.0):
			var side := -1.0 if rng.randf() < 0.78 else 1.0
			var away := absf(rng.randfn(0.0, 0.75)) + 0.35
			var p := Vector3(float(q[0]) + rng.randfn(0, float(q[1]) * 0.8), 0, Z + side * minf(away, 2.6 if side < 0.0 else 0.75))
			if absf(p.x - ARRIVAL) < 2.4 or absf(p.x) < LOOKOUT:
				continue
			var big := rng.randf_range(0.16, 0.5) * (1.0 - away * 0.12)
			var sz := Vector3(big, big * rng.randf_range(0.5, 0.8), big * rng.randf_range(0.6, 0.95))
			p.y = float(height.call(p.x, p.z)) + sz.y * 0.25
			_stone("field" if rng.randf() < 0.7 else "round", p, sz, Vector3(rng.randf_range(-28, 28), rng.randf() * 360.0, rng.randf_range(-28, 28)), 0.55 + rng.randf_range(-0.2, 0.2), 0.5)
	# and what took root in it
	x = x0 + 2.0
	while x < x1 - 2.0:
		var kind: String = ["bush", "flowers", "spikes", "bush"][rng.randi() % 4]
		var at := Vector3(x, 0, Z - rng.randf_range(0.5, 0.85))
		if rng.randf() < 0.3:
			at = Vector3(x, float(top.call(x)) - 0.05, _middle(x))
			kind = "flowers"
		else:
			at.y = float(height.call(at.x, at.z))
		tm.herb(kind, at, rng.randf_range(0.7, 1.1), rng.randf() * TAU, tm.Herbs.petal(rng))
		x += rng.randf_range(3.0, 9.0)


func _stone(kind: String, at: Vector3, size: Vector3, rot_deg: Vector3, moss: float, deep: float, pale := 0.0) -> void:
	var b := Basis.from_euler(rot_deg * (PI / 180.0))
	var turn := rng.randi() % 4         # the same shape shows another face
	if turn:
		b = b * Basis([Vector3.RIGHT, Vector3.UP, Vector3.BACK][turn - 1], PI)
	b = b * Basis.from_scale(size / (Stones.KINDS[kind][0] as Vector3))
	var key := floori(at.x / CHUNK)
	if not _chunks.has(key):
		_chunks[key] = {}
	if not _chunks[key].has(kind):
		_chunks[key][kind] = []
	_chunks[key][kind].append([Transform3D(b, at), Color(rng.randf(), clampf(moss, 0.0, 1.0), deep, pale)])


func _commit() -> void:
	for key: int in _chunks:
		var mid := Vector3((key + 0.5) * CHUNK, 0.5, Z)
		var all: Array = []
		for kind: String in _chunks[key]:
			var list: Array = _chunks[key][kind]
			var n: int = SHAPES_NEAR[kind]
			for i in n:
				var part := []
				for k in range(i, list.size(), n):
					part.append(list[k])
				_draw(part, Stones.mesh(kind, i, 0), mid, 0.0, NEAR)
			_draw(list, Stones.mesh(kind, 0, 1), mid, NEAR, MID)
			var fit := Basis.from_scale((Stones.KINDS[kind][0] as Vector3) / (Stones.KINDS["field"][0] as Vector3))
			for e in list:
				all.append([Transform3D((e[0] as Transform3D).basis * fit, (e[0] as Transform3D).origin), e[1]])
			await Pace.rest("cliff wall: stones")
		_draw(all, Stones.mesh("field", 0, 2), mid, MID, FAR)
		await Pace.rest("cliff wall: far stones")


func _draw(list: Array, mesh: Mesh, mid: Vector3, from: float, to: float) -> void:
	if list.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var x: Transform3D = list[i][0]
		x.origin -= mid
		mm.set_instance_transform(i, x)
		mm.set_instance_custom_data(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = mid
	mi.material_override = TownMats.get_mat("drystone")
	mi.set_meta("town_mat", "drystone")
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if from >= MID:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Offerings and old stores along the foot of the wall. Climbers leave one when
## they come up, and one when they go down.
func _pots(tm: TownMesh, height: Callable) -> void:
	for r in RUNS:
		var x: float = r[0] + rng.randf_range(4.0, 9.0)
		while x < r[1] - 3.0:
			var down := fallen.any(func(f): return absf((f as Vector3).x - x) < 3.0)
			Pottery.group(tm, Vector3(x, 0, Z - 0.98), Vector3(0, 0, -1), rng, rng.randi_range(2, 5), 0.75 if down else 0.45, height)
			x += rng.randf_range(13.0, 27.0)
			await Pace.rest("cliff wall: pots")
	# the Lookout and the head of the climb get the best ones
	for p: Array in [[Vector3(-8.7, 0, 37.3), 4], [Vector3(8.8, 0, 37.3), 5], [Vector3(-6.4, 0, 37.9), 3], [Vector3(6.1, 0, 38.2), 3], [Vector3(ARRIVAL - 3.8, 0, 37.5), 4], [Vector3(ARRIVAL + 4.4, 0, 37.5), 3]]:
		Pottery.group(tm, p[0], Vector3(0, 0, -1), rng, p[1], 0.2, height if absf((p[0] as Vector3).x) > 8.0 else Callable())
		await Pace.rest("cliff wall: pots")
	await tm.pottery.flush(root, "Cliff")


# ---------------------------------------------------------------- the Lookout

## Hewn blocks round the balcony, a worn coping on top, and one place where a
## shoulder leaned too often: the stones lie on the deck beneath it.
func _parapet(tm: TownMesh) -> void:
	var c := Vector3(0, 0, 37.5)
	var pts := PackedVector3Array()
	for k in 121:
		var a := PI * k / 120.0
		pts.append(c + Vector3(-cos(a) * 7.6, 0, sin(a) * 3.4))
	var along := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		along.append(along[k - 1] + pts[k].distance_to(pts[k - 1]))
	var total := along[along.size() - 1]
	var at := func(s: float) -> Transform3D:
		var k := clampi(along.bsearch(clampf(s, 0.0, total)), 1, pts.size() - 1)
		var d := (pts[k] - pts[k - 1]).normalized()
		return Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), pts[k - 1].lerp(pts[k], inverse_lerp(along[k - 1], along[k], clampf(s, 0.0, total))))
	var broken := total * 0.66
	_broken = [(at.call(broken - 1.55) as Transform3D).origin, (at.call(broken + 1.55) as Transform3D).origin]
	var left := func(s: float) -> float:        # how much wall stands here
		return lerpf(0.34, 1.0, smoothstep(0.5, 1.5, absf(s - broken)))
	var y := -0.08
	for course in 3:
		var ch: float = [0.38, 0.35, 0.31][course]
		var s := 0.0 if course % 2 else -0.3
		while s < total:
			var l := rng.randf_range(0.5, 0.95)
			var m := clampf(s + l * 0.5, 0.2, total - 0.2)
			if y + ch * 0.6 < float(left.call(m)):
				tm.push(at.call(m))
				Stones.block(tm, Vector3(0, y + ch * 0.5, rng.randf_range(-0.02, 0.02)), Vector3(l - 0.012, ch - 0.01, rng.randf_range(0.42, 0.48)), "stone_big_cut",
					Vector3(rng.randfn(0, 0.8), rng.randfn(0, 0.8), rng.randfn(0, 0.6)), 5, 0.045)
				tm.pop()
			s += l
		y += ch
		await Pace.rest("cliff wall: parapet course")
	# the coping: broad, hollowed by elbows, one stone slipped
	var s := -0.1
	while s < total:
		var l := rng.randf_range(0.65, 1.05)
		var m := s + l * 0.5
		s += l
		if float(left.call(m)) < 0.97 or m > total + 0.1:
			continue
		var slipped := absf(m - broken) < 2.4 and m > broken
		tm.push(at.call(m))
		Stones.block(tm, Vector3(0, y + 0.085 + rng.randf_range(-0.012, 0.012), 0.08 if slipped else rng.randf_range(-0.02, 0.02)), Vector3(l - 0.02, rng.randf_range(0.17, 0.21), rng.randf_range(0.58, 0.64)),
			"stone_big_cut", Vector3(rng.randfn(0, 1.0), 9.0 if slipped else rng.randfn(0, 1.2), -5.0 if slipped else rng.randfn(0, 0.8)), 6, 0.06)
		tm.pop()
	await Pace.rest("cliff wall: coping")
	# what broke away, on the paving inside
	var spot: Transform3D = at.call(broken)
	for k in 7:
		var p: Vector3 = spot * Vector3(rng.randfn(0, 0.75), 0, 0) + Vector3(-spot.origin.x, 0, 37.0 - spot.origin.z).normalized() * rng.randf_range(0.5, 1.5)
		var z := rng.randf_range(0.2, 0.52)
		Stones.block(tm, p + Vector3(0, z * 0.27, 0), Vector3(z * 1.4, z * 0.66, z), "stone_big_cut", Vector3(rng.randf_range(-14, 14), rng.randf() * 360.0, rng.randf_range(-14, 14)), 4, 0.09)
	# piers where the parapet meets the field wall
	for sx: float in [-1.0, 1.0]:
		tm.push_at(Vector3(sx * 7.85, 0, 37.95), rng.randf_range(-3, 3), Vector3(0, 0, sx * 1.2))
		Stones.courses(tm, Vector3(0, -0.1, 0), Vector3(0.82, 1.42, 0.95), "stone_big_cut", rng, 0.4, 0.0, 5)
		Stones.block(tm, Vector3(0, 1.41, 0), Vector3(1.0, 0.2, 1.12), "stone_big_cut", Vector3(0, 4, 0), 6, 0.06)
		tm.pop()
	await Pace.rest("cliff wall: piers")
	# solid all the way round, at the height it always was
	for k in 12:
		var xf: Transform3D = at.call(total * (k + 0.5) / 12.0)
		var b := BoxShape3D.new()
		b.size = Vector3(total / 12.0 + 0.2, 1.3, 0.46)
		tm.add_shape(b, xf.translated_local(Vector3(0, 0.6, 0)))
	for sx: float in [-1.0, 1.0]:
		var b := BoxShape3D.new()
		b.size = Vector3(0.85, 1.5, 1.6)
		tm.add_shape(b, Transform3D(Basis(), Vector3(sx * 7.85, 0.7, 38.1)))
	# the edge of the balcony: big squared stones over the drop
	Stones.courses(tm, Vector3(0, -0.62, 40.78), Vector3(16.1, 0.52, 0.6), "stone_dark_cut", rng, 0.62, 0.0, 4)
	for sx: float in [-1.0, 1.0]:
		Stones.courses(tm, Vector3(sx * 7.78, -0.62, 38.0), Vector3(0.6, 0.52, 5.0), "stone_dark_cut", rng, 0.62, 0.0, 4)


# ---------------------------------------------------------------- arrival

func _arrival(tm: TownMesh) -> void:
	var ap := Vector3(ARRIVAL, 0, 38.0)
	for k in 4:
		var size := Vector3(3.2 - k * 0.2, 0.3, 0.6)
		var c := ap + Vector3(0, -0.11 - k * 0.3, 0.6 + k * 0.55)
		var s := BoxShape3D.new()
		s.size = size
		tm.add_shape(s, Transform3D(Basis(), c))
		# three or four treads a step, trodden hollow and out of line
		var x := -size.x * 0.5
		while x < size.x * 0.5 - 0.05:
			var l := minf(rng.randf_range(0.75, 1.2), size.x * 0.5 - x)
			if size.x * 0.5 - x - l < 0.4:
				l = size.x * 0.5 - x
			Stones.block(tm, c + Vector3(x + l * 0.5, rng.randf_range(-0.02, 0.005), rng.randf_range(-0.02, 0.05)), Vector3(l - 0.02, 0.3, rng.randf_range(0.62, 0.74)), "stone_big_cut",
				Vector3(rng.randfn(0, 1.2), rng.randfn(0, 1.5), rng.randfn(0, 1.0)), 6, 0.055)
			x += l
	for sx: float in [-1.0, 1.0]:
		_cairn(ap + Vector3(sx * 2.4, 0, -0.6), 1.75 + sx * 0.12)
		for k in 5:     # loose stones holding the bank beside the steps
			var z := rng.randf_range(0.3, 0.55)
			_stone("field", ap + Vector3(sx * rng.randf_range(1.75, 2.05), -0.05 - k * 0.2, 0.5 + k * 0.45), Vector3(z * 1.2, z * 0.8, z), Vector3(rng.randf_range(-12, 12), rng.randf() * 360.0, rng.randf_range(-12, 12)), 0.6, 0.5)


## Traveller's cairn: a ring of big stones, flat ones balanced over them, a
## pointed one on top.
func _cairn(at: Vector3, tall: float) -> void:
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.2, 0.2)
		_stone("field", at + Vector3(cos(a) * 0.36, 0.11, sin(a) * 0.36), Vector3(0.42, 0.28, 0.36), Vector3(rng.randfn(0, 6), -rad_to_deg(a) + 90.0, rng.randfn(0, 6)), 0.6, 0.8)
	var y := 0.22
	var w := 0.78
	while y < tall - 0.2:
		var h := rng.randf_range(0.11, 0.2)
		var o := Vector3(rng.randf_range(-0.05, 0.05), y + h * 0.5, rng.randf_range(-0.05, 0.05))
		_stone("flat" if h < 0.16 else "round", at + o, Vector3(w, h * 1.15, w * rng.randf_range(0.75, 0.95)), Vector3(rng.randfn(0, 3), rng.randf() * 360.0, rng.randfn(0, 3)), 0.45 - y * 0.2, 0.7)
		if w > 0.55:       # chocked with small ones underneath
			for k in 3:
				var a := rng.randf() * TAU
				_stone("round", at + Vector3(cos(a) * w * 0.42, y + 0.02, sin(a) * w * 0.42), Vector3(0.14, 0.1, 0.12), Vector3(0, rng.randf() * 360.0, 0), 0.4, 0.8)
		y += h * 0.9
		w = maxf(w * rng.randf_range(0.78, 0.9), 0.16)
	_stone("cope", at + Vector3(0, y + 0.12, 0), Vector3(0.14, 0.3, 0.16), Vector3(rng.randfn(0, 5), rng.randf() * 360.0, rng.randfn(0, 5)), 0.15, 0.1)
