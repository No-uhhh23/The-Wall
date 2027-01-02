extends RefCounted
## The small homes, barns and byres of the outskirts: built by hand out of what lay about, mended for a hundred years,
## poor and looked after. A home is two halves:
##   Steading.draw(tm, h, at, yaw, kind, seed)     on a worker: walls, roof, and every room furnished
##   Steading.finish(root, h, at, yaw, kind, seed)  on the main thread: its door, its lights, its smoke
## at is the middle of its floor in the world, yaw where its door looks (0 = +Z, degrees). The ground there has to be
## level (ReachPlaces.LEVEL), and worn bare under the floor (the paint of bake_reach.gd).
## No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const U := preload("res://scripts/outpost/town/upper_things.gd")
const StrawRoof := preload("res://scripts/outpost/reach/places/straw_roof.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Hours := preload("res://scripts/outpost/town/town_hours.gd")
const DoorDesigns := preload("res://scripts/outpost/town/doors/door_designs.gd")
const TownDoor := preload("res://scripts/outpost/town/doors/town_door.gd")

const T := 0.56          # how thick a wall is
const UP := 0.10         # the floor over the ground
const OAT := Color(0.93, 0.92, 0.86)

## Half of its outside [x, z], eaves, ridge, where its door is along the front.
const CROFT := {"hx": 3.75, "hz": 2.7, "eave": 2.62, "ridge": 4.5, "door": 0.95}


static func draw(tm: TownMesh, h: Callable, at: Vector2, yaw: float, kind: String, seed_value: int) -> void:
	tm.push_at(Kit.on(h, at.x, at.y, UP), yaw)
	match kind:
		"croft": _croft(tm, seed_value)
		"mound": load("res://scripts/outpost/reach/places/mound_home.gd").draw(tm, seed_value)
		"tree": load("res://scripts/outpost/reach/places/tree_home.gd").draw(tm, seed_value)
		"barn": load("res://scripts/outpost/reach/places/farm_houses.gd").barn(tm, seed_value)
		"byre": load("res://scripts/outpost/reach/places/farm_houses.gd").byre(tm, seed_value)
	tm.weather(false)
	tm.pop()


static func finish(root: Node3D, h: Callable, at: Vector2, yaw: float, kind: String, seed_value: int) -> Node3D:
	var home := Node3D.new()
	home.name = "Home%d" % seed_value
	home.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Kit.on(h, at.x, at.y, UP))
	root.add_child(home)
	match kind:
		"croft":
			var c := CROFT
			_door(home, Vector3(c.door, 0, c.hz), seed_value, Rect2(-c.hx + T, -c.hz + T, (c.hx - T) * 2.0, (c.hz - T) * 2.0))
			_fire(home, Vector3(-c.hx + T + 0.75, 0.75, 0))
			TownFx.light(home, Vector3(0.9, 1.75, -0.7), Color(1.0, 0.76, 0.48), 0.45, 4.5)
			_smoke(home, Vector3(-c.hx + 0.42, 5.8, 0))
		"mound": load("res://scripts/outpost/reach/places/mound_home.gd").finish(home, seed_value)
		"tree": load("res://scripts/outpost/reach/places/tree_home.gd").finish(home, seed_value)
		"barn": load("res://scripts/outpost/reach/places/farm_houses.gd").barn_finish(home, seed_value)
		"byre": load("res://scripts/outpost/reach/places/farm_houses.gd").byre_finish(home, seed_value)
	return home


static var _haze: ShaderMaterial

## Damp wood in a small hearth: thinner than the town's.
static func _smoke(home: Node3D, at: Vector3) -> void:
	var smoke := TownFx.smoke(at)
	if _haze == null:
		_haze = smoke.mesh.surface_get_material(0).duplicate()
		_haze.set_shader_parameter("thick", 0.34)
		_haze.set_shader_parameter("by_day", 1.0)
		_haze.set_shader_parameter("full", 0.06)
		_haze.set_shader_parameter("color", Color(0.66, 0.65, 0.64))
	smoke.material_override = _haze
	smoke.scale = Vector3(1.0, 0.62, 1.0)
	home.add_child(smoke)


static func _fire(home: Node3D, at: Vector3) -> void:
	var l := TownFx.light(home, at, Color(1.0, 0.58, 0.28), 1.3, 5.5)
	l.shadow_enabled = true      # or it shines through the wall onto the grass behind the chimney
	l.distance_fade_shadow = 6.0      # each of its six sides draws the whole farm again
	l.distance_fade_length = 4.0


static func _door(home: Node3D, at: Vector3, seed_value: int, room: Rect2, swing := 100.0) -> void:
	var look := DoorDesigns.look("", "steading %d" % seed_value)
	look.make = "planks"
	look.top = ["low", "flat"][seed_value % 2]
	look.hinge = "plain"
	look.pull = ["latch", "rope"][seed_value % 2]
	look.motif = "none"
	look.shape = "none"
	look.band = 0
	look.trim = Color(0.27, 0.22, 0.175)
	look.size = 0.5
	look.metal = "iron"
	look.iron = Color(0.115, 0.078, 0.058)
	look.wood = [Color(0.40, 0.33, 0.26), Color(0.36, 0.28, 0.21), Color(0.43, 0.38, 0.32)][seed_value % 3]
	look.paint = [null, Color(0.24, 0.31, 0.33), null, Color(0.36, 0.20, 0.16)][seed_value % 4]
	TownDoor.make(home, "Door", Transform3D(Basis.IDENTITY, at), look, {"c": 0.60, "h": 2.02, "outer": 0.64, "top": 2.08, "back": -0.34, "front": -0.05, "hang": -0.28, "swing": swing, "room": room})


# ---------------------------------------------------------------- walls

## A field stone: rolled by ice and rain, all its edges gone.
static func _stone(tm: TownMesh, c: Vector3, size: Vector3, turn := Vector3.ZERO, rows := 4, key := "field_stone") -> void:
	var sz := Vector3(maxf(snappedf(size.x, 0.12), 0.06), maxf(snappedf(size.y, 0.12), 0.06), maxf(snappedf(size.z, 0.12), 0.06))
	var id := absi(hash(Vector3i(tm.xf * c * 64.0)) + tm.blocks_laid * 7)
	tm.blocks_laid += 1
	var thin := minf(sz.x, minf(sz.y, sz.z))
	var sh := Stones.shape(sz, id % 9, 0.10, 3 + (id / 9) % 4, thin * 0.24, clampf(thin * 0.10, 0.006, 0.03), rows)
	Stones._lay(tm, key, sh, tm.xf * Transform3D(Basis.from_euler(turn * (PI / 180.0)) * Basis.from_scale(size / sz), c), Transform2D(0.0, Vector2(50.0 + 100.0 * (id % 61), 0.0)), 0.0, sz.y)


## Metres over the plaster, the mud and the floor of the house drawn since `was`, whatever they were drawn with: the
## shader lets damp, soot and cracks run on from one to the next. The wall with the hearth lies about x = 100.
static func _settle(tm: TownMesh, was: Dictionary, hearth: float, round_ := 0.0, flat_front := true) -> void:
	var back := tm.xf.affine_inverse()
	for key: String in was:
		var s := tm._surf(key)
		var v: PackedVector3Array = s.v
		var uv: PackedVector2Array = s.uv
		for i in range(was[key], v.size(), 3):
			var p := [back * v[i], back * v[i + 1], back * v[i + 2]]
			var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).abs()
			var mid: Vector3 = (p[0] + p[1] + p[2]) / 3.0
			for k in 3:
				var q: Vector3 = p[k]
				if key == "earth_floor":
					uv[i + k] = Vector2(q.x, q.z)
				elif round_ > 0.0 and flat_front and mid.z >= round_ * 0.9:
					uv[i + k] = Vector2(q.x - 200.0, q.y)
				elif round_ > 0.0:      # a round room: metres round it, from the back
					var turn := atan2(-q.x, -q.z)
					if absf(turn - atan2(-mid.x, -mid.z)) > PI:
						turn -= signf(turn) * TAU
					uv[i + k] = Vector2(turn * round_ - 200.0, q.y)
				elif n.y > maxf(n.x, n.z) * 1.5:
					uv[i + k] = Vector2(q.x + 60.0, q.y + q.z * 0.2)
				elif absf(mid.z) > 1.5 and n.z > n.x:      # the long walls
					uv[i + k] = Vector2(q.x + (40.0 if mid.z > 0.0 else 0.0), q.y)
				elif mid.x < hearth and n.x > n.z * 0.4 or mid.x < hearth - 0.5:
					uv[i + k] = Vector2(100.0 + q.z, q.y)
				elif mid.x < hearth:
					uv[i + k] = Vector2(100.0 + q.z + signf(q.z) * (hearth - q.x), q.y)      # round the side of the hood
				elif n.x > n.z:
					uv[i + k] = Vector2(q.z + 20.0, q.y)
				else:
					uv[i + k] = Vector2(q.x + (40.0 if mid.z > 0.0 else 0.0), q.y)
		s.uv = uv


