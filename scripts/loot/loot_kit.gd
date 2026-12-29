extends "res://scripts/items/weapons/weapon_kit.gd"
## The modelling bench for loot (loot_smith.gd): the weapon smithy's tools plus
## the soft shapes a bag full of finds needs, such as hide, horn, shell, petals
## and cut stones.
##
## Work in centimetres, +Z toward the viewer, a whole item 15 to 22 cm across.
## Material keys are "<colour>|<finish>", made with K(). Finishes: plain, gloss,
## fur, wood, metal, hammered, gem, lit (a gem with a light in it), glow. LootModels turns the colour into vertex
## colour, so every item shares one material per finish.

const CM := 0.01
const UP := Vector3.UP

var id := ""
var c1 := Color.WHITE
var c2 := Color.WHITE
var g := Color.WHITE
var open := false                 # a flask without its cork, to drink from
var lit := false                  # the item glows
var rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func setup(item_id: String, a: Color, c: Color, gl: Color, glows: bool) -> void:
	id = item_id
	c1 = a
	c2 = c
	g = gl if glows else c
	lit = glows
	rng.seed = hash(item_id)
	_noise.seed = absi(hash(item_id)) % 10000
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	xf = Transform3D(Basis().scaled(Vector3.ONE * CM), Vector3.ZERO)


static func K(c: Color, finish := "plain") -> String:
	return c.to_html(false) + "|" + finish


func A(finish := "plain") -> String:
	return K(c1, finish)


func B(finish := "plain") -> String:
	return K(c2, finish)


## The lit part of a magic item; a plain gem on anything else.
func GL() -> String:
	return K(g, "glow" if lit else "gem")


func ns(p: Vector3) -> float:
	return _noise.get_noise_3dv(p)


static func grey(v: float) -> Color:
	return Color(v, v, v)


static func turnm(x: float, y := 0.0, z := 0.0) -> Basis:
	return Basis.from_euler(Vector3(x, y, z))


## Weapons are metres: the same bright rings and dark grooves, measured in cm.
func turn(key: String, y: float, prof: Array, sides := 14, sq := Vector2.ONE, flat := false, tone := MID) -> void:
	var n := prof.size()
	surf(key, n - 1, maxi(sides, 14 if not flat else sides), func(u: float, v: float) -> Vector3:
		var i := clampi(int(round(u * (n - 1))), 0, n - 1)
		var a := v * TAU
		return Vector3(sin(a) * sq.x * float(prof[i][0]), y + float(prof[i][1]), cos(a) * sq.y * float(prof[i][0])),
		func(u: float, _v: float) -> float:
			var i := clampi(int(round(u * (n - 1))), 0, n - 1)
			if i == 0 or i == n - 1:
				return tone.r
			var k := float(prof[i][0]) - (float(prof[i - 1][0]) + float(prof[i + 1][0])) * 0.5
			return tone.r * clampf(1.0 + k * 0.5, 0.7, 1.15),
		{"wrap": true, "flat": flat, "crisp": true, "cap": true})


