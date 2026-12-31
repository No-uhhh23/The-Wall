extends RefCounted
## The mason's and carpenter's tools behind the small places of the land beyond
## (small_places.gd): walls laid stone by stone and broken off where you say,
## arches, round towers, warped boards, crooked poles, roofs in courses, rubble
## heaps, loose rock. Everything is in the place's own space, y = 0 at `root`.
##
## `tm` holds what is seen from afar, `fine` what only matters close by (drawn
## to FINE_RANGE), `rocks` is natural stone with the region's own rock photo.
## Nothing here touches the scene tree, so it may run on a worker thread;
## finish() makes the nodes.

const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const FINE_RANGE := 150.0
const FAR_RANGE := 1500.0

var gen                             # BeyondWorldGen, or a stand-in with height_at
var rng := RandomNumberGenerator.new()
var at: Transform3D                 # the place in the world
var look: Array                     # BeyondStructures.LOOK of the region
var biome := 0
var tm := TownMesh.new()
var fine := TownMesh.new()
var rocks := BeyondRocks.Shell.new()
var lights: Array = []              # [position, colour, range, energy]
var crystals: Array = []            # [transform, height, palette, seed]
var tops: Array = []                # stones with nothing on them: [Transform3D, size]


func _g(x: float, z: float) -> float:
	var w := at * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - at.origin.y


func _at(x: float, z: float, lift := 0.0) -> Vector3:
	return Vector3(x, _g(x, z) + lift, z)


## The lowest and highest ground under a turned rectangle.
func _span(c: Vector3, w: float, d: float, yaw := 0.0) -> Vector2:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var out := Vector2(INF, -INF)
	for i in 5:
		for j in 5:
			var p := c + b * Vector3((i * 0.25 - 0.5) * w, 0, (j * 0.25 - 0.5) * d)
			var g := _g(p.x, p.z)
			out = Vector2(minf(out.x, g), maxf(out.y, g))
	return out


# --- Stone ----------------------------------------------------------------------

## A straight run from a to b for lay(): x along it, y up from a.y.
static func along(a: Vector3, b: Vector3) -> Callable:
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var turn := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	return func(u: float, y: float) -> Transform3D: return Transform3D(turn, a + dir * u + Vector3.UP * y)


## A circle for lay(); u runs round it from angle `phase`.
static func round_about(c: Vector3, r: float, phase := 0.0) -> Callable:
	return func(u: float, y: float) -> Transform3D:
		var a := phase + u / r
		var out := Vector3(cos(a), 0, sin(a))
		var x := Vector3(-sin(a), 0, cos(a))
		return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), c + out * r + Vector3.UP * y)


## One stone. `wedge`: how much its length changes per metre of depth (walls that bend).
func stone(xf: Transform3D, size: Vector3, key: String, uneven := 0.06, wedge := 0.0, rows := 2) -> void:
	tm.push(xf)
	Stones.block(tm, Vector3.ZERO, size, key, Vector3(rng.randfn(0, 0.5), rng.randfn(0, 0.8), rng.randfn(0, 0.5)), rows, uneven)
	tm.pop()
	if wedge != 0.0:
		var s: Dictionary = tm._surf(key)
		var count: int = 12 * int(pow(rows, 2)) * 3
		var full := tm.xf * xf
		var back := full.affine_inverse()
		var v: PackedVector3Array = s.v
		for i in range(maxi(v.size() - count, 0), v.size()):
			var p := back * v[i]
			p.x *= 1.0 + p.z * wedge
			v[i] = full * p
		s.v = v


