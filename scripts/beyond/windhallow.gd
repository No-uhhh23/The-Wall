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
var _waymarks := false           # no wardens at the gate: the giants stand there


func _build() -> void:
	_site = root.global_transform
	_beds = [Vector3(-22, 0, -8), Vector3(22, 0, -8), Vector3(-38, U, 8), Vector3(31.5, U, 12), Vector3(43, U, 18)]
	# the road runs far beyond a castle's own clearing: no grass through it, no trees on it
	var clear := []
	for k in 9:
		var c := _road(k / 8.0)
		var w := _site * Vector3(c.x, 0, c.y)
		clear.append([Vector2(w.x, w.z), 14.0, 0.0, root])
	root.set_meta("clearings", clear)
	await super._build()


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
func _pennon(a: Vector3, long: float, wide: float, dye := "") -> void:
	var ph := a.x * 1.7 + a.z
	J.cloth(tm, 9, 2, String(th.banner) if dye == "" else dye, 0, Vector2(long, wide), func(u: float, v: float) -> Vector3:
		var cut := wide * (v - 0.5) * (1.0 - 0.55 * u) * (1.0 + 0.8 * u * absf(v - 0.5) * 2.0)
		return a + WIND * long * u * 0.97 + ASIDE * sin(u * 8.0 + ph) * long * 0.07 * u + Vector3(0, sin(u * 5.5 + ph * 2.0) * long * 0.05 * u - long * 0.10 * u * u - cut, 0))


func _finial(p: Vector3, r: float) -> void:
	var s := clampf(r / 3.0, 0.5, 1.8)
	tm.tube([p + Vector3(0, -0.4, 0), p + Vector3(0, 1.6, 0) * s, p + Vector3(0, 3.0, 0) * s + WIND * 0.3 * s], [0.10 * s, 0.07 * s, 0.03], "metal_" + theme, 6)
	_pennon(p + Vector3(0, 2.6, 0) * s + WIND * 0.25 * s, 3.4 * s, 0.8 * s)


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
	_pennon(mid[-2], r * 1.25, r * 0.20)


## No roof: a bronze trumpet with its mouth to the wind, for the wind to blow.
func _wind_horn(p: Vector3, r: float) -> void:
	var bronze := "metal_" + theme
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
	_pennon(line[7], 5.0 * s, 0.9 * s)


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


## Cloth on a wall goes with the wind: pressed flat where it blows against the
## stone, along the wall where it blows past, out and up in the lee.
func _banner(top: Vector3, w: float, h: float, m: TownMesh = null) -> void:
	if m == ins:
		super._banner(top, w, h, m)
		return
	var g := tm if m == null else m
	var n := absi(int(top.x * 7.0 + top.y * 3.0 + w * 11.0))
	var blow := (g.xf.basis.inverse() * WIND)
	blow = Vector3(blow.x, 0, minf(blow.z, 0.0) - 0.06)
	var power := clampf(blow.length(), 0.1, 1.0)
	blow = blow.normalized()
	var x := Vector3.LEFT      # (as J.cloth wants it, or its lit side faces the wall)
	var skew := 0.18 * h * power * -signf(blow.x)
	g.tube([top + Vector3(-w * 0.5 - 0.35, 0.10, -0.42), top + Vector3(0, 0.05, -0.44), top + Vector3(w * 0.5 + 0.35, 0.11, -0.42)], [0.07, 0.075, 0.06], "timber_old", 6)
	for sx: float in [-1.0, 1.0]:
		g.tube([top + Vector3(sx * w * 0.4, 0.26, 0.05), top + Vector3(sx * w * 0.4, 0.24, -0.46), top + Vector3(sx * w * 0.4, 0.02, -0.48)], [0.04, 0.035, 0.025], "iron_rust", 5)
	var from := top + Vector3(0, 0.0, -0.44)
	var rows := 12
	var line := [Vector2.ZERO]      # how far it is carried off and how far down, row by row
	for k in rows:
		var t := (k + 0.5) / rows
		var a := deg_to_rad(lerpf(6.0, 50.0, power * smoothstep(0.0, 0.7, t)) + 13.0 * sin(t * 7.0 + n) * t)
		line.append((line[-1] as Vector2) + Vector2(sin(a), cos(a)) * h * 1.08 / rows)
	J.cloth(g, 6, rows, String(th.banner), 5, Vector2(w, h), func(u: float, v: float) -> Vector3:
		var cut := 1.0 - 0.16 * v * absf(sin(PI * u * (1 + n % 3)))
		var f := v * cut * rows
		var q: Vector2 = (line[int(f)] as Vector2).lerp(line[mini(int(f) + 1, rows)], f - int(f))
		var fold := 0.09 * sin(u * 8.0 + n + v * 3.0) * (0.3 + v) * w * 0.6
		return from + x * (u - 0.5) * w * (1.0 - 0.10 * v) + blow * q.x + Vector3(0, -q.y + (u - 0.5) * skew * v, -absf(fold) - 0.03))