## Its wood is as old as the house: what was drawn since `was` in clean wood is that, darkened by hands and smoke.
const HANDLED := {"wood": "house_wood", "wood_dark": "house_wood_dark", "timber": "house_wood_dark", "timber_old": "house_wood_dark"}
static func _handle(tm: TownMesh, was: Dictionary) -> void:
	for key: String in was:
		var s := tm._surf(key)
		var to := tm._surf(HANDLED[key])
		for part: String in ["v", "n", "uv"]:
			to[part].append_array(s[part].slice(was[key]))
			s[part] = s[part].slice(0, was[key])
		if s.v.is_empty():
			tm._surfaces.erase(key)


## One side of a house, seen from outside: x along it, y up, +Z out. Field stones in clay outside, limewash inside.
## top.call(x): how high it stands. holes: [x0, x1, y0, y1]. inner: half its length inside.
static func _wall(tm: TownMesh, half: float, inner: float, top: Callable, holes: Array, seed_value: int, wash := "croft_wash") -> void:
	var r := J.dice(seed_value)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.55
	# the clay they lie in
	_face(tm, half - 0.02, -0.7, top, holes, "clay_daub", 0.2, func(x: float, y: float) -> float: return CLAY + 0.018 * noise.get_noise_2d(x * 9.0, y * 9.0), 1.0)
	var was := {"field_stone": tm._surf("field_stone").v.size()}
	var y := -0.62
	var high := 0.0
	var course := 0
	var laid: Array[Rect2] = []
	while y < 6.0:
		high = r.randf_range(0.17, 0.25) if y > 0.5 else r.randf_range(0.26, 0.36)
		var x := -half - (0.0 if course % 2 else r.randf_range(0.02, 0.1))
		var any := false
		while x < half - 0.02:
			var w := r.randf_range(0.20, 0.38) if r.randf() < 0.55 else r.randf_range(0.38, 0.66)
			if y < 0.3:
				w *= 1.35
			if half - x - w < 0.16:
				w = half - x + 0.03
			var x0 := x
			var x1 := x + w
			x = x1
			var wave := 0.05 * noise.get_noise_2d((x0 + x1) * 0.5 * 1.3, course * 0.4)
			var mid := y + high * 0.5 + wave
			for hole: Array in holes:
				var q := hole if float(hole[2]) > 0.3 else ([hole[0] - 0.01, hole[1] + 0.01, hole[2], hole[3] - 0.14] if mid < 2.05 else [hole[0] - 0.34, hole[1] + 0.34, 2.05, hole[3] + 0.42])      # (a door has posts and a lintel)
				if mid > float(q[2]) - 0.05 and mid < float(q[3]) + 0.02:
					if x0 < q[0] and x1 > q[0]:
						x1 = float(q[0]) - 0.035
					elif x0 >= float(q[0]) - 0.01 and x0 < q[1]:
						x0 = float(q[1]) + 0.035
			if x1 - x0 < 0.09:
				continue
			var m := (x0 + x1) * 0.5
			var room: float = float(top.call(m)) - (mid - high * 0.5)
			if room < 0.1:
				continue
			any = true
			var tall := minf(high * r.randf_range(1.0, 1.2), room)
			_stone(tm, Vector3(m, mid - high * 0.5 + tall * 0.5, -0.155 + r.randfn(0, 0.016)), Vector3(x1 - x0 + 0.035, tall, r.randf_range(0.30, 0.40)),
				Vector3(r.randfn(0, 3.0), r.randfn(0, 4.0), r.randfn(0, 3.2)), 4)
			laid.append(Rect2(x0, mid - high * 0.5, x1 - x0, tall).grow(-0.025))
		if not any and y > 0.5:
			break
		y += high
		course += 1
	# wherever a gap was left, a small one is driven in
	var gy := 0.0
	while gy < 6.0:
		var gx := -half + 0.05
		while gx < half - 0.05:
			var p := Vector2(gx + r.randfn(0, 0.015), gy + r.randfn(0, 0.015))
			gx += 0.095
			if p.y > float(top.call(p.x)) - 0.08 or laid.any(func(b: Rect2) -> bool: return b.has_point(p)) or holes.any(func(q: Array) -> bool: return Rect2(q[0], q[2], q[1] - q[0], q[3] - q[2]).grow(0.06 if float(q[2]) > 0.3 or p.y < 2.0 else 0.34).has_point(p)):
				continue
			var s := Vector2(r.randf_range(0.10, 0.19), r.randf_range(0.07, 0.12))
			laid.append(Rect2(p - s * 0.5, s).grow(0.02))
			_stone(tm, Vector3(p.x, p.y, -0.072), Vector3(s.x, s.y, 0.13), Vector3(r.randfn(0, 8), r.randfn(0, 8), r.randfn(0, 14)), 2)
		gy += 0.07
	for k in int(half * 2.4):      # the biggest lie at the foot, proud of it, half in the ground
		var px := lerpf(-half, half, r.randf())
		if holes.any(func(q: Array) -> bool: return float(q[2]) < 0.3 and px > float(q[0]) - 0.3 and px < float(q[1]) + 0.3):
			continue
		var big := r.randf_range(0.26, 0.62)
		_stone(tm, Vector3(px, -UP - 0.02 + big * 0.10, 0.03), Vector3(big * 1.3, big * 0.75, 0.30), Vector3(r.randf_range(-24, -6), r.randfn(0, 12), r.randfn(0, 7)), 4)
	_open_side(tm, was)
	# inside: limed every spring over the lumps of it, sooty toward the top, splashed at the foot
	_face(tm, inner + 0.06, -0.05, top, holes, wash, 0.24, func(px: float, py: float) -> float: return -T + 0.022 * noise.get_noise_2d(px * 3.4 + 40.0, py * 3.4) + 0.012 * noise.get_noise_2d(px * 9.0, py * 9.0), -1.0)
	for q: Array in holes:
		_reveal(tm, q, wash)
	# what you bump into
	var at := -half
	for q: Array in holes + [[half, half, 0, 0]]:
		var gap := float(q[2]) < 0.3
		if gap or q[0] == half:
			if float(q[0]) - at > 0.05:
				var c := (at + float(q[0])) * 0.5
				var t := minf(float(top.call(at + 0.05)), float(top.call(float(q[0]) - 0.05)))
				tm.add_shape(TownMesh.box_shape(Vector3(float(q[0]) - at, t + 0.7, T)), Transform3D(Basis(), Vector3(c, (t - 0.7) * 0.5, -T * 0.5)), "stone")
			at = q[1]
			if gap:
				var t: float = minf(float(top.call(q[0])), float(top.call(q[1])))
				tm.add_shape(TownMesh.box_shape(Vector3(float(q[1]) - float(q[0]), t - float(q[3]), T)), Transform3D(Basis(), Vector3((float(q[0]) + float(q[1])) * 0.5, (t + float(q[3])) * 0.5, -T * 0.5)), "stone")


## Of the stones drawn since `was`, only what stands out of the clay is ever seen: the rest (half of them) goes.
static func _open_side(tm: TownMesh, was: Dictionary) -> void:
	var back := tm.xf.affine_inverse()
	for key: String in was:
		var s := tm._surf(key)
		var from: int = was[key]
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in range(from, s.v.size(), 3):
			var p: Vector3 = back * s.v[i]
			var q: Vector3 = back * s.v[i + 1]
			var o: Vector3 = back * s.v[i + 2]
			if maxf(p.z, maxf(q.z, o.z)) < CLAY - 0.018 or (o - p).cross(q - p).normalized().z < -0.15:
				continue
			for k in 3:
				v.append(s.v[i + k])
				n.append(s.n[i + k])
				uv.append(s.uv[i + k])
		s.v = (s.v as PackedVector3Array).slice(0, from) + v
		s.n = (s.n as PackedVector3Array).slice(0, from) + n
		s.uv = (s.uv as PackedVector2Array).slice(0, from) + uv


const CLAY := -0.034      # how far the clay lies behind the face of a wall