## Lays a wall `length` long in broken courses, each stone going right through.
## top: how high it still stands at u (Callable or a number).
## holes: [u, half width, sill, spring, arched] doors, slits and windows.
func lay(length: float, place: Callable, thick: float, top: Variant, holes := [], opts := {}) -> void:
	var key: String = opts.get("key", Stones.cut_key(look[0]))
	var course: float = opts.get("course", 0.52)
	var longest: float = opts.get("longest", 2.3)
	var bend: float = opts.get("bend", 0.0)        # radius of a round wall
	var foot: float = opts.get("foot", -0.6)
	var stands := func(u: float) -> float: return (top as Callable).call(u) if top is Callable else float(top)
	var tall := 0.0
	for k in 25:
		tall = maxf(tall, stands.call(length * k / 24.0))
	var y := foot
	var row := rng.randi() % 2
	while y < tall:
		var ch := course * rng.randf_range(0.82, 1.2) * (1.25 if y < 0.3 else 1.0)
		var mid := y + ch * 0.5
		var cuts := []
		for h: Array in holes:
			if mid < float(h[2]):
				continue
			var half: float = h[1]
			if mid > float(h[3]):
				var deep: float = half + ARCH_DEEP if h[4] else 0.0
				half = sqrt(maxf(deep * deep - pow(mid - float(h[3]), 2.0), 0.0))
			if half > 0.0:
				cuts.append(Vector2(float(h[0]) - half, float(h[0]) + half))
		cuts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		cuts.append(Vector2(length, length))
		var u := 0.0
		for cut: Vector2 in cuts:
			if cut.x - u > 0.12:
				var x := u
				var first := row % 2 == 1
				while x < cut.x - 0.02:
					var l := course * rng.randf_range(1.2, longest) * (0.55 if first else 1.0)
					first = false
					if cut.x - x - l < course * 0.75:
						l = cut.x - x
					l = minf(l, course * longest * 1.3)
					var m := x + l * 0.5
					x += l
					var h: float = stands.call(m)
					if y + ch * 0.55 > h:
						continue
					var last := y + ch * 1.55 > h
					var proud := rng.randf_range(-0.03, 0.05) + (0.22 if y < 0.25 and opts.get("plinth", true) else 0.0)
					var size := Vector3(l, ch - (rng.randf_range(0.0, 0.1) if last else 0.0), thick + proud)
					var xf: Transform3D = place.call(m, mid)
					stone(xf, size, key, 0.10 if last else 0.055, (-1.0 / bend if bend > 0.0 else 0.0))
					# what you would see through the joints: it reaches into them where another
					# stone follows and stays inside the stone where the wall ends
					var from := -l * 0.5 + (-0.03 if m - l * 0.5 > u + 0.01 and y + ch * 0.55 <= stands.call(m - l * 0.5 - 0.35) else 0.05)
					var to := l * 0.5 + (0.03 if x < cut.x - 0.02 and y + ch * 0.55 <= stands.call(x + 0.35) else -0.05)
					var under := -ch * 0.5 - 0.03
					var over := size.y * 0.5 - 0.05 if last else ch * 0.5 + 0.03
					tm.push(xf)
					tm.box(Vector3((from + to) * 0.5, (under + over) * 0.5, 0), Vector3(to - from, over - under, thick * 0.5), key, Vector3.ZERO, false, 11)
					tm.pop()
					if last:
						tops.append([xf * Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), size])
			u = maxf(u, cut.y)
		y += ch
		row += 1
	for h: Array in holes:
		if h[4]:
			arch(place, h[0], h[1], h[3], thick + 0.1, key, stands.call(h[0]))
	if opts.get("solid", true):
		_wall_shapes(length, place, thick, stands, holes, foot)


const ARCH_DEEP := 0.46


## A ring of wedge stones over an opening, the keystone standing proud. Those
## above `standing` have fallen.
func arch(place: Callable, u: float, half: float, spring: float, thick: float, key: String, standing := INF) -> void:
	var n := maxi(5, int(PI * (half + ARCH_DEEP * 0.5) / 0.42) | 1)
	for k in n:
		var a := PI * (k + 0.5) / n
		var mid := half + ARCH_DEEP * 0.5
		var y := spring + sin(a) * mid
		if y - 0.4 > standing:
			continue
		var keystone := k == n / 2
		var l := PI * mid / n
		var turn: Transform3D = (place.call(u, y) as Transform3D).translated_local(Vector3(cos(a) * mid, 0, 0)).rotated_local(Vector3.BACK, a - PI * 0.5)
		tm.push(turn)
		Stones.block(tm, Vector3(0, 0.05 if keystone else 0.0, 0), Vector3(l * 0.98, ARCH_DEEP + (0.12 if keystone else rng.randf_range(-0.02, 0.05)), thick + (0.1 if keystone else 0.0)), key, Vector3.ZERO, 3, 0.03, l * 0.98 * ARCH_DEEP / mid)
		tm.pop()


func _wall_shapes(length: float, place: Callable, thick: float, stands: Callable, holes: Array, foot: float) -> void:
	var marks := [0.0, length]
	var n := int(ceil(length / 1.5))
	for k in range(1, n):
		marks.append(length * k / n)
	for h: Array in holes:
		if float(h[1]) > 0.35:
			marks.append(clampf(float(h[0]) - float(h[1]), 0.0, length))
			marks.append(clampf(float(h[0]) + float(h[1]), 0.0, length))
	marks.sort()
	for k in marks.size() - 1:
		var l: float = marks[k + 1] - marks[k]
		if l < 0.05:
			continue
		var m: float = (marks[k + 1] + marks[k]) * 0.5
		var low := foot
		for h: Array in holes:
			if float(h[1]) > 0.35 and absf(m - float(h[0])) < float(h[1]) and float(h[2]) < 0.6:
				low = float(h[3]) + (float(h[1]) * 0.7 if h[4] else 0.0)
		var high: float = stands.call(m)
		if high - low < 0.25:
			continue
		var s := BoxShape3D.new()
		s.size = Vector3(l, high - low, thick)
		tm.add_shape(s, place.call(m, (low + high) * 0.5), "stone")


