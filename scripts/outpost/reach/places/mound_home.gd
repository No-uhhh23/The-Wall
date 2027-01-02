extends RefCounted
## A home dug into a mound (steading.gd, kind "mound"): turf over crooked beams that lean in to a smoke hole, a fire in
## the middle of the floor, a front built of grave slabs nobody came back for. Roots come through the walls.
## Origin: middle of the room, on its floor; +Z out of the door. Steading.draw() and finish() call it.

const S := preload("res://scripts/outpost/reach/places/steading.gd")
const Kit := S.Kit
const J := S.J
const W := S.W
const F := S.F
const U := S.U
const Ruins := preload("res://scripts/outpost/town/ruin_stones.gd")

const R := 2.7           # the room, from its middle to its wall
const FRONT := 3.12      # where the front stands
const WIDE := 2.6        # half of it
const DOOR := 0.45
const R_TOP := 2.20      # where the walls end
const FOOT := 5.5        # how far out the mound goes
const TALL := 3.72


## How high the turf is, over the floor.
static func _hill(x: float, z: float, n: FastNoiseLite) -> float:
	var q := Vector2(x, z).length()
	var y := -S.UP + (TALL + S.UP) * pow(maxf(0.0, 1.0 - pow(q / FOOT, 2.3)), 0.92)
	var some := smoothstep(0.5, 1.4, q)
	y += some * (0.52 * n.get_noise_2d(x * 0.9, z * 0.9) + 0.26 * n.get_noise_2d(x * 2.6 + 40.0, z * 2.6))      # lumps and sags
	# the turf has crept, as it does on a slope, and lies in steps
	var step_ := (y + 0.25 * n.get_noise_2d(x * 1.4, z * 1.4 + 70.0)) / 0.46
	y += some * 0.24 * (smoothstep(0.45, 1.0, step_ - floorf(step_)) - (step_ - floorf(step_))) * clampf(0.5 + 1.6 * n.get_noise_2d(x * 1.2 - 30.0, z * 1.2), 0.0, 1.0)
	return y - 0.30 * smoothstep(FOOT - 0.9, FOOT, q)


static func _roof(q: float) -> float:      # its underside
	return 3.30 - 1.06 * pow(minf(q / R, 1.0), 1.8)


## The roof is higher over the door.
static func _under(x: float, z: float) -> float:
	return _roof(Vector2(x, z).length()) + 0.42 * smoothstep(0.6, 2.5, z) * (1.0 - smoothstep(1.0, 1.9, absf(x - 0.15)))


static func _top(x: float) -> float:      # of the front
	return 2.98 - 0.205 * x * x


static func draw(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value * 37 + 11)
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.5
	var was := {}
	for key: String in ["croft_wash", "clay_daub", "earth_floor"]:
		was[key] = tm._surf(key).v.size()
	var wood := {}
	for key: String in S.HANDLED:
		wood[key] = tm._surf(key).v.size()
	_front(tm, r, seed_value)
	_turf(tm, r, n)
	_walls(tm, r, n, seed_value)
	_beams(tm, r, n, seed_value)
	S._floor(tm, R + 0.1, R + 0.1, seed_value, [[DOOR, 2.3, 0.8], [0.0, -0.2, 0.95]])
	Kit.Stones.block(tm, Vector3(DOOR, -0.055, FRONT - 0.34), Vector3(1.5, 0.14, 0.62), "field_stone", Vector3(0.5, 2, 0), 5, 0.08)
	_fire(tm, r, n)
	_things(tm, r, seed_value)
	S._settle(tm, was, -99.0, R)
	S._handle(tm, wood)
	_outside(tm, r, n, seed_value)


# ---------------------------------------------------------------- the front