## A lumpy face over a wall with its openings left out, `way` +1 seen from outside.
static func _face(tm: TownMesh, half: float, y0: float, top: Callable, holes: Array, mat: String, cell: float, deep: Callable, way: float) -> void:
	var xs := _cuts(-half, half, cell, holes, 0)
	var high := 0.0
	for x: float in xs:
		high = maxf(high, top.call(x))
	var ys := _cuts(y0, high, cell, holes, 2)
	var at := func(x: float, y: float) -> Vector3:
		var t: float = minf(y, top.call(x))
		return Vector3(x, t, deep.call(x, t))
	var normal := func(x: float, y: float) -> Vector3:
		return Vector3(float(deep.call(x - 0.04, y)) - float(deep.call(x + 0.04, y)), float(deep.call(x, y - 0.04)) - float(deep.call(x, y + 0.04)), 0.08).normalized() * way
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var mx: float = (xs[i] + xs[i + 1]) * 0.5
			var my: float = (ys[j] + ys[j + 1]) * 0.5
			if ys[j] >= maxf(top.call(xs[i]), top.call(xs[i + 1])):
				continue
			if holes.any(func(q: Array) -> bool: return mx > q[0] and mx < q[1] and my > q[2] and my < q[3]):
				continue
			var p := [at.call(xs[i], ys[j]), at.call(xs[i + 1], ys[j]), at.call(xs[i + 1], ys[j + 1]), at.call(xs[i], ys[j + 1])]
			tm.quad(p[0], p[1], p[2], p[3], mat, p.map(func(v: Vector3) -> Vector2: return Vector2(v.x * way, v.y)), p.map(func(v: Vector3) -> Vector3: return normal.call(v.x, v.y)))


static func _cuts(a: float, b: float, cell: float, holes: Array, k: int) -> Array:
	var out := [a, b]
	for q: Array in holes:
		for e: float in [q[k], q[k + 1]]:
			if e > a + 0.01 and e < b - 0.01 and not out.has(e):
				out.append(e)
	out.sort()
	var all := []
	for i in out.size() - 1:
		var n := maxi(1, ceili((float(out[i + 1]) - float(out[i])) / cell))
		for q in n:
			all.append(lerpf(out[i], out[i + 1], float(q) / n))
	all.append(b)
	return all


## The sides of an opening, limed like the room.
static func _reveal(tm: TownMesh, q: Array, wash: String) -> void:
	var x0: float = q[0]
	var x1: float = q[1]
	var y0: float = q[2]
	var y1: float = q[3]
	var a := -T - 0.01
	var b := CLAY
	for e: Array in [[Vector3(x0, y0, a), Vector3(x0, y1, a), Vector3(x0, y1, b), Vector3(x0, y0, b), Vector3.RIGHT], [Vector3(x1, y0, a), Vector3(x1, y1, a), Vector3(x1, y1, b), Vector3(x1, y0, b), Vector3.LEFT],
			[Vector3(x0, y1, a), Vector3(x1, y1, a), Vector3(x1, y1, b), Vector3(x0, y1, b), Vector3.DOWN], [Vector3(x0, y0, a), Vector3(x1, y0, a), Vector3(x1, y0, b), Vector3(x0, y0, b), Vector3.UP]]:
		if e[4] == Vector3.UP and y0 < 0.3:
			continue
		tm.quad(e[0], e[1], e[2], e[3], wash, [], [e[4], e[4], e[4], e[4]])


## A small window deep in such a wall: bad old glass in a frame somebody made with a knife, one shutter that still shuts.
static func _window(tm: TownMesh, q: Array, seed_value: int, keep := "") -> void:
	var r := J.dice(seed_value)
	var c := Vector3((float(q[0]) + float(q[1])) * 0.5, (float(q[2]) + float(q[3])) * 0.5, 0)
	var ww: float = q[1] - q[0]
	var wh: float = q[3] - q[2]
	tm.weather()
	for sx: float in [-1.0, 1.0]:
		J.plank(tm, c + Vector3(sx * (ww * 0.5 - 0.03), 0, -0.245), Vector3(0.075, wh + 0.02, 0.09), "timber_old", seed_value + int(sx))
	for sy: float in [-1.0, 1.0]:
		J.plank(tm, c + Vector3(0, sy * (wh * 0.5 - 0.03), -0.245), Vector3(ww, 0.075, 0.09), "timber_old", seed_value + 4 + int(sy))
	J.beam(tm, c + Vector3(-ww * 0.5 - 0.24, wh * 0.5 + 0.07, -0.13), c + Vector3(ww * 0.5 + 0.22, wh * 0.5 + 0.09, -0.13), 0.32, 0.15, "timber_old", seed_value + 9)
	tm.weather(false)
	# no glass out here: withies woven across, each bent by hand
	for k in 4:
		var x := lerpf(-ww * 0.5, ww * 0.5, (k + 1) / 5.0) + r.randfn(0, 0.012)
		tm.tube([c + Vector3(x, -wh * 0.5, -0.245), c + Vector3(x + 0.012, -wh * 0.17, -0.258 + 0.026 * (k % 2)), c + Vector3(x - 0.01, wh * 0.17, -0.232 - 0.026 * (k % 2)), c + Vector3(x, wh * 0.5, -0.245)], [0.012, 0.011, 0.011, 0.009], "bark_felled", 6)
	for k in 3:
		var y := lerpf(-wh * 0.5, wh * 0.5, (k + 1) / 4.0) + r.randfn(0, 0.012)
		tm.tube([c + Vector3(-ww * 0.5, y, -0.245), c + Vector3(-ww * 0.17, y + 0.01, -0.232 - 0.026 * (k % 2)), c + Vector3(ww * 0.17, y - 0.01, -0.258 + 0.026 * (k % 2)), c + Vector3(ww * 0.5, y, -0.245)], [0.010, 0.011, 0.010, 0.009], "bark_felled", 6)
	_stone(tm, c + Vector3(0.01, -wh * 0.5 - 0.05, -0.05), Vector3(ww + 0.22, 0.11, 0.36), Vector3(6, 1, r.randfn(0, 1.5)), 5)
	var way := 1.0 if seed_value % 2 else -1.0
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-way * r.randf_range(8, 30))) * Basis(Vector3.BACK, r.randfn(0, 0.035)), c + Vector3(way * (ww * 0.5 + 0.03), 0, 0.07)))
	tm.weather()
	StreetArt.shutter(tm, ww * 0.96, wh + 0.1, way, ["shutter_bare", "shutter_slate", "shutter_clay", "shutter_moss"][r.randi() % 4], r.randi() % 3, seed_value)
	tm.weather(false)
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(ww, wh, 0.1)), Transform3D(Basis(), c + Vector3(0, 0, -0.245)), "wood")
	# inside: a deep sill, and what stands on it
	tm.push(Transform3D(Basis(Vector3.UP, PI), c + Vector3(0, 0, -0.29)))
	J.plank(tm, Vector3(0, -wh * 0.5 + 0.02, 0.17), Vector3(ww + 0.12, 0.045, 0.34), "wood", seed_value + 14, {"arris": 0.016, "rough": 0.008})
	var on := -wh * 0.5 + 0.045
	match keep:
		"candle": W.candle(tm, Vector3(0.1, on, 0.16), 0.12)
		"pot": tm.pot("planter", Vector3(-0.08, on, 0.16), seed_value % 97, 1.0, {"size": 0.19, "plant": "spikes", "moss": 0.0, "collide": false}, 1.0)
		"jar": W.jar(tm, Vector3(-0.12, on, 0.16), "clay", 0.7)
		"bottles":
			W.bottle(tm, Vector3(-0.14, on, 0.16), "glass_green", 0.8)
			W.bottle(tm, Vector3(0.0, on, 0.18), "glass_amber", 0.6)
	tm.pop()


## Where the lime has come off: a ragged hole in it with the stones and the daub of the wall looking out. In a wall's own
## frame seen from inside (+Z into the room), its middle at p.
static func _scar(tm: TownMesh, p: Vector3, big: float, seed_value: int, wash := "croft_wash") -> void:
	var r := J.dice(seed_value)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.8
	var rim := func(a: float) -> float: return big * (0.85 + 0.60 * noise.get_noise_2d(cos(a) * 0.9 + 5.0, sin(a) * 0.9) + 0.07 * noise.get_noise_2d(cos(a) * 2.6, sin(a) * 2.6 + 9.0) + 0.05 * noise.get_noise_2d(cos(a) * 14.0, sin(a) * 14.0))
	tm.push_at(p)
	J.sheet(tm, 72, 3, "clay_daub", Vector3.BACK, Vector2.ONE, func(u: float, v: float) -> Vector3:
		var q: float = (float(rim.call(u * TAU)) + 0.01) * v
		return Vector3(cos(u * TAU) * q * 1.25, sin(u * TAU) * q, 0.026 + 0.008 * noise.get_noise_2d(q * 20.0, u * 30.0)))
	J.sheet(tm, 72, 6, wash, Vector3.BACK, Vector2.ONE, func(u: float, v: float) -> Vector3:      # it has come away from the wall here, and broken
		var q: float = float(rim.call(u * TAU)) + [-0.004, 0.0, 0.008, 0.04, 0.09, 0.15, 0.22][roundi(v * 6.0)]
		return Vector3(cos(u * TAU) * q * 1.25, sin(u * TAU) * q, [0.020, 0.050, 0.055, 0.048, 0.031, 0.012, -0.03][roundi(v * 6.0)]))
	var y := -big * 1.2
	while y < big * 1.2:      # course on course, as in the rest of the wall
		var high := r.randf_range(0.09, 0.15)
		var x := -big * 1.7 - r.randf() * 0.1
		while x < big * 1.7:
			var w := r.randf_range(0.10, 0.26)
			var mid := Vector2((x + w * 0.5) / 1.25, y + high * 0.5)
			if mid.length() + maxf(w * 0.16, high * 0.18) < float(rim.call(atan2(mid.y, mid.x))):
				_stone(tm, Vector3(x + w * 0.5, y + high * 0.5, 0.012), Vector3(w * 1.06, high * 1.06, 0.075), Vector3(0, 0, r.randfn(0, 4)), 4, "house_stone")
			x += w
		y += high
	tm.pop()