## How high a broken wall stands along its length: heights at even steps,
## joined, with bites out of them.
func broken(length: float, heights: Array, bite := 0.7) -> Callable:
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 100000
	n.frequency = 0.35
	var last := heights.size() - 1
	return func(u: float) -> float:
		var f := clampf(u / length, 0.0, 1.0) * last
		var i := mini(int(f), last - 1)
		return lerpf(heights[i], heights[i + 1], smoothstep(0.0, 1.0, f - i)) + n.get_noise_1d(u) * bite * 2.0


## Stones that came down, heaped where they fell: thick in the middle, a few
## rolled away. `high` is how deep the heap is.
func rubble(c: Vector3, span: float, count: int, high := 0.5, key := "") -> void:
	if key == "":
		key = Stones.cut_key(look[0])
	for k in count:
		var a := rng.randf() * TAU
		var r := span * pow(rng.randf(), 0.8) * (1.6 if k % 7 == 0 else 1.0)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		var s := rng.randf_range(0.28, 0.62) * (1.35 if rng.randf() < 0.2 else 1.0)
		var y := _g(x, z) + high * exp(-pow(r / span * 1.7, 2.0)) * rng.randf_range(0.3, 1.0) + s * 0.12
		var size := Vector3(s * rng.randf_range(1.1, 2.0), s * rng.randf_range(0.7, 1.0), s * rng.randf_range(0.9, 1.4))
		var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.3), a * 3.0, rng.randfn(0, 0.3)))
		tm.push(Transform3D(turn, Vector3(x, y, z)))
		Stones.block(tm, Vector3.ZERO, size, key, Vector3.ZERO, 2, 0.11)
		tm.pop()
		if s > 0.5:
			var sh := BoxShape3D.new()
			sh.size = size * 0.9
			tm.add_shape(sh, Transform3D(turn, Vector3(x, y, z)), "stone")
	if high > 0.45:
		for k in 5:      # the dust and small stuff they lie in
			var a := k * TAU / 5.0
			loose(_at(c.x + cos(a) * span * 0.35, c.z + sin(a) * span * 0.35, -0.15), Vector3(span * 0.4, high * 0.6, span * 0.36), 1)


## A stone nobody cut, in the region's own rock.
func loose(p: Vector3, s: Vector3, detail := 1, cut := BeyondRocks.Cut.SPLIT, solid := false) -> void:
	var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.12), rng.randf() * TAU, rng.randfn(0, 0.12)))
	BeyondRocks._stone(rocks, rng, detail, cut, Transform3D(turn * Basis.from_scale(s), p))
	if solid:
		var sh := SphereShape3D.new()
		sh.radius = minf(s.x, minf(s.y, s.z)) * 0.9
		tm.add_shape(sh, Transform3D(Basis(), p), "stone")


## Flat stones balanced one on another. Returns the height of the top.
func stack(p: Vector3, size: float, count: int) -> float:
	var y := -0.1
	for s in count:
		var w := size * lerpf(1.0, 0.24, pow(float(s) / count, 0.8)) * rng.randf_range(0.82, 1.18)
		var h := w * rng.randf_range(0.34, 0.55)
		var cut := BeyondRocks.Cut.WORN if s % 3 else BeyondRocks.Cut.SLAB
		if s > 0 and cut == BeyondRocks.Cut.SLAB:
			y -= h * 0.35      # thin ones lie closer
		var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.05), rng.randf() * TAU, rng.randfn(0, 0.05)))
		BeyondRocks._stone(rocks, rng, 2, cut,
			Transform3D(turn * Basis.from_scale(Vector3(w, h * 1.12, w * 0.85)), p + Vector3(rng.randfn(0, 0.05) * w, y + h * 0.8, rng.randfn(0, 0.05) * w)))
		y += h * (1.28 if cut == BeyondRocks.Cut.WORN else 0.8)
	var sh := CylinderShape3D.new()
	sh.radius = size * 0.85
	sh.height = maxf(y, 0.5)
	tm.add_shape(sh, Transform3D(Basis(), p + Vector3(0, y * 0.5, 0)), "stone")
	return y


## A tall rough stone set on end, leaning a little.
func menhir(p: Vector3, h: float, w: float, yaw: float, lean := Vector2.ZERO) -> void:
	var turn := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(lean.x, 0, lean.y))
	BeyondRocks._stone(rocks, rng, 3, BeyondRocks.Cut.SLAB if rng.randf() < 0.4 else BeyondRocks.Cut.SPLIT, Transform3D(turn * Basis.from_scale(Vector3(w, h * 0.62, w * 0.62)), p + Vector3(0, h * 0.42, 0)))
	var sh := BoxShape3D.new()
	sh.size = Vector3(w * 1.6, h, w)
	tm.add_shape(sh, Transform3D(turn, p + Vector3(0, h * 0.5, 0)), "stone")


## Snow, moss or sand lying on the tops of the broken walls.
func dust_tops(key: String, chance := 0.8) -> void:
	for t: Array in tops:
		if rng.randf() > chance:
			continue
		var s: Vector3 = t[1]
		tm.push(t[0])
		tm.blob(Vector3(rng.randf_range(-0.05, 0.05), -0.02, 0), Vector3(s.x * 0.56, rng.randf_range(0.08, 0.17), s.z * 0.55), key, 9, 4)
		tm.pop()