static func _front(tm: TownMesh, r: RandomNumberGenerator, seed_value: int) -> void:
	tm.push_at(Vector3(0, 0, FRONT), 0)
	var holes := [[-1.56, -1.06, 1.10, 1.62], [DOOR - 0.72, DOOR + 0.72, -0.06, 2.19]]
	S._wall(tm, WIDE, WIDE - 0.5, _top, holes, seed_value * 11 + 1, "croft_wash")
	S._window(tm, holes[0], seed_value * 13 + 1, "pot")
	# slabs off forgotten graves, each with what is left of a sign on it, and one laid over the door
	var signs := [
		[Ruins._ring(Vector2(0.03, 0.0), 0.15, 0.6, TAU - 0.9, 14), Ruins._ring(Vector2(0.09, 0.0), 0.12, 1.2, TAU - 1.5, 12), [Vector2(-0.03, -0.24), Vector2(0.06, -0.26)], [Vector2(-0.05, -0.32), Vector2(0.04, -0.34)]],
		[Ruins._ring(Vector2(0, -0.02), 0.15, PI, TAU, 12), Ruins._ring(Vector2(0, -0.02), 0.07, PI, TAU, 8), [Vector2(-0.19, 0.05), Vector2(0.19, 0.05)], [Vector2(-0.06, 0.13), Vector2(0.06, 0.13)]],
		[Ruins._ring(Vector2(0, 0.12), 0.14, PI, TAU, 10), Ruins._ring(Vector2(0, -0.04), 0.14, PI, TAU, 10), [Vector2(0, 0.16), Vector2(0, -0.34)]],
		[[Vector2(0, 0.18), Vector2(0.10, 0.0), Vector2(0, -0.18), Vector2(-0.10, 0.0), Vector2(0, 0.18)], [Vector2(0, -0.18), Vector2(0, -0.34)], [Vector2(-0.03, 0.0), Vector2(0.03, 0.0)]]]
	var which := seed_value
	for e: Array in [[-2.16, 1.75, 0.62, 3.0, 1], [-0.62, 1.48, 0.50, -2.5, 0], [1.55, 1.92, 0.60, 2.0, 1], [2.22, 1.40, 0.58, -5.0, 1]]:
		tm.push(Transform3D(Basis.from_euler(Vector3(-0.05, r.randfn(0, 0.05), deg_to_rad(e[3]))), Vector3(e[0], -S.UP - 0.06, 0.10)))
		var face := Ruins.slab(tm, e[1], e[2], 0.15, e[4], seed_value * 5 + int(e[0] * 10.0), "field_stone")
		var up: float = e[1] * 0.64
		for line: Array in signs[which % signs.size()]:
			_carve(tm, face, line.map(func(p: Vector2) -> Vector2: return p * 1.15 + Vector2(0, up)), 0.046, r)
		which += 1
		tm.pop()
	S._stone(tm, Vector3(DOOR - 0.04, 2.40, 0.02), Vector3(2.2, 0.46, 0.38), Vector3(-2, 0, 1.2), 7)
	tm.weather()
	for sx: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(DOOR + sx * 0.70, -0.14, -0.15), Vector3(DOOR + sx * 0.69, 2.2, -0.16), 0.15, 0.24, "timber_old", seed_value + 6 + int(sx), {"up": Vector3.BACK})
	J.beam(tm, Vector3(DOOR - 0.7, 2.14, -0.20), Vector3(DOOR + 0.7, 2.13, -0.20), 0.20, 0.13, "timber_old", seed_value + 5)
	J.beam(tm, Vector3(DOOR - 1.0, 2.30, -0.51), Vector3(DOOR + 1.0, 2.32, -0.51), 0.20, 0.20, "timber_old", seed_value + 4)
	tm.weather(false)
	Kit.Stones.block(tm, Vector3(DOOR, -0.07, 0.30), Vector3(1.45, 0.16, 0.72), "field_stone", Vector3(1.0, -4, 0.6), 7, 0.10)
	# flat stones along the top hold the turf back
	var x := -WIDE
	while x < WIDE:
		var w := r.randf_range(0.28, 0.55)
		var m := x + w * 0.5
		S._stone(tm, Vector3(m, _top(m) + 0.02, -0.14 + r.randfn(0, 0.02)), Vector3(w * 1.05, r.randf_range(0.10, 0.17), 0.46), Vector3(r.randfn(0, 3), r.randfn(0, 5), rad_to_deg(atan(-0.41 * m)) + r.randfn(0, 3)), 4)
		x += w
	tm.pop()


