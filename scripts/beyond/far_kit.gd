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
		var fall := 1.0 - smoothstep(0.72, 1.0, sqrt(u * u + v * v))
		var y := _g(q.x, q.z)
		var steep := Vector2(_g(q.x + 1.0, q.z) - y, _g(q.x, q.z + 1.0) - y).length()
		var sunk := 0.25 + 2.0 * minf(2.0, steep)      # nothing lies on a steep slope: there it goes in deep, or its rim shows as teeth
		fall *= 1.0 - smoothstep(0.95, 1.35, steep)
		return Vector3(q.x, y - sunk + (float(rise.call(u, v)) + sunk) * fall, q.z)
	var grid := []
	for i in n + 1:
		for j in n + 1:
			grid.append(at_.call(i, j))
	var norm := func(i: int, j: int) -> Vector3:
		var e: Vector3 = grid[mini(i + 1, n) * (n + 1) + j] - grid[maxi(i - 1, 0) * (n + 1) + j]
		var f: Vector3 = grid[i * (n + 1) + mini(j + 1, n)] - grid[i * (n + 1) + maxi(j - 1, 0)]
		var m := f.cross(e).normalized()
		return m if m.y > 0.0 else -m
	var over := mat == "dune_drift"      # its shader wants to know how far each point lies above the land
	var solid := PackedVector3Array()
	for i in n:
		for j in n:
			var q := [i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1]
			var p := q.map(func(k: int) -> Vector3: return grid[k])
			if p.all(func(e: Vector3) -> bool: return e.y < _g(e.x, e.z) - 0.05):
				continue
			tm.quad(p[0], p[1], p[2], p[3], mat, p.map(func(e: Vector3) -> Vector2: return Vector2(e.y - _g(e.x, e.z), 0.0) if over else Vector2(e.x, e.z)), [norm.call(i, j), norm.call(i + 1, j), norm.call(i + 1, j + 1), norm.call(i, j + 1)])
			solid.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	tm.add_shape(sh, Transform3D.IDENTITY, "sand")


# --- Hide on ribs ---------------------------------------------------------------------------

## A long tent of skins stretched over pairs of ribs, along local Z. rings: [z, half
## the width, height] for every pair. It has an inside, so one can walk through it.
## o: skin, lining, rib (material), r (thickness of a rib), over (how far the ribs' tips
##    cross above the ridge), thick, gone (Callable(ring, column) -> bool: skin torn away there)
func hide_over(rings: Array, o := {}) -> void:
	const M := 18
	const BETWEEN := 4
	var th: float = o.get("thick", 0.10)
	var skin: String = o.get("skin", "leather")
	var lining: String = o.get("lining", "leather_dark")
	var gone: Callable = o.get("gone", Callable())
	var r: float = o.get("r", 0.13)
	var over: float = o.get("over", 0.0)
	var cut := func(row: Array, a: float, by: float) -> Vector3:
		var c := cos(a)
		return Vector3(signf(c) * pow(absf(c), 0.85) * (float(row[1]) + by), pow(sin(a), 0.85) * (float(row[2]) + by) - (0.3 if sin(a) < 0.02 else 0.0), row[0])
	var fine_rings := []
	for i in rings.size() - 1:
		for s in BETWEEN:
			var t := s / float(BETWEEN)
			var dip := 1.0 - 0.055 * sin(t * PI)
			var a: Array = rings[i]
			var b: Array = rings[i + 1]
			fine_rings.append([lerpf(a[0], b[0], t), lerpf(a[1], b[1], t) * dip, lerpf(a[2], b[2], t) * dip])
	fine_rings.append(rings[-1])
	var solid := PackedVector3Array()
	var out_ := []
	var in_ := []
	for row: Array in fine_rings:
		var p := []
		var q := []
		for m in M + 1:
			p.append(cut.call(row, PI * m / M, 0.0) + Vector3(0, 0.03 * sin(m * 2.1 + float(row[0]) * 1.7), 0))
			q.append(cut.call(row, PI * m / M, -th))
		out_.append(p)
		in_.append(q)
	for i in fine_rings.size() - 1:
		for m in M:
			if gone.is_valid() and gone.call(i / float(BETWEEN), m / float(M)):
				continue
			var a := [out_[i][m], out_[i + 1][m], out_[i + 1][m + 1], out_[i][m + 1]]
			var b := [in_[i][m], in_[i + 1][m], in_[i + 1][m + 1], in_[i][m + 1]]
			var n: Vector3 = ((a[1] as Vector3) - a[0]).cross((a[3] as Vector3) - a[0]).normalized()
			var mid: Vector3 = ((a[0] as Vector3) + a[2]) * 0.5
			if n.dot(Vector3(mid.x, mid.y - 0.5, 0)) < 0.0:
				n = -n
			var uv := [Vector2(a[0].z, m * 0.45), Vector2(a[1].z, m * 0.45), Vector2(a[1].z, (m + 1) * 0.45), Vector2(a[0].z, (m + 1) * 0.45)]
			tm.quad(a[0], a[1], a[2], a[3], skin, uv, [n, n, n, n])
			tm.quad(b[0], b[1], b[2], b[3], lining, uv, [-n, -n, -n, -n])
			solid.append_array([a[0], a[1], a[2], a[0], a[2], a[3]])
	for e: int in [0, fine_rings.size() - 1]:      # the hems at both ends, rolled round a cord
		tm.tube((out_[e] as Array).map(func(q: Vector3) -> Vector3: return q - Vector3(0, th * 0.4, 0)), _same(M + 1, th * 0.75), skin, 6)
	for row: Array in rings:
		for sx: float in [-1.0, 1.0]:
			var pts := []
			var rad := []
			for m in 9:
				var a := PI * 0.5 * m / 8.0
				var q: Vector3 = cut.call(row, a, r * 0.35)
				pts.append(Vector3(q.x * sx, q.y, q.z + 0.10 * sx * r))
				rad.append(r * lerpf(1.25, 0.8, m / 8.0))
			pts[0] = (pts[0] as Vector3) + Vector3(sx * 0.05, -0.35, 0)
			if over > 0.0:
				var top: Vector3 = pts[-1]
				pts[-1] = top + Vector3(sx * 0.10, 0.02, 0)
				pts.append(top + Vector3(-sx * over * 0.45, over * 0.42, 0))
				pts.append(top + Vector3(-sx * over * 0.75, over * 1.05, 0))
				rad.append_array([r * 0.62, r * 0.2])
			tm.tube(pts, rad, String(o.get("rib", "old_bone")), 8)
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	tm.add_shape(sh, Transform3D.IDENTITY, "wood")


