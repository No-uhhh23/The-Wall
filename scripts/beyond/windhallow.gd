extends BeyondCastles
## Windhallow, the castle at the edge of the world. The wind comes over the land,
## goes through it and drops off the brink behind, and it has never once stopped
## pulling. So the place is moored like a ship: two stone giants on the road have
## its chains over their shoulders, the roofs have grown the shape of the wind,
## a harp taller than a house stands on the great tower and plays, and the side
## toward the brink has already gone over.
##
## The plan, the courts, the hall and every way through are the other castles'
## (beyond_castles.gd); this only says what Windhallow does another way.

const WIND := Vector3(0.64, 0.0, 0.77)       # where it blows to, in the castle's space
const ASIDE := Vector3(0.77, 0.0, -0.64)     # across it
const Flags := preload("res://scripts/beyond/wind_flags.gd")
const Loose := preload("res://scripts/beyond/loose_stones.gd")
const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")
const HAUL := 5.0                            # the giants' size; one unit of the sculpture in metres
const GIANT := Vector2(21.5, -74.0)
const BREACH := Vector2(24.6, 34.0)          # where the back wall is open, x from and to
const PIER_X := 29.3
const PIER_END := 113.0

var _site := Transform3D()
var _plain := Transform3D()      # tm's frame before a tower was bent
var _bend := 0.0
var _bare := false               # the next crests have lost their slates
var _flags := Flags.new()
var _loose: Loose
var _belts := []                 # where the shaft being drawn has its dark courses
var _waymarks := false           # no wardens at the gate: the giants stand there


func _build(ahead: Array = []) -> void:   # (never drawn ahead: its road is drawn in the world, BeyondCastles.draw_ahead)
	_site = root.global_transform
	_beds = [Vector3(-22, 0, -8), Vector3(22, 0, -8), Vector3(-38, U, 8), Vector3(31.5, U, 12), Vector3(43, U, 18)]
	# the road runs far beyond a castle's own clearing: no grass through it, no trees on it
	var clear := []
	for k in 9:
		var c := _road(k / 8.0)
		var w := _site * Vector3(c.x, 0, c.y)
		clear.append([Vector2(w.x, w.z), 14.0, 0.0, root])
	root.set_meta("clearings", clear)
	var bare := []      # and only tufts between its stones, more of them lower down
	for k in 46:
		var t := k / 45.0
		if t < 0.6 or k % 3:
			bare.append([_road(t) + Vector2(1.1 * sin(k * 2.4), 0.0), 3.3 - 1.7 * smoothstep(0.35, 0.95, t)])
	root.set_meta("bare", bare)
	_loose = Loose.new(417, _ground, {"stone_a": Color(0.53, 0.51, 0.46), "stone_b": Color(0.37, 0.39, 0.40), "stone_c": Color(0.47, 0.44, 0.38),
		"moss_color": Color(0.33, 0.37, 0.20), "lichen_color": Color(0.70, 0.68, 0.55)})
	_later.append(func() -> void:      # (after the drawing: by then they are all laid and hoisted)
		_loose.commit(root)
		_flags.commit(root))
	await super._build(ahead)
	if is_instance_valid(root):
		_near_only("CastleFine", 185.0, true)      # there is twice as much of it here as at the others


## The ground at a spot in the castle's space, from its paving.
func _ground(x: float, z: float) -> float:
	var w := _site * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - _site.origin.y


# --- What the wind does to things --------------------------------------------------

## Everything drawn until _unbend() leans down the wind from p.y up; what one can
## bump into stays upright.
func _bend_from(p: Vector3, k: float) -> void:
	_plain = tm.xf
	_bend = k
	var b := Basis(Vector3.RIGHT, Vector3(WIND.x * k, 1.0, WIND.z * k), Vector3.BACK)
	for m: TownMesh in [tm, fd, ins]:
		m.push(Transform3D(b, p - b * p))


func _unbend() -> void:
	_bend = 0.0
	_pop()


func _solid_round(p: Vector3, r: float, y0: float, y1: float) -> void:
	if _bend == 0.0:
		super._solid_round(p, r, y0, y1)
		return
	var mid := (y0 + y1) * 0.5
	tm.add_shape(TownMesh.cyl_shape(r, y1 - y0), tm.xf.affine_inverse() * _plain * Transform3D(Basis(), p + Vector3(0, mid, 0) + WIND * _bend * mid))


## A smooth line through points, `n` steps to each stretch.
static func _smooth(p: Array, n: int) -> Array:
	var out := []
	for k in p.size() - 1:
		for i in n:
			out.append(_between(p, k, float(i) / n))
	out.append(p[-1])
	return out


static func _between(p: Array, k: int, t: float) -> Variant:
	var a: Variant = p[maxi(k - 1, 0)]
	var b: Variant = p[k]
	var c: Variant = p[k + 1]
	var d: Variant = p[mini(k + 2, p.size() - 1)]
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)


## A streamer on the wind from `a`.
func _pennon(a: Vector3, long: float, wide: float, dye := Flags.STORM) -> void:
	_flags.streamer(tm.xf * a, tm.xf.basis * WIND, long, wide, dye)


func _finial(p: Vector3, r: float) -> void:
	var s := clampf(r / 3.0, 0.5, 1.8)
	tm.tube([p + Vector3(0, -0.4, 0), p + Vector3(0, 1.6, 0) * s, p + Vector3(0, 3.0, 0) * s + WIND * 0.3 * s], [0.10 * s, 0.07 * s, 0.03], "metal_" + theme, 6)
	_pennon(p + Vector3(0, 2.9, 0) * s + WIND * 0.28 * s, 4.6 * s, 1.35 * s, Flags.SALT if absi(int(p.x)) % 3 == 0 else Flags.STORM)


## The tower tops: a hood of slates drawn out down the wind until its peak curls
## over like a breaking wave, a bronze keel along its back.
func _roof(p: Vector3, r: float, kind: String) -> void:
	if kind == "horn":
		_wind_horn(p, r)
		return
	if kind != "crest":
		super._roof(p, r, kind)
		return
	r *= 1.30 if r < 4.5 else 1.12
	var tall := 1.12
	# where its middle runs (downwind, up), and how deep and how broad it is there: round
	# at the eaves, a blade at the top
	var spine := _smooth([Vector2(0, -0.10), Vector2(0.03, 0.30), Vector2(0.12, 0.80), Vector2(0.30, 1.34), Vector2(0.60, 1.88), Vector2(1.02, 2.36), Vector2(1.56, 2.72), Vector2(2.16, 2.90), Vector2(2.66, 2.88)], 2)
	var wide := _smooth([Vector2(1.10, 1.10), Vector2(0.96, 0.92), Vector2(0.86, 0.72), Vector2(0.73, 0.53), Vector2(0.58, 0.37), Vector2(0.43, 0.24), Vector2(0.28, 0.14), Vector2(0.13, 0.06), Vector2(0.01, 0.008)], 2)
	var rows := spine.size()
	var sides := 16
	var mid := []
	var out := []
	for i in rows:
		var t: Vector2 = ((spine[mini(i + 1, rows - 1)] as Vector2) - (spine[maxi(i - 1, 0)] as Vector2)).normalized()
		mid.append(p + (WIND * spine[i].x + Vector3(0, spine[i].y * tall, 0)) * r)
		out.append(-WIND * t.y + Vector3(0, t.x, 0))
	var at := func(i: int, a: float, k := 1.0) -> Vector3:
		return mid[i] + ((out[i] as Vector3) * cos(a) * float(wide[i].x) + ASIDE * sin(a) * float(wide[i].y)) * r * k
	if _bare:
		_ribs(p, r, rows, at)
	else:
		var v := 0.0
		for i in rows - 1:
			# laid in tiers: the foot of each stands out over the one below it
			var lap := 1.07 if i % 3 == 0 else (1.035 if i % 3 == 1 else 1.0)
			var lap2 := 1.035 if i % 3 == 0 else 1.0
			var dv := (mid[i] as Vector3).distance_to(mid[i + 1])
			for k in sides:
				var a := TAU * k / sides
				var b := TAU * (k + 1) / sides
				var q := [at.call(i, a, lap), at.call(i, b, lap), at.call(i + 1, b, lap2), at.call(i + 1, a, lap2)]
				var na: Vector3 = ((out[i] as Vector3) * cos(a) * float(wide[i].y) + ASIDE * sin(a) * float(wide[i].x)).normalized()
				var nb: Vector3 = ((out[i] as Vector3) * cos(b) * float(wide[i].y) + ASIDE * sin(b) * float(wide[i].x)).normalized()
				var ring := float(wide[i].x) * r
				var ring2 := float(wide[i + 1].x) * r
				tm.quad(q[0], q[1], q[2], q[3], "roofs_" + theme, [Vector2(a * ring, v), Vector2(b * ring, v), Vector2(b * ring2, v + dv), Vector2(a * ring2, v + dv)], [na, nb, nb, na])
				if i % 3 == 0:      # the lip under a tier
					var under: Vector3 = -((mid[i + 1] as Vector3) - mid[i]).normalized()
					var q1: Vector3 = at.call(i, a, 0.97 if i > 0 else 0.55)
					var q2: Vector3 = at.call(i, b, 0.97 if i > 0 else 0.55)
					tm.quad(q1, q2, q[1], q[0], "roofs_" + theme, [], [under, under, under, under])
			v += dv
		var keel := []
		var thick := []
		for i in rows:
			keel.append(at.call(i, 0.0, 1.05))
			thick.append(r * lerpf(0.075, 0.03, float(i) / rows))
		tm.tube(keel, thick, "metal_" + theme, 6)
		for i in range(1, rows - 3, 2):      # teeth on it, all blown one way
			var q: Vector3 = keel[i]
			var o: Vector3 = out[i]
			tm.tube([q, q + o * r * 0.13 + WIND * r * 0.05, q + o * r * 0.17 + WIND * r * 0.20], [r * 0.045, r * 0.035, 0.01], "metal_" + theme, 5)
		for a: float in [1.15, -1.15]:
			var rib := []
			for i in range(0, rows, 2):
				rib.append(at.call(i, a, 1.045))
			tm.tube(rib, rib.map(func(_q: Vector3) -> float: return r * 0.028), "metal_" + theme, 5)
	_pennon(mid[-2], r * 1.7, r * 0.34, Flags.RUST if _bare else Flags.STORM)