## A chimney of the same stones through the roof, two slates set over it against the rain.
static func _chimney(tm: TownMesh, at: Vector3, top: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var y := at.y
	tm.box(Vector3(at.x, (at.y + top) * 0.5, at.z), Vector3(0.56, top - at.y, 0.66), "ancient_bed", Vector3.ZERO, false)
	while y < top:
		var high := r.randf_range(0.17, 0.27)
		var t := (y - at.y) / (top - at.y)
		var hx := lerpf(0.42, 0.34, t)
		var hz := lerpf(0.52, 0.41, t)
		var turn := r.randf() * 0.5
		for k in 9:
			var a := TAU * (k + turn) / 9.0
			var c := Vector2(clampf(cos(a) * 1.35, -1, 1) * hx, clampf(sin(a) * 1.35, -1, 1) * hz)
			_stone(tm, Vector3(at.x + c.x * 0.86, y + high * 0.5, at.z + c.y * 0.86), Vector3(r.randf_range(0.26, 0.38), high * 1.1, r.randf_range(0.24, 0.32)), Vector3(r.randfn(0, 4), r.randi() % 4 * 90.0 + r.randfn(0, 8), r.randfn(0, 4)), 4)
		y += high
	for k in 5:      # the cap stands on what was at hand, and the smoke goes out between
		var c: Vector2 = [Vector2(-0.24, -0.31), Vector2(0.23, -0.33), Vector2(0.25, 0.30), Vector2(-0.22, 0.33), Vector2(-0.26, 0.02)][k]
		_stone(tm, Vector3(at.x + c.x, top + 0.16, at.z + c.y), Vector3(r.randf_range(0.16, 0.26), 0.36, r.randf_range(0.15, 0.22)), Vector3(r.randfn(0, 4), r.randf() * 90.0, r.randfn(0, 4)), 4)
	_stone(tm, Vector3(at.x + 0.02, top + 0.36, at.z), Vector3(0.86, 0.10, 0.98), Vector3(4, 7, -5), 6)
	tm.add_shape(TownMesh.box_shape(Vector3(0.8, top - at.y, 0.95)), Transform3D(Basis(), Vector3(at.x, (top + at.y) * 0.5, at.z)), "stone")


## A floor of trodden earth, flat stones where the most feet go. open: where the stones lie, [x, z, radius].
static func _floor(tm: TownMesh, hx: float, hz: float, seed_value: int, flags: Array, round_ := false) -> void:
	var r := J.dice(seed_value)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	J.sheet(tm, 48, 34, "earth_floor", Vector3.UP, Vector2(hx * 2.0, hz * 2.0), func(u: float, v: float) -> Vector3:
		var x := lerpf(-hx, hx, u)
		var z := lerpf(-hz, hz, v)
		if round_:
			var s := maxf(absf(x), absf(z)) / maxf(Vector2(x, z).length(), 0.001)
			return Vector3(x * s, 0.004 + 0.045 * noise.get_noise_2d(x * 70.0, z * 70.0) + 0.012 * noise.get_noise_2d(x * 300.0, z * 300.0), z * s)
		return Vector3(x, 0.004 + 0.045 * noise.get_noise_2d(x * 70.0, z * 70.0) + 0.012 * noise.get_noise_2d(x * 300.0, z * 300.0) + 0.05 * smoothstep(0.35, 0.0, minf(hx - absf(x), hz - absf(z))), z))
	tm.add_shape(TownMesh.box_shape(Vector3(hx * 2.0 + 0.3, 0.5, hz * 2.0 + 0.3)), Transform3D(Basis(), Vector3(0, -0.245, 0)), "earth")
	for f: Array in flags:
		var n := int(float(f[2]) * float(f[2]) * 11.0)
		var put := []
		for k in n * 5:
			var q := Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * float(f[2]) + Vector2(f[0], f[1])
			var s := r.randf_range(0.30, 0.62)
			if absf(q.x) > hx - 0.16 or absf(q.y) > hz - 0.16 or put.any(func(e: Vector3) -> bool: return Vector2(e.x, e.y).distance_to(q) < (e.z + s) * 0.46):
				continue
			put.append(Vector3(q.x, q.y, s))
			_stone(tm, Vector3(q.x, -0.058, q.y), Vector3(s, 0.18, s * r.randf_range(0.7, 0.95)), Vector3(r.randfn(0, 1.0), r.randf() * 360.0, r.randfn(0, 1.0)), 5, "house_stone")
	for k in 70:      # grit trodden into it, thickest by the walls
		var q := Vector2(r.randf_range(-hx, hx), (hz - absf(r.randfn(0, 0.35))) * (1.0 if r.randf() < 0.5 else -1.0) if k % 3 else r.randf_range(-hz, hz))
		var s := r.randf_range(0.015, 0.05)
		if absf(q.y) < hz - 0.03 and not (round_ and q.length() > hx - 0.3):
			tm.blob(Vector3(q.x, 0.004 + 0.05 * smoothstep(0.35, 0.0, hz - absf(q.y)), q.y), Vector3(s, s * 0.4, s * 0.8), "river_stone", 6, 4)
	for k in 9:      # straw that came in on boots, and lies where it was dropped
		var c := Vector2(r.randf_range(-hx, hx), r.randf_range(-hz, hz)) * (0.6 if round_ else 0.9)
		for q in r.randi_range(3, 16):
			var a := Vector3(clampf(c.x + r.randfn(0, 0.16), -hx, hx), 0.022 + r.randf() * 0.012, clampf(c.y + r.randfn(0, 0.13), -hz, hz))
			var d := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * r.randf_range(0.02, 0.10)
			tm.tube([a - d, a + Vector3(d.z * 0.2, 0.006, -d.x * 0.2), a + d], [0.0022, 0.0022, 0.0015], "straw", 3)


# ---------------------------------------------------------------- the croft

static func _croft(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value * 31 + 7)
	var was := {}
	for key: String in ["croft_wash", "clay_daub", "earth_floor"]:
		was[key] = tm._surf(key).v.size()
	var wood := {}
	for key: String in HANDLED:
		wood[key] = tm._surf(key).v.size()
	var c := CROFT
	var hx: float = c.hx
	var hz: float = c.hz
	var ix := hx - T
	var iz := hz - T
	var eave: float = c.eave
	var ridge: float = c.ridge
	var flat := func(_x: float) -> float: return eave + 0.06
	var gable := func(x: float) -> float: return StrawRoof.under(hz, eave, ridge, x) - 0.10
	var door: float = c.door
	var front := [[-2.05, -1.35, 1.02, 1.72], [door - 0.72, door + 0.72, -0.06, 2.19], [2.22, 2.80, 1.08, 1.70]]
	var back := [[-1.0, -0.3, 1.05, 1.75]]
	tm.push_at(Vector3(0, 0, hz), 0)
	_wall(tm, hx, ix, flat, front, seed_value * 11 + 1)
	_window(tm, front[0], seed_value * 13 + 1, "pot")
	_window(tm, front[2], seed_value * 13 + 2, "jar")
	tm.weather()
	for sx: float in [-1.0, 1.0]:      # two posts out of the wood, as they grew
		J.beam(tm, Vector3(door + sx * 0.72, -0.14, -0.15), Vector3(door + sx * 0.715, 2.2, -0.16), 0.17, 0.26, "timber_old", seed_value + 6 + int(sx), {"up": Vector3.BACK})
	J.beam(tm, Vector3(door - 1.05, 2.25, -0.17), Vector3(door + 1.05, 2.28, -0.17), 0.40, 0.24, "timber_old", seed_value + 3)
	tm.weather(false)
	J.beam(tm, Vector3(door - 1.0, 2.29, -0.485), Vector3(door + 1.0, 2.28, -0.485), 0.20, 0.19, "timber_old", seed_value + 4, {"arris": 0.03, "rough": 0.012})
	J.beam(tm, Vector3(door - 0.7, 2.13, -0.22), Vector3(door + 0.7, 2.14, -0.22), 0.20, 0.13, "timber_old", seed_value + 5)      # packs the frame under the lintel
	_stone(tm, Vector3(door, -0.07, 0.22), Vector3(1.5, 0.16, 0.66), Vector3(1.0, 3, 0.6), 7)
	tm.pop()
	tm.push_at(Vector3(0, 0, -hz), 180)
	_wall(tm, hx, ix, flat, back, seed_value * 11 + 2)
	_window(tm, back[0], seed_value * 13 + 3, "bottles")
	tm.pop()
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3(s * hx, 0, 0), 90.0 * s)
		_wall(tm, hz, iz, gable, [], seed_value * 11 + 5 + int(s))
		tm.pop()
	StrawRoof.lay(tm, hx, hz, eave, ridge, seed_value * 17 + 3)
	_chimney(tm, Vector3(-hx + 0.42, ridge - 0.9, 0), 5.55, seed_value * 7 + 2)
	_floor(tm, ix, iz, seed_value, [[door, iz - 0.3, 0.95], [-ix + 0.85, 0.0, 0.92]])
	# two tie beams from wall to wall, and what hangs from them
	for x: float in [-1.15, 1.35]:
		Kit.limb(tm, [Vector3(x, 2.50, -iz - 0.2), Vector3(x + 0.05, 2.56, 0.0), Vector3(x - 0.02, 2.52, iz + 0.2)], 0.105, 0.09, "timber_old", seed_value + int(x * 9.0), 11, 0.14, 0.5)
		for sz: float in [-1.0, 1.0]:      # each end on a stone of its own
			_stone(tm, Vector3(x, 2.35, sz * (iz - 0.04)), Vector3(0.34, 0.15, 0.30), Vector3(sz * 4.0, r.randfn(0, 4), r.randfn(0, 3)), 4, "house_stone")
	_hang(tm, -1.15, iz, r)
	_hang(tm, 1.35, iz, r)
	# the hearth end
	tm.push_at(Vector3(-ix, 0, 0), 90)
	_hearth(tm, iz, func(z: float) -> float: return StrawRoof.under(hz, eave, ridge, z), seed_value)
	tm.pop()
	tm.push_at(Vector3(-ix, 0, 1.52), 90)
	_logs(tm, 0.95, 5, seed_value + 3)
	tm.pop()
	_rag_rug(tm, Vector3(-1.06, 0.006, 0.12), 0.62, seed_value)
	F.chair(tm, Vector3(-1.5, 0, -0.92), -42)
	# a few pots on two boards, then the table under the back window
	tm.push_at(Vector3(-1.95, 0, -iz), 0)
	_boards(tm, 1.15, seed_value)
	tm.pop()
	F.table(tm, Vector3(0.70, 0, -1.52), 0, Vector2(1.35, 0.78), false, null)
	_meal(tm, Vector3(0.70, 0.78, -1.52), r)
	F.stool(tm, Vector3(0.35, 0, -0.85))
	tm.push(Transform3D(Basis.from_euler(Vector3(0.0, 1.9, 0.0)).scaled(Vector3(0.92, 0.84, 0.95)), Vector3(1.20, 0, -0.74)))
	F.stool(tm, Vector3.ZERO)
	tm.pop()
	# the bed in the far corner, a box for everything one owns at its foot
	_pallet(tm, Vector3(ix - 0.56, 0, -iz + 1.06), seed_value)
	_box(tm, Vector3(ix - 0.36, 0, 0.66), -90, seed_value)
	_bedside(tm, Vector3(ix, 0, -iz + 1.05), -90, seed_value)
	_stone(tm, Vector3(door, -0.055, hz - 0.36), Vector3(1.5, 0.14, 0.62), Vector3(0.5, 2, 0), 5, "house_stone")
	W.boots(tm, Vector3(ix - 1.22, 0.0, -iz + 1.7), 160)
	for e: Array in [[Vector3(-0.55, 1.42, -iz), 0.0, 0.30], [Vector3(1.85, 0.42, -iz), 0.0, 0.30], [Vector3(ix, 0.5, 1.45), -90.0, 0.36], [Vector3(-0.62, 0.40, iz), 180.0, 0.30], [Vector3(-ix, 2.2, -1.35), 90.0, 0.3], [Vector3(ix, 2.75, 0.55), -90.0, 0.4]]:
		tm.push_at(e[0], e[1])
		_scar(tm, Vector3.ZERO, e[2], seed_value * 7 + int((e[0] as Vector3).x * 10.0))
		tm.pop()
	# by the door: what one puts on and takes along
	W.cloak_on_peg(tm, Vector3(2.02, 1.72, iz), 180, ["cloth_brown", "cloth_moss", "cloth_slate"][seed_value % 3])
	W.hat_on_peg(tm, Vector3(2.98, 1.82, iz), 180)
	W.broom(tm, Vector3(-0.15, 0, iz - 0.12), 180, 10)
	W.sack(tm, Vector3(ix - 0.34, 0, iz - 0.34), 30, "hessian", 1.1)
	W.sack(tm, Vector3(ix - 0.78, 0, iz - 0.26), 200, "hessian", 0.85, true)
	_trade(tm, Vector3(-1.72, 0, 1.28), seed_value, r)
	_handle(tm, wood)
	# outside
	_dooryard(tm, hx, hz, door, seed_value)
	_settle(tm, was, -ix + 0.9)