func _same(n: int, r: float) -> Array:
	var out_ := []
	out_.resize(n)
	out_.fill(r)
	return out_


## Closes one end of such a tent with laced skins, a door left in the middle.
## out: +1 or -1, the way it looks. door: [half width, height, how far the flap is drawn aside 0..1]
func hide_end(row: Array, out_way: float, door: Array, skin := "leather", glow := "window") -> void:
	const N := 14
	var hw: float = row[1]
	var h: float = row[2]
	var z: float = row[0]
	for s: float in [0.0, 1.0]:
		for i in N:
			var x0 := lerpf(-hw, hw, i / float(N))
			var x1 := lerpf(-hw, hw, (i + 1) / float(N))
			var y := func(x: float) -> float: return h * pow(maxf(1.0 - pow(absf(x) / hw, 1.0 / 0.85 * 2.0), 0.0), 0.425)
			var low := float(door[1]) if absf((x0 + x1) * 0.5) < float(door[0]) else -0.25
			if maxf(y.call(x0), y.call(x1)) <= low:
				continue
			var n := Vector3(0.10 * sin(i * 2.3), 0.05, out_way * (1.0 if s == 0.0 else -1.0)).normalized()
			var zz := z + out_way * (0.0 if s == 0.0 else -0.10)
			var bow := func(x: float) -> float: return zz + out_way * 0.05 * sin(x * 5.0)
			tm.quad(Vector3(x0, low, bow.call(x0)), Vector3(x1, low, bow.call(x1)), Vector3(x1, maxf(y.call(x1), low), bow.call(x1)), Vector3(x0, maxf(y.call(x0), low), bow.call(x0)), skin,
				[Vector2(x0, low), Vector2(x1, low), Vector2(x1, y.call(x1)), Vector2(x0, y.call(x0))], [n, n, n, n])
	var half: float = door[0]
	var dh: float = door[1]
	for sx: float in [-1.0, 1.0]:
		pole(Vector3(sx * half, -0.3, z + out_way * 0.06), Vector3(sx * half * 0.94, dh + 0.12, z + out_way * 0.06), 0.06, 0.05, "old_bone", null, 7, 0.02)
	pole(Vector3(-half - 0.2, dh + 0.05, z + out_way * 0.1), Vector3(half + 0.2, dh + 0.07, z + out_way * 0.1), 0.06, 0.05, "old_bone", null, 7, 0.02)
	if glow != "":
		tm.box(Vector3(0, dh * 0.5 - 0.1, z - out_way * 0.35), Vector3(half * 2.1, dh + 0.2, 0.04), glow, Vector3.ZERO, false)
	var open_: float = door[2]
	if open_ < 1.0:
		var w := half * 2.0 * (1.0 - open_)
		rag(Vector3(-half, dh, z + out_way * 0.05), Vector3(-half + w, dh, z + out_way * 0.09), dh * 0.98, skin, 0.05 * out_way)