## No roof: a bronze trumpet with its mouth to the wind, for the wind to blow.
func _wind_horn(p: Vector3, r: float) -> void:
	var bronze := "bronze_" + theme
	tm.lathe(p, [Vector2(r + 0.2, -0.1), Vector2(r + 0.2, 0.5), Vector2(r - 0.4, 0.7), Vector2(r * 0.42, 1.1), Vector2(r * 0.36, 2.4), Vector2(0, 2.4)], 16, dark)
	var s := r / 3.6
	var up := Vector3.UP * s
	var w := WIND * s
	# from the small end, curled round over the post, forward to the bell
	var line := _smooth([p + up * 2.2 + w * 2.6, p + up * 1.7 + w * 3.9, p + up * 2.7 + w * 5.0, p + up * 4.3 + w * 4.4, p + up * 4.4 + w * 2.0, p + up * 3.9 - w * 0.6, p + up * 4.3 - w * 3.0, p + up * 5.1 - w * 4.7, p + up * 5.6 - w * 5.5], 3)
	var n := line.size()
	var rad := []
	for k in n:
		var t := float(k) / (n - 1)
		rad.append((0.16 + 0.75 * t * t + 2.0 * pow(t, 9.0)) * s)
	tm.tube(line, rad, bronze, 14, true)
	var mouth: Vector3 = line[-1]
	var d: Vector3 = ((line[-1] as Vector3) - line[-2]).normalized()
	var lip := []
	var a0: Vector3 = d.cross(Vector3.UP).normalized()
	var b0: Vector3 = a0.cross(d).normalized()
	for k in 17:
		lip.append(mouth + (a0 * cos(TAU * k / 16.0) + b0 * sin(TAU * k / 16.0)) * float(rad[-1]))
	tm.tube(lip, lip.map(func(_q: Vector3) -> float: return 0.17 * s), "brass", 6)
	# the throat, dark, so that one looks into it and not through it
	for k in 16:
		var ma: Vector3 = (line[-3] as Vector3).lerp(lip[k] - mouth + line[-3], 0.42)
		var mb: Vector3 = (line[-3] as Vector3).lerp(lip[k + 1] - mouth + line[-3], 0.42)
		var inw: Vector3 = (mouth - lip[k]).normalized() * 0.7 + d * 0.7
		tm.quad(lip[k], lip[k + 1], mb, ma, bronze, [], [inw, inw, inw, inw])
		tm.tri(ma, mb, line[-5], "ancient_dark", [], [d, d, d])
	for k: int in [n - 5, n - 11, n - 16]:
		var q: Vector3 = ((line[k + 1] as Vector3) - line[k - 1]).normalized()
		tm.tube([line[k] - q * 0.18 * s, line[k] - q * 0.12 * s, line[k] + q * 0.12 * s, line[k] + q * 0.18 * s], [rad[k], float(rad[k]) * 1.22, float(rad[k]) * 1.22, rad[k]], "brass", 14)
	tm.tube([p + up * 2.3 + ASIDE * 0.9 * s, p + up * 3.3 + ASIDE * 0.85 * s, p + up * 3.75], [0.16 * s, 0.13 * s, 0.13 * s], "iron_rust", 6)
	tm.tube([p + up * 2.3 - ASIDE * 0.9 * s, p + up * 3.3 - ASIDE * 0.85 * s, p + up * 3.75], [0.16 * s, 0.13 * s, 0.13 * s], "iron_rust", 6)
	_pennon(line[7], 6.4 * s, 1.5 * s, Flags.SALT)


## A hood the wind has stripped: its ribs and hoops, and a sail somebody bent over
## them in place of slates, in ribbons.
func _ribs(p: Vector3, r: float, rows: int, at: Callable) -> void:
	for k in 9:
		var a := TAU * k / 9.0
		var to: int = [rows, rows, rows - 5, rows, 7, rows, rows - 7, rows, rows][k]
		var line := []
		for i in range(0, to, 2):
			line.append(at.call(i, a))
		if line.size() > 1:
			tm.tube(line, line.map(func(_q: Vector3) -> float: return r * 0.034), "timber_old", 5)
	for i: int in [0, 4, 8, 11]:
		var hoop := []
		for k in 13:
			hoop.append(at.call(i, TAU * k / 12.0, 0.99))
		tm.tube(hoop, hoop.map(func(_q: Vector3) -> float: return r * 0.030), "metal_" + theme, 5)
	for s: Array in [[0.25, 1.35, 2, 11], [-0.45, -1.7, 1, 9], [2.0, 2.9, 0, 6]]:
		J.cloth(tm, 5, 7, "cloth_oat", 0, Vector2(r * 1.1, r * 1.7), func(u: float, v: float) -> Vector3:
			var i0 := lerpf(s[3], s[2], v)
			var i := int(i0)
			var a := lerpf(s[0], s[1], u)
			var q: Vector3 = (at.call(i, a, 1.03) as Vector3).lerp(at.call(mini(i + 1, rows - 1), a, 1.03), i0 - i)
			var loose := smoothstep(0.45, 1.0, v) * (0.35 + 0.65 * absf(sin(u * 9.0 + p.x)))
			return q + (WIND * 0.55 + Vector3(0, 0.12 * sin(u * 7.0), 0) + ASIDE * 0.1 * sin(v * 6.0 + u * 5.0)) * r * 0.55 * loose)


## Cloth on a wall goes with the wind: against the stone where it blows at it,
## along the wall where it blows past, up in the lee.
func _banner(top: Vector3, w: float, h: float, m: TownMesh = null) -> void:
	if m == ins:
		super._banner(top, w, h, m)
		return
	var g := tm if m == null else m
	var blow := (g.xf.basis.inverse() * WIND)
	blow.z = minf(blow.z, 0.0) * 0.6
	g.tube([top + Vector3(-w * 0.5 - 0.35, 0.10, -0.42), top + Vector3(0, 0.05, -0.44), top + Vector3(w * 0.5 + 0.35, 0.11, -0.42)], [0.07, 0.075, 0.06], "timber_old", 6)
	for sx: float in [-1.0, 1.0]:
		g.tube([top + Vector3(sx * w * 0.4, 0.26, 0.05), top + Vector3(sx * w * 0.4, 0.24, -0.46), top + Vector3(sx * w * 0.4, 0.02, -0.48)], [0.04, 0.035, 0.025], "iron_rust", 5)
	for k in 6:      # laced to the pole
		var x := (k - 2.5) / 2.5 * w * 0.46
		g.tube([top + Vector3(x, 0.15, -0.44), top + Vector3(x, 0.05, -0.53), top + Vector3(x, -0.06, -0.46), top + Vector3(x, 0.05, -0.36), top + Vector3(x, 0.15, -0.44)], [0.018, 0.018, 0.018, 0.018, 0.018], "rope", 4)
	_flags.wall(g.xf * (top + Vector3(0, 0.0, -0.46)), g.xf.basis * Vector3.LEFT, g.xf.basis * Vector3.FORWARD, w, h * 1.06, g.xf.basis * blow,
		Flags.SALT if absi(int(top.x * 7.0 + top.y)) % 3 == 1 else Flags.STORM)


# --- Stone ---------------------------------------------------------------------------

func _tower(p: Vector3, r: float, h: float, o := {}) -> void:
	if absf(p.z + 51.0) < 0.5 or (absf(p.x) == KEEP.end.x and p.z == KEEP.position.y):      # the gate's two and the keep's front two
		o = o.merged({"roof": "horn", "drum": 2.6})
	_belts = []
	if not o.get("broken", false):
		var y0: float = float(o.get("windows", 7.0)) + 3.3
		while y0 < h - 4.6:
			_belts.append(y0 + 0.6)
			y0 += 6.2
	_bend_from(p, o.get("lean", 0.045))
	super._tower(p, r, h, o)
	# courses of dark slate-stone between the windows' rows, standing a hand proud
	if not o.get("broken", false):
		var y: float = float(o.get("windows", 7.0)) + 3.3
		while y < h - 4.6:
			_belt(p, r + (0.24 if absf(y + 0.5 - h * 0.55 - 0.3) < 1.0 else 0.09), y, 1.25)
			y += 6.2
		_belt(p, r + 0.46, 1.6, 1.3)
	_unbend()


## Every storey was built by other masons: great blocks at the foot, small stuff
## at the top, the change hidden behind a dark course.
func _shaft(p: Vector3, prof: Array, sides: int, ph: float) -> void:
	var from := [prof[0]]
	var cuts := _belts.duplicate()
	var n := 0
	for k in range(1, prof.size()):
		var a: Vector2 = prof[k - 1]
		var b: Vector2 = prof[k]
		while not cuts.is_empty() and float(cuts[0]) < b.y:
			var c := a.lerp(b, (float(cuts[0]) - a.y) / maxf(b.y - a.y, 0.001))
			cuts.pop_front()
			tm.lathe(p, from + [c], sides, _course(n, p), Vector3.ZERO, false, 1.0, ph)
			from = [c]
			n += 1
		from.append(b)
	tm.lathe(p, from, sides, _course(n, p), Vector3.ZERO, false, 1.0, ph)