# --- Wood -----------------------------------------------------------------------

func _aim(d: Vector3, up := Vector3.UP) -> Basis:
	var y := d.normalized()
	if absf(y.dot(up)) > 0.97:
		up = Vector3.FORWARD
	var x := up.cross(y).normalized()
	return Basis(x, y, x.cross(y))


## A sawn end: growth rings round a pith that is never quite in the middle.
func _sawn(m: TownMesh, p: Vector3, out: Vector3, r: float, sides: int) -> void:
	var b := _aim(out)
	var pith := Vector2(rng.randfn(0, 0.1), rng.randfn(0, 0.1)) * r
	var c := p + b.y * 0.004
	for k in sides:
		var q0 := Vector2.from_angle(k * TAU / sides) * r
		var q1 := Vector2.from_angle((k + 1) * TAU / sides) * r
		m.tri(c + b.x * pith.x + b.z * pith.y, c + b.x * q0.x + b.z * q0.y, c + b.x * q1.x + b.z * q1.y, "log", [Vector2.ZERO, q0 - pith, q1 - pith], [b.y, b.y, b.y])


## A pole or beam as it grew: a little crooked, thinner at one end, sawn ends.
func pole(a: Vector3, b: Vector3, r0: float, r1 := -1.0, mat := "pole_grey", into: TownMesh = null, sides := 8, crook := 0.03) -> void:
	var m := into if into else tm
	r1 = r0 * 0.85 if r1 < 0.0 else r1
	var l := a.distance_to(b)
	var side := _aim(b - a)
	var off := (side.x * rng.randfn() + side.z * rng.randfn()) * l * crook * 0.5
	var pts := [a, a.lerp(b, 0.33) + off, a.lerp(b, 0.7) + off * 0.6, b]
	var rad := [r0 * rng.randf_range(0.98, 1.08), lerpf(r0, r1, 0.33) * rng.randf_range(0.94, 1.04), lerpf(r0, r1, 0.7) * rng.randf_range(0.96, 1.05), r1]
	m.tube(pts, rad, mat, sides)
	fine.note_pole(pts, rad)      # the ropes are drawn in there
	for e: Array in [[a, r0, -1.0], [b, r1, 1.0]]:
		_sawn(m, e[0], (b - a) * float(e[2]), float(e[1]), sides)


func pole_shape(a: Vector3, b: Vector3, r: float) -> void:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = a.distance_to(b)
	tm.add_shape(s, Transform3D(_aim(b - a), (a + b) * 0.5), "wood")


## A riven board from a to b: uneven in width, a little warped, its ends split.
## `face` is the way its broad side looks.
func board(a: Vector3, b: Vector3, w: float, thick: float, face: Vector3, mat := "boards_grey", into: TownMesh = null) -> void:
	var m := into if into else tm
	var d := (b - a).normalized()
	var x := d.cross(face).normalized()
	var z := x.cross(d).normalized()
	if z.dot(face) < 0.0:
		z = -z
	var l := a.distance_to(b)
	var cup := rng.randfn(0.0, 0.012) * minf(l, 3.0)
	var rings := []
	var shift := rng.randf_range(0.0, 300.0) + TownMesh.SOLID_WOOD
	for k in 4:
		var t := float(k) / 3.0
		var c := a.lerp(b, t) + z * cup * sin(t * PI) + x * rng.randfn(0.0, w * 0.03)
		var hw := w * 0.5 * rng.randf_range(0.9, 1.04)
		var slant := d * rng.randf_range(-0.35, 0.35) * w * (1.0 if k == 0 or k == 3 else 0.0)
		rings.append([c - x * hw - slant - z * thick * 0.5, c + x * hw + slant - z * thick * 0.5, c + x * hw * 0.97 + slant + z * thick * 0.5, c - x * hw * 0.97 - slant + z * thick * 0.5])
	var ns := [-z, x, z, -x]
	for k in 3:
		for e in 4:
			var f := (e + 1) % 4
			var q := [rings[k][e], rings[k][f], rings[k + 1][f], rings[k + 1][e]]
			var uv := []
			for p: Vector3 in q:
				uv.append(Vector2((p - a).dot(d) + shift, (p - a).dot(x) + (p - a).dot(z)))
			m.quad(q[0], q[1], q[2], q[3], mat, uv, [ns[e], ns[e], ns[e], ns[e]])
	m.quad(rings[0][0], rings[0][1], rings[0][2], rings[0][3], mat, [Vector2(shift, 0), Vector2(shift, w), Vector2(shift + thick, w), Vector2(shift + thick, 0)], [-d, -d, -d, -d])
	m.quad(rings[3][0], rings[3][1], rings[3][2], rings[3][3], mat, [Vector2(shift, 0), Vector2(shift, w), Vector2(shift + thick, w), Vector2(shift + thick, 0)], [d, d, d, d])


