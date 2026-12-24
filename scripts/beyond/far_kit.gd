extends "res://scripts/beyond/small_places.gd"
## The small places' tools with what the hand-made places of the outer land need
## on top (scripts/beyond/places/stead.gd): cottages with a door and lit panes,
## boats, masts, ropes, dunes, chains, stones laid one by one, cloth that moves.

const Loose := preload("res://scripts/beyond/loose_stones.gd")
const Flags := preload("res://scripts/beyond/wind_flags.gd")
const Shipwright := preload("res://scripts/beyond/shipwright.gd")

var stones: Loose
var flags := Flags.new()
var tint := {}


static func of(p: BeyondPlace, stone_tint := {}) -> RefCounted:
	var k := new()
	k.gen = p.gen
	k.at = p.global_transform
	k.biome = p.biome
	k.look = BeyondStructures.LOOK[p.biome]
	k.rng.seed = p.rng.randi()
	k.stones = Loose.new(p.rng.randi(), k._g, stone_tint)
	return k


func finish(root: Node3D) -> void:
	await super.finish(root)
	if is_instance_valid(root):
		stones.commit(root)
		flags.commit(root, 500.0)


## Work in a frame of its own until out(). Both meshes go along.
func into(p: Vector3, yaw := 0.0, tilt := Vector3.ZERO) -> void:
	tm.push_at(p, yaw, tilt)
	fine.push(tm.xf)


func out() -> void:
	fine.pop()
	tm.pop()


## Where a point of the present frame lies in the place's own space.
func here(p: Vector3) -> Vector3:
	return tm.xf * p


# --- Houses -----------------------------------------------------------------------------

## A cottage, door toward local +Z at (door, front). Nobody can go in: door and
## shutters are shut or show a lit pane, so there is no empty shell to look into.
## o: wall ("stone" | "boards" | "wash"), key, roof, rise, over, door (x), lit, chimney,
##    windows [x...], thick, sag, shutters (colour key), back (windows behind)
func cottage(p: Vector3, yaw: float, w: float, d: float, h: float, o := {}) -> void:
	var over: float = o.get("over", 0.5)
	var rise: float = o.get("rise", d * 0.52)
	var kind: String = o.get("wall", "stone")
	var th: float = o.get("thick", 0.5 if kind != "boards" else 0.14)
	var span := _span(p, w + 0.6, d + 0.6, yaw)
	p.y = span.y + float(o.get("lift", 0.10))
	var foot := span.x - p.y - 0.5
	var dx: float = o.get("door", 0.0)
	var wins: Array = o.get("windows", [w * 0.30] if dx < 0.4 else [-w * 0.28])
	var lit: bool = o.get("lit", true)
	into(p, yaw)
	var hw := w * 0.5
	var hd := d * 0.5
	var front := [[hw + dx, 0.52, -1.0, 2.05, false]]
	for x: float in wins:
		front.append([hw + x, 0.36, 1.05, 1.80, false])
	var gable := func(u: float) -> float: return under_roof(u - hd, d, h, rise, over)
	if kind == "boards":
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				pole(Vector3(sx * hw, foot, sz * hd), Vector3(sx * hw, h + 0.1, sz * hd), 0.14, 0.12, "timber_old", null, 7, 0.01)
		var holes := [Rect2(dx - 0.52, -0.3, 1.04, 2.3)]
		for x: float in wins:
			holes.append(Rect2(x - 0.36, 1.05, 0.72, 0.75))
		var key: String = o.get("key", "boards_grey")
		boarding(-hw, hw, 0.0, h, hd, key, holes, 0.0)
		boarding(-hw, hw, 0.0, h, -hd, key, [], 0.0)
		for sx: float in [-1.0, 1.0]:
			tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
			boarding(-hd, hd, 0.0, func(z: float) -> float: return under_roof(z, d, h, rise, over), hw, key, [], 0.0)
			tm.pop()
		tm.box(Vector3(0, foot * 0.5, 0), Vector3(w + 0.1, -foot, d + 0.1), "stone_dark", Vector3.ZERO, false)
		tm.box(Vector3(0, h * 0.5, 0), Vector3(w - 0.12, h, d - 0.12), "wood_dark", Vector3.ZERO, false)      # (no light through a crack)
	else:
		var key: String = o.get("key", Stones.cut_key(look[0]))
		var opts := {"key": key, "course": o.get("course", 0.46), "foot": foot, "plinth": false, "longest": 1.9}
		lay(w, along(Vector3(-hw, 0, hd), Vector3(hw, 0, hd)), th, h, front, opts)
		lay(w, along(Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd)), th, h, [], opts)
		lay(d - th, along(Vector3(hw, 0, hd - th * 0.5), Vector3(hw, 0, -hd + th * 0.5)), th, func(u: float) -> float: return gable.call(u + th * 0.5), [], opts)
		lay(d - th, along(Vector3(-hw, 0, -hd + th * 0.5), Vector3(-hw, 0, hd - th * 0.5)), th, func(u: float) -> float: return gable.call(u + th * 0.5), [], opts)
		tm.box(Vector3(0, h * 0.5, 0), Vector3(w - th * 1.3, h, d - th * 1.3), "ancient_dark", Vector3.ZERO, false)
		board(Vector3(dx - 0.85, 2.16, hd), Vector3(dx + 0.85, 2.18, hd), 0.24, th + 0.08, Vector3(0, 0, 1), "timber_old")
		for x: float in wins:
			board(Vector3(x - 0.55, 1.88, hd), Vector3(x + 0.55, 1.89, hd), 0.17, th + 0.05, Vector3(0, 0, 1), "timber_old")
	_door_and_panes(dx, wins, hd, th, lit, String(o.get("shutters", "shutter_bare")), String(o.get("door_key", "boards")))
	roof(w, d, h, rise, over, String(o.get("roof", look[2])), Callable(), float(o.get("sag", 0.2)))
	if o.has("chimney"):
		var cx: float = o.chimney
		Stones.courses(tm, Vector3(cx, h * 0.5, -d * 0.12), Vector3(0.85, h * 0.5 + rise + 0.55, 0.75), String(o.get("chimney_key", Stones.cut_key(look[1] if (look[1] as String).begins_with("stone") else look[0]))), rng, 0.36, 0.0, 2)
		tm.box(Vector3(cx, h + rise + 0.58, -d * 0.12), Vector3(0.5, 0.06, 0.42), "coal", Vector3.ZERO, false)
	var body := BoxShape3D.new()
	body.size = Vector3(w, h + rise * 0.4, d)
	tm.add_shape(body, Transform3D(Basis(), Vector3(0, body.size.y * 0.5, 0)), "stone")
	out()
	# the step, and what grows at the foot of the walls
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var step := p + b * Vector3(dx, 0, hd + th * 0.5 + 0.45)
	stones.put("flat", Vector3(step.x, _g(step.x, step.z) + 0.03, step.z), Vector3(1.5, 0.30, 0.85), Basis(Vector3.UP, deg_to_rad(yaw)), 0.3, 0.6)