func _course(n: int, p: Vector3) -> String:
	return ["stone_gale_big", "stone_gale", "stone_gale_small", "stone_gale", "stone_gale_small"][mini(n + absi(int(p.x)) % 2 * mini(n, 1), 4)] + "_grand"


## Two courses of dark stone along a wall, on its -Z face. Where they end they are
## toothed into the pale, and a few strays go on: no mason ever stopped on a line.
func _dark_courses(x0: float, x1: float, y: float, z: float, out := -1.0) -> void:
	var h := 0.52
	for row in 2:
		var a := x0 + (0.9 if row == 1 else 0.0) + rng.randf_range(0.0, 0.5)
		var b := x1 - (0.0 if row == 1 else 1.1) - rng.randf_range(0.0, 0.5)
		tm.box(Vector3((a + b) * 0.5, y + h * (row + 0.5), z), Vector3(b - a, h, 0.24), dark, Vector3.ZERO, false)
		for side: float in [-1.0, 1.0]:
			var x := a if side < 0.0 else b
			for i in 3:
				x += side * rng.randf_range(0.7, 1.5)
				var w := rng.randf_range(0.6, 1.1)
				if x - w * 0.5 < x0 - 3.2 or x + w * 0.5 > x1 + 3.2:
					break
				tm.box(Vector3(x, y + h * (row + 0.5), z - out * 0.03 * (i + 1)), Vector3(w, h * 0.96, 0.24), dark, Vector3.ZERO, false)


## A ring of dark courses round a tower.
func _belt(p: Vector3, r: float, y: float, h: float) -> void:
	var sides: int = th.sides
	tm.lathe(p, [Vector2(r - 0.3, y), Vector2(r, y)], sides, dark)
	tm.lathe(p, [Vector2(r, y), Vector2(r, y + h)], sides, dark)
	tm.lathe(p, [Vector2(r, y + h), Vector2(r - 0.3, y + h)], sides, dark)