## A wall of upright boards along x, from `foot` to `top` (Callable of x, or a
## number), gaps between some, a few missing. holes: Rect2 in x and y.
func boarding(x0: float, x1: float, foot: float, top: Variant, z: float, mat := "boards_grey", holes := [], lost := 0.04) -> void:
	var x := x0
	while x < x1 - 0.06:
		var w := minf(rng.randf_range(0.19, 0.32), x1 - x)
		var c := x + w * 0.5
		x += w + rng.randf_range(0.004, 0.018)
		if rng.randf() < lost:
			continue
		var hi: float = (top as Callable).call(c) if top is Callable else float(top)
		var spans := [Vector2(foot + rng.randf_range(-0.04, 0.06), hi)]
		for h: Rect2 in holes:
			if c > h.position.x and c < h.end.x:
				var rest := []
				for s: Vector2 in spans:
					rest.append(Vector2(s.x, minf(s.y, h.position.y)))
					rest.append(Vector2(maxf(s.x, h.end.y), s.y))
				spans = rest
		for s: Vector2 in spans:
			if s.y - s.x > 0.12:
				board(Vector3(c, s.x, z + rng.randf_range(-0.012, 0.012)), Vector3(c + rng.randfn(0, 0.012), s.y, z), w, 0.045, Vector3(0, 0, signf(z) if z != 0.0 else 1.0), mat)