## What hangs from a beam over x: herbs, onions, a net of something for the winter.
static func _hang(tm: TownMesh, x: float, iz: float, r: RandomNumberGenerator) -> void:
	var z := -iz + 0.3
	var coil := r.randf() < 0.7
	while z < iz - 0.25:
		z += r.randf_range(0.07, 0.16) if r.randf() < 0.55 else r.randf_range(0.5, 1.0)      # in bunches
		if absf(z - 0.9) < 0.55 and x > 0.0:      # (not over the way in)
			continue
		if absf(z) > iz - 0.25:
			break
		var top := Vector3(x + r.randfn(0, 0.03), 2.44, z)
		tm.tube([top + Vector3(0, 0.13, 0), top], [0.005, 0.005], "rope", 4)
		if coil and r.randf() < 0.3:
			coil = false
			W.hanging_coil(tm, top + Vector3(0.06, 0, 0), 0.13)
		else:
			_bunch(tm, top, r)


## The hearth of such a house, +Z into the room: two piers of stones, a beam over them black from it, and a hood of wattle
## and daub that leans back to the chimney. half: to the side walls. roof.call(x): how high the roof is there.
static func _hearth(tm: TownMesh, half: float, roof: Callable, seed_value: int) -> void:
	var r := J.dice(seed_value * 5 + 1)
	const WIDE := 0.98      # half of it
	tm.box(Vector3(0, 0.62, 0.02), Vector3(1.5, 1.3, 0.05), "clay_daub", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 0.77, 0.6, 0.30), Vector3(0.30, 1.2, 0.50), "clay_daub", Vector3.ZERO, false)
		var y := -0.03
		while y < 1.14:
			var high := minf(r.randf_range(0.13, 0.22), 1.2 - y)
			var cut := r.randf_range(0.36, 0.64)
			for q: Array in ([[0.0, cut], [cut, 1.0]] if r.randf() < 0.55 else [[0.0, 1.0]]):
				var x0 := lerpf(0.55, WIDE, q[0])
				var x1 := lerpf(0.55, WIDE, q[1])
				_stone(tm, Vector3(sx * (x0 + x1) * 0.5, y + high * 0.5, 0.45), Vector3(x1 - x0 + 0.015, high * 1.04, 0.30), Vector3(r.randfn(0, 2), r.randfn(0, 4), r.randfn(0, 3)), 3, "house_stone")
			for z: float in [0.12, 0.34]:      # its sides, toward the room and toward the fire
				_stone(tm, Vector3(sx * (WIDE - 0.10), y + high * 0.5, z), Vector3(0.24, high * 1.04, 0.25), Vector3(r.randfn(0, 3), r.randfn(0, 5), r.randfn(0, 2)), 3, "house_stone")
				_stone(tm, Vector3(sx * 0.63, y + high * 0.5, z), Vector3(0.22, high * 1.04, 0.25), Vector3(r.randfn(0, 3), r.randfn(0, 5), r.randfn(0, 2)), 3, "house_stone")
			y += high
	J.beam(tm, Vector3(-WIDE - 0.14, 1.27, 0.42), Vector3(WIDE + 0.16, 1.29, 0.42), 0.40, 0.25, "wood_dark", seed_value + 31, {"arris": 0.045, "rough": 0.016, "bow": Vector3(0, 0.03, 0)})
	# the hood: soot above the beam, lime over it that nobody has managed to keep white
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	var top: float = roof.call(0.0) + 0.1
	var hood := func(u: float, v: float) -> Vector3:
		var w := lerpf(WIDE + 0.02, 0.50, smoothstep(0.0, 0.75, v))
		var d := lerpf(0.60, 0.40, smoothstep(0.0, 0.8, v))
		var a := (u - 0.5) * 2.0 * (w + d)      # round three sides of it
		var p := Vector3(clampf(a, -w, w), lerpf(1.39, top, v), d - maxf(absf(a) - w, 0.0))
		var round_ := smoothstep(0.12, 0.0, absf(absf(a) - w)) * 0.035
		return p - Vector3(signf(a) * round_, 0, round_) + Vector3(0.018 * noise.get_noise_2d(a * 90.0, v * 200.0), 0, 0.03 * noise.get_noise_2d(a * 60.0, v * 130.0 + 50.0))
	J.sheet(tm, 30, 16, "croft_wash", Vector3.BACK, Vector2(3.2, 3.0), hood)
	_scar(tm, Vector3(0.32, 2.15, 0.455), 0.24, seed_value + 91)
	# what stands on the beam
	W.candle(tm, Vector3(-0.72, 1.41, 0.52), 0.12)
	tm.pot("jar", Vector3(0.70, 1.41, 0.50), seed_value % 50, 0.42, {"moss": 0.0, "collide": false}, 0.7)
	W.skull(tm, Vector3(0.28, 1.41, 0.53), 20, 0.55)
	tm.pot("bowl", Vector3(-0.35, 1.41, 0.52), seed_value % 41, 0.5, {"moss": 0.0, "collide": false}, 0.2)
	# the fire, its ash raked out over the stones, the pot on its chain
	Pieces._fire(tm, 1.9, seed_value % 3)
	tm.flame(Vector3(0, 0.2, 0.34), 0.70, 0.66)
	tm.flame(Vector3(-0.17, 0.17, 0.4), 0.40, 0.45)
	tm.flame(Vector3(0.19, 0.17, 0.37), 0.44, 0.48)
	J.sheet(tm, 26, 4, "ash", Vector3.UP, Vector2(3.0, 0.8), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var q := v * (0.60 + 0.35 * noise.get_noise_2d(cos(a) * 90.0, sin(a) * 90.0))
		return Vector3(cos(a) * q * 1.05, 0.050 * (1.0 - v * v * 1.15) + 0.012 * noise.get_noise_2d(cos(a) * q * 400.0, sin(a) * q * 400.0), 0.48 + sin(a) * q * 0.75))
	tm.tube([Vector3(-0.62, 1.18, 0.45), Vector3(0.0, 1.17, 0.46), Vector3(0.62, 1.18, 0.45)], [0.017, 0.016, 0.017], "iron_rust", 7)
	F._chain(tm, Vector3(0.30, 1.16, 0.46), Vector3(0.30, 0.80, 0.46))
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3(0.30, 0.47, 0.46)))
	W.cooking_pot(tm, Vector3.ZERO)
	tm.pop()
	W.pan(tm, Vector3(1.20, 1.55, 0.05), 0, 0.15)
	W.ladle(tm, Vector3(1.42, 1.5, 0.05), 0)
	W.bellows(tm, Vector3(-1.16, 0.03, 0.42), 62)
	tm.add_shape(TownMesh.box_shape(Vector3(WIDE * 2.0, 1.45, 0.6)), Transform3D(Basis(), Vector3(0, 0.72, 0.3)), "stone")
	tm.add_shape(TownMesh.box_shape(Vector3(1.5, top - 1.4, 0.5)), Transform3D(Basis(), Vector3(0, (top + 1.4) * 0.5, 0.25)), "stone")