## A dressed block with its own cut of stone: worn edges, a face a little out of true.
func _block(c: Vector3, size: Vector3, rot := Vector3.ZERO, mat := "", m: TownMesh = null) -> void:
	var g := fd if m == null else m
	var id := rng.randi() % 60
	var key := mat if mat != "" else String(th.stone) + "_cut"
	g.push(Transform3D(Basis.from_euler(rot * (PI / 180.0)), c))
	var h := size * 0.5
	var top := []
	var foot := []
	var in_ := minf(size.y, minf(size.x, size.z)) * 0.22
	var e := Vector2(rng.randf_range(0.0, 0.10), rng.randf_range(0.0, 0.10))
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var x := s.x * h.x * (1.0 - (e.x if s.y > 0 else e.y))
		var z := s.y * h.z * (1.0 - (e.y if s.x > 0 else e.x))
		foot.append(Vector3(x, -h.y, z))
		top.append(Vector3(x - s.x * in_, h.y + rng.randf_range(-0.04, 0.03) * size.y, z - s.y * in_))
	var u0 := id * 100.0 + 20.0
	var flat := func(q: Vector3) -> Vector2: return Vector2(u0 + q.x, q.z)
	g.quad(top[0], top[1], top[2], top[3], key, top.map(flat), [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	for k in 4:
		var j := (k + 1) % 4
		var d: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][k]
		var a := Vector3(foot[k].x, h.y - in_ * 0.8, foot[k].z)
		var b := Vector3(foot[j].x, h.y - in_ * 0.8, foot[j].z)
		var w := a.distance_to(b)
		var n1 := (d + Vector3.UP).normalized()
		g.quad(foot[k], foot[j], b, a, key, [Vector2(u0, 0), Vector2(u0 + w, 0), Vector2(u0 + w, size.y), Vector2(u0, size.y)], [d, d, d, d])
		g.quad(a, b, top[j], top[k], key, [Vector2(u0, 0), Vector2(u0 + w, 0), Vector2(u0 + w, in_), Vector2(u0, in_)], [n1, n1, n1, n1])
	g.pop()


## A feather cut in stone, its root at `a`, lying on a face that looks along `n`.
func _feather(m: TownMesh, a: Vector3, dir: Vector3, n: Vector3, long: float, wide: float, curl: float, mat: String) -> void:
	var side := dir.cross(n).normalized()
	var last := []
	for k in 6:
		var t := k / 5.0
		var c := a + dir * long * t + side * curl * t * t + n * (0.10 + 0.16 * sin(t * PI)) * wide
		var w: float = wide * 0.5 * [0.55, 0.95, 1.0, 0.86, 0.55, 0.04][k]
		var row := [c - side * w - n * wide * 0.14, c + n * wide * 0.10, c + side * w - n * wide * 0.14]
		if k > 0:
			var n1 := (n - side * 0.6).normalized()
			var n2 := (n + side * 0.6).normalized()
			m.quad(last[0], last[1], row[1], row[0], mat, [], [n1, n1, n1, n1])
			m.quad(last[1], last[2], row[2], row[1], mat, [], [n2, n2, n2, n2])
		last = row


# --- The chains and those who hold them ---------------------------------------------------

## Great links from a to b, hanging `sag` below the straight line.
func _chain(a: Vector3, b: Vector3, sag: float, long := 2.5, wide := 1.45, r := 0.27) -> void:
	var line := []
	for k in 41:
		var t := k / 40.0
		line.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	_links(line, long, wide, r)


func _links(line: Array, long: float, wide: float, r: float, m: TownMesh = null) -> void:
	var g := tm if m == null else m
	var step := long - r * 2.3
	var walk := 0.0
	var k := 0
	var n := 0
	while k < line.size() - 1:
		var span := (line[k] as Vector3).distance_to(line[k + 1])
		if walk > span:
			walk -= span
			k += 1
			continue
		var c: Vector3 = (line[k] as Vector3).lerp(line[k + 1], walk / span)
		var d: Vector3 = ((line[k + 1] as Vector3) - line[k]).normalized()
		var q := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		if n % 2 == 1:
			q = q.cross(d).normalized()
		q = q.rotated(d, 0.3 * sin(n * 1.7))
		var ring := []
		var thick := []
		for i in 9:
			var t := TAU * i / 8.0 + 0.39
			ring.append(c + d * (signf(cos(t)) * (long - wide) * 0.5 + cos(t) * (wide * 0.5 - r)) + q * sin(t) * (wide * 0.5 - r))
			thick.append(r)
		g.tube(ring, thick, "iron_rust", 5, true)
		walk += step
		n += 1


func _guardian(p: Vector3, yaw: float, h: float, m := "ancient_statue", mesh: TownMesh = null) -> void:
	if not _waymarks:
		super._guardian(p, yaw, h, m, mesh)


func _haulers(collar: Vector3) -> void:
	for sx: float in [1.0, -1.0]:
		var x := GIANT.x * sx
		var y := 99.0
		for q: Vector2 in [Vector2(-5, -9), Vector2(5, -9), Vector2(-5, 9), Vector2(5, 9), Vector2.ZERO]:
			y = minf(y, _ground(x + q.x, GIANT.y + q.y))
		var at := Vector3(x, y + 1.9, GIANT.y)
		var who := 0 if sx > 0.0 else 1
		_later.append(_stand.bind("far_keeper%d" % who, Transform3D(Basis.from_scale(Vector3.ONE * HAUL), at)))
		_later.append(_stand.bind("far_keeper_arms%d" % who, Transform3D(Basis.from_scale(Vector3.ONE * HAUL), at), false))
		# the head by itself, finer: it is what one looks at
		_later.append(_stand.bind("far_keeper_head%d" % who, Transform3D(Basis.from_euler(Vector3(-0.10, sx * 0.16, sx * 0.05)).scaled(Vector3.ONE * HAUL), at + Vector3(0, 3.05, -1.0) * HAUL)))
		_giant_base(at, y)
		# up from the staple, through the fists, over the shoulder and away to the great tower
		var held := _smooth([Vector3(0.16, 0.20, -1.90), Vector3(0.05, 1.2, -1.76), Vector3(0.09, 2.13, -1.66), Vector3(0.24, 2.47, -1.62), Vector3(0.44, 2.92, -1.30), Vector3(0.60, 3.34, -0.55), Vector3(0.66, 3.52, 0.6)].map(func(q: Vector3) -> Vector3:
			return at + Vector3(q.x * sx, q.y, q.z) * HAUL), 4)
		_links(held, 1.95, 1.10, 0.22)
		_chain(held[-1], collar + Vector3(sx * 4.6, 0, -2.2), 9.0)
		_loose.heap(Vector2(x - sx * 6.0, GIANT.y - 9.0), 4.0, 16, 1.2, 0.3, 0.6)
		_loose.heap(Vector2(x + sx * 7.0, GIANT.y + 7.0), 4.0, 14, 1.4, 0.3, 0.6)


## What a giant stands on: a stepped base laid block by block, a moulded edge, and
## in the front of it the staple the chain begins at. `at`: its top, at the feet.
func _giant_base(at: Vector3, ground: float) -> void:
	var top := at.y + 0.45
	for tier: Array in [[6.2, 10.9, ground - 4.6, ground + 1.0], [5.3, 10.0, ground + 1.0, top - 0.42]]:
		var hx: float = tier[0]
		var hz: float = tier[1]
		var y0: float = tier[2]
		var y1: float = tier[3]
		tm.box(Vector3(at.x, (y0 + y1) * 0.5, at.z), Vector3(hx * 2.0 - 0.7, y1 - y0 - 0.02, hz * 2.0 - 0.7), dark)
		var rows := maxi(roundi((y1 - maxf(y0, ground - 3.6)) / 0.85), 1)
		var h := (y1 - maxf(y0, ground - 3.6)) / rows
		for r in rows:
			var y := y1 - h * (r + 0.5)
			for side in 4:
				var long := hx if side % 2 == 0 else hz
				var off := hz if side % 2 == 0 else hx
				var s := -long + (0.0 if (r + side) % 2 else -0.0)
				while s < long - 0.2:
					var w := minf(rng.randf_range(1.2, 2.3), long - s)
					if long - s - w < 0.7:
						w = long - s
					var u := s + w * 0.5
					var out := off - 0.42 + rng.randf_range(-0.05, 0.05)
					var c := Vector3(u, 0, -out) if side == 0 else (Vector3(out, 0, u) if side == 1 else (Vector3(-u, 0, out) if side == 2 else Vector3(-out, 0, -u)))
					Stones.block(fd, Vector3(at.x, y, at.z) + c, Vector3(w - 0.04, h - 0.03, 0.9), "stone_storm_cut" if r == rows - 1 and rng.randf() < 0.7 else "stone_gale_cut", Vector3(rng.randf_range(-1, 1), -90.0 * side, rng.randf_range(-0.8, 0.8)), 3, 0.045)
					s += w
	# the slab the feet are on, its edge moulded and chipped
	tm.box(Vector3(at.x, top - 0.22, at.z), Vector3(11.0, 0.44, 20.4), stone)
	for e: Array in [[Vector3(0, 0, -10.2), 11.4, 0.0], [Vector3(0, 0, 10.2), 11.4, 0.0], [Vector3(-5.5, 0, 0), 20.0, 90.0], [Vector3(5.5, 0, 0), 20.0, 90.0]]:
		tm.push_at(Vector3(at.x, 0, at.z) + (e[0] as Vector3), e[2])
		tm.tube([Vector3(-float(e[1]) * 0.5, top - 0.24, 0), Vector3(float(e[1]) * 0.5, top - 0.24, 0)], [0.27, 0.27], trim, 8)
		tm.pop()
	# the staple
	var c := Vector3(at.x + signf(at.x) * 0.16 * HAUL, top, at.z - 1.90 * HAUL)
	tm.lathe(c + Vector3(0, -0.02, 0), [Vector2(1.05, 0), Vector2(1.05, 0.16), Vector2(0.9, 0.24), Vector2(0, 0.26)], 10, "iron_rust")
	for k in 6:
		var a := TAU * k / 6.0
		tm.blob(c + Vector3(cos(a) * 0.82, 0.24, sin(a) * 0.82), Vector3(0.12, 0.08, 0.12), "iron", 6, 4)
	var bow := []
	for k in 11:
		var a := PI * k / 10.0
		bow.append(c + Vector3(cos(a) * 0.52, 0.1 + sin(a) * 1.15, 0))
	tm.tube(bow, bow.map(func(_q: Vector3) -> float: return 0.19), "iron_rust", 8)


static func statue_material() -> ShaderMaterial:
	var m := Wonder.stone("windhallow", Color(0.54, 0.52, 0.47), Color(0.40, 0.42, 0.43), Color(0.50, 0.47, 0.36), 0.35, 0.8)
	m.set_shader_parameter("deep", Color(0.25, 0.25, 0.25))
	m.set_shader_parameter("cracked", 0.25)
	m.set_shader_parameter("lichen", 0.5)
	return m


## Oak off a ship's bow, the last of its paint in the folds.
static var _painted: ShaderMaterial


static func wood_material() -> ShaderMaterial:
	if _painted == null:
		_painted = ShaderMaterial.new()
		_painted.shader = load("res://art/shaders/figurehead.gdshader")
	return _painted


## A sculpture out of models/beyond, with its collision. (Main thread.)
func _stand(what: String, xf: Transform3D, solid := true, reach := 0.0, wood := false) -> void:
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = load(Monuments.DIR % what)
	mi.material_override = wood_material() if wood else statue_material()
	mi.transform = xf
	if reach > 0.0:      # indoors: gone with the room, and no sun to throw a shadow
		mi.visibility_range_end = reach
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := load("res://models/beyond/%s_shape.res" % what).duplicate() as ConcavePolygonShape3D
		var faces := shape.get_faces()
		for k in faces.size():
			faces[k] = xf.basis * faces[k]
		shape.set_faces(faces)
		cs.shape = shape
		body.position = xf.origin
		body.add_child(cs)
		root.add_child(body)


# --- The way up ------------------------------------------------------------------------------

## Where the road runs, t from the gate's apron (0) down to the plain (1).
static func _road(t: float) -> Vector2:
	return Vector2(11.0 * sin(t * 4.4) * smoothstep(0.0, 0.25, t), -63.5 - 128.0 * t)


func _ground_works() -> void:
	_waymarks = true
	super._ground_works()
	_waymarks = false
	var rows := 68
	var edge := []      # left and right of the paving, row by row
	for k in rows + 1:
		var t := float(k) / rows
		var c := _road(t)
		var d := (_road(minf(t + 0.01, 1.0)) - _road(maxf(t - 0.01, 0.0))).normalized()
		var side := Vector2(-d.y, d.x)      # to the right of whoever comes down
		var wide := 3.3 + 0.5 * sin(k * 0.9) * smoothstep(0.1, 0.5, t)
		var l := c - side * wide
		var r := c + side * wide
		var y := maxf(maxf(_ground(l.x, l.y), _ground(r.x, r.y)), _ground(c.x, c.y)) + 0.10
		edge.append([l, r, y, d, minf(minf(_ground(l.x, l.y), _ground(r.x, r.y)), y)])
	# worn flags sunk in the turf, whole by the gate, more grass than stone at the bottom
	var line := []
	var s := -0.5
	while s < 128.0:
		line.append(_road(s / 128.0) if s >= 0.0 else Vector2(0, -63.5 - s))
		s += _loose.rng.randf_range(0.85, 1.25)
	_loose.pave(line, func(t: float) -> float: return 6.7 + 0.6 * sin(t * 40.0) - 1.6 * smoothstep(0.6, 1.0, t),
		func(t: float) -> float: return 0.03 + 0.16 * smoothstep(0.35, 0.5, t) * (0.5 + 0.5 * sin(t * 51.0)) + 0.6 * smoothstep(0.62, 1.0, t), 1.25,
		func(k: int, y: float) -> float: return maxf(y, lerpf(-0.62, y, clampf(k / 5.0, 0.0, 1.0))))
	await Pace.rest("windhallow: the way up")
	_wind_wall(edge)
	_hand_line(edge)


## A dry wall on the side the wind comes from, down in places.
func _wind_wall(edge: Array) -> void:
	var run := []
	for k in range(4, edge.size() - 1):
		var out: Vector2 = ((edge[k][0] as Vector2) - (edge[k][1] as Vector2)).normalized()
		run.append((edge[k][0] as Vector2) + out * 0.85)
	var gone := [[31.0, 2.2, 0.3], [40.5, 1.3, 0.0], [66.0, 3.0, 0.35], [89.0, 2.0, 0.0], [103.0, 3.5, 0.2]]
	_loose.wall(run, func(s: float) -> float:
		var h := (1.62 + 0.16 * sin(s * 0.31) + 0.10 * sin(s * 0.83 + 2.0)) * lerpf(1.0, 0.62, s / 122.0) * smoothstep(-0.8, 1.2, s)
		for q: Array in gone:
			h = lerpf(float(q[2]), h, smoothstep(0.45, 1.3, absf(s - float(q[0])) / float(q[1])))
		return h * (1.0 - smoothstep(112.0, 121.0, s)), tm, dark)
	for q: Array in gone:
		var i := clampi(int(float(q[0]) / 122.0 * run.size()), 1, run.size() - 2)
		var d: Vector2 = ((run[i + 1] as Vector2) - run[i - 1]).normalized()
		_loose.heap((run[i] as Vector2) - Vector2(-d.y, d.x) * 0.2, float(q[1]) * 1.25, 26, 0.75, 0.25, 0.5, 0.7, d.angle())


## On the other side a rope between iron posts, for the days when one has to hold
## on; people tie a ribbon to it when they have come up safe.
func _hand_line(edge: Array) -> void:
	var last := Vector3.INF
	for k in range(6, edge.size(), 5):
		var e: Array = edge[k]
		var out: Vector2 = ((e[1] as Vector2) - (e[0] as Vector2)).normalized()
		var p: Vector2 = (e[1] as Vector2) + out * 0.55
		var foot := Vector3(p.x, _ground(p.x, p.y) - 0.4, p.y)
		var head := foot + Vector3(0, 1.75, 0) + WIND * rng.randf_range(0.12, 0.42)
		tm.tube([foot, foot + Vector3(0, 0.9, 0), head], [0.075, 0.06, 0.05], "iron_rust", 6)
		tm.tube([head + ASIDE * 0.02, head + Vector3(0, 0.13, 0) + ASIDE * 0.09, head + Vector3(0, 0.22, 0), head + Vector3(0, 0.13, 0) - ASIDE * 0.09, head], [0.028, 0.028, 0.028, 0.028, 0.028], "iron_rust", 5)
		_block(foot + Vector3(0, 0.42, 0), Vector3(0.62, 0.42, 0.56), Vector3(0, rng.randf() * 90.0, 0), "stone_storm_cut")
		tm.add_shape(TownMesh.cyl_shape(0.12, 1.8), Transform3D(Basis(), foot + Vector3(0, 0.9, 0)), "iron")
		var eye := head + Vector3(0, 0.12, 0)
		if last != Vector3.INF:
			var line := []
			for i in 8:
				var t := i / 7.0
				line.append(last.lerp(eye, t) - Vector3(0, 1.3 * t * (1.0 - t), 0) + WIND * 0.9 * t * (1.0 - t))
			fd.tube(line, line.map(func(_q: Vector3) -> float: return 0.035), "rope", 5)
			for i in 2 + k % 3:
				_flags.streamer(tm.xf * (line[1 + (i * 2 + k) % 6] as Vector3), WIND + ASIDE * rng.randf_range(-0.2, 0.2), rng.randf_range(0.7, 1.5), rng.randf_range(0.10, 0.17), [Flags.SALT, Flags.STORM, Flags.RUST][(i + k) % 3])
		last = eye


# --- Walls and towers ------------------------------------------------------------------------------

## Low at the gate and higher toward the brink, like a sea about to break.
func _corner_towers() -> void:
	var tall := [18.0, 22.0, 27.0, 22.0, 38.0, 30.0, 24.0, 17.0]
	for i in RING.size():
		_bare = i in [2, 6]
		_tower(_at(RING[i], 0.0), (5.0 if i in [0, 4, 7] else 4.4) * float(th.r), tall[i], {"broken": i == 3, "lean": 0.03 + 0.0009 * float(tall[i])})
		_bare = false
		await Pace.rest("castle: corner towers")


func _curtain() -> void:
	for i in RING.size():
		if i == 3:
			await _brink_wall()
			continue
		var a: Vector2 = RING[i]
		var b: Vector2 = RING[(i + 1) % RING.size()]
		var mid := (a + b) * 0.5
		var out := (b - a).orthogonal().normalized()
		if out.dot(mid) < 0.0:
			out = -out
		var len := a.distance_to(b)
		var h := WH if i in [0, 1, 5, 6, 7] else U + 11.0
		_push(Vector3(mid.x, 0, mid.y), _facing(out))
		for span: Array in ([[-len * 0.5, -13.0], [13.0, len * 0.5]] if i == 7 else [[-len * 0.5, len * 0.5]]):
			_wall(span[0], span[1], h, false)
			for y: float in [4.6, h - 4.4]:
				_dark_courses(span[0], span[1], y, -T * 0.5)
		if i == 0 or i == 6:
			_wall_stair(1.0 if i == 0 else -1.0, h)
		_pop()
		await Pace.rest("castle: curtain")


## The wall toward the brink: whole on the left, then lower and lower, then gone.
func _brink_wall() -> void:
	var h := U + 11.0
	_push(Vector3(-29.0, 0, 48), 180.0)
	_wall(-9.0, 9.0, h, false)
	for y: float in [4.6, h - 4.4]:
		_dark_courses(-9.0, 9.0 if y > 6.0 else 7.0, y, -T * 0.5)
	_pop()
	var x := -20.0
	while x < 37.6:
		var w := rng.randf_range(1.5, 2.4)
		var mid := x + w * 0.5
		if mid > BREACH.x and mid < BREACH.y:
			x = BREACH.y
			continue
		w = minf(w, (BREACH.x if mid < BREACH.x else 38.0) - x)
		mid = x + w * 0.5
		var top := lerpf(h, U + 0.5, smoothstep(-20.0, -3.0, x)) + rng.randf_range(-1.0, 0.9) * smoothstep(12.0, -4.0, x) if mid < BREACH.x else lerpf(U + 2.5, U + 8.0, (mid - BREACH.y) / 4.0)
		tm.box(Vector3(mid, top * 0.5 - 3.0, 48), Vector3(w + 0.02, top + 6.0, T), stone)
		if rng.randf() < 0.72:      # the low course goes on, with stones out of it
			tm.box(Vector3(mid, 5.1 + (0.0 if rng.randf() < 0.6 else 0.26), 50.0), Vector3(w * rng.randf_range(0.7, 1.0), 1.0 if rng.randf() < 0.6 else 0.5, 0.24), dark, Vector3.ZERO, false)
		for z: float in [46.9, 49.0]:      # the core shows: ragged stones on the break
			_broken(Vector3(mid + rng.randf_range(-0.3, 0.3), top + rng.randf_range(0.1, 0.5), z), Vector3(w * rng.randf_range(0.6, 0.95), rng.randf_range(0.7, 1.7), rng.randf_range(1.3, 2.0)), stone, Vector3(rng.randf_range(-6, 6), rng.randf_range(-10, 10), rng.randf_range(-6, 6)), false)
		var n1 := Vector3(0, 0.35, 1).normalized()
		tm.quad(Vector3(x, -6, 52.4), Vector3(x + w, -6, 52.4), Vector3(x + w, 3.4, 50.25), Vector3(x, 3.4, 50.25), dark, [], [n1, n1, n1, n1])
		tm.box(Vector3(mid, 3.55, 50.15), Vector3(w, 0.4, 0.5), trim, Vector3.ZERO, false)
		x += w
	await Pace.rest("windhallow: the brink wall")
	_spill()
	_fallen_tower()
	await _last_step()


## What the wall was, under where it stood: a bank of it against the foot, then
## single pieces down the slope, half in the ground, some of them still telling
## what they were cut for.
func _spill() -> void:
	_loose.heap(Vector2(4.0, 53.6), 8.0, 90, 1.9, 0.35, 0.40, 0.42)
	_loose.heap(Vector2(15.5, 54.6), 7.5, 110, 2.1, 0.35, 0.40, 0.48)
	_loose.heap(Vector2(-8.5, 53.0), 5.0, 40, 1.4, 0.3, 0.45, 0.4)
	for q: Array in [[Vector2(8, 60), 4.5, 26, 1.5], [Vector2(17, 66), 5.0, 30, 1.3], [Vector2(-1, 66), 4.0, 16, 1.2], [Vector2(12, 76), 6.0, 18, 1.1]]:
		_loose.heap(q[0], q[1], q[2], q[3], 0.25, 0.55)
	var lay := func(x: float, z: float, up: float, rot: Vector3) -> void:
		var t := Transform3D(Basis.from_euler(rot * (PI / 180.0)), Vector3(x, _ground(x, z) + up, z))
		tm.push(t)
		fd.push(t)
	lay.call(9.5, 57.5, 0.1, Vector3(-64, 24, 10))      # two merlons with the walk still between them
	tm.box(Vector3(0, -0.5, 0), Vector3(4.4, 1.2, 0.8), stone, Vector3.ZERO, false)
	_merlon(Vector3(-1.2, 0, 0), 1.2, 0.7)
	_merlon(Vector3(1.3, 0, 0), 1.2, 0.7)
	fd.pop()
	tm.pop()
	lay.call(19.5, 61.0, -0.7, Vector3(12, -35, 9))      # a window's head, stood in the grass like a gate
	for i in 7:
		var a := PI * (i + 0.5) / 7.0
		Stones.block(fd, Vector3(cos(a) * 1.45, sin(a) * 1.7, 0), Vector3(0.72, 0.68, 0.9), "stone_gale_cut", Vector3(0, 0, rad_to_deg(a) - 90.0), 3, 0.05, 0.25)
	for sx: float in [-1.0, 1.0]:
		Stones.block(fd, Vector3(sx * 1.5, -0.5, 0), Vector3(0.66, 1.1, 0.88), "stone_gale_cut", Vector3(0, 0, sx * 3.0), 3)
	fd.pop()
	tm.pop()
	lay.call(3.5, 62.5, 0.55, Vector3(82, 40, 0))      # a length of a stair turret, rolled
	tm.lathe(Vector3.ZERO, [Vector2(0.5, -1.3), Vector2(1.35, -1.4), Vector2(1.4, 0.0), Vector2(1.35, 1.5), Vector2(0.55, 1.3)], 12, "stone_gale_small_grand")
	tm.lathe(Vector3.ZERO, [Vector2(0, 0.9), Vector2(0.55, 1.3)], 12, dark)
	tm.lathe(Vector3.ZERO, [Vector2(0.5, -1.3), Vector2(0, -0.9)], 12, dark)
	fd.pop()
	tm.pop()


## The top of the corner tower, lying where it came down: half in the ground, its
## hood's ribs crushed under it.
func _fallen_tower() -> void:
	var at := Vector2(52.0, 74.0)
	var y := _ground(at.x, at.y)
	var y2 := _ground(at.x + 5.0, at.y + 12.0)
	var b := Basis.from_euler(Vector3(PI * 0.5 + atan2(y - y2, 13.0), 0.4, 0.0))
	tm.push(Transform3D(b, Vector3(at.x, y + 1.2, at.y)))
	fd.push(Transform3D(b, Vector3(at.x, y + 1.2, at.y)))
	var r := 4.1
	tm.lathe(Vector3.ZERO, [Vector2(r - 1.3, 0.3), Vector2(r, 0.0), Vector2(r, 6.6), Vector2(r + 0.25, 6.8), Vector2(r + 0.95, 7.6), Vector2(r + 0.95, 8.3), Vector2(r + 1.1, 8.4), Vector2(r + 1.1, 8.7), Vector2(r + 0.95, 8.8), Vector2(r + 0.95, 9.6), Vector2(r + 0.35, 9.6), Vector2(r + 0.35, 8.8), Vector2(0, 8.8)], 16, stone)
	tm.lathe(Vector3.ZERO, [Vector2(0, 1.6), Vector2(r - 1.3, 1.5), Vector2(r - 1.3, 0.3)], 16, dark)
	_belt(Vector3.ZERO, r + 0.09, 2.6, 1.25)
	for k in 14:      # torn courses round the break
		var a := TAU * k / 14.0
		_block(Vector3(cos(a) * (r - 0.65), rng.randf_range(-0.9, 0.1), sin(a) * (r - 0.65)), Vector3(1.4, rng.randf_range(0.8, 1.9), 1.7), Vector3(0, -rad_to_deg(a), rng.randf_range(-6, 6)))
	for k in 5:
		var a := TAU * k / 5.0
		tm.tube([Vector3(cos(a) * 3.4, 8.6, sin(a) * 3.4), Vector3(cos(a) * 3.0, 10.6 + 0.4 * (k % 2), sin(a) * 3.0), Vector3(cos(a) * 1.6 + 0.8, 12.4 - 0.8 * (k % 3), sin(a) * 1.9)], [0.17, 0.15, 0.09], "timber_old", 6)
	tm.add_shape(TownMesh.cyl_shape(r + 0.2, 9.4), Transform3D(Basis(), Vector3(0, 4.7, 0)), stone)
	fd.pop()
	tm.pop()


## Through the breach: a causeway on arches that runs out over the brink and stops.
## The third chain was made fast at the end of it. It has parted.
func _last_step() -> void:
	var w := 2.7
	tm.box(Vector3((BREACH.x + BREACH.y) * 0.5, U - 3.0 - 0.04, 48.2), Vector3(BREACH.y - BREACH.x, 6.0, 4.6), stone)
	for k in 16:
		_block(Vector3(BREACH.x + 1.0 + (k % 4) * 2.45, U - 0.22, 46.6 + (k / 4) * 1.15), Vector3(2.4, 0.5, 1.12), Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0), "stone_gale_cut")
	var z := 50.4
	var span := 10.4
	var bay := 0
	while z < PIER_END - 6.0:
		var foot := z + span - 1.1
		var ground := minf(_ground(PIER_X, foot), 0.0)
		var deep := clampf(ground - 1.5, -17.0, -1.5)
		if ground < -14.0:      # past the edge: it leans back on two struts let into the cliff
			deep = -3.2
			for s: float in [-1.0, 1.0]:
				tm.box(Vector3(PIER_X + s * 1.75, -10.6, foot - 6.0), Vector3(1.7, 21.0, 2.0), stone, Vector3(38, 0, 0), false)
				tm.box(Vector3(PIER_X + s * 1.75, -7.4, foot - 3.5), Vector3(2.0, 0.6, 2.4), dark, Vector3(38, 0, 0), false)
		_push(Vector3(PIER_X, 0, z + span * 0.5 - 1.1), 90.0)
		_arch_wall(tm, span * 0.5 - 1.1, 0.9, 3.6, U - 0.5, -w, w, stone, trim, 6)
		for s: float in [0.0, 180.0]:
			tm.push_at(Vector3.ZERO, s)
			_arch_trim(tm, span * 0.5 - 1.1, 0.9, 3.6, 0.9, 0.45, -w, 0.16, trim, 6)
			tm.pop()
		_pop()
		tm.box(Vector3(PIER_X, (deep + U - 0.5) * 0.5, foot), Vector3(w * 2.0, U - 0.5 - deep, 2.2), stone)
		tm.box(Vector3(PIER_X, 0.75, foot), Vector3(w * 2.0 + 0.5, 0.36, 2.7), trim, Vector3.ZERO, false)
		tm.box(Vector3(PIER_X, -1.4, foot), Vector3(w * 2.0 + 0.9, 3.6, 3.1), dark, Vector3.ZERO, false)
		_solid(Vector3(PIER_X, U - 0.35, z + span * 0.5), Vector3(w * 2.0, 0.7, span), stone)
		tm.box(Vector3(PIER_X, U - 0.42, z + span * 0.5), Vector3(w * 2.0 + 0.5, 0.36, span), trim, Vector3.ZERO, false)
		var y := z
		while y < z + span - 0.1:
			var step := minf(1.3, z + span - y)
			for s: float in [-0.5, 0.5]:
				_block(Vector3(PIER_X + s * w, U - 0.17, y + step * 0.5), Vector3(w - 0.05, 0.44, step - 0.05), Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), "stone_gale_cut")
			y += step
		_pier_rail(z, z + span, w, bay)
		z += span
		bay += 1
		await Pace.rest("windhallow: the last step")
	# the end of it, a round head over nothing
	var c := Vector3(PIER_X, 0, z + 1.6)
	tm.lathe(c, [Vector2(0, -7.0), Vector2(1.6, -5.4), Vector2(3.4, -1.2), Vector2(4.4, U - 1.3), Vector2(4.8, U - 1.0), Vector2(4.8, U - 0.4), Vector2(4.5, U - 0.02), Vector2(0, U)], 18, stone)
	tm.lathe(c, [Vector2(4.42, U - 0.03), Vector2(4.42, U + 0.02), Vector2(0, U + 0.05)], 18, "inlay_" + theme)
	tm.add_shape(TownMesh.cyl_shape(4.7, 1.2), Transform3D(Basis(), c + Vector3(0, U - 0.58, 0)), stone)
	var post := c + Vector3(1.9, U, 1.7)      # the bollard, and what is left of the chain on it
	tm.lathe(post, [Vector2(1.0, 0), Vector2(1.0, 0.25), Vector2(0.62, 0.45), Vector2(0.55, 1.1), Vector2(0.80, 1.4), Vector2(0.86, 1.7), Vector2(0.55, 1.95), Vector2(0, 2.0)], 14, dark)
	_solid_round(post, 0.75, 0.0, 2.0)
	var coil := []
	for k in 15:
		var a := k * 0.62
		coil.append(post + Vector3(cos(a) * 0.95, 0.62 + 0.035 * k, sin(a) * 0.95))
	coil.append_array([post + Vector3(1.6, 0.35, 1.2), post + Vector3(2.0, 0.25, 2.2), post + Vector3(2.15, -0.7, 3.0), post + Vector3(2.2, -4.0, 3.15), post + Vector3(2.35, -9.0, 3.2)])
	_links(coil, 1.25, 0.75, 0.13)
	# a bench where the last of them sat to listen; one lantern
	tm.box(c + Vector3(-1.9, U + 0.24, -0.4), Vector3(0.75, 0.5, 2.5), stone, Vector3(0, 14, 0))
	_block(c + Vector3(-1.9, U + 0.56, -0.4), Vector3(1.0, 0.2, 2.9), Vector3(0, 14, 0), "stone_storm_cut")
	TownFurniture.lantern(tm, c + Vector3(-2.1, U + 1.08, 0.75), "lantern", 1.0)
	_lights.append([c + Vector3(-1.7, U + 1.2, 0.7), Color(1.0, 0.70, 0.40), 7.0])
	# what they kept for whoever would take the next watch
	var spot := Marker3D.new()
	spot.position = c + Vector3(-3.0, U + 0.08, 1.9)
	spot.rotation.y = deg_to_rad(130.0)
	spot.set_meta("loot_tier", 4)
	spot.set_meta("loot_yaw", _yaw + deg_to_rad(130.0))
	spot.add_to_group("loot_spots")
	_later.append(root.add_child.bind(spot))
	_stairs_down(w)