## A pitched roof laid in courses from the eaves up, ridge along x. Every slate
## or shake is its own piece; thatch lies in deep shaggy layers instead.
## gone: Callable(x, s) -> bool, where it has fallen in.
func roof(w: float, d: float, eave: float, rise: float, over: float, mat: String, gone := Callable(), sag := 0.18) -> void:
	var thatch := mat == "thatch" or mat == "straw"
	var hw := w * 0.5 + over
	var hd := d * 0.5 + over
	var slope := sqrt(hd * hd + rise * rise)
	var rows := maxi(3, int(slope / (0.62 if thatch else 0.42)))
	var wide := 0.34 if thatch else 0.40
	var n := int(ceil(hw * 2.0 / wide))
	var drop := rise * over / (d * 0.5)
	var n0 := FastNoiseLite.new()
	n0.seed = rng.randi() % 10000
	n0.frequency = 0.5
	var spot := func(x: float, s: float, side: float, lift: float) -> Vector3:
		var tx := x / hw
		var y := lerpf(eave - drop, eave + rise, s * 0.75 + s * s * 0.25) - sag * (1.0 - tx * tx) * s + absf(tx * tx * tx) * 0.14 * (1.0 - s)
		y += 0.05 * n0.get_noise_2d(x, s * 5.0 + side * 40.0)
		var norm := Vector3(0, hd, side * rise).normalized()
		return Vector3(x, y, side * hd * (1.0 - s)) + norm * lift
	for side: float in [-1.0, 1.0]:
		var norm := Vector3(0, hd, side * rise).normalized()
		for j in rows:
			var s0 := float(j) / rows
			var s1 := minf(float(j + 1) / rows + 0.5 / rows, 1.0)
			var edge := []
			for i in n + 1:
				edge.append([rng.randf_range(-0.10, 0.07) if thatch else 0.0, rng.randf_range(0.16, 0.24) if thatch else 0.0])
			var shift := (j % 2) * wide * 0.5
			for i in n:
				var x0 := -hw + i * wide - (0.0 if thatch else shift)
				var x1 := x0 + wide - (0.0 if thatch else rng.randf_range(0.006, 0.02))
				x0 = clampf(x0, -hw, hw)
				x1 = clampf(x1, -hw, hw)
				if x1 - x0 < 0.05:
					continue
				if gone.is_valid() and gone.call((x0 + x1) * 0.5, side * (1.0 - (s0 + s1) * 0.5)):
					continue
				if not thatch and rng.randf() < 0.012:
					continue
				var la := 0.07 + rng.randf_range(-0.012, 0.022)
				var lb := la + rng.randf_range(-0.012, 0.012)
				var ja := rng.randfn(0.0, 0.035) / slope
				var jb := ja + rng.randfn(0.0, 0.012) / slope
				if thatch:
					la = edge[i][1]
					lb = edge[i + 1][1]
					ja = float(edge[i][0]) / slope
					jb = float(edge[i + 1][0]) / slope
				var a: Vector3 = spot.call(x0, s0 + ja, side, la)
				var b: Vector3 = spot.call(x1, s0 + jb, side, lb)
				var c: Vector3 = spot.call(x1, s1, side, 0.03)
				var e: Vector3 = spot.call(x0, s1, side, 0.03)
				var turn := (norm + Vector3(rng.randfn(0, 0.05), 0, 0)).normalized()
				var v0 := s0 * slope + j * 0.37
				tm.quad(a, b, c, e, mat, [Vector2(x0 * side, v0), Vector2(x1 * side, v0), Vector2(x1 * side, s1 * slope + j * 0.37), Vector2(x0 * side, s1 * slope + j * 0.37)], [turn, turn, turn, turn])
				var deep := norm * (la + 0.05 if j == 0 else la * 0.8)
				var out := Vector3(0, -0.35, side).normalized()
				tm.quad(a, b, b - deep, a - deep, mat, [Vector2(x0, 0.02), Vector2(x1, 0.02), Vector2(x1, 0.10), Vector2(x0, 0.10)], [out, out, out, out])
				# the gable end shows how thick it is
				for tip: Array in [[x0 <= -hw + 0.001, x0, a, e, Vector3.LEFT], [x1 >= hw - 0.001, x1, b, c, Vector3.RIGHT]]:
					if tip[0]:
						tm.quad(tip[2], tip[3], spot.call(tip[1], s1, side, -0.03), spot.call(tip[1], s0, side, -0.03), mat, [Vector2(0, v0), Vector2(0.1, v0), Vector2(0.1, v0 + 0.1), Vector2(0, v0 + 0.1)], [tip[4], tip[4], tip[4], tip[4]])
		# the underside, and the rafters that carry it
		var under := 0.0
		for k in 6:
			var x0 := -hw + hw * k / 3.0
			var x1 := x0 + hw / 3.0
			if gone.is_valid() and (gone.call((x0 + x1) * 0.5, side * 0.5) or gone.call((x0 + x1) * 0.5, side * 0.2)):
				continue
			for q in 3:
				tm.quad(spot.call(x0, q / 3.0, side, -0.03), spot.call(x1, q / 3.0, side, -0.03), spot.call(x1, (q + 1) / 3.0, side, -0.03), spot.call(x0, (q + 1) / 3.0, side, -0.03), "wood_dark", [], [-norm, -norm, -norm, -norm])
				# the same boards from above, where a shingle is gone
				tm.quad(spot.call(x0, q / 3.0, side, -0.01), spot.call(x1, q / 3.0, side, -0.01), spot.call(x1, (q + 1) / 3.0, side, -0.01), spot.call(x0, (q + 1) / 3.0, side, -0.01), "wood_dark", [], [norm, norm, norm, norm])
		for k in maxi(3, int(w / 1.3)) + 1:
			var x := lerpf(-hw + 0.12, hw - 0.12, float(k) / maxi(3, int(w / 1.3)))
			pole(spot.call(x, 0.02, side, -0.13), spot.call(x, 1.0, side, -0.13), 0.075, 0.06, "pole_grey", null, 6, 0.012)
		var hull := ConvexPolygonShape3D.new()
		hull.points = PackedVector3Array([spot.call(-hw, 0.0, side, 0.1), spot.call(hw, 0.0, side, 0.1), spot.call(-hw, 1.0, side, 0.1), spot.call(hw, 1.0, side, 0.1),
			spot.call(-hw, 0.0, side, -0.1), spot.call(hw, 0.0, side, -0.1), spot.call(-hw, 1.0, side, -0.1), spot.call(hw, 1.0, side, -0.1)])
		if not gone.is_valid():
			tm.add_shape(hull, Transform3D.IDENTITY, "wood")
	# the ridge
	var pts := []
	var rad := []
	for k in 9:
		var x := lerpf(-hw - 0.05, hw + 0.05, k / 8.0)
		var p: Vector3 = spot.call(x, 1.0, 1.0, 0.0)
		pts.append(Vector3(x, p.y + (0.10 if thatch else 0.05), 0))
		rad.append((0.24 if thatch else 0.1) * rng.randf_range(0.92, 1.08))
	if not gone.is_valid():
		tm.tube(pts, rad, mat if thatch else "timber_old", 8)
		if thatch:      # hazel rods pinned over it
			for sx: float in [-0.6, 0.6]:
				tm.tube(pts.map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0.12, sx * 0.3)), rad.map(func(_r: float) -> float: return 0.022), "pole_grey", 4)


## The height of roof()'s underside at (x, z): for gable boards.
static func under_roof(z: float, d: float, eave: float, rise: float, over: float) -> float:
	var hd := d * 0.5 + over
	var s := 1.0 - absf(z) / hd
	return lerpf(eave - rise * over / (d * 0.5), eave + rise, s * 0.75 + s * s * 0.25) - 0.12


## Rope lashed round where two poles meet, tight on the pole that runs along axis.
func lashing(p: Vector3, axis: Vector3, r: float) -> void:
	var on := fine.on_pole(p, axis)
	if not on.is_empty():
		p = on[0]
		axis = on[1]
		r = minf(r, float(on[2]) + 0.012)
	fine.push(Transform3D(_aim(axis), p))
	for k in 4:
		var pts := []
		for i in 7:
			var a := i * TAU / 6.0
			pts.append(Vector3(cos(a) * r, (k - 1.5) * 0.035 + sin(a * 0.5) * 0.02, sin(a) * r))
		fine.tube(pts, [0.017, 0.017, 0.017, 0.017, 0.017, 0.017, 0.017], "rope", 4)
	fine.pop()