# --- Stone ---------------------------------------------------------------------------

func _tower(p: Vector3, r: float, h: float, o := {}) -> void:
	if absf(p.z + 51.0) < 0.5 or (absf(p.x) == KEEP.end.x and p.z == KEEP.position.y):      # the gate's two and the keep's front two
		o = o.merged({"roof": "horn", "drum": 2.6})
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
		for i in 11:
			var t := TAU * i / 10.0 + 0.31
			ring.append(c + d * (signf(cos(t)) * (long - wide) * 0.5 + cos(t) * (wide * 0.5 - r)) + q * sin(t) * (wide * 0.5 - r))
			thick.append(r)
		g.tube(ring, thick, "iron_rust", 6, true)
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
		var at := Vector3(x, y + 1.7, GIANT.y)
		var who := 0 if sx > 0.0 else 1
		_later.append(_stand.bind("far_keeper%d" % who, Transform3D(Basis.from_scale(Vector3.ONE * HAUL), at)))
		# the head by itself, finer: it is what one looks at
		_later.append(_stand.bind("far_keeper_head%d" % who, Transform3D(Basis.from_euler(Vector3(-0.10, sx * 0.16, sx * 0.05)).scaled(Vector3.ONE * HAUL), at + Vector3(0, 3.05, -1.0) * HAUL)))
		# through the fists, over the shoulder and away up to the great tower
		var held := _smooth([Vector3(0.20, 0.42, -1.95), Vector3(0.10, 1.2, -1.72), Vector3(0.08, 2.14, -1.72), Vector3(0.25, 2.55, -1.68), Vector3(0.50, 3.16, -1.02), Vector3(0.62, 3.40, -0.45), Vector3(0.66, 3.52, 0.6)].map(func(q: Vector3) -> Vector3:
			return at + Vector3(q.x * sx, q.y, q.z) * HAUL), 4)
		_links(held, 2.1, 1.2, 0.24)
		_chain(held[-1], collar + Vector3(sx * 4.6, 0, -2.2), 9.0)
		for k in 9:      # what has come down round their feet
			var a := rng.randf() * TAU
			_block(Vector3(x + cos(a) * rng.randf_range(6.0, 9.0), y + rng.randf_range(0.1, 0.4), GIANT.y + sin(a) * rng.randf_range(10.0, 13.0)), Vector3(rng.randf_range(0.7, 1.7), rng.randf_range(0.5, 1.0), rng.randf_range(0.7, 1.4)), Vector3(rng.randf_range(-20, 20), rng.randf() * 180.0, rng.randf_range(-20, 20)))


static func statue_material() -> ShaderMaterial:
	var m := Wonder.stone("windhallow", Color(0.54, 0.52, 0.47), Color(0.40, 0.42, 0.43), Color(0.50, 0.47, 0.36), 0.35, 0.8)
	m.set_shader_parameter("deep", Color(0.25, 0.25, 0.25))
	m.set_shader_parameter("cracked", 0.25)
	m.set_shader_parameter("lichen", 0.5)
	return m