func _pier_rail(z0: float, z1: float, w: float, bay: int) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := PIER_X + sx * (w - 0.05)
		var z := z0
		while z < z1 - 0.2:
			var whole := bay < 2 or (bay < 4 and rng.randf() < 0.55)
			if sx < 0.0 and z > 65.0 and z < 69.6:      # the stair comes up here
				whole = false
			elif not whole and rng.randf() < 0.5:
				_block(Vector3(x, U + 0.16, z + 0.6), Vector3(0.5, 0.42, 0.9), Vector3(rng.randf_range(-8, 8), rng.randf_range(-20, 20), 0))
			if whole:
				_block(Vector3(x, U + 0.36, z + 0.66), Vector3(0.46, 0.8, 1.3), Vector3.ZERO)
				_block(Vector3(x, U + 0.86, z + 0.66), Vector3(0.62, 0.24, 1.32), Vector3(0, 0, rng.randf_range(-1, 1)), "stone_storm_cut")
				_solid(Vector3(x, U + 0.5, z + 0.66), Vector3(0.5, 1.0, 1.3), stone)
			z += 1.32


## From the causeway down to the grass behind the castle: solid stone, every step
## bedded on the one below, treads worn hollow, a kerb on the side that drops.
func _stairs_down(w: float) -> void:
	var x1 := PIER_X - w
	var mid := x1 - 1.4
	var n := 24
	var z0 := 54.0
	var z1 := 66.2
	var foot := minf(minf(_ground(mid, z0), _ground(mid, z1)), 0.0) - 1.5
	var low := maxf(_ground(mid, z0) + 0.05, -1.0)
	for k in n:
		var top := lerpf(low, U, (k + 1.0) / n)
		var z := lerpf(z0, z1, (k + 0.5) / n)
		var deep := (z1 - z0) / n
		tm.box(Vector3(mid, (top + foot) * 0.5 - 0.06, z), Vector3(2.8, top - foot - 0.12, deep + 0.01), stone, Vector3.ZERO, false)
		for i in 2:
			Stones.block(fd, Vector3(mid + (i - 0.5) * 1.42 + rng.randf_range(-0.03, 0.03), top - 0.12, z - 0.05), Vector3(1.44, 0.26, deep + 0.14), "stone_gale_cut" if (k + i) % 4 else "stone_storm_cut",
				Vector3(rng.randf_range(-1.5, 1.0), rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)), 3)
		if k % 2 == 0:      # the kerb steps up with it
			Stones.block(fd, Vector3(x1 - 2.72, top - 0.02, z + deep * 0.5), Vector3(0.40, 0.80, deep * 2.0 + 0.04), "stone_gale_cut", Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-2, 2)), 3)
	var v := PackedVector3Array()
	for x: float in [x1, x1 - 2.8]:
		for q: Vector2 in [Vector2(z0 - 0.3, low), Vector2(z1 - 0.3, U), Vector2(z1, U), Vector2(z1, foot), Vector2(z0 - 0.3, foot)]:
			v.append(Vector3(x, q.y, q.x))
	tm.add_shape(TownMesh.hull_shape(v), Transform3D.IDENTITY, stone)
	var f2 := minf(_ground(mid, 69.4), foot + 1.5) - 1.5
	tm.box(Vector3(mid, (U + f2) * 0.5, 67.8), Vector3(2.8, U - f2, 3.2), stone)
	tm.box(Vector3(mid, U - 0.42, 67.8), Vector3(3.2, 0.36, 3.5), trim, Vector3.ZERO, false)
	_loose.heap(Vector2(mid - 2.4, 57.0), 2.2, 12, 0.6)