## Washing, fish or herbs on a line from a to b: thing(i, point) draws the i-th.
func strung(a: Vector3, b: Vector3, sag: float, n: int, thing: Callable) -> void:
	rope(a, b, sag, 0.014)
	for i in n:
		var t := (i + 0.5) / n
		thing.call(i, a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))


## A fish hung up to dry, split and spread.
func dry_fish(p: Vector3, long := 0.55, mat := "leather") -> void:
	var yaw := rng.randf() * TAU
	var x := Vector3(cos(yaw), 0, sin(yaw))
	fine.push(Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), p))
	fine.lathe(Vector3(0, -long, 0), [Vector2(0, 0), Vector2(long * 0.13, long * 0.10), Vector2(long * 0.17, long * 0.35), Vector2(long * 0.10, long * 0.70), Vector2(long * 0.03, long * 0.86), Vector2(0, long * 0.92)], 7, mat)
	fine.quad(Vector3(0, -long * 0.18, 0.004), Vector3(-long * 0.16, 0.02, 0.004), Vector3(0, -long * 0.05, 0.004), Vector3(long * 0.16, 0.02, 0.004), mat, [], [Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)])
	fine.quad(Vector3(0, -long * 0.18, -0.004), Vector3(-long * 0.16, 0.02, -0.004), Vector3(0, -long * 0.05, -0.004), Vector3(long * 0.16, 0.02, -0.004), mat, [], [Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1)])
	fine.pop()


## A flight of slab steps up a round wall from angle a0, `turn` radians long; walks as a ramp.
func round_steps(c: Vector3, r: float, out_: float, a0: float, turn: float, y0: float, y1: float, key: String, rail := true, swing := 0.0) -> void:
	var n := int(absf(y1 - y0) / 0.24)
	var off := func(t: float) -> float: return r + swing * smoothstep(0.70, 0.84, t)      # it steps out from the wall before the top, clear of what juts out up there
	var solid := PackedVector3Array()
	var last := []
	for i in n:
		var t := (i + 0.5) / n
		var a := a0 + turn * t
		var y := lerpf(y0, y1, (i + 1.0) / n)
		var d := Vector3(cos(a), 0, sin(a))
		var b := Basis(Vector3.UP, atan2(d.x, d.z))
		var at: float = off.call(t)
		var go := absf(turn) / n * (at + out_)
		tm.push(Transform3D(b, c + d * (at + out_ * 0.5 - 0.15) + Vector3(0, y - 0.11, 0)))
		Stones.block(tm, Vector3.ZERO, Vector3(go * 1.25, 0.22, out_ + 0.3), key, Vector3(0, rng.randfn(0, 1.2), 0), 2, 0.05)
		if i % 2 == 0:
			Stones.block(tm, Vector3(0, -0.27, -out_ * 0.22), Vector3(go * 0.7, 0.32, out_ * 0.6), key, Vector3.ZERO, 2, 0.08)
		tm.pop()
		if swing > 0.0 and at > r + 0.15 and i % 3 == 0:      # beams from the wall carry it there
			pole(c + d * (r - 0.35) + Vector3(0, y - 0.95, 0), c + d * (at + out_ * 0.8) + Vector3(0, y - 0.30, 0), 0.12, 0.10, "timber_old", null, 7)
		if rail and i % 4 == 1:
			var q := c + d * (at + out_ - 0.10) + Vector3(0, y, 0)
			tm.tube([q - Vector3(0, 0.1, 0), q + Vector3(0, 1.0, 0)], [0.035, 0.03], "iron_rust", 6)
			if last:
				rope(last[0], q + Vector3(0, 0.97, 0), 0.10, 0.022)
			last = [q + Vector3(0, 0.97, 0)]
	for i in 25:
		var q := []
		for e: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
			var t := float(e[0]) / 25.0
			var a := a0 + turn * t
			q.append(c + Vector3(cos(a), 0, sin(a)) * (float(off.call(t)) + out_ * float(e[1])) + Vector3(0, lerpf(y0, y1, t), 0))
		solid.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	tm.add_shape(sh, Transform3D.IDENTITY, "stone")