## Oak off a ship's bow, the last of its paint in the folds.
static func wood_material() -> ShaderMaterial:
	var m := Wonder.stone("windhallow_wood", Color(0.36, 0.27, 0.19), Color(0.25, 0.30, 0.33), Color(0.47, 0.42, 0.33), 0.25, 0.3)
	m.set_shader_parameter("deep", Color(0.12, 0.09, 0.07))
	m.set_shader_parameter("cracked", 0.5)
	m.set_shader_parameter("lichen", 0.0)
	return m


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
		if k < 4:
			y = maxf(y, lerpf(-0.70, y, k / 4.0))
		edge.append([l, r, y, d, minf(minf(_ground(l.x, l.y), _ground(r.x, r.y)), y)])
	for k in rows:
		var a: Array = edge[k]
		var b: Array = edge[k + 1]
		# worn flags, three or four to a row; the lowest rows have half gone back to the grass
		var n := 3 + k % 2
		var x := 0.0
		for i in n:
			var w := 1.0 / n + (rng.randf_range(-0.05, 0.05) if i < n - 1 else 0.0)
			if i == n - 1:
				w = 1.0 - x
			var mid: Vector2 = (a[0] as Vector2).lerp(a[1], x + w * 0.5).lerp((b[0] as Vector2).lerp(b[1], x + w * 0.5), 0.5)
			x += w
			if rng.randf() < smoothstep(0.55, 1.0, float(k) / rows) * 0.55:
				continue
			var y := (float(a[2]) + float(b[2])) * 0.5
			var long := (a[0] as Vector2).distance_to(a[1]) * w
			var deep: float = ((a[0] as Vector2) + a[1]).distance_to((b[0] as Vector2) + b[1]) * 0.5
			var d: Vector2 = a[3]
			var slope := rad_to_deg(atan2(float(b[2]) - float(a[2]), deep))
			var thick := 0.5 + y - minf(a[4], b[4])
			_block(Vector3(mid.x, y - thick * 0.5 + rng.randf_range(-0.03, 0.03), mid.y), Vector3(long - 0.07, thick, deep + 0.02), Vector3(slope * 0.75 + rng.randf_range(-1.5, 1.5), rad_to_deg(atan2(-d.x, -d.y)), rng.randf_range(-1.8, 1.8)), "stone_storm_cut" if rng.randf() < 0.4 else "stone_gale_cut")
		if k % 2 == 0 and k + 2 <= rows:
			var c: Array = edge[k + 2]
			var v := PackedVector3Array()
			for e: Array in [a, c]:
				for s: Vector2 in [e[0], e[1]]:
					v.append(Vector3(s.x, float(e[2]) + 0.02, s.y))
					v.append(Vector3(s.x, float(e[2]) - 1.2, s.y))
			tm.add_shape(TownMesh.hull_shape(v), Transform3D.IDENTITY, stone)
		if k % 12 == 0:
			await Pace.rest("windhallow: the way up")
	_wind_wall(edge)
	_hand_line(edge)