func _door_and_panes(dx: float, wins: Array, hd: float, th: float, lit: bool, shut: String, door_key: String) -> void:
	tm.push(Transform3D(Basis(), Vector3(dx, 0, hd - th * 0.15)))
	boarding(-0.52, 0.52, 0.0, 2.05, 0.0, door_key, [], 0.0)
	for y: float in [0.45, 1.6]:
		board(Vector3(-0.48, y, 0.05), Vector3(0.48, y, 0.05), 0.14, 0.05, Vector3(0, 0, 1), "timber_old")
		tm.box(Vector3(-0.30, y, 0.085), Vector3(0.42, 0.05, 0.012), "iron", Vector3.ZERO, false)
	tm.box(Vector3(0, 1.0, -0.05), Vector3(1.06, 2.1, 0.03), "wood_dark", Vector3.ZERO, false)
	fine.tube([Vector3(0.36, 1.10, 0.05), Vector3(0.36, 1.07, 0.12), Vector3(0.36, 0.95, 0.12), Vector3(0.36, 0.92, 0.05)], [0.014, 0.016, 0.016, 0.014], "iron", 5)
	tm.pop()
	for x: float in wins:
		var q := Vector3(x, 1.43, hd - th * 0.12)
		tm.box(q, Vector3(0.74, 0.77, 0.03), "window" if lit else "pane_cool", Vector3.ZERO, false)
		for e: Array in [[Vector3(-0.36, 0, 0.03), Vector3(0.05, 0.78, 0.07)], [Vector3(0.36, 0, 0.03), Vector3(0.05, 0.78, 0.07)], [Vector3(0, 0.37, 0.03), Vector3(0.76, 0.05, 0.07)], [Vector3(0, -0.38, 0.05), Vector3(0.86, 0.06, 0.16)],
				[Vector3(0, 0, 0.03), Vector3(0.035, 0.76, 0.04)], [Vector3(0, 0.05, 0.03), Vector3(0.74, 0.03, 0.04)]]:
			tm.box(q + (e[0] as Vector3), e[1], "timber_old", Vector3.ZERO, false)
		for sx: float in [-1.0, 1.0]:      # the shutters, folded back on the wall
			tm.push(Transform3D(Basis(Vector3.UP, sx * rng.randf_range(0.04, 0.35)), Vector3(x + sx * 0.40, 1.05, hd + th * 0.5 + 0.03)))
			for i in 2:
				board(Vector3(sx * (0.10 + 0.19 * i), 0.0, 0), Vector3(sx * (0.10 + 0.19 * i), 0.76, 0), 0.18, 0.035, Vector3(0, 0, 1), shut)
			board(Vector3(sx * 0.02, 0.15, 0.03), Vector3(sx * 0.37, 0.60, 0.03), 0.07, 0.03, Vector3(0, 0, 1), shut)
			tm.pop()


# --- Boats and rigging ----------------------------------------------------------------------