## Firewood against a wall: big and small, split and whole, a corner of it slumped. +Z out of the wall.
static func _logs(tm: TownMesh, wide: float, rows: int, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var tops := []      # how high it is filled, every 2 cm
	var n := int(wide / 0.02)
	tops.resize(n)
	tops.fill(0.0)
	for k in int(wide * rows / 0.115):
		var rad := r.randf_range(0.038, 0.085)
		var best := 99.0
		var at := 0
		for t in 7:      # it goes where there is room, more or less
			var i := r.randi() % n
			var high := 0.0
			for q in range(maxi(0, i - int(rad / 0.022)), mini(n, i + int(rad / 0.022) + 1)):
				high = maxf(high, tops[q])
			high += 0.26 * smoothstep(0.55, 1.0, float(i) / n) * (0.3 + 0.7 * minf(high, 1.0))      # lower at the end people take from
			if high < best:
				best = high
				at = i
		var base := 0.0
		for q in range(maxi(0, at - int(rad / 0.022)), mini(n, at + int(rad / 0.022) + 1)):
			base = maxf(base, tops[q])
		for q in range(maxi(0, at - int(rad / 0.02)), mini(n, at + int(rad / 0.02) + 1)):
			var dx := (q - at) * 0.02
			tops[q] = maxf(tops[q], base + rad * 0.72 + sqrt(maxf(rad * rad - dx * dx, 0.0)) * 0.95)
		var c := Vector3((at + 0.5) * 0.02 - wide * 0.5, base + rad * 0.80, 0)
		var out := r.randf_range(0.34, 0.50)
		var tilt := Vector3(r.randfn(0, 0.018), r.randfn(0, 0.010), 0)
		var split := r.randf() < 0.55
		var mat: String = ["bark", "bark", "bark_felled", "bark_pale"][r.randi() % 4]
		if split:      # a wedge with bark on its back only
			var turn := r.randf() * TAU
			var ring := func(z: float, k_: int) -> Vector3:
				var a: float = [0.0, 0.55, 1.1, 1.65, 3.6][k_] + turn
				return c + tilt * (z / 0.4 - 0.5) + Vector3(cos(a), sin(a), 0) * rad * (1.15 if k_ < 4 else 0.75) + Vector3(0, 0, z)
			for k_ in 5:
				var a: Vector3 = ring.call(0.03, k_)
				var b: Vector3 = ring.call(0.03, (k_ + 1) % 5)
				var a2: Vector3 = ring.call(out, k_)
				var b2: Vector3 = ring.call(out, (k_ + 1) % 5)
				var nn := ((a + b) * 0.5 - c)
				nn = Vector3(nn.x, nn.y, 0).normalized()
				var v := r.randf() * 3.0
				tm.quad(a, b, b2, a2, mat if k_ < 3 else "wood", [Vector2(0, v), Vector2(0, v + 0.06), Vector2(out, v + 0.06), Vector2(out, v)], [nn, nn, nn, nn])
			for k_ in range(1, 4):
				tm.tri(ring.call(out, 0), ring.call(out, k_), ring.call(out, k_ + 1), "wood", [Vector2(0, 0), Vector2(0.03, 0.05), Vector2(0.06, 0)], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		else:
			tm.tube([c - tilt * 0.5 + Vector3(0, 0, 0.03), c + Vector3(0, 0, out * 0.5), c + tilt * 0.5 + Vector3(0, 0, out)], [rad, rad * r.randf_range(0.96, 1.06), rad * r.randf_range(0.93, 1.0)], mat, 9)
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + tilt * 0.5 + Vector3(0, 0, out)))
			tm.lathe(Vector3.ZERO, [Vector2(rad * 0.93, 0), Vector2(0, 0.004)], 9, "wood")
			tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(wide, rows * 0.1, 0.45)), Transform3D(Basis(), Vector3(0, rows * 0.05, 0.24)), "wood")


## A mat plaited from what was left of everybody's clothes, and sewn round and round.
static func _rag_rug(tm: TownMesh, p: Vector3, big: float, seed_value: int) -> void:
	var r := J.dice(seed_value + 5)
	const STUFFS := ["cloth_deep_rust", "cloth_oat", "cloth_deep_slate", "hessian", "cloth_deep_moss", "cloth_brown"]
	var turns := int(big / 0.036)
	var each := 30
	var run := []
	var mat := 0
	for i in turns * each + 1:
		var t := float(i) / each
		var a := t * TAU
		var q := 0.02 + t * 0.036
		run.append(p + Vector3(cos(a) * (q * 1.0 + 0.16 * clampf(cos(a) * 2.5, -1.0, 1.0)), 0.012 + 0.004 * sin(a * 3.0) + 0.006 * (i % 2), sin(a) * q))
		if run.size() > each * 1.2 and r.randf() < 0.035 or i == turns * each:
			var rad := []
			for k in run.size():
				rad.append(0.019 if k % 2 else 0.0215)
			tm.tube(run, rad, STUFFS[mat % STUFFS.size()], 5)
			run = [run[-1]]
			mat += 1 + r.randi() % 2