## A dry wall on the side the wind comes from, down in places.
func _wind_wall(edge: Array) -> void:
	for k in range(5, edge.size() - 1):
		var a: Array = edge[k]
		var b: Array = edge[k + 1]
		var t := float(k) / edge.size()
		var tall := (1.55 + 0.35 * sin(k * 0.7)) * (0.25 if k in [17, 18, 33, 47, 48, 49] else 1.0) * lerpf(1.0, 0.55, t)
		if k in [24, 25, 40, 55]:
			continue
		var out: Vector2 = ((a[0] as Vector2) - (a[1] as Vector2)).normalized()
		var p: Vector2 = ((a[0] as Vector2) + b[0]) * 0.5 + out * 0.75
		var y := minf(_ground(p.x, p.y), (float(a[2]) + float(b[2])) * 0.5) - 0.25
		var yaw := rad_to_deg(atan2(-(a[3] as Vector2).x, -(a[3] as Vector2).y))
		var long := (a[0] as Vector2).distance_to(b[0]) + 0.12
		var rise := y
		var n := 0
		while rise < y + tall:
			var h := rng.randf_range(0.32, 0.50)
			var off := (long * 0.5 if n % 2 == 1 else 0.0) + rng.randf_range(-0.12, 0.12)
			var d: Vector2 = a[3]
			_block(Vector3(p.x + d.x * off, rise + h * 0.5, p.y + d.y * off), Vector3(rng.randf_range(0.78, 0.98) - n * 0.07, h, long * rng.randf_range(0.93, 1.02)), Vector3(rng.randf_range(-2, 2), yaw + rng.randf_range(-3, 3), rng.randf_range(-3, 3)), "stone_storm_cut" if rng.randf() < 0.35 else "")
			rise += h - 0.03
			n += 1
		if tall > 0.8:      # copes set on edge, leaning with the wind
			for i in 3:
				var d: Vector2 = a[3]
				var off := (i - 1) * long / 3.0
				_block(Vector3(p.x + d.x * off, rise + 0.16, p.y + d.y * off), Vector3(0.66, 0.46, 0.34), Vector3(rng.randf_range(4, 16), yaw + rng.randf_range(-6, 6), rng.randf_range(-6, 6)), "stone_storm_cut")
			tm.add_shape(TownMesh.box_shape(Vector3(0.8, tall + 0.4, long)), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(p.x, y + tall * 0.5, p.y)), stone)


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
				var q: Vector3 = line[1 + (i * 2 + k) % 6]
				var long := rng.randf_range(0.6, 1.3)
				var ph := rng.randf() * 6.0
				J.cloth(fd, 5, 1, ["cloth_oat", "cloth_slate", "cloth_rust", "cloth_cream"][(i + k) % 4], 0, Vector2(long, 0.09), func(u: float, v: float) -> Vector3:
					return q + WIND * long * u + ASIDE * 0.10 * sin(u * 9.0 + ph) * u + Vector3(0, 0.12 * sin(u * 6.0 + ph) * u - 0.18 * u * u - v * 0.09, 0))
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
			var w: float = float(span[1]) - float(span[0])      # two dark courses the length of it
			for y: float in [4.6, h - 4.4]:
				tm.box(Vector3((span[0] + span[1]) * 0.5, y + 0.5, -T * 0.5), Vector3(w, 1.0, 0.24), dark, Vector3.ZERO, false)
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
		tm.box(Vector3(0, y + 0.5, -T * 0.5), Vector3(18.0, 1.0, 0.24), dark, Vector3.ZERO, false)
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
		tm.box(Vector3(mid, 5.1, 50.0), Vector3(w + 0.02, 1.0, 0.24), dark, Vector3.ZERO, false)
		for z: float in [46.9, 49.0]:      # the core shows: ragged stones on the break
			_broken(Vector3(mid + rng.randf_range(-0.3, 0.3), top + rng.randf_range(0.1, 0.5), z), Vector3(w * rng.randf_range(0.6, 0.95), rng.randf_range(0.7, 1.7), rng.randf_range(1.3, 2.0)), stone, Vector3(rng.randf_range(-6, 6), rng.randf_range(-10, 10), rng.randf_range(-6, 6)), false)
		var n1 := Vector3(0, 0.35, 1).normalized()
		tm.quad(Vector3(x, -6, 52.4), Vector3(x + w, -6, 52.4), Vector3(x + w, 3.4, 50.25), Vector3(x, 3.4, 50.25), dark, [], [n1, n1, n1, n1])
		tm.box(Vector3(mid, 3.55, 50.15), Vector3(w, 0.4, 0.5), trim, Vector3.ZERO, false)
		x += w
	await Pace.rest("windhallow: the brink wall")
	# blocks of it lie down the slope, bigger ones nearer
	for k in 34:
		var far := rng.randf()
		var q := Vector2(rng.randf_range(-14.0, 22.0), 54.0 + far * 34.0)
		var s := lerpf(1.5, 0.7, far) * rng.randf_range(0.8, 1.25)
		_block(Vector3(q.x, _ground(q.x, q.y) + s * 0.12, q.y), Vector3(1.6, 0.9, 1.2) * s, Vector3(rng.randf_range(-28, 28), rng.randf() * 180.0, rng.randf_range(-28, 28)), "stone_storm_cut" if k % 3 == 0 else "")
		if s > 0.9:
			_solid(Vector3(q.x, _ground(q.x, q.y) + s * 0.12, q.y), Vector3(1.2, 0.8, 1.2) * s, stone)
	_fallen_tower()
	await _last_step()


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


## From the causeway down to the grass behind the castle.
func _stairs_down(w: float) -> void:
	_push(Vector3.ZERO, -90.0)      # local +x is +z, local +z is -x
	var x1 := PIER_X - w
	_flight(54.0, 0.0, 66.2, U, -x1, -(x1 - 2.8), -1.5, stone)
	_pop()
	tm.box(Vector3(x1 - 1.4, U * 0.5 - 0.8, 67.8), Vector3(2.8, U + 1.6, 3.2), stone)


# --- The gate ----------------------------------------------------------------------------------------

func _gatehouse() -> void:
	await super._gatehouse()
	# two wings folded over the mouth, every feather turned by the same wind
	var line := _smooth(_arch_line(5.7, 4.6, 6.7, 7), 1)
	var f := -54.6
	for sx: float in [-1.0, 1.0]:
		for row in 2:
			for k in 9:
				var t := (k + 0.5 * row) / 9.0 * 0.96
				var i := t * 7.0
				var q: Vector2 = (line[int(i)] as Vector2).lerp(line[int(i) + 1], i - int(i))
				var d: Vector2 = ((line[int(i) + 1] as Vector2) - line[int(i)]).normalized()
				var out := Vector2(-d.y, d.x)
				var dir: Vector2 = (d * 0.72 + out * (0.55 + 0.1 * row)).normalized()
				q += out * (0.28 * row - 0.12)
				_feather(fd, Vector3(q.x * -sx, q.y, f - 0.5 + row * 0.16), Vector3(dir.x * -sx, dir.y, 0), Vector3.FORWARD, 1.55 + 0.35 * row, 0.52, 0.12 * sx, trim if row == 0 else dark)
	_haulers(Vector3(0, U + ROOF + 13.0 + 20.0, 31.0) + WIND * 0.6)