## A hull (Shipwright.hull), its keel's middle at `p`. tilt: degrees rolled over (z) and down by the head (x).
func boat(p: Vector3, yaw: float, long: float, wide: float, deep: float, tilt := Vector3.ZERO, o := {}) -> Transform3D:
	var b := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_euler(tilt * (PI / 180.0))
	var xf := Transform3D(b, p + b * Vector3(0, deep, 0))
	tm.push(xf)
	fine.push(tm.xf)
	Shipwright.hull(tm, rng, Transform3D.IDENTITY, long, wide, deep, {"skin": "boards_grey", "lining": "boards_grey", "beam": "timber_old", "n": 10, "strakes": 6, "ribs": 7}.merged(o, true))
	var sheer: float = o.get("sheer", wide * 0.16)
	for t: float in o.get("thwarts", [-0.45, 0.0, 0.42]):
		var q := Shipwright.hull_at(t, 0.22, 1.0, long, wide, deep, sheer)
		board(Vector3(-q.x, q.y, q.z), Vector3(q.x, q.y, q.z), wide * 0.13, 0.05, Vector3.UP, "boards_grey")
	var v := PackedVector3Array()
	for t: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
		for side: float in [-1.0, 1.0]:
			for s: float in [0.0, 0.5, 0.97]:
				v.append(Shipwright.hull_at(t, s, side, long, wide, deep, sheer))
	var hull := ConvexPolygonShape3D.new()
	hull.points = v
	tm.add_shape(hull, Transform3D.IDENTITY, "wood")
	fine.pop()
	tm.pop()
	return xf


## A rope from a to b hanging `sag` low.
func rope(a: Vector3, b: Vector3, sag := 0.4, r := 0.03, mat := "rope", into_fine := true) -> Array:
	var line := []
	for i in 9:
		var t := i / 8.0
		line.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	(fine if into_fine else tm).tube(line, line.map(func(_q: Vector3) -> float: return r), mat, 5)
	return line


## A chain along a line of points.
func chain(line: Array, long: float, wide: float, r: float, mat := "iron_rust", into_fine := true) -> void:
	var g := fine if into_fine else tm
	var step := long - r * 2.3
	var run := 0.0
	var n := 0
	for k in line.size() - 1:
		var a: Vector3 = line[k]
		var b: Vector3 = line[k + 1]
		var span := a.distance_to(b)
		while run <= span:
			var c := a.lerp(b, run / maxf(span, 0.001))
			var d := (b - a).normalized()
			var q := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			if n % 2:
				q = q.cross(d).normalized()
			var ring := []
			for i in 9:
				var t := TAU * i / 8.0 + 0.39
				ring.append(c + d * (signf(cos(t)) * (long - wide) * 0.5 + cos(t) * (wide * 0.5 - r)) + q * sin(t) * (wide * 0.5 - r))
			g.tube(ring, ring.map(func(_q: Vector3) -> float: return r), mat, 5, true)
			run += step
			n += 1
		run -= span


## Nets hung from a to b.
func net(a: Vector3, b: Vector3, drop: float) -> void:
	_net(a, b, drop)


## Ground that has been blown over things: a smooth hump, `rise(x, z)` metres over the land.
func drift(c: Vector3, rx: float, rz: float, yaw: float, rise: Callable, mat: String, n := 26) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var at_ := func(i: int, j: int) -> Vector3:
		var u := (i / float(n) - 0.5) * 2.0
		var v := (j / float(n) - 0.5) * 2.0
		var q := c + b * Vector3(u * rx, 0, v * rz)
		var fall := 1.0 - smoothstep(0.55, 1.0, sqrt(u * u + v * v))
		return Vector3(q.x, _g(q.x, q.z) - 0.25 + (float(rise.call(u, v)) + 0.25) * fall, q.z)
	var grid := []
	for i in n + 1:
		for j in n + 1:
			grid.append(at_.call(i, j))
	var norm := func(i: int, j: int) -> Vector3:
		var e: Vector3 = grid[mini(i + 1, n) * (n + 1) + j] - grid[maxi(i - 1, 0) * (n + 1) + j]
		var f: Vector3 = grid[i * (n + 1) + mini(j + 1, n)] - grid[i * (n + 1) + maxi(j - 1, 0)]
		var m := f.cross(e).normalized()
		return m if m.y > 0.0 else -m
	var solid := PackedVector3Array()
	for i in n:
		for j in n:
			var q := [i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1]
			var p := q.map(func(k: int) -> Vector3: return grid[k])
			if p.all(func(e: Vector3) -> bool: return e.y < _g(e.x, e.z) - 0.05):
				continue
			tm.quad(p[0], p[1], p[2], p[3], mat, p.map(func(e: Vector3) -> Vector2: return Vector2(e.x, e.z)), [norm.call(i, j), norm.call(i + 1, j), norm.call(i + 1, j + 1), norm.call(i, j + 1)])
			solid.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	tm.add_shape(sh, Transform3D.IDENTITY, "sand")