## Two boards on pegs and the four pots of the house, one of them mended.
static func _boards(tm: TownMesh, wide: float, seed_value: int) -> void:
	var r := J.dice(seed_value * 3 + 2)
	for row in 2:
		var y := 1.18 + row * 0.44
		J.plank(tm, Vector3(0.03 * row, y, 0.13), Vector3(wide - 0.18 * row, 0.034, 0.23), "wood_dark", seed_value + row * 3, {"arris": 0.012, "rough": 0.007})
		for sx: float in [-0.36, 0.36]:
			tm.tube([Vector3(sx * wide, y - 0.13, 0.0), Vector3(sx * wide, y - 0.10, 0.08), Vector3(sx * wide, y - 0.02, 0.19)], [0.019, 0.018, 0.014], "wood_dark", 7)
	tm.pot("jug", Vector3(-0.34, 1.197, 0.13), seed_value * 3 + 1, 0.72, {"moss": 0.0, "collide": false}, r.randf() * TAU)
	tm.pot("bowl", Vector3(0.0, 1.197, 0.13), seed_value * 3 + 8, 0.7, {"moss": 0.0, "collide": false}, r.randf() * TAU)
	W.tankard(tm, Vector3(0.3, 1.197, 0.12), r.randf() * 360.0)
	W.jar(tm, Vector3(-0.22, 1.637, 0.13), "clay", 0.85)
	W.basket(tm, Vector3(0.2, 1.637, 0.14), "", r, 0.62)
	# under them a shelf on the floor: a crock, kindling
	W.jar(tm, Vector3(-0.28, 0.0, 0.26), "clay", 2.1)
	W.bucket(tm, Vector3(0.25, 0.0, 0.27))


## Six boards, a lid that does not quite shut, a rope for a handle.
static func _box(tm: TownMesh, p: Vector3, yaw: float, seed_value: int) -> void:
	tm.push_at(p, yaw)
	const L := 0.92
	const H := 0.42
	const D := 0.44
	for sz: float in [-1.0, 1.0]:
		for k in 2:
			J.plank(tm, Vector3(0, 0.12 + k * 0.205, sz * D * 0.5), Vector3(L, 0.195, 0.026), "wood", seed_value + 3 + k * 2 + int(sz), {"arris": 0.008, "rough": 0.005})
	for sx: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(sx * (L * 0.5 - 0.02), H * 0.5, 0), Vector3(0.026, H, D - 0.03), "wood_dark", seed_value + 9 + int(sx), {"arris": 0.008, "rough": 0.005})
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * (L * 0.5 - 0.05), 0, sz * (D * 0.5 + 0.02)), Vector3(sx * (L * 0.5 - 0.05), H, sz * (D * 0.5 + 0.02)), 0.07, 0.03, "wood_dark", seed_value + 14 + int(sx * 2 + sz), {"up": Vector3.BACK, "arris": 0.008})
		tm.tube([Vector3(sx * (L * 0.5 + 0.005), 0.30, -0.09), Vector3(sx * (L * 0.5 + 0.03), 0.22, -0.05), Vector3(sx * (L * 0.5 + 0.03), 0.21, 0.05), Vector3(sx * (L * 0.5 + 0.005), 0.30, 0.09)], [0.011, 0.012, 0.012, 0.011], "rope", 6)
	tm.push(Transform3D(Basis(Vector3.RIGHT, -0.055) * Basis(Vector3.UP, 0.02), Vector3(0, H + 0.02, 0)))
	for k in 2:
		J.plank(tm, Vector3(0.006 * k, 0, (k - 0.5) * 0.245), Vector3(L + 0.06, 0.028, 0.238), "wood", seed_value + 20 + k, {"arris": 0.01, "rough": 0.006})
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(L, H, D)), Transform3D(Basis(), Vector3(0, H * 0.5, 0)), "wood")
	tm.pop()


## A bed of split boards, a sack of straw in it, one blanket patched by three people.
static func _pallet(tm: TownMesh, p: Vector3, seed_value: int) -> void:
	var r := J.dice(seed_value * 11 + 5)
	tm.push_at(p)
	const L := 1.96
	const B := 0.94
	for sx: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(sx * B * 0.5, 0.27, 0), Vector3(0.05, 0.23, L), "wood_dark", seed_value + 40 + int(sx), {"arris": 0.012, "rough": 0.012})
		for sz: float in [-1.0, 1.0]:
			var tall := (0.86 if sz < 0.0 else 0.52) + r.randf_range(-0.05, 0.07)
			Kit.limb(tm, [Vector3(sx * (B * 0.5 + 0.01), -0.02, sz * L * 0.5), Vector3(sx * (B * 0.5 + 0.02), tall * 0.5, sz * (L * 0.5 + 0.01)), Vector3(sx * (B * 0.5), tall, sz * L * 0.5)], 0.045, 0.036, "timber", seed_value + 44 + int(sx * 2.0 + sz), 8, 0.14, 0.5)
	for k in 2:
		J.plank(tm, Vector3(0.0, 0.38 + k * 0.21, -L * 0.5), Vector3(B - 0.02, 0.18, 0.03), "wood_dark", seed_value + 50 + k, {"arris": 0.012, "rough": 0.012})
	J.plank(tm, Vector3(0.0, 0.33, L * 0.5), Vector3(B - 0.02, 0.20, 0.03), "wood_dark", seed_value + 53, {"arris": 0.012, "rough": 0.012})
	J.cushion(tm, Vector3(0, 0.40, 0), Vector3(B - 0.03, 0.24, L - 0.06), "hessian", seed_value + 4, 0.30, 22, 10)
	for k in 22:      # it leaks
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var a := Vector3(-B * 0.5 + 0.03, 0.40, r.randf_range(-0.9, 0.9)) if k % 3 else Vector3(r.randf_range(-0.4, 0.4), 0.42, L * 0.5 - 0.05)
		tm.tube([a, a + Vector3(-0.05, 0.03, 0.03 * side), a + Vector3(-0.10, -0.02, 0.07 * side)], [0.0025, 0.0025, 0.0015], "straw", 3)
	tm.push(Transform3D(Basis.from_euler(Vector3(0.14, 0.09, 0.03)), Vector3(-0.02, 0.565, -0.70)))
	J.cushion(tm, Vector3.ZERO, Vector3(0.58, 0.15, 0.34), "hessian", seed_value + 7, 0.42, 18, 8)
	tm.pop()
	# the blanket, thrown back on one side; patches sewn on where it wore through
	var wool: String = ["cloth_deep_moss", "cloth_deep_rust", "cloth_deep_slate", "cloth_deep_wine"][(seed_value + 1) % 4]
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.1
	var lay := func(x: float, z: float) -> Vector3:      # x across, from the wall; what goes over the edge hangs
		var over := maxf(0.0, absf(x) - B * 0.5 - 0.02)
		var fold := 0.018 * noise.get_noise_2d(x * 2.0, z * 1.6) + 0.012 * sin(z * 9.0 + x * 4.0) * smoothstep(0.1, 0.5, absf(x))
		return Vector3(clampf(x, -B * 0.5 - 0.02, B * 0.5 + 0.02) + signf(x) * (0.03 * sin(minf(over * 12.0, 1.57)) + fold * minf(over * 8.0, 1.0)), 0.575 - 0.05 * pow(absf(x) / (B * 0.5), 3.0) * (1.0 if over == 0.0 else 1.0) - over + fold * 1.4, z)
	J.cloth(tm, 30, 30, wool, 0, Vector2(1.3, 1.5), func(u: float, v: float) -> Vector3: return lay.call(lerpf(-0.72, 0.60, u), lerpf(-0.40 + 0.25 * (1.0 - u), 0.955, v)))
	for k in 4:
		var c := Vector2(r.randf_range(-0.5, 0.25), r.randf_range(-0.05, 0.75))
		var big := Vector2(r.randf_range(0.10, 0.17), r.randf_range(0.09, 0.15))
		var t := r.randfn(0, 0.2)
		J.sheet(tm, 6, 6, ["hessian", "cloth_deep_rust", "cloth_deep_slate"][r.randi() % 3], Vector3.UP, big * 2.0, func(u: float, v: float) -> Vector3:
			var q := Vector2(u - 0.5, v - 0.5) * 2.0 * big
			q = q.rotated(t) + c
			return (lay.call(q.x, q.y) as Vector3) + Vector3(-0.004 if absf(q.x) > B * 0.5 else 0.0, 0.005, 0))
		for e in 20:      # big stitches in whatever thread there was
			var f := e / 20.0 * 4.0
			var a: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][int(f)]
			var b: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][int(f)]
			var q := (a.lerp(b, fposmod(f, 1.0) + 0.1) * big)
			var o := (q + q.normalized() * 0.014).rotated(t) + c
			q = (q * 0.93).rotated(t) + c
			tm.tube([(lay.call(q.x, q.y) as Vector3) + Vector3(0, 0.008, 0), (lay.call(o.x, o.y) as Vector3) + Vector3(0, 0.006, 0)], [0.0022, 0.0022], "rope", 3)
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 0.4, 2.0)), Transform3D(Basis(), Vector3(0, 0.28, 0)), "wood")
	tm.pop()