## A groove in a stone, cut by hand long ago: one side of it in its own shade, the other in the light, worn shallow at
## the ends. In the stone's own picture, so it is the stone that is missing and not paint that is there.
static func _carve(tm: TownMesh, face: Callable, line: Array, wide: float, r: RandomNumberGenerator) -> void:
	var pts := []      # steps of 2 cm, so that it follows the stone
	for k in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var n := maxi(1, int(a.distance_to(b) / 0.02))
		for q in n:
			pts.append(a.lerp(b, float(q) / n))
	pts.append(line[-1])
	var shut: bool = (line[0] as Vector2).distance_to(line[-1]) < 0.01
	var rows := []
	var off := r.randf() * TAU
	for k in pts.size():
		var d: Vector2 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if shut and k in [0, pts.size() - 1]:
			d = (pts[1] - pts[-2]).normalized()
		var o := Vector2(-d.y, d.x)
		var w := wide * 0.5 * r.randf_range(0.86, 1.1) * smoothstep(-0.62, 0.1, sin(k * 0.33 + off) + 0.5 * sin(k * 0.91 + off * 2.0)) + 0.002      # worn away in places
		if not shut:
			w *= lerpf(0.3, 1.0, smoothstep(0.0, 2.5, minf(k, pts.size() - 1 - k)))
		rows.append([pts[k], o, w])
	var on := func(p: Vector2, up: float) -> Vector3: return (face.call(p.x, p.y) as Vector3) + Vector3(0, 0, up)
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		for side: float in [-1.0, 1.0]:
			var na := Vector3(-a[1].x * side * 0.86, -a[1].y * side * 0.86, 0.5)
			var nb := Vector3(-b[1].x * side * 0.86, -b[1].y * side * 0.86, 0.5)
			var q := [on.call(a[0] + a[1] * a[2] * side, 0.011), on.call(b[0] + b[1] * b[2] * side, 0.011), on.call(b[0], 0.011), on.call(a[0], 0.011)]
			var m := [na, nb, nb, na]
			if side > 0.0:
				q.reverse()
				m.reverse()
			tm.quad(q[0], q[1], q[2], q[3], "house_stone", [], m)
		tm.quad(on.call(a[0] - a[1] * a[2] * 0.13, 0.0125), on.call(b[0] - b[1] * b[2] * 0.13, 0.0125), on.call(b[0] + b[1] * b[2] * 0.13, 0.0125), on.call(a[0] + a[1] * a[2] * 0.13, 0.0125), "ancient_bed", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])


# ---------------------------------------------------------------- the mound