# --- The gate ----------------------------------------------------------------------------------------

func _gatehouse() -> void:
	await super._gatehouse()
	_wings()
	_haulers(Vector3(0, U + ROOF + 13.0 + 18.5, 31.0) + WIND * 0.55)


## Over the mouth a pair of wings folded down round it, from an anchor hung in the
## crown: long primaries lying on the wall, secondaries on those, coverts on top,
## and a wing bone along the edge.
func _wings() -> void:
	var f := -54.6
	var half := _arch_line(5.75, 4.6, 6.75, 12).slice(0, 13)
	half.reverse()      # from the crown down to the springing, then on down the jamb
	for y: float in [3.4, 2.2, 1.0]:
		half.append(Vector2((half[-1] as Vector2).x - 0.10, y))
	var run := [0.0]
	for k in range(1, half.size()):
		run.append(float(run[-1]) + (half[k] as Vector2).distance_to(half[k - 1]))
	var spot := func(s: float) -> Array:
		var k := 0
		while k < run.size() - 2 and s > float(run[k + 1]):
			k += 1
		var d: Vector2 = ((half[k + 1] as Vector2) - half[k]).normalized()
		return [(half[k] as Vector2) + d * (s - float(run[k])), d]
	for sx: float in [-1.0, 1.0]:
		# [feathers, first and last root, length there, width, out from the edge, turned out, height off the wall, stone]
		for row: Array in [[9, 1.0, 9.4, 3.3, 5.4, 1.55, 0.70, 34.0, 0.16, "stone_storm_cut"], [9, 0.6, 8.8, 2.3, 3.5, 1.30, 0.35, 26.0, 0.50, "stone_gale_cut"], [11, 0.2, 9.6, 1.5, 2.0, 1.02, -0.10, 22.0, 0.86, trim]]:
			for k: int in row[0]:
				var t := 1.0 - k / (float(row[0]) - 1.0)      # from the tip up: each lies on the one below it
				var q: Array = spot.call(lerpf(row[1], row[2], t))
				var d: Vector2 = q[1]
				var out := Vector2(d.y, -d.x)
				if out.dot(q[0] as Vector2 - Vector2(0, 4.6)) < 0.0:
					out = -out
				var dir := d.rotated((1.0 if out.dot(d.orthogonal()) < 0.0 else -1.0) * deg_to_rad(float(row[7]) * lerpf(1.35, 0.55, t)))
				var at: Vector2 = (q[0] as Vector2) + out * float(row[6])
				_plume(Vector3(-at.x * sx, at.y, f - float(row[8]) - 0.05 * (1.0 - t)), Vector3(-dir.x * sx, dir.y, 0), Vector3.FORWARD, lerpf(row[3], row[4], t) * rng.randf_range(0.93, 1.06), float(row[5]) * rng.randf_range(0.95, 1.05), String(row[9]))
	# the anchor in the crown
	var c := Vector3(0, 11.9, f - 1.5)
	var b := "bronze_" + theme
	fd.tube([c + Vector3(0, 1.7, 0), c + Vector3(0, -1.5, 0)], [0.17, 0.24], b, 8)
	var ring := []
	for k in 13:
		ring.append(c + Vector3(cos(TAU * k / 12.0) * 0.42, 2.05 + sin(TAU * k / 12.0) * 0.42, 0))
	fd.tube(ring, ring.map(func(_q: Vector3) -> float: return 0.11), b, 6)
	fd.tube([c + Vector3(-1.15, 1.05, 0), c + Vector3(0, 1.15, 0), c + Vector3(1.15, 1.05, 0)], [0.10, 0.19, 0.10], b, 8)
	var arm := []
	var fat := []
	for k in 15:
		var a := lerpf(-1.28, 1.28, k / 14.0)
		arm.append(c + Vector3(sin(a) * 1.62, 0.12 - cos(a) * 1.62, 0))
		fat.append(lerpf(0.27, 0.10, absf(a) / 1.28))
	fd.tube(arm, fat, b, 8)
	for sx: float in [-1.0, 1.0]:      # its flukes break inward like two seas
		fd.tube([c + Vector3(sx * 1.55, -0.35, 0), c + Vector3(sx * 1.66, 0.12, 0), c + Vector3(sx * 1.45, 0.50, 0), c + Vector3(sx * 1.06, 0.50, 0), c + Vector3(sx * 0.95, 0.20, 0), c + Vector3(sx * 1.14, 0.08, 0)], [0.12, 0.17, 0.17, 0.13, 0.09, 0.04], b, 7)