## A bunch hung head down to dry: stems tied at the top, all of it gone the colour of hay.
static func _bunch(tm: TownMesh, top: Vector3, r: RandomNumberGenerator) -> void:
	var long := r.randf_range(0.26, 0.42)
	var mat: String = ["hand_hay", "hand_hay", "hand_straw_new"][r.randi() % 3]
	var wide := r.randf_range(0.055, 0.085)
	for k in 7:
		var a := TAU * (k + r.randf() * 0.5) / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var deep := 1.0 if k % 2 else 0.55
		StrawRoof._handful(tm, r, 0.09, func(u: float, v: float) -> Vector3:
			var w := lerpf(0.010, wide, smoothstep(0.0, 0.75, v)) * deep
			return top + out * w + side * (u - 0.5) * (0.016 + 0.085 * v) - Vector3(0, v * long * (0.8 + 0.2 * deep), 0), out, mat)
	tm.tube([top + Vector3(0.011, -0.03, 0), top + Vector3(0, -0.034, 0.012), top + Vector3(-0.012, -0.03, 0), top + Vector3(0, -0.026, -0.012), top + Vector3(0.011, -0.03, 0)], [0.004, 0.004, 0.004, 0.004, 0.004], "rope", 4)
	for k in 9:      # seed heads
		var a := r.randf() * TAU
		var q := top + Vector3(cos(a) * wide * r.randf_range(0.6, 1.2), -long * r.randf_range(0.78, 1.06), sin(a) * wide * r.randf_range(0.6, 1.2))
		tm.blob(q, Vector3(0.008, 0.016, 0.008), "rope" if k % 2 else "bark", 5, 4)


## Over the bed: a cloth against the cold of the stones, older than anyone in the house, and a board for what one keeps.
static func _bedside(tm: TownMesh, p: Vector3, yaw: float, seed_value: int) -> void:
	tm.push_at(p, yaw)
	var dye: String = ["cloth_deep_rust", "cloth_deep_moss", "cloth_deep_wine", "cloth_deep_slate"][seed_value % 4]
	J.cloth(tm, 34, 8, dye, [5, 1, 4, 2][seed_value % 4], Vector2(1.9, 1.0), func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 1.86
		var hung := 0.045 * absf(sin(u * PI * 5.0))      # five nails, and it sags from one to the next
		return Vector3(x, 1.74 - v * 0.98 - hung * (1.0 - v * 0.6), 0.045 + 0.020 * v * sin(x * 13.0 + v) + 0.012 * sin(x * 29.0) * v))
	tm.tube([Vector3(-0.98, 1.735, 0.04), Vector3(0.0, 1.745, 0.045), Vector3(0.98, 1.73, 0.04)], [0.012, 0.014, 0.011], "pole_grey", 6)
	J.plank(tm, Vector3(0.25, 1.95, 0.13), Vector3(0.95, 0.03, 0.22), "wood", seed_value + 21, {"arris": 0.01})
	for sx: float in [-0.1, 0.6]:
		tm.tube([Vector3(sx, 1.76, 0.03), Vector3(sx, 1.80, 0.12), Vector3(sx, 1.935, 0.20)], [0.014, 0.013, 0.012], "wood_dark", 6)
	W.candle(tm, Vector3(-0.08, 1.965, 0.13), 0.09)
	W.book(tm, Vector3(0.2, 1.965, 0.13), 12, "book_green")
	U.toy_horse(tm, Vector3(0.48, 1.965, 0.13), 65, 0.9)
	W.feather(tm, Vector3(0.64, 1.965, 0.12), 0.16)
	tm.pop()


## Not much, and all of it on the table: half a loaf, a bowl, a cup, the knife.
static func _meal(tm: TownMesh, p: Vector3, r: RandomNumberGenerator) -> void:
	W.round_loaf(tm, p + Vector3(-0.35, 0.0, -0.08), 0.9)
	tm.pot("bowl", p + Vector3(0.02, 0.0, 0.14), r.randi() % 50, 0.62, {"moss": 0.0, "collide": false}, 0.4)
	W.tankard(tm, p + Vector3(0.24, 0.0, -0.12), r.randf() * 360.0)
	W.candle(tm, p + Vector3(-0.02, 0.0, -0.18), 0.1)


## What the people of the house do when it rains. Nobody out here does only one thing.
static func _trade(tm: TownMesh, p: Vector3, seed_value: int, r: RandomNumberGenerator) -> void:
	match seed_value % 3:
		0:
			W.spinning_wheel(tm, p, 150)
			W.basket(tm, p + Vector3(0.72, 0, 0.35), "yarn", r, 0.9)
			F.stool(tm, p + Vector3(0.25, 0, -0.62))
		1:      # a wooden trestle with a grave marker half carved on it
			F.bench(tm, p + Vector3(0, 0, 0.3), 0, 1.3)
			J.plank(tm, p + Vector3(0.0, 0.49, 0.3), Vector3(0.9, 0.05, 0.26), "wood", 31, {"arris": 0.01})
			W.hammer(tm, p + Vector3(0.35, 0.53, 0.34), 30, Vector3.ZERO, 0.3, 0.045)
			U.toy_horse(tm, p + Vector3(-0.3, 0.53, 0.3), 40, 1.1)
			U.toy_horse(tm, p + Vector3(-0.62, 0.0, -0.35), 200, 1.5)
			for k in 26:      # shavings
				var q := p + Vector3(r.randfn(0, 0.4), 0.02, r.randfn(0, 0.3))
				tm.tube([q, q + Vector3(0.02, 0.018, 0.01), q + Vector3(0.045, 0.006, 0.02)], [0.006, 0.008, 0.004], "straw", 4)
		_:      # nets and ropes for the men who go over the edge
			W.rope_coil(tm, p + Vector3(0.1, 0, 0.35), 0.24, 5)
			W.rope_coil(tm, p + Vector3(0.66, 0, 0.45), 0.17, 4)
			F.crate(tm, p + Vector3(-0.2, 0, -0.1), 0.5, 20)
			W.hanging_coil(tm, p + Vector3(-0.25, 1.6, 0.62), 0.2)
			W.sack(tm, p + Vector3(0.45, 0, -0.1), 40, "hessian", 0.9, true)


## Round the door and along the walls: a bench for the evening, the water butt, firewood under the eaves, weeds.
static func _dooryard(tm: TownMesh, hx: float, hz: float, door: float, seed_value: int) -> void:
	var r := J.dice(seed_value * 3 + 41)
	tm.weather()
	F.bench(tm, Vector3(-0.72, -UP, hz + 0.34), 0, 1.25)
	F.barrel(tm, Vector3(hx - 0.32, -UP, hz + 0.45))
	W.bucket(tm, Vector3(hx - 0.95, -UP, hz + 0.5))
	tm.weather(false)
	F.lantern(tm, Vector3(door - 0.98, 1.62, hz + 0.16), "lantern", 0.8)
	tm.tube([Vector3(door - 0.98, 1.72, hz - 0.08), Vector3(door - 0.98, 1.77, hz + 0.1), Vector3(door - 0.98, 1.73, hz + 0.18), Vector3(door - 0.98, 1.655, hz + 0.185), Vector3(door - 0.98, 1.625, hz + 0.16), Vector3(door - 0.98, 1.645, hz + 0.135)], [0.014, 0.013, 0.012, 0.011, 0.01, 0.008], "iron_rust", 6)
	# logs along the gable
	tm.push_at(Vector3(hx + 0.05, -UP, 0.45), 90)
	_logs(tm, 2.6, 9, seed_value + 9)
	tm.pop()
	for k in 54:      # what grows where nobody treads
		var side := r.randi() % 4
		var t := r.randfn(0, 0.5)
		var p := Vector3.ZERO
		match side:
			0: p = Vector3(t * hx, 0, -hz - r.randf_range(0.06, 0.3))
			1: p = Vector3(-hx - r.randf_range(0.06, 0.3), 0, t * hz)
			2: p = Vector3(-hx + r.randf_range(0.0, 1.6), 0, hz + r.randf_range(0.06, 0.25))
			_: p = Vector3(hx + r.randf_range(0.06, 0.25), 0, -hz + r.randf_range(0.0, 1.3))
		if absf(p.x) > hx + 0.4 or absf(p.z) > hz + 0.4:
			continue
		p.y = -UP - 0.02
		tm.herb(["tussock", "tussock", "meadow", "plume", "spikes", "bush"][r.randi() % 6], p, r.randf_range(0.5, 1.0), r.randf() * TAU, [OAT, Color(0.62, 0.5, 0.86), Color(0.98, 0.8, 0.32)][r.randi() % 3])