## Any surface: f(u, v) -> point, tone(u, v) -> brightness, both 0..1. o:
##   wrap   v runs round and closes     flat   facets instead of soft normals
##   two    seen from both sides        cap    close the ends of a wrapped one
##   crisp  keep corners sharper than about 40 degrees along u
##   flip   the outside is the other side
func surf(key: String, nu: int, nv: int, f: Callable, tone: Variant = 0.85, o := {}) -> void:
	var wrap: bool = o.get("wrap", false)
	var flat: bool = o.get("flat", false)
	var p := []
	var t := []
	for i in nu + 1:
		var row := PackedVector3Array()
		var tr := PackedFloat32Array()
		for j in nv + 1:
			var u := float(i) / nu
			var v := float(j) / nv
			if wrap and j == nv:
				row.append(row[0])
				tr.append(tr[0])
				continue
			row.append(f.call(u, v))
			tr.append(tone.call(u, v) if tone is Callable else float(tone))
		p.append(row)
		t.append(tr)
	# Which way is out, for the whole of it at once. A sheet is seen from the front:
	# most of it says which side that is, so an edge that curls over keeps its own two
	# sides. Round things go by the room inside: a cup's inside looks into the cup.
	var way := 1.0
	var closed: bool = wrap
	if not wrap and o.get("front", true):
		var seen := 0.0
		var area := 0.0
		for i in nu:
			for j in nv:
				var q: Vector3 = (p[i + 1][j + 1] - p[i][j]).cross(p[i + 1][j] - p[i][j + 1])
				seen += q.z
				area += q.length()
		way = -1.0 if seen < 0.0 else 1.0
		closed = absf(seen) < area * 0.15
	if closed:
		var room := 0.0
		var o0: Vector3 = p[nu / 2][0]
		for i in nu:
			for j in nv:
				var a: Vector3 = p[i][j] - o0
				var c: Vector3 = p[i + 1][j + 1] - o0
				room += a.dot((p[i][j + 1] - o0).cross(c)) + a.dot(c.cross(p[i + 1][j] - o0))
		for e: int in [0, nu]:
			var c := Vector3.ZERO
			for j in nv:
				c += p[e][j]
			c = c / nv - o0
			for j in nv:
				room += c.dot((p[e][j] - o0).cross(p[e][j + 1] - o0)) * (1.0 if e == nu else -1.0)
		way = -1.0 if room < 0.0 else 1.0
	var fn := []
	for i in nu:
		var row := PackedVector3Array()
		for j in nv:
			var a: Vector3 = p[i][j]
			var nr: Vector3 = (p[i + 1][j + 1] - a).cross(p[i + 1][j] - p[i][j + 1])
			nr *= way
			if o.get("flip", false):
				nr = -nr
			row.append(nr.normalized())
		fn.append(row)
	var crisp: bool = o.get("crisp", false)
	var vn := func(i: int, j: int, qi: int, qj: int) -> Vector3:
		var own: Vector3 = fn[qi][qj]
		var sum := Vector3.ZERO
		for a: int in [i - 1, i]:
			for c: int in [j - 1, j]:
				var cc := posmod(c, nv) if wrap else c
				if a < 0 or a >= nu or cc < 0 or cc >= nv:
					continue
				var q: Vector3 = fn[a][cc]
				if crisp and a != qi and q.dot(own) < 0.76:
					continue
				sum += q
		return sum.normalized() if sum.length_squared() > 1e-6 else own
	var bb := b(key)
	# The far side of a two-sided skin lies a little behind the near one, or the
	# two shade and outline each other in black specks. They meet at the rim.
	var tube: bool = p[nu][0].distance_to(p[nu][nv]) < 0.01 or wrap
	var back := func(i: int, j: int, n: Vector3) -> Vector3:
		var rim := i == nu or (i == 0 and not tube) or (not tube and (j == 0 or j == nv))
		return p[i][j] if rim else p[i][j] - n * 0.28
	for i in nu:
		for j in nv:
			var out: Vector3 = fn[i][j]
			if out == Vector3.ZERO:
				continue
			var q := [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]
			var pt := []
			var cl := []
			var nn := []
			for e in q:
				pt.append(p[e[0]][e[1]])
				cl.append(grey(t[e[0]][e[1]]))
				nn.append(Vector3.ZERO if flat else vn.call(e[0], e[1], i, j))
			for s: float in ([1.0, -1.0] if o.get("two", false) else [1.0]):
				var m := [nn[0] * s, nn[1] * s, nn[2] * s, nn[3] * s]
				if s < 0.0:
					for k in 4:
						pt[k] = back.call(q[k][0], q[k][1], vn.call(q[k][0], q[k][1], i, j))
				bb.tri(pt[0], pt[1], pt[2], out * s, cl[0], cl[1], cl[2], m[0], m[1], m[2])
				bb.tri(pt[0], pt[2], pt[3], out * s, cl[0], cl[2], cl[3], m[0], m[2], m[3])
	if wrap and o.get("cap", false):
		for e: int in [0, nu]:
			var c := Vector3.ZERO
			for j in nv:
				c += p[e][j]
			c /= nv
			if c.distance_to(p[e][0]) < 0.05:
				continue
			var out: Vector3 = (p[e][0] - c).cross(p[e][nv / 3] - c) * (way if e == nu else -way) * (-1.0 if o.get("flip", false) else 1.0)
			for j in nv:
				bb.tri(c, p[e][j], p[e][j + 1], out, grey(t[e][j]), grey(t[e][j]), grey(t[e][j + 1]))


## A lump with soft dents: rough is how deep, freq how many.
func blob(key: String, c: Vector3, r: Vector3, rough := 0.08, freq := 1.4, tone := 0.85, nu := 12, nv := 18, flat := false) -> void:
	var off := Vector3(rng.randf(), rng.randf(), rng.randf()) * 40.0
	surf(key, nu, nv, func(u: float, v: float) -> Vector3:
		var a := lerpf(-PI * 0.5, PI * 0.5, u)
		var d := Vector3(cos(a) * sin(v * TAU), sin(a), cos(a) * cos(v * TAU))
		return c + d * r * (1.0 + rough * 2.0 * ns(d * freq + off)),
		func(u: float, v: float) -> float:
			var a := lerpf(-PI * 0.5, PI * 0.5, u)
			var d := Vector3(cos(a) * sin(v * TAU), sin(a), cos(a) * cos(v * TAU))
			return tone * (0.86 + 0.16 * u + 0.5 * minf(ns(d * freq + off), 0.12)),
		{"wrap": true, "flat": flat})