static func _turf(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite) -> void:
	var corner := atan2(WIDE + 0.05, FRONT - 0.18)
	const HOLE := 0.46
	var at := func(a: float, q: float) -> Vector3:
		var x := sin(a) * q
		var z := cos(a) * q
		var y := _hill(x, z, n)
		if z > 0.6:      # it is no higher than the front it leans on
			var near := 1.0 - smoothstep(WIDE - 0.1, WIDE + 0.8, absf(x))
			var top := _top(clampf(x, -WIDE, WIDE))
			y = lerpf(y, minf(y, top + 0.07), smoothstep(0.6, FRONT - 0.3, z) * near)
			y = lerpf(y, top + 0.05, smoothstep(FRONT - 1.0, FRONT - 0.25, z) * near)
		return Vector3(x, y, z)
	J.sheet(tm, 120, 40, "mound_turf", Vector3.UP, Vector2(14, 0), func(u: float, v: float) -> Vector3: 
		var q := lerpf(HOLE, FOOT, v)
		var lap := 0.022 * smoothstep(3.75, 4.0, q)      # (over the tops of the walls beside the front)
		return at.call(lerpf(corner - lap, TAU - corner + lap, u), q))
	J.sheet(tm, 30, 22, "mound_turf", Vector3.UP, Vector2(5, 0), func(u: float, v: float) -> Vector3:
		var a := lerpf(-corner, corner, u)
		return at.call(a, lerpf(HOLE, (FRONT - 0.20) / cos(a), v)))
	for sx: float in [-1.0, 1.0]:      # two walls of big stones splay out from the front and hold its sides, like the way into a barrow
		var d := Vector3(sin(corner) * sx, 0, cos(corner))
		var out := Vector3(-cos(corner) * sx, 0, sin(corner))
		var q0 := Vector2(WIDE, FRONT).length() - 0.12
		J.sheet(tm, 8, 6, "clay_daub", Vector3.BACK, Vector2.ONE, func(u: float, v: float) -> Vector3:
			var p: Vector3 = at.call(sx * corner, lerpf(q0, FOOT, u))
			return Vector3(p.x, lerpf(-S.UP - 0.1, p.y - 0.03, v), p.z) + out * 0.06)
		var y := -S.UP - 0.08
		while y < 1.6:
			var high := r.randf_range(0.20, 0.36)
			var q := q0 + r.randf() * 0.1
			while q < FOOT + 0.1:
				var w := r.randf_range(0.30, 0.72)
				var p: Vector3 = at.call(sx * corner, minf(q + w * 0.5, FOOT))
				q += w
				if y + high * 0.45 > p.y + 0.17:
					continue
				var c := d * (q - w * 0.5) + out * (0.19 - (y + 0.1) * 0.07 + r.randfn(0, 0.02))
				S._stone(tm, Vector3(c.x, y + high * 0.5, c.z), Vector3(w * 1.08, high * 1.10, r.randf_range(0.36, 0.48)), Vector3(r.randfn(-3, 3), rad_to_deg(atan2(out.x, out.z)) + r.randfn(0, 5), r.randfn(0, 4)), 5)
			y += high * 0.96
		var m: Vector3 = d * (q0 + FOOT) * 0.5
		tm.add_shape(TownMesh.box_shape(Vector3(FOOT - q0, 1.2, 0.4)), Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), m + out * 0.12 + Vector3(0, 0.3, 0)), "stone")
	for sx: float in [-1.0, 1.0]:      # packed solid between the room, the front and the turf
		S._stone(tm, Vector3(sx * 2.42, 0.85, 2.48), Vector3(0.74, 2.2, 0.72), Vector3(0, sx * 20.0, 0), 4)
	J.sheet(tm, 24, 3, "clay_daub", Vector3.LEFT, Vector2.ONE, func(u: float, v: float) -> Vector3:      # the sides of the smoke hole
		var a := u * TAU
		return Vector3(sin(a) * (HOLE - 0.02), lerpf(_roof(0.4) - 0.04, _hill(sin(a) * HOLE, cos(a) * HOLE, n) + 0.02, v), cos(a) * (HOLE - 0.02)))
	for row in 2:      # a low ring of stones round it, bedded in the turf
		for k in 11:
			var a := TAU * (k + 0.5 * row + r.randf() * 0.15) / 11.0
			var q := 0.60 - 0.03 * row
			S._stone(tm, Vector3(sin(a) * q, _hill(sin(a) * q, cos(a) * q, n) + 0.02 + 0.13 * row, cos(a) * q), Vector3(0.40, 0.19, 0.30), Vector3(r.randfn(0, 4), rad_to_deg(a), r.randfn(0, 4)), 4)
	# what grows on it: hay, in clumps that the wind has combed; less where children slide down it
	for k in 1000:
		var a := r.randf() * TAU
		var q := sqrt(r.randf()) * (FOOT + 0.25)
		var p: Vector3 = at.call(a, q)
		if q < 0.8 or p.z > 1.2 and absf(p.x) < 1.7 or p.z > FRONT - 0.15 and absf(p.x) < WIDE + 0.5 or n.get_noise_2d(p.x * 2.2, p.z * 2.2 + 90.0) < -0.02 + 0.28 * r.randf():
			continue
		tm.herb(["meadow", "tussock", "plume", "meadow", "tussock", "daisy", "spikes"][r.randi() % 7], p - Vector3(0, 0.03, 0), r.randf_range(0.55, 1.15), r.randf() * TAU, [S.OAT, Color(0.60, 0.48, 0.80), Color(0.95, 0.80, 0.42)][r.randi() % 3])
	for sx: float in [-1.0, 1.0]:
		for k in 12:
			tm.herb(["tussock", "meadow", "tussock", "plume"][k % 4], at.call(sx * (corner + 0.02), r.randf_range(4.1, FOOT)) as Vector3 - Vector3(0, 0.02, 0), r.randf_range(0.45, 0.85), r.randf() * TAU, S.OAT)
	for k in 15:      # along the front's edge it hangs over
		var x := r.randf_range(-WIDE, WIDE)
		tm.herb("tussock", Vector3(x, _top(x) + 0.05, FRONT - 0.32), r.randf_range(0.4, 0.8), r.randf() * TAU, S.OAT)
	# one can climb it
	const PARTS := 14
	for k in PARTS:
		var a0 := lerpf(corner, TAU - corner, float(k) / PARTS)
		var a1 := lerpf(corner, TAU - corner, float(k + 1) / PARTS)
		for e: Array in [[0.5, 2.2], [2.2, 3.9], [3.9, FOOT]]:
			var pts := PackedVector3Array()
			for a: float in [a0, a1]:
				for q: float in [e[0], e[1]]:
					var p: Vector3 = at.call(a, q)
					pts.append(p)
					pts.append(Vector3(p.x, minf(p.y - 0.1, _roof(minf(q, R)) + 0.06) if q < R + 0.4 else -0.6, p.z))
			tm.add_shape(TownMesh.hull_shape(pts), Transform3D.IDENTITY, "dirt")
	var lid := PackedVector3Array()
	for k in 7:
		var a := lerpf(-corner, corner, k / 6.0)
		var p: Vector3 = at.call(a, (FRONT - 0.25) / cos(a))
		lid.append_array([p, p - Vector3(0, 0.2, 0)])
	lid.append_array([at.call(0.0, 0.5), (at.call(0.0, 0.5) as Vector3) - Vector3(0, 0.3, 0)])
	tm.add_shape(TownMesh.hull_shape(lid), Transform3D.IDENTITY, "dirt")


# ---------------------------------------------------------------- inside

## The plan of the room: straight from the front, then round. t: 0 to 1, metres out: into the wall.
static func _plan(t: float, out := 0.0) -> Vector3:
	const A := 0.77
	var arc := TAU - A * 2.0
	const LEG := 0.72
	var all := arc * R + LEG * 2.0
	var s := t * all
	var q := R + out
	if s < LEG:
		return Vector3(sin(A) * q, 0, cos(A) * R + LEG - s)
	if s > all - LEG:
		return Vector3(-sin(A) * q, 0, cos(A) * R + s - (all - LEG))
	var a := A + (s - LEG) / R
	return Vector3(sin(a) * q, 0, cos(a) * q)