## A long feather with a quill, root at `a`, lying on a face that looks along `n`.
func _plume(a: Vector3, dir: Vector3, n: Vector3, long: float, wide: float, mat: String) -> void:
	var side := dir.cross(n).normalized()
	var shape := [0.30, 0.66, 0.90, 1.0, 1.0, 0.97, 0.86, 0.60, 0.10]
	var split := rng.randi_range(4, 6)
	var last := []
	var norms := []
	var bend := rng.randf_range(-0.05, 0.10) * long
	for k in 9:
		var t := k / 8.0
		var c := a + dir * long * t + side * bend * t * t + n * (0.02 + 0.13 * sin(t * 2.6)) * wide
		var w: float = wide * 0.5 * float(shape[k])
		var wl := w * (0.80 if k == split else 1.0)
		var row := [c - side * wl - n * 0.10 * wide - dir * 0.10 * w, c - side * w * 0.5 + n * 0.035 * wide, c + n * 0.075 * wide, c + side * w * 0.5 + n * 0.035 * wide, c + side * w - n * 0.10 * wide - dir * 0.10 * w]
		if k > 0:
			for i in 4:
				fd.quad(last[i], last[i + 1], row[i + 1], row[i], mat, [], [norms[i], norms[i + 1], norms[i + 1], norms[i]])
		else:
			for i in 5:
				norms.append((n + side * (i - 2) * 0.40).normalized())
		last = row
	var q0 := a + n * 0.10 * wide
	fd.tube([q0, a + dir * long * 0.5 + side * bend * 0.25 + n * 0.21 * wide, a + dir * long * 0.93 + side * bend * 0.86 + n * 0.18 * wide], [0.055 * wide, 0.042 * wide, 0.012], mat, 4)


# --- The great tower --------------------------------------------------------------------------------------