## Horn, tusk, root, stalk: a tapering limb along smooth points. r is keys. o:
##   rings, depth  growth rings       tone0, tone1  brightness from foot to tip
##   lump          uneven thickness   sides, steps, sq
func limb(key: String, pts: Array, r: Variant, o := {}) -> void:
	var path := line(pts, o.get("steps", 6)) if pts.size() > 2 else line([pts[0], (pts[0] + pts[1]) * 0.5, pts[1]], o.get("steps", 6))
	var rings := float(o.get("rings", 0.0))
	if rings > 0.0:
		var fine := []
		for i in path.size() - 1:
			for k in 3:
				fine.append(path[i].lerp(path[i + 1], k / 3.0))
		fine.append(path[path.size() - 1])
		path = PackedVector3Array(fine)
	var n := path.size() - 1
	var frames := []
	var nrm := Vector3(0, 0, 1)
	for i in n + 1:
		var tg := (path[mini(i + 1, n)] - path[maxi(i - 1, 0)]).normalized()
		if absf(nrm.dot(tg)) > 0.98:
			nrm = Vector3(1, 0, 0)
		nrm = (nrm - tg * nrm.dot(tg)).normalized()
		frames.append([nrm, tg.cross(nrm)])
	var depth := float(o.get("depth", 0.07))
	var lump := float(o.get("lump", 0.0))
	var sq: Vector2 = o.get("sq", Vector2.ONE)
	var off := rng.randf() * 50.0
	var last := float(o.get("rings_to", 0.8))
	surf(key, n, o.get("sides", 12), func(u: float, v: float) -> Vector3:
		var i := int(round(u * n))
		var q := kf(r, u)
		if rings > 0.0 and u < last:
			q *= 1.0 + depth * (pow(absf(sin(u * rings * PI)), 0.6) - 0.5) * smoothstep(last, last - 0.15, u)
		var a := v * TAU
		var d: Vector3 = frames[i][0] * cos(a) * sq.x + frames[i][1] * sin(a) * sq.y
		if lump > 0.0:
			q *= 1.0 + lump * 2.0 * ns(path[i] * 0.35 + d + Vector3(off, 0, 0))
		return path[i] + d * q,
		func(u: float, v: float) -> float:
			var k := lerpf(float(o.get("tone0", 0.62)), float(o.get("tone1", 1.0)), smoothstep(0.0, 0.85, u))
			if rings > 0.0 and u < last:
				k *= 0.8 + 0.25 * pow(absf(sin(u * rings * PI)), 0.6)
			return k * (1.0 + 0.12 * ns(Vector3(v * 9.0, u * 2.0, off))),
		{"wrap": true, "cap": true})


## A thin sheet filling an outline (in XY, seen from +Z), lifted by h(p) -> z.
func sheet(key: String, outline: PackedVector2Array, h: Callable, tone: Variant = 0.85, c := Vector2.ZERO, nu := 9) -> void:
	var n := outline.size()
	surf(key, nu, n, func(u: float, v: float) -> Vector3:
		var q := c.lerp(outline[int(round(v * n)) % n], maxf(u, 0.001))
		return Vector3(q.x, q.y, h.call(q, u)),
		func(u: float, v: float) -> float:
			return tone.call(c.lerp(outline[int(round(v * n)) % n], u), u) if tone is Callable else float(tone),
		{"wrap": false, "two": true})


## Tufts of hair over a sheet: n points taken from spots(), combed along dir(p).
func tufts(key: String, spots: Array, dir: Callable, len: float, wid: float, h: Callable) -> void:
	for p: Vector2 in spots:
		var d: Vector2 = dir.call(p)
		var l := len * rng.randf_range(0.7, 1.25)
		leaf(key, Vector3(p.x, p.y, h.call(p, 0.5) + 0.12), Vector3(d.x, d.y, 0.16), Vector3(0, 0, 1), l, wid * rng.randf_range(0.7, 1.2),
			{"n": 3, "curl": rng.randf_range(-0.12, 0.05), "fold": -0.15, "w": [[0, 0.5], [0.3, 1.0], [1, 0.02]], "col": grey(rng.randf_range(0.7, 1.08))})


## Points spread inside an outline.
func inside(outline: PackedVector2Array, n: int, shrink := 0.94) -> Array:
	var box := Rect2(outline[0], Vector2.ZERO)
	for p in outline:
		box = box.expand(p)
	var out := []
	var tries := 0
	while out.size() < n and tries < n * 12:
		tries += 1
		var p := box.position + Vector2(rng.randf(), rng.randf()) * box.size
		if Geometry2D.is_point_in_polygon(p / shrink, outline):
			out.append(p)
	return out