## How far down the lime still holds.
static func _lime(t: float, n: FastNoiseLite) -> float:
	return clampf(0.62 + 0.75 * n.get_noise_2d(t * 17.0, 7.0), 0.28, 0.98)


static func _walls(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite, seed_value: int) -> void:
	# a skirt of stones as high as a knee or a hip, and over it the earth, daubed and limed as far as the lime went
	J.sheet(tm, 220, 12, "croft_wash", Vector3.BACK, Vector2.ONE, func(u: float, v: float) -> Vector3:
		var p := _plan(u, 0.05 * n.get_noise_2d(u * 46.0, v * 9.0) + 0.02 * n.get_noise_2d(u * 190.0, v * 30.0))
		var low := _lime(u, n) + 0.09 * n.get_noise_2d(u * 420.0, 3.0) + 0.05 * n.get_noise_2d(u * 1400.0, 9.0)      # it has broken off over the stones
		p.y = lerpf(low, _roof(Vector2(p.x, p.z).length()) + 0.08, v)
		return p)
	J.sheet(tm, 60, 6, "clay_daub", Vector3.BACK, Vector2.ONE, func(u: float, v: float) -> Vector3:
		var p := _plan(u, 0.075)
		p.y = lerpf(-0.06, 1.3, v)
		return p)
	const ROUND := 14.9
	var y := -0.05
	while y < 1.2:
		var high := r.randf_range(0.15, 0.24)
		var s := r.randf() * 0.2
		while s < ROUND:
			var w := r.randf_range(0.20, 0.52)
			var t := (s + w * 0.5) / ROUND
			s += w
			if t > 0.995 or y > _lime(t, n) + 0.02:
				continue
			var a := _plan(t - 0.002)
			var b := _plan(t + 0.002)
			var c := _plan(t, 0.10)
			S._stone(tm, Vector3(c.x, y + high * 0.5, c.z), Vector3(w * 1.06, high * 1.08, 0.22), Vector3(r.randfn(0, 3), rad_to_deg(atan2(-(b.z - a.z), b.x - a.x)), r.randfn(0, 3)), 3, "house_stone")
		y += high
	# roots that found the warmth
	for big: Array in [[2.05, 4], [3.1, 7], [5.7, 8], [9.25, 5]]:
		var t0: float = (0.72 + (TAU * big[0] / 11.0 - 0.77) * R) / (0.72 * 2.0 + (TAU - 1.54) * R)
		var knot := _plan(t0, 0.03)
		knot.y = R_TOP + 0.26
		for q in 3:      # the earth they have pushed out
			S._stone(tm, Vector3(knot.x, R_TOP + 0.10 - 0.05 * q, knot.z) * Vector3(0.995, 1, 0.995), Vector3(0.16, 0.11, 0.10) * r.randf_range(0.6, 1.1), Vector3(r.randf() * 90.0, r.randf() * 360.0, 0), 3, "house_stone")
		for q in int(big[1]):
			var t := t0 + r.randfn(0, 0.004)
			var lean := r.randfn(0, 0.0022)
			var thin := r.randf_range(0.005, 0.014)
			var pts := [knot]
			for e in r.randi_range(4, 8):
				t = clampf(t + lean + r.randfn(0, 0.0022), 0.01, 0.99)
				var p := _plan(t, -0.034 - 0.015 * r.randf())
				p.y = (pts[-1] as Vector3).y - r.randf_range(0.07, 0.19)
				pts.append(p)
				if e > 0 and r.randf() < 0.45:      # a finer one leaves it
					var f := [p]
					var tf := t
					var away := lean + r.randfn(0, 0.004)
					for g in r.randi_range(2, 4):
						tf = clampf(tf + away + r.randfn(0, 0.0015), 0.01, 0.99)
						var pf := _plan(tf, -0.034)
						pf.y = (f[-1] as Vector3).y - r.randf_range(0.05, 0.11)
						f.append(pf)
					tm.tube(f, range(f.size()).map(func(i: int) -> float: return lerpf(thin * 0.55, 0.0015, float(i) / (f.size() - 1))), "bark", 4)
			tm.tube(pts, range(pts.size()).map(func(i: int) -> float: return lerpf(thin, 0.002, float(i) / (pts.size() - 1))), "bark", 5)
	# niches: a slab let into the wall with something on it
	for e: Array in [[4, 1.28], [7, 1.22], [8, 1.36]]:      # (between two posts)
		e[0] = (0.72 + (TAU * e[0] / 11.0 - 0.77) * R) / (0.72 * 2.0 + (TAU - 1.54) * R)
		var c := _plan(e[0], -0.02)
		var a := _plan(e[0] - 0.002)
		var b := _plan(e[0] + 0.002)
		tm.push_at(Vector3(c.x, e[1], c.z), rad_to_deg(atan2(-(b.z - a.z), b.x - a.x)) + 180.0)
		S._stone(tm, Vector3(0, 0, 0.06), Vector3(0.62, 0.07, 0.30), Vector3(2, r.randfn(0, 4), r.randfn(0, 2)), 5, "house_stone")
		tm.pot(["jug", "bowl", "jar"][r.randi() % 3], Vector3(-0.14, 0.04, 0.09), r.randi() % 60, 0.45, {"moss": 0.0, "collide": false}, r.randf() * TAU)
		W.candle(tm, Vector3(0.14, 0.04, 0.10), r.randf_range(0.05, 0.12))
		tm.pop()
	const SIDES := 12
	for k in SIDES:
		var t := (k + 0.5) / SIDES
		var c := _plan(t, 0.16)
		var a := _plan(float(k) / SIDES)
		var b := _plan(float(k + 1) / SIDES)
		tm.add_shape(TownMesh.box_shape(Vector3(a.distance_to(b) + 0.2, 2.6, 0.3)), Transform3D(Basis(Vector3.UP, atan2(-(b.z - a.z), b.x - a.x)), Vector3(c.x, 1.2, c.z)), "stone")