## The great tower was built for one thing: to hold the harp up. Eight ribs climb
## it, part at the top like fingers, close round the harp's bronze foot and hold it
## there, with nothing under it but the wind.
func _great_tower(r: float, ty: float, zc: float, _spire_h: float) -> void:
	var p := Vector3(0, ty, zc)
	var sides := 16
	var h := 24.0
	_bend_from(p, 0.03)
	var slim := func(y: float) -> float: return lerpf(r + 0.1, 3.5, pow(clampf(y / h, 0.0, 1.0), 0.75))
	var prof := []
	for k in 9:
		prof.append(Vector2(slim.call(k * h / 8.0), k * h / 8.0 - (1.0 if k == 0 else 0.0)))
	_belts = [5.6, 13.0]
	_shaft(p, prof, sides, 0.0)
	_solid_round(p, r, -1.0, h)
	for y: float in [5.0, 12.4]:
		_belt(p, float(slim.call(y)) + 0.10, y, 1.25)
	for row in 3:
		for k in 4:
			var y := 2.6 + row * 6.6
			_on_round(p, float(slim.call(y + 1.6)) + 0.03, TAU * (k * 2 + row % 2 + 0.5) / 8.0)
			_lancet(Vector3(0, y, 0), 0.9, 2.7)
			_pop()
	await Pace.rest("windhallow: great tower")
	# the iron collar the chains are made fast to
	var cy := 17.6
	var cr := float(slim.call(cy)) + 0.95
	tm.lathe(p, [Vector2(cr - 1.3, cy), Vector2(cr + 0.3, cy + 0.1), Vector2(cr + 0.34, cy + 1.7), Vector2(cr - 1.3, cy + 1.8)], sides, "iron_rust")
	for k in 16:
		var a := TAU * k / 16.0
		tm.blob(p + Vector3(cos(a) * (cr + 0.36), cy + 0.9, sin(a) * (cr + 0.36)), Vector3(0.24, 0.24, 0.24), "iron", 6, 4)
	# a gallery round the wrist, with a floor one can see from below
	tm.lathe(p, [Vector2(3.4, h - 1.4), Vector2(4.9, h - 0.2), Vector2(4.9, h + 0.5), Vector2(4.4, h + 0.6), Vector2(3.0, h + 1.0), Vector2(1.4, h + 2.6), Vector2(0, h + 3.0)], sides, trim)
	# the ribs: each is one long stone hand's finger, thick where it bears
	var out := _smooth([Vector2(r + 0.35, -1.0), Vector2(r - 0.1, 5.0), Vector2(4.6, 12.0), Vector2(4.0, 19.0), Vector2(4.25, 24.0), Vector2(5.9, 28.5), Vector2(7.5, 33.0), Vector2(7.3, 37.0), Vector2(5.2, 40.2), Vector2(3.5, 42.4), Vector2(3.5, 44.6), Vector2(4.7, 46.4)], 3)
	for k in 8:
		var a := TAU * k / 8.0
		var tall := 1.0 if k % 2 == 0 else 0.93
		_rib(p, a, out if k % 2 == 0 else out.slice(0, out.size() - 4), 1.05 * tall, 1.55 * tall)
		# knuckles, bound with bronze
		for i: int in [16, 23]:
			var q: Vector2 = out[i]
			var d: Vector2 = ((out[i + 1] as Vector2) - out[i - 1]).normalized()
			var c := p + Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
			var up := Vector3(cos(a) * d.x, d.y, sin(a) * d.x)
			var side := Vector3(-sin(a), 0, cos(a))
			var o := side.cross(up)
			tm.push(Transform3D(Basis(side, up, o), c))
			tm.box(Vector3.ZERO, Vector3(1.10, 0.62, 1.52), "bronze_" + theme, Vector3.ZERO, false)
			tm.pop()
	await Pace.rest("windhallow: great tower")
	# between the ribs, two hoops of tracery hold them to each other
	for q: Vector2 in [Vector2(6.35, 29.7), Vector2(6.9, 37.8)]:
		for k in 8:
			var line := []
			for i in 7:
				var a := TAU * (k + i / 6.0) / 8.0
				var sag := sin(PI * i / 6.0)
				line.append(p + Vector3(cos(a) * (q.x - 0.25 * sag), q.y + 1.15 * sag, sin(a) * (q.x - 0.25 * sag)))
			tm.tube(line, [0.34, 0.27, 0.23, 0.21, 0.23, 0.27, 0.34], trim, 6)
	_harp(p + Vector3(0, 41.0, 0))
	_unbend()


## One rib of the cradle, along `line` (out from the middle, up) at angle a: a
## four-sided stone with its outer edge taken off, slimmer as it goes.
func _rib(p: Vector3, a: float, line: Array, wide: float, deep: float) -> void:
	var o := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-sin(a), 0, cos(a))
	var last := []
	var v := 0.0
	var n := line.size()
	for i in n:
		var q: Vector2 = line[i]
		var d: Vector2 = ((line[mini(i + 1, n - 1)] as Vector2) - line[maxi(i - 1, 0)]).normalized()
		var nn: Vector3 = (o * d.y - Vector3.UP * d.x).normalized()      # away from the middle
		var t := float(i) / (n - 1)
		var k := lerpf(1.0, 0.72, smoothstep(0.3, 0.75, t)) * (1.0 - 0.75 * smoothstep(0.88, 1.0, t))
		var c := p + o * q.x + Vector3.UP * q.y
		var w := wide * 0.5 * k
		var e := deep * 0.5 * k
		var row := [c - side * w - nn * e, c - side * w + nn * e * 0.45, c - side * w * 0.45 + nn * e, c + side * w * 0.45 + nn * e, c + side * w + nn * e * 0.45, c + side * w - nn * e]
		if i > 0:
			var dv := (line[i] as Vector2).distance_to(line[i - 1])
			var ns := [-side, (nn - side).normalized(), nn, (nn + side).normalized(), side, -nn]
			for j in 6:
				var m := (j + 1) % 6
				var u := j * 0.5
				tm.quad(last[j], last[m], row[m], row[j], trim, [Vector2(u, v), Vector2(u + 0.5, v), Vector2(u + 0.5, v + dv), Vector2(u, v + dv)], [ns[j], ns[j], ns[j], ns[j]])
			v += dv
		last = row
	var tip: Vector3 = p + o * (line[-1] as Vector2).x + Vector3.UP * (float((line[-1] as Vector2).y) + 0.12)
	for j in 6:
		var nt := ((last[j] as Vector3) - tip).normalized() + Vector3.UP
		tm.tri(last[j], last[(j + 1) % 6], tip, trim, [], [nt, nt, nt])


## The harp nobody plays. Its two horns are one wave, rising and going over.
func _harp(at: Vector3) -> void:
	var bronze := "bronze_" + theme
	# its foot goes down into the ribs' grip like the root of a tooth
	tm.lathe(at, [Vector2(0, -14.5), Vector2(0.35, -13.6), Vector2(0.55, -11.0), Vector2(1.15, -7.5), Vector2(2.1, -4.0), Vector2(2.9, -1.2), Vector2(3.1, 0.4), Vector2(2.7, 1.5), Vector2(1.6, 2.4), Vector2(0, 2.7)], 14, bronze)
	for y: float in [-10.2, -6.6, -2.4]:
		var rr: float = {-10.2: 0.78, -6.6: 1.45, -2.4: 2.65}[y]
		tm.lathe(at, [Vector2(rr - 0.2, y - 0.4), Vector2(rr + 0.2, y - 0.28), Vector2(rr + 0.26, y + 0.28), Vector2(rr - 0.1, y + 0.4)], 14, "brass")
	for k in 4:      # moored there too
		var a := TAU * k / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		_links([at + o * 6.7 + Vector3(0, -4.4, 0), at + o * 3.9 + Vector3(0, -8.2, 0), at + o * 0.7 + Vector3(0, -10.6, 0)], 1.25, 0.72, 0.13)
	var put := func(q: Vector2) -> Vector3: return at + (ASIDE * q.x + Vector3(0, q.y, 0)) * 1.25
	var long := _smooth([Vector2(-1.6, 0), Vector2(-5.2, 2.8), Vector2(-8.0, 8.0), Vector2(-8.4, 14.0), Vector2(-6.2, 20.0), Vector2(-1.6, 24.6), Vector2(4.4, 26.4), Vector2(9.6, 24.6), Vector2(12.2, 20.8), Vector2(11.2, 17.6), Vector2(9.3, 18.2)], 4)
	var short := _smooth([Vector2(1.6, 0), Vector2(5.0, 2.2), Vector2(7.4, 6.4), Vector2(7.6, 11.4), Vector2(8.8, 14.8), Vector2(11.2, 15.0), Vector2(12.2, 13.0), Vector2(11.0, 11.8)], 4)
	for horn: Array in [[long, 1.7], [short, 1.5]]:
		var line: Array = horn[0]
		var n := line.size()
		var pts := []
		var rad := []
		for k in n:
			var t := float(k) / (n - 1)
			pts.append(put.call(line[k]))
			rad.append(float(horn[1]) * lerpf(1.0, 0.10, pow(t, 1.5)) + 0.06)
		tm.tube(pts, rad, bronze, 10)
		for k in range(3, n - 6, 4):      # bands on it, each with a row of scales standing off the outer side
			var d: Vector3 = ((pts[k + 1] as Vector3) - pts[k - 1]).normalized()
			tm.tube([pts[k] - d * 0.28, pts[k] - d * 0.2, pts[k] + d * 0.2, pts[k] + d * 0.28], [rad[k] * 1.0, rad[k] * 1.2, rad[k] * 1.2, rad[k] * 1.0], "brass", 10)
	# from the outer edge of the wave its spray, blown off it
	for k in 9:
		var i := 15 + k * 3
		var q: Vector2 = long[i]
		var d: Vector2 = ((long[mini(i + 1, long.size() - 1)] as Vector2) - long[i - 1]).normalized()
		var out := Vector2(-d.y, d.x)
		var s := 2.7 * sin((k + 1.0) / 10.0 * PI) + 0.5
		tm.tube([put.call(q), (put.call(q + out * s * 0.55 + d * s * 0.35) as Vector3), (put.call(q + out * s * 0.75 + d * s * 1.15) as Vector3)], [0.34, 0.24, 0.02], bronze, 6)
	tm.tube([put.call(Vector2(-6.6, 4.6)), put.call(Vector2(0, 3.9)), put.call(Vector2(6.7, 4.8))], [0.5, 0.62, 0.5], bronze, 8)
	for k in 13:
		var x := lerpf(-6.3, 6.2, k / 12.0)
		var head := 26.0
		for i in long.size() - 1:
			var a: Vector2 = long[i]
			var b: Vector2 = long[i + 1]
			if a.y > 12.0 and a.x <= x and b.x > x:
				head = lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
				break
		tm.tube([put.call(Vector2(x, 4.2)), put.call(Vector2(x + 0.02 * k, head))], [0.13, 0.13], "brass", 5)
	_later.append(_sing.bind(at + Vector3(0, 12, 0)))


func _sing(p: Vector3) -> void:
	var stream := load("res://audio/wonders/hill_hum.ogg") as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		(stream as AudioStreamOggVorbis).loop = true
	var a := AudioStreamPlayer3D.new()
	a.name = "Harp"
	a.stream = stream
	a.position = p
	a.pitch_scale = 1.35
	a.volume_db = -4.0
	a.unit_size = 34.0
	a.max_distance = 260.0
	a.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	a.autoplay = true
	root.add_child(a)