## A cut stone, table up along n: the facets catch light one by one.
func cut(key: String, c: Vector3, n: Vector3, r: float, sides := 8, o := {}) -> void:
	key = key.replace("|glow", "|lit")   # facets need light and shade
	var crown := float(o.get("crown", 0.42)) * r
	var deep := float(o.get("deep", 0.9)) * r
	var sq: Vector2 = o.get("sq", Vector2.ONE)
	at(c, along(n, float(o.get("turn", PI / sides))), func():
		var ring := func(rad: float, y: float, half: float) -> Array:
			var out := []
			for j in sides:
				var a := TAU * (j + half) / sides
				out.append(Vector3(sin(a) * rad * sq.x, y, cos(a) * rad * sq.y))
			return out
		var table: Array = ring.call(r * 0.56, crown, 0.0)
		var star: Array = ring.call(r * 0.82, crown * 0.62, 0.5)
		var girdle: Array = ring.call(r, 0.0, 0.0)
		var under: Array = ring.call(r * 0.55, -deep * 0.5, 0.5)
		var tip := Vector3(0, -deep, 0)
		var bb := b(key)
		var face := func(a: Vector3, d: Vector3, e: Vector3) -> void:
			var m := (a + d + e) / 3.0
			var t := grey(rng.randf_range(0.5, 1.12))
			bb.tri(a, d, e, m - Vector3(0, -deep * 0.2, 0), t, t, t)
		var mid := Vector3(0, crown, 0)
		var tt := grey(0.98)
		for j in sides:
			var k := (j + 1) % sides
			bb.tri(mid, table[j], table[k], UP, tt * 0.86, tt, tt)
			face.call(table[j], table[k], star[j])
			face.call(table[k], star[j], star[k])
			face.call(girdle[j], girdle[k], star[j])
			face.call(girdle[k], star[j], star[k])
			face.call(girdle[j], girdle[k], under[j])
			face.call(girdle[k], under[j], under[k])
			face.call(under[j], under[k], tip))


## A stone in a claw setting, facing n.
func set_stone(key: String, metal: String, c: Vector3, n: Vector3, r: float, sides := 8, sq := Vector2.ONE) -> void:
	cut(key, c + n.normalized() * r * 0.12, n, r, sides, {"sq": sq, "deep": 0.5})
	at(c, along(n), func():
		turn(metal, 0.0, [[r * 0.8, -r * 0.5], [r * 1.12, -r * 0.3], [r * 1.2, -r * 0.02], [r * 1.08, r * 0.1], [r * 0.98, 0.0]], 20, sq)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var d := Vector3(sin(a) * sq.x, 0, cos(a) * sq.y)
			tb(metal, [d * r * 1.16, d * r * 1.06 + UP * r * 0.24, d * r * 0.8 + UP * r * 0.36], [[0, r * 0.13], [1, r * 0.09]], {"sides": 6, "steps": 3}))


## A drawn line of ink or thread: flat, on a surface that faces +Z.
func ink(key: String, pts: Array, w: float) -> void:
	var path := line(pts, 5) if pts.size() > 2 else PackedVector3Array(pts)
	var n := path.size()
	for i in n - 1:
		var d := path[i + 1] - path[i]
		var s := Vector3(-d.y, d.x, 0).normalized() * w * 0.5
		var a := 0.55 + 0.45 * sin(PI * (i + 0.5) / maxf(n - 1, 1))
		b(key).quad(path[i] - s * a, path[i] + s * a, path[i + 1] + s * a, path[i + 1] - s * a, Vector3(0, 0, 1), MID)


## A flame, in three tongues.
func flame(key: String, p: Vector3, h: float) -> void:
	for q: Array in [[0.0, 1.0, 0.0], [0.5, 0.62, 0.16], [-0.45, 0.7, -0.12]]:
		limb(key, [p + Vector3(q[2] * h, 0, 0), p + Vector3(q[2] * h * 1.8 + q[0] * h * 0.08, h * 0.35 * q[1], 0), p + Vector3(q[2] * h, h * 0.7 * q[1], 0.02), p + Vector3(q[2] * h * 1.3, h * q[1], 0)],
			[[0, h * 0.05], [0.25, h * 0.17 * q[1]], [0.6, h * 0.08], [1, 0.0]], {"sides": 8, "tone0": 1.0, "tone1": 0.8})


## Moss: a crowd of little pads and sprigs on top of something.
func moss(key: String, spots: Array, r: float) -> void:
	for p: Vector3 in spots:
		blob(key, p, Vector3(r, r * 0.55, r) * rng.randf_range(0.7, 1.3), 0.2, 2.6, 0.8, 5, 8)
		for i in 5:
			leaf(key, p + Vector3(rng.randf_range(-r, r), r * 0.3, rng.randf_range(-r, r)) * 0.8, Vector3(rng.randf_range(-1, 1), 1.4, rng.randf_range(-0.4, 1)), Vector3(0, 0.2, 1), r * 0.9, r * 0.34, {"n": 2})