## A ladder of round rungs from the ground at a to b.
func ladder(a: Vector3, b: Vector3, w := 0.55) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * w * 0.5
	for s: float in [-1.0, 1.0]:
		pole(a + side * s, b + side * s * 0.85, 0.05, 0.04, "pole_grey", null, 6, 0.01)
	var n := int(a.distance_to(b) / 0.36)
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		pole(p - side * 1.12, p + side * 1.12, 0.028, 0.026, "pole_grey", fine, 5, 0.02)
	var s := BoxShape3D.new()
	s.size = Vector3(w + 0.3, a.distance_to(b), 0.14)
	var y := (b - a).normalized()
	var x := side.normalized()
	tm.add_shape(s, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), "wood")


## Split-rail fence along the ground; `lost` of its rails are down.
func fence(points: Array, lost := 0.18) -> void:
	for k in points.size():
		var p := _at(points[k].x, points[k].z)
		var lean := Vector3(rng.randfn(0, 0.07), 0, rng.randfn(0, 0.07))
		pole(p - Vector3(0, 0.35, 0), p + Vector3(0, rng.randf_range(1.15, 1.4), 0) + lean, 0.1, 0.075, "pole_grey", null, 6)
		if k == points.size() - 1:
			break
		var q := _at(points[k + 1].x, points[k + 1].z)
		var out := (q - p).cross(Vector3.UP).normalized() * 0.09
		for hy: float in [0.45, 0.95]:
			if rng.randf() < lost:
				if rng.randf() < 0.6:
					pole(p + Vector3(0, hy * 0.8, 0) + out, q.lerp(p, 0.15) + out * 3.0 + Vector3(0, 0.07, 0), 0.055, 0.045, "pole_grey", null, 5)
				continue
			pole(p + Vector3(0, hy + rng.randfn(0, 0.04), 0) + out - (q - p).normalized() * 0.2, q + Vector3(0, hy + rng.randfn(0, 0.04), 0) + out + (q - p).normalized() * 0.2, 0.06, 0.05, "pole_grey", null, 6)
		var s := BoxShape3D.new()
		var d := q - p
		s.size = Vector3(0.2, 1.2, d.length())
		tm.add_shape(s, Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (p + q) * 0.5 + Vector3(0, 0.55, 0)), "wood")


# --- Cloth, fire, odds and ends ---------------------------------------------------

## Cloth hung from a to b, `drop` long, blown to one side and torn at the foot.
func rag(a: Vector3, b: Vector3, drop: float, mat: String, blow := 0.3, into: TownMesh = null) -> void:
	var m := into if into else tm
	const NX := 6
	const NY := 7
	var side := (b - a).cross(Vector3.UP).normalized()
	var ph := rng.randf() * TAU
	var hem := []
	for i in NX + 1:
		hem.append(rng.randf_range(0.72, 1.0) if i % 2 else rng.randf_range(0.9, 1.06))
	var p := func(i: int, j: int) -> Vector3:
		var t := float(j) / NY
		var q := a.lerp(b, float(i) / NX) + Vector3.DOWN * drop * t * lerpf(1.0, hem[i], t)
		return q + side * (blow * t * t * drop + 0.07 * sin(ph + i * 1.7 + t * 4.0) * (0.3 + t)) + Vector3.DOWN * 0.05 * sin(PI * i / NX) * (1.0 - t)
	for i in NX:
		for j in NY:
			var q := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
			var uv := [Vector2(float(i) / NX, float(j) / NY), Vector2(float(i + 1) / NX, float(j) / NY), Vector2(float(i + 1) / NX, float(j + 1) / NY), Vector2(float(i) / NX, float(j + 1) / NY)]
			m.quad(q[0], q[1], q[2], q[3], mat, uv, [n, n, n, n])
			m.quad(q[0], q[1], q[2], q[3], mat, uv, [-n, -n, -n, -n])


## A fire ring that has been used: blackened stones, charred logs, a flame.
func campfire(p: Vector3, lit := true) -> void:
	for k in 10:
		var a := TAU * k / 10.0 + rng.randfn(0, 0.08)
		var s := rng.randf_range(0.17, 0.28)
		loose(p + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.78, 0.9) + Vector3(0, s * 0.35, 0), Vector3(s, s * 0.8, s), 1, BeyondRocks.Cut.WORN)
	tm.blob(p + Vector3(0, 0.02, 0), Vector3(0.72, 0.09, 0.72), "coal", 12, 4)
	for k in 6:
		var a := TAU * k / 6.0 + rng.randfn(0, 0.2)
		pole(p + Vector3(cos(a), 0.08, sin(a)) * 0.68, p + Vector3(cos(a + 0.5) * 0.12, 0.42 if lit else 0.2, sin(a + 0.5) * 0.12), 0.07, 0.05, "coal" if k % 2 else "pole_grey", null, 7, 0.06)
	if lit:
		tm.flame(p + Vector3(0, 0.12, 0), 1.3, 1.45)
		lights.append([p + Vector3(0, 1.2, 0), Color(1.0, 0.62, 0.3), 9.0, 2.2])