# --- The great tower --------------------------------------------------------------------------------------

## A shaft that grows slimmer all the way, a stage of open arches one can see the
## sky through, and on that the harp.
func _great_tower(r: float, ty: float, zc: float, _spire_h: float) -> void:
	var p := Vector3(0, ty, zc)
	var sides := 16
	var h := 28.0
	_bend_from(p, 0.03)
	var slim := func(y: float) -> float: return lerpf(r + 0.3, 4.1, pow(clampf(y / h, 0.0, 1.0), 0.8))
	var prof := []
	for k in 9:
		prof.append(Vector2(slim.call(k * h / 8.0), k * h / 8.0 - (1.0 if k == 0 else 0.0)))
	tm.lathe(p, prof, sides, stone)
	_solid_round(p, r, -1.0, h)
	# a dark course that winds up it
	var coil := []
	for k in 73:
		var y := k * (h - 2.0) / 72.0
		var a := y * 0.62
		coil.append(p + Vector3(cos(a), 0, sin(a)) * (float(slim.call(y)) + 0.02) + Vector3(0, y, 0))
	tm.tube(coil, coil.map(func(_q: Vector3) -> float: return 0.42), dark, 6)
	for row in 3:
		for k in 4:
			var y := 4.0 + row * 7.4
			_on_round(p, float(slim.call(y + 1.6)) + 0.03, TAU * k / 4.0 + 0.55 + row * 0.8)
			_lancet(Vector3(0, y, 0), 1.0, 3.2)
			_pop()
	await Pace.rest("windhallow: great tower")
	# the iron collar the chains are made fast to
	var cy := 19.6
	var cr := float(slim.call(cy)) + 0.12
	tm.lathe(p, [Vector2(cr - 0.3, cy), Vector2(cr + 0.3, cy + 0.1), Vector2(cr + 0.34, cy + 1.7), Vector2(cr - 0.3, cy + 1.8)], sides, "iron_rust")
	for k in 12:
		var a := TAU * k / 12.0
		tm.blob(p + Vector3(cos(a) * (cr + 0.36), cy + 0.9, sin(a) * (cr + 0.36)), Vector3(0.22, 0.22, 0.22), "iron", 6, 4)
	# the stage
	tm.lathe(p, [Vector2(4.1, h - 0.1), Vector2(4.6, h + 0.5), Vector2(6.0, h + 2.0), Vector2(6.0, h + 2.7), Vector2(6.3, h + 2.8), Vector2(6.3, h + 3.2), Vector2(0, h + 3.2)], sides, trim)
	_belt(p, 6.06, h + 2.0, 0.7)
	var floor_y := h + 3.2
	for k in 8:
		var a := TAU * k / 8.0
		_column(tm, p + Vector3(cos(a) * 4.9, floor_y, sin(a) * 4.9), 0.55, 6.6)
	tm.lathe(p + Vector3(0, floor_y, 0), [Vector2(1.6, 0), Vector2(1.2, 1.0), Vector2(1.0, 4.0), Vector2(1.5, 7.0)], 12, stone)
	for k in 8:      # arches from column to column
		_on_round(p, 4.95 * cos(PI / 8.0) + 0.35, TAU * (k + 0.5) / 8.0)
		_arch_wall(tm, 1.45, floor_y + 5.9, 2.1, floor_y + 9.0, 0.0, 0.8, stone, trim, 4)
		tm.box(Vector3(-1.72, floor_y + 7.6, 0.4), Vector3(0.56, 2.8, 0.8), stone, Vector3.ZERO, false)
		tm.box(Vector3(1.72, floor_y + 7.6, 0.4), Vector3(0.56, 2.8, 0.8), stone, Vector3.ZERO, false)
		_pop()
	var top := floor_y + 9.0
	tm.lathe(p, [Vector2(0, top - 0.3), Vector2(5.3, top - 0.3), Vector2(6.0, top + 0.3), Vector2(6.0, top + 0.9), Vector2(5.4, top + 1.1), Vector2(4.6, top + 2.4), Vector2(3.2, top + 3.4), Vector2(0, top + 3.8)], sides, trim)
	_belt(p, 5.75, top + 0.95, 0.5)
	await Pace.rest("windhallow: great tower")
	_harp(p + Vector3(0, top + 2.6, 0))
	_unbend()


## The harp nobody plays. Its two horns are one wave, rising and going over.
func _harp(at: Vector3) -> void:
	var bronze := "metal_" + theme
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