static func _beams(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite, seed_value: int) -> void:
	# old hay and sticks between the beams
	J.sheet(tm, 60, 9, "hand_straw_in", Vector3.DOWN, Vector2(16.0, -1.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var far := R + 0.25
		if cos(a) > 0.0:
			far = minf(3.35, maxf(far, minf((FRONT - S.T + 0.28) / maxf(cos(a), 0.01), (R * 0.7 + 0.1) / maxf(absf(sin(a)), 0.01))))
		var q := lerpf(0.42, far, v)
		return Vector3(sin(a) * q, _under(sin(a) * q, cos(a) * q) + 0.05 + 0.03 * n.get_noise_3d(sin(a) * 15.0, v * 20.0, cos(a) * 15.0), cos(a) * q))
	const N := 11
	for k in N:
		var a := TAU * (k + 0.5) / N + r.randfn(0, 0.05)
		var d := Vector3(sin(a), 0, cos(a))
		var side := Vector3(cos(a), 0, -sin(a))
		var far := R - 0.16
		if absf(a - TAU * roundf(a / TAU)) < 0.6:      # (those over the door rest on the front)
			far = (FRONT - S.T + 0.16) / cos(a)
		var bend := r.randfn(0, 0.14)
		var thick := r.randf_range(0.062, 0.088)
		var foot := d * far
		var pts := [foot + Vector3(0, _under(foot.x, foot.z) - 0.08, 0), d * far * 0.66 + side * bend + Vector3(0, _under(foot.x * 0.66, foot.z * 0.66) - 0.07, 0), d * far * 0.36 - side * bend * 0.4 + Vector3(0, _under(foot.x * 0.36, foot.z * 0.36) - 0.06, 0), d * 0.40 + Vector3(0, _roof(0.4) - 0.05, 0)]
		Kit.limb(tm, pts, thick, thick * 0.72, "timber", seed_value + k * 7, 9, 0.16, 0.7)
		if far < R:      # the post it stands on, out of the same tree
			Kit.limb(tm, [Vector3(foot.x, -0.05, foot.z), foot * 0.99 + side * r.randfn(0, 0.05) + Vector3(0, 1.1, 0), foot + Vector3(0, _roof(far) - 0.08, 0)], thick * 1.1, thick * 0.95, "timber", seed_value + k * 7 + 3, 9, 0.16, 0.7)
			W_rope(tm, foot + Vector3(0, _roof(far) - 0.14, 0), d, thick * 1.14)
	J.beam(tm, Vector3(-1.45, _under(0.0, FRONT - 0.7) - 0.24, FRONT - 0.70), Vector3(1.75, _under(0.0, FRONT - 0.7) - 0.22, FRONT - 0.70), 0.15, 0.15, "timber_old", seed_value + 88)      # those over the door lie on this
	for ring: Array in [[0.44, -0.09, 0.055], [1.15, -0.02, 0.022], [1.75, 0.0, 0.02], [2.25, 0.01, 0.02]]:      # hoops of green wood round them
		var pts := []
		for q in 9:
			var a := TAU * q / 8.0
			pts.append(Vector3(sin(a) * ring[0], _under(sin(a) * ring[0], cos(a) * ring[0]) + ring[1] + 0.01 * sin(q * 2.0), cos(a) * ring[0]))
		Kit.limb(tm, pts, ring[2], ring[2], "timber", seed_value + int(ring[0] * 50.0), 7, 0.1, 0.5)


## A few turns of rope where a beam meets its post.
static func W_rope(tm: TownMesh, c: Vector3, d: Vector3, q: float) -> void:
	var side := Vector3(d.z, 0, -d.x)
	var pts := []
	var rad := []
	for k in 25:
		var a := TAU * k / 8.0
		pts.append(c + (side * cos(a) + d * sin(a)) * q + Vector3(0, (k - 12) * 0.006, 0))
		rad.append(0.012)
	tm.tube(pts, rad, "leather_dark", 4)


static func _fire(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite) -> void:
	for k in 13:
		var a := TAU * (k + r.randf() * 0.3) / 13.0
		S._stone(tm, Vector3(sin(a) * 0.52, 0.05, cos(a) * 0.52), Vector3(0.27, r.randf_range(0.16, 0.24), 0.20), Vector3(r.randfn(0, 7), rad_to_deg(a), r.randfn(0, 7)), 4, "house_stone")
	J.sheet(tm, 26, 4, "ash", Vector3.UP, Vector2(3.0, 0.8), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		return Vector3(cos(a) * v * 0.50, 0.075 * (1.0 - v * v * 0.6) + 0.012 * n.get_noise_2d(cos(a) * v * 200.0, sin(a) * v * 200.0), sin(a) * v * 0.50))
	for k in 7:      # logs leaned together, black where they meet
		var a := TAU * k / 7.0 + r.randfn(0, 0.15)
		var d := Vector3(sin(a), 0, cos(a))
		tm.tube([d * 0.40 + Vector3(0, 0.09, 0), d * 0.18 + Vector3(0, 0.21, 0), d * 0.03 + Vector3(0, 0.30, 0)], [0.042, 0.040, 0.028], "bark" if k % 2 else "coal", 8)
	for k in 30:
		tm.blob(Vector3(r.randfn(0, 0.15), 0.09, r.randfn(0, 0.15)), Vector3(0.045, 0.032, 0.04) * r.randf_range(0.7, 1.3), "coal", 6, 4)
	for k in 22:      # and between them it glows
		tm.blob(Vector3(r.randfn(0, 0.12), 0.088, r.randfn(0, 0.12)), Vector3(0.020, 0.012, 0.011) * r.randf_range(0.5, 1.2), "fire", 5, 3)
	tm.flame(Vector3(0, 0.12, 0), 0.62, 0.66)
	tm.flame(Vector3(-0.14, 0.11, 0.07), 0.38, 0.45)
	tm.flame(Vector3(0.13, 0.11, -0.08), 0.40, 0.48)
	# three poles and a chain
	var tip := Vector3(0.02, 1.72, 0.0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		Kit.limb(tm, [Vector3(sin(a) * 0.74, -0.02, cos(a) * 0.74), Vector3(sin(a) * 0.40, 0.85, cos(a) * 0.40), tip + Vector3(-sin(a) * 0.05, 0.10, -cos(a) * 0.05)], 0.027, 0.02, "timber", 311 + k, 7, 0.12, 0.4)
	F._chain(tm, tip, Vector3(0.02, 1.02, 0.0))
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(0.02, 0.72, 0.0)))
	W.cooking_pot(tm, Vector3.ZERO)
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(0.95, 0.5, 0.95)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "stone")