## A stretch of trunk to sit on, bark on, ends sawn.
func log_seat(p: Vector3, yaw: float, l := 1.8, r := 0.27) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw)) * l * 0.5
	var a := p - d
	var b := p + d
	trunk(Vector3(a.x, _g(a.x, a.z) + r * 0.8, a.z), Vector3(b.x, _g(b.x, b.z) + r * 0.8, b.z), r)
	pole_shape(a + Vector3(0, r * 0.8, 0), b + Vector3(0, r * 0.8, 0), r)


## A felled trunk with its bark, lumps where the boughs were.
func trunk(a: Vector3, b: Vector3, r: float, taper := 0.9, into: TownMesh = null) -> void:
	var m := into if into else tm
	var pts := []
	var rad := []
	var turn := _aim(b - a)
	var off := (turn.x * rng.randfn() + turn.z * rng.randfn()) * a.distance_to(b) * 0.012
	for k in 6:
		var t := k / 5.0
		pts.append(a.lerp(b, t) + off * sin(t * PI))
		rad.append(r * lerpf(1.0, taper, t) * rng.randf_range(0.95, 1.05))
	m.tube(pts, rad, "great_bark", 12)
	for e: Array in [[a, rad[0], -1.0], [b, rad[5], 1.0]]:
		_sawn(m, e[0], (b - a) * float(e[2]), float(e[1]), 12)


func lantern_on(p: Vector3, reach: Vector3, h: float, glow := "lantern", colour := Color(1.0, 0.7, 0.4)) -> void:
	var top := p + Vector3(rng.randfn(0, 0.05), h, rng.randfn(0, 0.05))
	pole(p - Vector3(0, 0.4, 0), top, 0.085, 0.06)
	pole(top + Vector3(0, -0.25, 0) - reach * 0.15, top + reach + Vector3(0, -0.12, 0), 0.05, 0.04, "pole_grey", null, 6)
	lashing(top + Vector3(0, -0.24, 0), Vector3.UP, 0.085)
	var hang := top + reach * 0.92 + Vector3(0, -0.16, 0)
	fine.tube([hang + Vector3(0, 0.02, 0), hang + Vector3(0, -0.22, 0)], [0.012, 0.012], "iron", 4)
	TownFurniture.lantern(tm, hang + Vector3(0, -0.2, 0), glow, 1.15)
	lights.append([hang + Vector3(0, -0.5, 0), colour, 8.0, 1.5])
	pole_shape(p, top, 0.12)


## Weeds and tufts at the foot of things.
func weeds(c: Vector3, span: float, count: int, kinds := ["bush", "spikes"]) -> void:
	for k in count:
		var a := rng.randf() * TAU
		var r := span * rng.randf_range(0.7, 1.15)
		tm.herb(kinds[rng.randi() % kinds.size()], _at(c.x + cos(a) * r, c.z + sin(a) * r, -0.03), rng.randf_range(0.7, 1.3), rng.randf() * TAU, TownMesh.Herbs.petal(rng))


# --- Nodes ------------------------------------------------------------------------

func finish(root: Node3D) -> void:
	await BeyondMats.commit_paced(tm, root, "Mesh")
	if not is_instance_valid(root):
		return   # the land was left while still being built
	if root.has_node("Mesh"):
		(root.get_node("Mesh") as GeometryInstance3D).visibility_range_end = FAR_RANGE
		if root.has_node("Mesh/Shadow"):
			(root.get_node("Mesh/Shadow") as GeometryInstance3D).visibility_range_end = FAR_RANGE
	var f := await fine.commit_paced(root, "Fine", false)       # all the small goods in one draw, made on a worker
	if not is_instance_valid(root):
		return   # the land was left while still being built
	if f:
		f.visibility_range_end = FINE_RANGE
		for i in f.mesh.get_surface_count():
			var key: String = (f.mesh as ArrayMesh).surface_get_name(i)
			if BeyondMats.has_own(key):
				f.mesh.surface_set_material(i, BeyondMats.get_mat(key))
	await Pace.rest("place: small goods")
	if not is_instance_valid(root):
		return   # the land was left while still being built
	if rocks.verts.size() > 0:
		var m: Array = []
		await Pace.on_worker(func() -> void: m.append(rocks.commit(null, true)), "place: rocks")
		if not is_instance_valid(root):
			return   # the land was left while still being built
		var mi := MeshInstance3D.new()
		mi.name = "Rocks"
		mi.mesh = m[0]
		mi.material_override = BeyondRocks.material("boulder_bare")
		mi.visibility_range_end = FAR_RANGE
		root.add_child(mi)
	for c: Array in crystals:
		CrystalCluster.place(root, c[0], c[1], c[2], c[3], 0.6, 0.7)
	for l: Array in lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.light_energy = l[3]
		light.omni_range = l[2]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 30.0
		root.add_child(light)
	await Pace.rest("place: nodes")