static func _things(tm: TownMesh, r: RandomNumberGenerator, seed_value: int) -> void:
	# the bed at the back, where it is warmest
	tm.push_at(Vector3(-0.15, 0, -2.06), 90.0 + r.randfn(0, 3))
	S._pallet(tm, Vector3.ZERO, seed_value)
	tm.pop()
	S._box(tm, Vector3(1.55, 0, -1.62), -52, seed_value)
	# a board on two stones to eat at, stumps to sit on
	tm.push_at(Vector3(-1.72, 0, 0.55), 78)
	for sx: float in [-0.42, 0.42]:
		S._stone(tm, Vector3(sx, 0.20, 0), Vector3(0.30, 0.44, 0.36), Vector3(0, r.randfn(0, 10), 0), 5, "house_stone")
	J.plank(tm, Vector3(0, 0.45, 0), Vector3(1.30, 0.055, 0.46), "wood", seed_value + 71, {"arris": 0.018, "rough": 0.012})
	S._meal(tm, Vector3(0, 0.48, 0), r)
	tm.add_shape(TownMesh.box_shape(Vector3(1.3, 0.48, 0.46)), Transform3D(Basis(), Vector3(0, 0.24, 0)), "wood")
	tm.pop()
	for p: Vector3 in [Vector3(-1.05, 0, 0.78), Vector3(0.92, 0, -0.55)]:
		Kit.trunk(tm, p + Vector3(0, -0.05, 0), p + Vector3(r.randfn(0, 0.02), r.randf_range(0.34, 0.42), 0), 0.19, 0.165, "timber_old", r.randi() % 900)
	S._rag_rug(tm, Vector3(-0.1, 0.008, -1.22), 0.48, seed_value)
	# on the other side what they live by
	tm.push_at(Vector3(1.72, 0, 0.50), -68)
	S._trade(tm, Vector3(-0.15, 0, 0.0), seed_value, r)
	tm.pop()
	W.sack(tm, Vector3(-1.62, 0, 1.95), 30, "hessian", 1.0)
	W.sack(tm, Vector3(-1.20, 0, 2.24), 200, "hessian", 0.8, true)
	W.broom(tm, Vector3(1.50, 0, 2.38), 180, 10)
	W.cloak_on_peg(tm, Vector3(-0.60, 1.66, FRONT - S.T - 0.02), 180, ["cloth_moss", "cloth_slate", "cloth_brown"][seed_value % 3])
	for k in 12:      # bunches from the hoops
		var a := r.randf() * TAU
		var q := r.randf_range(1.25, 2.1)
		if cos(a) > 0.45:
			continue
		var top := Vector3(sin(a) * q, _under(sin(a) * q, cos(a) * q) - 0.09, cos(a) * q)
		tm.tube([top + Vector3(0, 0.15, 0), top], [0.005, 0.005], "rope", 4)
		S._bunch(tm, top, r)
	tm.tube([Vector3(1.3, _under(1.3, 1.2) + 0.08, 1.2), Vector3(1.3, _under(1.3, 1.2) - 0.06, 1.2)], [0.006, 0.006], "rope", 4)
	W.hanging_coil(tm, Vector3(1.3, _under(1.3, 1.2) - 0.05, 1.2), 0.14)


static func _outside(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite, seed_value: int) -> void:
	tm.weather()
	F.bench(tm, Vector3(-1.45, -S.UP, FRONT + 0.50), 4, 1.1)
	W.bucket(tm, Vector3(1.62, -S.UP, FRONT + 0.52))
	tm.weather(false)
	F.lantern(tm, Vector3(DOOR - 0.98, 1.62, FRONT + 0.22), "lantern", 0.8)
	tm.tube([Vector3(DOOR - 0.98, 1.74, FRONT - 0.05), Vector3(DOOR - 0.98, 1.79, FRONT + 0.14), Vector3(DOOR - 0.98, 1.75, FRONT + 0.24), Vector3(DOOR - 0.98, 1.655, FRONT + 0.245), Vector3(DOOR - 0.98, 1.625, FRONT + 0.22)], [0.014, 0.013, 0.012, 0.01, 0.008], "iron_rust", 6)
	tm.push_at(Vector3(4.1, -S.UP, FRONT + 1.5), 50)
	for z: float in [-0.18, 0.18]:
		Kit.limb(tm, [Vector3(-0.85, 0.02, z), Vector3(0, 0.03, z), Vector3(0.85, 0.01, z)], 0.055, 0.05, "bark", 41 + int(z * 50.0), 8, 0.12, 0.5)
	for sx: float in [-0.78, 0.78]:
		Kit.limb(tm, [Vector3(sx, -0.1, 0.0), Vector3(sx * 1.02, 0.5, 0.02), Vector3(sx * 1.08, 0.98, 0.0)], 0.045, 0.035, "bark", 51 + int(sx * 9.0), 8, 0.12, 0.5)
	tm.push_at(Vector3(0, 0.05, 0), 0)
	S._logs(tm, 1.3, 5, seed_value + 9)
	tm.pop()
	tm.pop()
	for k in 30:      # weeds along the foot of the front
		var x := r.randf_range(-3.6, 3.6)
		if absf(x - DOOR) < 0.95:
			continue
		tm.herb(["tussock", "meadow", "tussock", "spikes", "bush"][r.randi() % 5], Vector3(x, -S.UP - 0.02, FRONT + r.randf_range(0.14, 0.4)), r.randf_range(0.45, 0.9), r.randf() * TAU, S.OAT)


static func finish(home: Node3D, seed_value: int) -> void:
	S._door(home, Vector3(DOOR, 0, FRONT), seed_value, Rect2(-R + 0.3, -R + 0.3, R * 2.0 - 0.6, R + FRONT - S.T - 0.3))
	S._fire(home, Vector3(0, 0.50, 0))
	TownFx.light(home, Vector3(0.0, 2.1, 0.9), Color(1.0, 0.76, 0.48), 0.52, 4.5)
	S._smoke(home, Vector3(0, TALL, 0))
