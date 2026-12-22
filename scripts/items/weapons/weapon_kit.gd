extends RefCounted
## The smithy: modelling tools for the hand-designed weapon models. Each
## family file (blades.gd, hafted.gd, ...) extends this and has one method per
## weapon id that shapes it and returns its length. WeaponBuilder calls them.
##
## Space follows WeaponBuilder: grip at the origin, blade along +Y, cutting
## edge toward +X, flats facing +-Z. Sizes are metres.
##
## Material keys are ItemMaterials keys. "steel#blade" is plain steel kept
## apart so it can carry its own ornament (see orn). "plain:<key>" is that
## colour without grain or wrap marks (ribbons, painted things).
##
## Numbers that change along a length are "keys": one float, or
## [[t, value], ...] with t from 0 to 1, eased smoothly between.

const M := preload("res://scripts/items/item_meshes.gd")

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const HI := Color(1, 1, 1)
const MID := Color(0.8, 0.8, 0.8)
const LOW := Color(0.58, 0.58, 0.6)
const DEEP := Color(0.36, 0.36, 0.38)

var bufs: Dictionary = {}          # material key -> ItemMeshes.Buf
var xf := Transform3D.IDENTITY
var marks: Dictionary = {}         # marker name -> Transform3D
var rune_spot: Dictionary = {}     # where rarity and upgrades put their runes
var params: Dictionary = {}        # material key -> shader parameters
var grain := Vector3.UP
var _stack: Array[Transform3D] = []


# --- placing ---------------------------------------------------------------

func b(key: String) -> ItemMeshes.Buf:
	if not bufs.has(key):
		bufs[key] = M.Buf.new()
	bufs[key].xf = xf
	return bufs[key]


## Runs `f` with everything it makes moved by `pos` and turned by `basis`.
func at(pos: Vector3, basis: Basis, f: Callable) -> void:
	_stack.append(xf)
	xf = xf * Transform3D(basis, pos)
	f.call()
	xf = _stack.pop_back()


## Runs `f` twice, the second time mirrored: both flats, or both edges.
func both_z(f: Callable) -> void:
	at(Vector3.ZERO, Basis(), f)
	at(Vector3.ZERO, Basis(X, Y, -Z), f)


func both_x(f: Callable) -> void:
	at(Vector3.ZERO, Basis(), f)
	at(Vector3.ZERO, Basis(-X, Y, Z), f)


## A basis whose +Y points along dir.
static func along(dir: Vector3, turn := 0.0) -> Basis:
	var d := dir.normalized()
	var q := Basis(X, PI) if d.dot(Y) < -0.9999 else Basis(Quaternion(Y, d))
	return q * Basis(Y, turn)


func mark(marker: String, pos: Vector3) -> void:
	marks[marker] = xf * Transform3D(Basis(), pos)


## Runes on a flat strip (half_w across X) or wrapped round a haft.
func runes(key: String, u0: float, u1: float, half_w: float, cell := 0.03, wrap := false, side := X) -> void:
	rune_spot = {"key": key, "u0": u0, "u1": u1, "half_w": half_w, "cell": cell, "wrap": wrap, "side": side}


const ORN := {"scroll": 1, "knot": 2, "scales": 3, "hammer": 4, "cracks": 5, "stars": 6}

## Surface ornament for one material key. o: scale, u0, u1, half_w, x, wrap,
## color, fill (inlay), dark (engraving), energy (glow).
func orn(key: String, kind: String, o := {}) -> void:
	var p: Dictionary = params.get(key, {})
	p["orn_kind"] = ORN[kind]
	for k in o:
		p["orn_" + str(k)] = o[k]
	params[key] = p


static func glow_col(g: String) -> Color:
	return ItemMaterials.GLOWS[g]


# --- numbers and lines -------------------------------------------------------

static func kf(keys: Variant, t: float) -> float:
	if keys is float or keys is int:
		return float(keys)
	var a: Array = keys
	var n := a.size()
	if t <= float(a[0][0]):
		return float(a[0][1])
	if t >= float(a[n - 1][0]):
		return float(a[n - 1][1])
	var i := 0
	while i < n - 2 and t > float(a[i + 1][0]):
		i += 1
	var h := float(a[i + 1][0]) - float(a[i][0])
	if h <= 1e-6:
		return float(a[i + 1][1])
	var s := (float(a[i + 1][1]) - float(a[i][1])) / h
	var m0 := s
	var m1 := s
	if i > 0:
		var sp := (float(a[i][1]) - float(a[i - 1][1])) / maxf(float(a[i][0]) - float(a[i - 1][0]), 1e-6)
		m0 = 0.0 if sp * s <= 0.0 else 2.0 * sp * s / (sp + s)
	if i < n - 2:
		var sn := (float(a[i + 2][1]) - float(a[i + 1][1])) / maxf(float(a[i + 2][0]) - float(a[i + 1][0]), 1e-6)
		m1 = 0.0 if sn * s <= 0.0 else 2.0 * sn * s / (sn + s)
	var u := (t - float(a[i][0])) / h
	var u2 := u * u
	var u3 := u2 * u
	return float(a[i][1]) * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * h * (u3 - 2.0 * u2 + u) \
		+ float(a[i + 1][1]) * (-2.0 * u3 + 3.0 * u2) + m1 * h * (u3 - u2)


## A closed outline through the points. Vector2 points are smooth, Vector3
## points (x, y, 1) are sharp corners; two corners in a row join straight.
static func shape(pts: Array, steps := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0 := _p2(pts[(i - 1 + n) % n])
		var p1 := _p2(pts[i])
		var p2 := _p2(pts[(i + 1) % n])
		var p3 := _p2(pts[(i + 2) % n])
		var c1: bool = pts[i] is Vector3
		var c2: bool = pts[(i + 1) % n] is Vector3
		out.append(p1)
		if c1 and c2:
			continue
		var m1 := (p2 - p0) * 0.5 if not c1 else (p2 - p1)
		var m2 := (p3 - p1) * 0.5 if not c2 else (p2 - p1)
		for k in range(1, steps):
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			out.append(p1 * (2.0 * t3 - 3.0 * t2 + 1.0) + m1 * (t3 - 2.0 * t2 + t) + p2 * (-2.0 * t3 + 3.0 * t2) + m2 * (t3 - t2))
	return out


static func _p2(p: Variant) -> Vector2:
	return Vector2(p.x, p.y)


static func circle(c: Vector2, r: float, n := 12, sy := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2(cos(TAU * i / n) * r, sin(TAU * i / n) * r * sy))
	return out


## A smooth line through 3D points.
static func line(pts: Array, steps := 5) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := pts.size()
	for i in n - 1:
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p0: Vector3 = pts[i - 1] if i > 0 else p1 * 2.0 - p2
		var p3: Vector3 = pts[i + 2] if i < n - 2 else p2 * 2.0 - p1
		for k in steps:
			var t := float(k) / steps
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[n - 1])
	return out


# --- blades --------------------------------------------------------------------

## A blade from y up over L. o:
##   r, l      half width toward +X and -X (keys; l defaults to r)
##   cx        sideways drift of the centre line (keys)
##   er, el    Callable(t) added to an edge: waves, teeth, nicks
##   ht        half thickness (keys)
##   bev       share of the half width that is honed bevel
##   bz, cz    height at the bevel line and beside the middle, share of ht
##   fw, fd    middle groove: half width (share) and depth (share, < 0 = ridge)
##   spine     thickness of the -X edge (share of ht): > 0 = single edged
##   ke, kf    other material for the honed bevels, for the groove floor
##   n         rows
func blade(key: String, o: Dictionary) -> void:
	var y0: float = o.get("y", 0.0)
	var L: float = o.L
	var n: int = o.get("n", 26)
	var ts: Array[float] = []
	for i in n + 1:
		ts.append(float(i) / n)
	ts.append_array([1.0 - 0.45 / n, 1.0 - 0.2 / n])
	for w in ["r", "l", "fw", "fd"]:
		if o.get(w) is Array:
			for e in o[w]:
				ts.append(float(e[0]))
	ts.sort()
	var spine := float(o.get("spine", 0.0))
	var rows := []
	var last := -1.0
	for t in ts:
		if t - last < 0.0015:
			continue
		last = t
		var c := kf(o.get("cx", 0.0), t)
		var r := kf(o.r, t)
		var l := kf(o.get("l", o.r), t)
		if o.has("er"):
			r += float(o.er.call(t))
		if o.has("el"):
			l += float(o.el.call(t))
		r = maxf(r, 0.0006 - l)
		var h := kf(o.get("ht", 0.005), t) * clampf((r + l) / 0.012, 0.12, 1.0)
		var bev := kf(o.get("bev", 0.34), t)
		var bz := float(o.get("bz", 0.55))
		var cz := float(o.get("cz", 0.95))
		var fw := kf(o.get("fw", 0.05), t)
		var fd := kf(o.get("fd", 0.0), t)
		var lb := bev if spine <= 0.0 else 0.12
		var lz := bz if spine <= 0.0 else cz
		var y := y0 + t * L
		rows.append([
			Vector3(c - l, y, spine * h if spine > 0.0 else 0.0), Vector3(c - l * (1.0 - lb), y, h * lz),
			Vector3(c - l * fw, y, h * cz), Vector3(c - l * fw * 0.6, y, h * (cz - fd)),
			Vector3(c + r * fw * 0.6, y, h * (cz - fd)), Vector3(c + r * fw, y, h * cz),
			Vector3(c + r * (1.0 - bev), y, h * bz), Vector3(c + r, y, 0.0)])
	var ke := str(o.get("ke", key))
	var kfl := str(o.get("kf", key))
	var tones := [HI if spine <= 0.0 else MID, MID, LOW, LOW, LOW, MID, HI]
	var keys := [ke if spine <= 0.0 else key, key, key, kfl, key, key, ke]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var d: Array = rows[i + 1]
		for j in 7:
			var out := Vector3(-0.8 if j == 0 else (0.8 if j == 6 else 0.0), 0, 1)
			var bb := b(keys[j])
			for s: float in [1.0, -1.0]:
				var m := Vector3(1, 1, s)
				bb.quad(a[j] * m, a[j + 1] * m, d[j + 1] * m, d[j] * m, out * m, tones[j])
		if spine > 0.0:
			var m := Vector3(1, 1, -1)
			b(key).quad(a[0], a[0] * m, d[0] * m, d[0], -X, LOW)
	for e: int in [0, rows.size() - 1]:
		var row: Array = rows[e]
		if row[7].x - row[0].x < 0.003:
			continue
		var mid := Vector3((row[0].x + row[7].x) * 0.5, row[0].y, 0)
		for j in 7:
			for s: float in [1.0, -1.0]:
				b(key).tri(mid, row[j] * Vector3(1, 1, s), row[j + 1] * Vector3(1, 1, s), -Y if e == 0 else Y, LOW, LOW, LOW)


# --- plates --------------------------------------------------------------------

## A bevelled plate from an XY outline, half_thick thick. o:
##   bev       width of the bevel round the rim (0 = square cut)
##   e         half thickness at the rim (default 0.45 of the plate)
##   hone      Vector2 direction that is honed: hw wide, sharp
##   thin      [x0, x1, half thick at x1]: the plate thins from |x| x0 to x1
##   holes     outlines cut through it
##   ke, kh    other material for the bevel, for the hole walls
##   col       tone of the face
func plate(key: String, outline: PackedVector2Array, ht: float, o := {}) -> void:
	var bev := float(o.get("bev", 0.0))
	var e := float(o.get("e", ht * 0.45 if bev > 0.0 else ht))
	var loops: Array = [_oriented(outline, true)]
	for h in o.get("holes", []):
		loops.append(_oriented(h, false))
	var thin: Array = o.get("thin", [])
	var height := func(p: Vector2, full: float) -> float:
		if thin.is_empty():
			return full
		return lerpf(full, float(thin[2]) * full / ht, clampf((absf(p.x) - float(thin[0])) / (float(thin[1]) - float(thin[0])), 0.0, 1.0))
	var hone: Vector2 = o.get("hone", Vector2.ZERO)
	var inner: Array = []
	var ke := str(o.get("ke", key))
	var face: Color = o.get("col", MID)
	# A bevel too wide for a narrow neck would cross itself: narrow it to fit.
	if bev > 0.0 or hone != Vector2.ZERO:
		var fit := false
		for k in 5:
			var test: Array = []
			for li in loops.size():
				test.append(_inset(loops[li], bev, float(o.get("hw", 0.02)), hone if li == 0 else Vector2.ZERO))
			fit = Geometry2D.is_polygon_clockwise(test[0]) == Geometry2D.is_polygon_clockwise(loops[0]) \
				and not Geometry2D.triangulate_polygon(_bridge(test)).is_empty()
			if fit:
				break
			bev *= 0.6
			o = o.merged({"hw": float(o.get("hw", 0.02)) * 0.75}, true)
		if not fit:
			push_warning("weapon plate: outline crosses itself after the bevel")
	for li in loops.size():
		var lp: PackedVector2Array = loops[li]
		var ins := PackedVector2Array()
		var rim := PackedFloat32Array()
		var n := lp.size()
		for i in n:
			var d1 := (lp[i] - lp[(i - 1 + n) % n]).normalized()
			var d2 := (lp[(i + 1) % n] - lp[i]).normalized()
			var n1 := Vector2(d1.y, -d1.x)
			var n2 := Vector2(d2.y, -d2.x)
			var mit := (n1 + n2) / maxf(1.0 + n1.dot(n2), 0.35)
			var w := bev
			var ee: float = height.call(lp[i], e)
			if hone != Vector2.ZERO and li == 0:
				var k := smoothstep(0.25, 0.75, (n1 + n2).normalized().dot(hone.normalized()))
				w = lerpf(bev, float(o.get("hw", 0.02)), k)
				ee = lerpf(ee, 0.0004, k)
			ins.append(lp[i] - mit * w)
			rim.append(ee)
		inner.append(ins if bev > 0.0 or hone != Vector2.ZERO else lp)
		for i in n:
			var j := (i + 1) % n
			var nd := (lp[j] - lp[i]).normalized()
			var nn := Vector3(nd.y, -nd.x, 0)
			var wall := str(o.get("kh", ke)) if li > 0 else ke
			var a := Vector3(lp[i].x, lp[i].y, rim[i])
			var c := Vector3(lp[j].x, lp[j].y, rim[j])
			var flip := Vector3(1, 1, -1)
			if maxf(rim[i], rim[j]) > 0.0006:
				b(wall).quad(a, c, c * flip, a * flip, nn, MID if li == 0 else LOW)
			if inner[li] != lp:
				var ia: Vector2 = ins[i]
				var ic: Vector2 = ins[j]
				var a2 := Vector3(ia.x, ia.y, height.call(ia, ht))
				var c2 := Vector3(ic.x, ic.y, height.call(ic, ht))
				for s: float in [1.0, -1.0]:
					var m := Vector3(1, 1, s)
					b(ke).quad(a * m, c * m, c2 * m, a2 * m, nn * 0.5 + Vector3(0, 0, s), HI)
	var poly := _bridge(inner)
	var tris := Geometry2D.triangulate_polygon(poly)
	for k in range(0, tris.size(), 3):
		for s: float in [1.0, -1.0]:
			var v := []
			for q in 3:
				var p := poly[tris[k + q]]
				v.append(Vector3(p.x, p.y, float(height.call(p, ht)) * s))
			b(key).tri(v[0], v[1], v[2], Vector3(0, 0, s), face, face, face)


static func _inset(lp: PackedVector2Array, bev: float, hw: float, hone: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := lp.size()
	for i in n:
		var d1 := (lp[i] - lp[(i - 1 + n) % n]).normalized()
		var d2 := (lp[(i + 1) % n] - lp[i]).normalized()
		var n1 := Vector2(d1.y, -d1.x)
		var n2 := Vector2(d2.y, -d2.x)
		var w := bev
		if hone != Vector2.ZERO:
			w = lerpf(bev, hw, smoothstep(0.25, 0.75, (n1 + n2).normalized().dot(hone.normalized())))
		out.append(lp[i] - (n1 + n2) / maxf(1.0 + n1.dot(n2), 0.35) * w)
	return out


static func _oriented(p: PackedVector2Array, ccw: bool) -> PackedVector2Array:
	var q := p.duplicate()
	if Geometry2D.is_polygon_clockwise(q) == ccw:
		q.reverse()
	return q


## Joins holes to the outline with a cut each, so it can be triangulated.
static func _bridge(loops: Array) -> PackedVector2Array:
	var poly: PackedVector2Array = loops[0]
	var used: Array[Vector2] = []   # two cuts from one corner confuse the triangulator
	for h in range(1, loops.size()):
		var hole: PackedVector2Array = loops[h]
		var best := INF
		var bi := 0
		var bj := 0
		for i in poly.size():
			for j in hole.size():
				var d := poly[i].distance_squared_to(hole[j])
				if d >= best or poly[i] in used:
					continue
				var clear := true
				for lp: PackedVector2Array in [poly, hole]:
					for q in lp.size():
						var u := lp[q]
						var w := lp[(q + 1) % lp.size()]
						if u == poly[i] or w == poly[i] or u == hole[j] or w == hole[j]:
							continue
						if Geometry2D.segment_intersects_segment(poly[i], hole[j], u, w) != null:
							clear = false
							break
				if clear:
					best = d
					bi = i
					bj = j
		used.append_array([poly[bi], hole[bj]])
		var out := poly.slice(0, bi + 1)
		for j in hole.size() + 1:
			out.append(hole[(bj + j) % hole.size()])
		out.append_array(poly.slice(bi))
		poly = out
	return poly


# --- round work ----------------------------------------------------------------

## A tapering tube through the points. r is keys. o: sides, steps, sq, ref, col, flat.
func tb(key: String, pts: Array, r: Variant, o := {}) -> void:
	var path := line(pts, o.get("steps", 5)) if pts.size() > 2 else PackedVector3Array(pts)
	var rad := PackedFloat32Array()
	for i in path.size():
		rad.append(kf(r, float(i) / (path.size() - 1)))
	M.tube(b(key), path, rad, o.get("sides", 7), not o.get("flat", false), true, o.get("col", MID), o.get("sq", Vector2.ONE), o.get("ref", Z))


## Turned work round Y: prof is [[radius, y], ...] bottom to top. Gentle
## bends are smooth, corners stay crisp. sq squashes it across X and Z.
func turn(key: String, y: float, prof: Array, sides := 14, sq := Vector2.ONE, flat := false, tone := MID) -> void:
	var n := prof.size()
	var seg: Array[Vector2] = []
	for i in n - 1:
		var d := Vector2(prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1])
		seg.append(Vector2(d.y, -d.x).normalized())
	var bb := b(key)
	for i in n - 1:
		var na := seg[i]
		var nb := seg[i]
		if i > 0 and seg[i].dot(seg[i - 1]) > 0.78:
			na = (seg[i] + seg[i - 1]).normalized()
		if i < n - 2 and seg[i].dot(seg[i + 1]) > 0.78:
			nb = (seg[i] + seg[i + 1]).normalized()
		# Rings standing proud are bright, grooves dark.
		var c0 := _turn_tone(prof, i, tone)
		var c1 := _turn_tone(prof, i + 1, tone)
		for j in sides:
			var v := []
			var nr := []
			for q in [[i, j, na], [i, j + 1, na], [i + 1, j + 1, nb], [i + 1, j, nb]]:
				var a := TAU * float(q[1]) / sides
				var dir := Vector3(sin(a), 0, cos(a))
				v.append(Vector3(dir.x * sq.x, 0, dir.z * sq.y) * float(prof[q[0]][0]) + Vector3(0, y + float(prof[q[0]][1]), 0))
				nr.append(Vector3.ZERO if flat else (Vector3(dir.x / sq.x, 0, dir.z / sq.y).normalized() * q[2].x + Y * q[2].y).normalized())
			var am := TAU * (j + 0.5) / sides
			var out := Vector3(sin(am) * seg[i].x, seg[i].y, cos(am) * seg[i].x)
			bb.tri(v[0], v[1], v[2], out, c0, c0, c1, nr[0], nr[1], nr[2])
			bb.tri(v[0], v[2], v[3], out, c0, c1, c1, nr[0], nr[2], nr[3])
	for e: int in [0, n - 1]:
		var r := float(prof[e][0])
		if r < 0.0004:
			continue
		var c := Vector3(0, y + float(prof[e][1]), 0)
		for j in sides:
			var a0 := TAU * float(j) / sides
			var a1 := TAU * float(j + 1) / sides
			bb.tri(c, c + Vector3(sin(a0) * sq.x, 0, cos(a0) * sq.y) * r, c + Vector3(sin(a1) * sq.x, 0, cos(a1) * sq.y) * r,
				-Y if e == 0 else Y, tone, tone, tone)


static func _turn_tone(prof: Array, i: int, tone: Color) -> Color:
	if i == 0 or i == prof.size() - 1:
		return tone
	var k := float(prof[i][0]) - (float(prof[i - 1][0]) + float(prof[i + 1][0])) * 0.5
	return tone * clampf(1.0 + k * 40.0, 0.62, 1.22)


## A ball, or an egg with sy.
func ball(key: String, c: Vector3, r: float, sides := 12, s := Vector3.ONE, tone := MID) -> void:
	var prof := []
	var n := maxi(5, sides / 2 + 1)
	for i in n + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / n)
		prof.append([cos(a) * r, sin(a) * r * s.y])
	at(c, Basis(), func(): turn(key, 0.0, prof, sides, Vector2(s.x, s.z), false, tone))


## Rows [y, centre x, centre z, half x, half z] skinned into one body. pw 2 is
## an ellipse, higher is boxier, below 2 pinches into a diamond.
func loft(key: String, rows: Array, sides := 12, pw := 2.0, flat := false, tone := MID) -> void:
	var rings := []
	for r in rows:
		var ring := []
		for j in sides:
			var a := TAU * (j + 0.5) / sides
			var ca := cos(a)
			var sa := sin(a)
			ring.append(Vector3(float(r[1]) + signf(ca) * pow(absf(ca), 2.0 / pw) * float(r[3]), float(r[0]),
				float(r[2]) + signf(sa) * pow(absf(sa), 2.0 / pw) * float(r[4])))
		rings.append(ring)
	var bb := b(key)
	var n := rows.size()
	var nrm := func(i: int, j: int) -> Vector3:
		var up: Vector3 = rings[mini(i + 1, n - 1)][j] - rings[maxi(i - 1, 0)][j]
		var ac: Vector3 = rings[i][(j + 1) % sides] - rings[i][(j - 1 + sides) % sides]
		return up.cross(ac).normalized()
	for i in n - 1:
		var c := Vector3(rows[i][1] + rows[i + 1][1], rows[i][0] + rows[i + 1][0], rows[i][2] + rows[i + 1][2]) * 0.5
		for j in sides:
			var k := (j + 1) % sides
			var v := [rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]]
			var out: Vector3 = (v[0] + v[1] + v[2] + v[3]) * 0.25 - c
			var ns := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			if not flat:
				ns = [nrm.call(i, j), nrm.call(i, k), nrm.call(i + 1, k), nrm.call(i + 1, j)]
				for q in 4:
					if (ns[q] as Vector3).dot(out) < 0.0:
						ns[q] = -ns[q]
			bb.tri(v[0], v[1], v[2], out, tone, tone, tone, ns[0], ns[1], ns[2])
			bb.tri(v[0], v[2], v[3], out, tone, tone, tone, ns[0], ns[2], ns[3])
	for e: int in [0, n - 1]:
		if maxf(rows[e][3], rows[e][4]) < 0.0006:
			continue
		var c := Vector3(rows[e][1], rows[e][0], rows[e][2])
		var o := Y * (1.0 if (float(rows[e][0]) > float(rows[1 if e == 0 else n - 2][0])) else -1.0)
		for j in sides:
			bb.tri(c, rings[e][j], rings[e][(j + 1) % sides], o, tone, tone, tone)


func ring(key: String, c: Vector3, axis: Vector3, R: float, r: float, sides := 6, n := 16, arc := TAU) -> void:
	var bs := along(axis)
	var path := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in n + 1:
		var a := arc * i / n
		path.append(c + bs * Vector3(cos(a) * R, 0, sin(a) * R))
		rad.append(r)
	M.tube(b(key), path, rad, sides, true, arc < TAU, MID, Vector2.ONE, axis)


## Wire or vine wound round Y. rr (keys) is the winding radius, sq its squash.
func coil(key: String, y0: float, y1: float, rr: Variant, turns: float, r: Variant, o := {}) -> void:
	var n := int(absf(turns) * float(o.get("res", 10)))
	var path := PackedVector3Array()
	var rad := PackedFloat32Array()
	var sq: Vector2 = o.get("sq", Vector2.ONE)
	for i in n + 1:
		var t := float(i) / n
		var a := t * turns * TAU + float(o.get("a", 0.0))
		var q := kf(rr, t)
		path.append(Vector3(cos(a) * q * sq.x, lerpf(y0, y1, t), sin(a) * q * sq.y))
		rad.append(kf(r, t))
	M.tube(b(key), path, rad, o.get("sides", 5), true, true, o.get("col", MID), Vector2.ONE, Y)


func box(key: String, c: Vector3, size: Vector3, ch := 0.004, axis := 2, tone := MID) -> void:
	M.box(b(key), c, size, tone, ch, axis)


# --- fittings --------------------------------------------------------------------

func stud(key: String, p: Vector3, n: Vector3, r: float, h := 0.6, sides := 8) -> void:
	at(p, along(n), func(): turn(key, 0.0, [[r, -r * 0.2], [r * 0.95, r * h * 0.45], [r * 0.6, r * h * 0.85], [0.0, r * h]], sides))


func spike(key: String, p: Vector3, d: Vector3, len: float, r: float, sides := 6) -> void:
	at(p, along(d), func(): turn(key, 0.0, [[r * 1.25, -r * 0.5], [r, r * 0.35], [r * 0.45, len * 0.55], [0.0, len]], sides, Vector2.ONE, sides < 6, HI))


## A cut stone in a claw setting. set_key "" leaves the setting out.
func gem(glow: String, p: Vector3, n: Vector3, r: float, set_key := "", sides := 8, tall := 1.0) -> void:
	at(p, along(n), func():
		turn("glow_" + glow, 0.0, [[r * 0.5, -r * 0.3], [r, 0.0], [r * 0.7, r * 0.42 * tall], [0.0, r * 0.52 * tall]], sides, Vector2.ONE, true, HI)
		if set_key != "":
			turn(set_key, 0.0, [[r * 1.18, -r * 0.55], [r * 1.42, -r * 0.2], [r * 1.36, r * 0.12], [r * 1.04, r * 0.16], [r * 0.98, -r * 0.1]], 14)
			for i in 4:
				var a := TAU * (i + 0.5) / 4.0
				var d := Vector3(cos(a), 0, sin(a))
				tb(set_key, [d * r * 1.25, d * r * 1.12 + Y * r * 0.3, d * r * 0.78 + Y * r * 0.42], [[0, r * 0.16], [1, r * 0.08]], {"sides": 5, "steps": 3}))


## Six-sided crystal growing from p along d.
func crystal(key: String, p: Vector3, d: Vector3, len: float, r: float, sides := 6, turned := 0.0) -> void:
	at(p, along(d, turned), func(): turn(key, 0.0, [[r * 0.72, 0.0], [r, len * 0.3], [r * 0.86, len * 0.68], [0.0, len]], sides, Vector2(1.0, 0.82), true, HI))


## A leaf, feather, petal, scale or flame: a folded, curling sliver.
## o: curl, fold, n, w (width keys), th, col, rib (key for a raised midrib).
func leaf(key: String, p: Vector3, d: Vector3, up: Vector3, len: float, wid: float, o := {}) -> void:
	d = d.normalized()
	up = (up - d * up.dot(d)).normalized()
	var s := d.cross(up)
	var n: int = o.get("n", 6)
	var curl := float(o.get("curl", 0.15))
	var fold := float(o.get("fold", 0.25))
	var th := float(o.get("th", 0.0012))
	var w: Variant = o.get("w", [[0, 0.2], [0.38, 1.0], [0.75, 0.62], [1, 0.02]])
	var hi: Color = o.get("col", HI)
	var lo := hi * 0.62
	lo.a = 1.0
	var mid := []
	var ea := []
	var eb := []
	for i in n + 1:
		var t := float(i) / n
		var c := p + d * len * t * (1.0 - absf(curl) * 0.25 * t) + up * curl * len * t * t
		var q := kf(w, t) * wid * 0.5
		mid.append(c)
		ea.append(c + s * q + up * fold * q)
		eb.append(c - s * q + up * fold * q)
	var bb := b(key)
	var u := up * th
	for i in n:
		for q in [ea, eb]:
			for side: float in [1.0, -1.0]:
				bb.tri(mid[i] + u * side, q[i] + u * side * 0.3, q[i + 1] + u * side * 0.3, up * side, lo, hi, hi)
				bb.tri(mid[i] + u * side, q[i + 1] + u * side * 0.3, mid[i + 1] + u * side, up * side, lo, hi, lo)
	if o.has("rib"):
		tb(o.rib, [mid[0], mid[n / 2], mid[n]], [[0, wid * 0.07], [1, wid * 0.015]], {"sides": 5})


## Hammered links from a to b, hanging in between by sag.
func chain(key: String, a: Vector3, c: Vector3, n: int, r: float, sag := 0.0) -> void:
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(c, t) - Y * sag * 4.0 * t * (1.0 - t)
		var d := (c - a).normalized() - Y * sag * 4.0 * (1.0 - 2.0 * t) / maxf((c - a).length(), 0.01)
		at(p, along(d, PI * 0.5 * (i % 2)), func():
			var pts := []
			for k in 9:
				var g := TAU * k / 8.0
				pts.append(Vector3(cos(g) * r * 0.62, sin(g) * r, 0))
			M.tube(b(key), PackedVector3Array(pts), M.radii_taper(9, r * 0.2, r * 0.2), 5, true, false, MID))


## Cloth or leather hanging along the points, w wide, notched at the end.
func ribbon(key: String, pts: Array, w: float, side := Z) -> void:
	var path := line(pts, 5)
	var n := path.size()
	var bb := b(key)
	for i in n - 1:
		var d := (path[i + 1] - path[i]).normalized()
		var up := d.cross(side).normalized() * 0.0009
		var s := side * w * 0.5
		var tone := MID.lerp(HI, 0.5 + 0.5 * sin(i * 1.4))
		for q: float in [1.0, -1.0]:
			bb.quad(path[i] - s + up * q, path[i] + s + up * q, path[i + 1] + s + up * q, path[i + 1] - s + up * q, up * q, tone)
			if i == n - 2:
				var e := path[n - 1]
				bb.tri(e + s + up * q, e + s + d * w * 0.8 + up * q, e + up * q, up * q, tone, tone, tone)
				bb.tri(e - s + up * q, e - s + d * w * 0.8 + up * q, e + up * q, up * q, tone, tone, tone)


## A lump of living rock: flat faces, no two alike.
func rock(key: String, c: Vector3, half: Vector3, sd: int, rough := 0.16, rows := 7, sides := 9, pw := 3.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var g := []
	for i in rows + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / rows)
		var ring := []
		for j in sides:
			var q := TAU * (j + 0.5 * (i % 2)) / sides
			var d := Vector3(cos(a) * cos(q), sin(a), cos(a) * sin(q))
			var v := Vector3(signf(d.x) * pow(absf(d.x), 2.0 / pw), signf(d.y) * pow(absf(d.y), 2.0 / pw), signf(d.z) * pow(absf(d.z), 2.0 / pw))
			ring.append(v * half * (1.0 + rng.randf_range(-rough, rough)) if i > 0 and i < rows else Vector3(0, v.y * half.y, 0))
		g.append(ring)
	for i in rows:
		for j in sides:
			var k := (j + 1) % sides
			for t: Array in [[g[i][j], g[i][k], g[i + 1][k]], [g[i][j], g[i + 1][k], g[i + 1][j]]]:
				var m: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				var tone := MID * rng.randf_range(0.82, 1.18)
				tone.a = 1.0
				b(key).tri(c + t[0], c + t[1], c + t[2], m, tone, tone, tone)


# --- grips, hafts and hilts ----------------------------------------------------------

## A hand grip round the origin line. styles:
##   wrap     leather or cord wound round it (the wrap is in the material)
##   cord     thick cord you can count the turns of (key2 = cord)
##   wire     leather bound with twisted wire (key2)
##   diamond  crossed braid over ray skin (key2 = braid)
##   slab     two riveted scales on a tang (key2 = rivets)
##   strap    crossed leather thong with a loose end (key2)
##   ribbed   rings carved into it
func grip(style: String, y0: float, y1: float, r: float, key: String, key2 := "", sq := Vector2(1.0, 0.8)) -> void:
	var L := y1 - y0
	var body := []
	var n := 14
	for i in n + 1:
		var t := float(i) / n
		var q := r * (1.0 - 0.1 * sin(t * PI)) + r * 0.07 * exp(-pow((t - 0.42) * 7.0, 2.0))
		if style == "ribbed":
			q *= 1.0 + 0.09 * (1 if i % 2 == 0 else -1)
		elif style == "wrap":
			q *= 1.0 + 0.03 * (1 if i % 2 == 0 else -1)
		body.append([q, t * L])
	if style == "slab":
		loft(key, [[y0, 0, 0, r * 0.95, r * 0.5], [y0 + L * 0.12, 0, 0, r * 1.12, r * 0.82], [y0 + L * 0.32, 0.0, 0, r * 0.94, r * 0.8],
			[y0 + L * 0.5, 0.0, 0, r * 1.08, r * 0.88], [y0 + L * 0.8, 0, 0, r * 0.94, r * 0.8], [y1, 0, 0, r * 1.05, r * 0.62]], 12, 2.6)
		for t: float in [0.18, 0.5, 0.82]:
			both_z(func(): stud(key2, Vector3(0, y0 + L * t, r * 0.8), Z, r * 0.24, 0.5))
		return
	turn(key, y0, body, 12, sq)
	match style:
		"cord":
			coil(key2, y0 + 0.004, y1 - 0.004, r * 1.0, L / (r * 0.34), r * 0.17, {"sq": sq, "sides": 4, "res": 9})
		"wire":
			coil(key2, y0 + 0.004, y1 - 0.004, r * 1.02, L / (r * 0.9), r * 0.085, {"sq": sq, "sides": 4})
			coil(key2, y0 + 0.004, y1 - 0.004, r * 1.02, -L / (r * 0.9), r * 0.05, {"sq": sq, "sides": 4})
		"diamond":
			for a: float in [0.0, PI]:
				coil(key2, y0 + 0.003, y1 - 0.003, r * 1.04, L / (r * 3.1), r * 0.2, {"sq": sq, "a": a, "sides": 5, "res": 12})
				coil(key2, y0 + 0.003, y1 - 0.003, r * 1.06, -L / (r * 3.1), r * 0.2, {"sq": sq, "a": a, "sides": 5, "res": 12})
		"strap":
			coil(key2, y0 + 0.006, y1 - 0.006, r * 1.04, L / (r * 2.4), r * 0.16, {"sq": sq, "sides": 5})
			coil(key2, y0 + 0.006, y1 - 0.006, r * 1.05, -L / (r * 2.4), r * 0.16, {"sq": sq, "sides": 5})
			tb(key2, [Vector3(r * 0.8, y0 + 0.01, r * 0.5), Vector3(r * 1.6, y0 - 0.012, r * 0.8), Vector3(r * 1.3, y0 - 0.05, r * 1.0)], [[0, r * 0.14], [1, r * 0.1]], {"sides": 5})


## A metal collar with a bead on it.
func collar(key: String, y: float, r: float, h := 0.012, sq := Vector2(1.0, 0.85)) -> void:
	turn(key, y, [[r * 0.94, -h * 0.5], [r * 1.08, -h * 0.4], [r * 1.08, -h * 0.15], [r * 1.18, 0.0], [r * 1.08, h * 0.15], [r * 1.08, h * 0.4], [r * 0.94, h * 0.5]], 14, sq)


## A shaft with a little life in it. o: sides, wob (wander), swell (keys), knots
## (how many), flat (faceted), n.
func haft(key: String, y0: float, y1: float, r: float, o := {}) -> void:
	var n: int = o.get("n", 16)
	var wob := float(o.get("wob", 0.0))
	var path := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in n + 1:
		var t := float(i) / n
		path.append(Vector3(sin(t * 13.0 + 1.0) * wob, lerpf(y0, y1, t), cos(t * 9.0) * wob * 0.7))
		rad.append(r * kf(o.get("swell", 1.0), t))
	M.tube(b(key), path, rad, o.get("sides", 10), not o.get("flat", false), true, MID, o.get("sq", Vector2.ONE))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(y1 * 1000.0) + int(r * 1e5)
	for i in int(o.get("knots", 0)):
		var a := rng.randf() * TAU
		var t := rng.randf_range(0.3, 0.95)
		var d := Vector3(cos(a), rng.randf_range(0.1, 0.6), sin(a))
		stud(key, Vector3(cos(a), 0, sin(a)) * r * 0.75 + Y * lerpf(y0, y1, t), d, r * rng.randf_range(0.4, 0.65), 1.1, 7)


## A straight or drooping cross guard with a worked middle block. ends:
## "ball", "flare", "curl", "spade", "" (cut).
func cross(key: String, y: float, half: float, r: float, droop := 0.0, ends := "flare", sq := 1.0) -> void:
	both_x(func():
		var tip := Vector3(half, y + droop, 0)
		tb(key, [Vector3(0, y, 0), Vector3(half * 0.5, y + droop * 0.18, 0), tip], [[0, r * 1.15], [0.35, r * 0.72], [0.8, r * 0.78], [1, r]], {"sides": 8, "sq": Vector2(sq, 1.0)})
		_cross_end(key, tip, half, y, r, droop, ends))
	loft(key, [[y - r * 1.5, 0, 0, r * 1.7, r * 1.3], [y - r * 0.9, 0, 0, r * 2.3, r * 1.55], [y + r * 0.9, 0, 0, r * 2.3, r * 1.55], [y + r * 1.7, 0, 0, r * 1.5, r * 1.1]], 12, 3.4)


func _cross_end(key: String, tip: Vector3, half: float, y: float, r: float, droop: float, ends: String) -> void:
	match ends:
		"ball":
			ball(key, tip, r * 1.5, 10)
			ring(key, tip - Vector3(r * 1.4, droop * 0.1, 0), X, r * 1.05, r * 0.3)
		"flare":
			at(tip, along(Vector3(1, droop * 4.0, 0)), func():
				turn(key, -r * 0.4, [[r * 0.9, 0.0], [r * 1.25, r * 0.5], [r * 1.45, r * 1.1], [r * 1.1, r * 1.5], [0.0, r * 1.7]], 10))
		"curl":
			var pts := []
			for i in 11:
				var a := -PI * 0.5 + i * 0.52
				var q := r * (2.4 - i * 0.16)
				pts.append(tip + Vector3(cos(a) * q, r * 2.4 + sin(a) * q, 0))
			tb(key, pts, [[0, r], [1, r * 0.4]], {"steps": 2})
		"spade":
			plate(key, shape([Vector3(half - r, y + droop - r * 0.7, 1), Vector2(half + r * 1.4, y + droop - r * 2.2), Vector3(half + r * 4.4, y + droop, 1),
				Vector2(half + r * 1.4, y + droop + r * 2.2), Vector3(half - r, y + droop + r * 0.7, 1)]), r * 0.8, {"bev": r * 0.7})


## Pommels, hanging down from y. s scales them; r is about 2.4 cm at 1.
func pommel(key: String, y: float, style: String, s := 1.0, sq := Vector2.ONE) -> void:
	var u := 0.01 * s
	match style:
		"wheel":
			turn(key, y, [[u * 1.1, -u * 0.9], [u * 1.35, -u * 0.3], [u * 1.1, 0.0]], 12)
			at(Vector3(0, y - u * 3.3, 0), Basis(X, PI * 0.5), func():
				turn(key, 0.0, [[0.0, -u * 1.5], [u * 1.2, -u * 1.5], [u * 1.45, -u * 1.05], [u * 2.3, -u * 1.05], [u * 2.9, -u * 0.55], [u * 2.9, u * 0.55],
					[u * 2.3, u * 1.05], [u * 1.45, u * 1.05], [u * 1.2, u * 1.5], [0.0, u * 1.5]], 20))
			stud(key, Vector3(0, y - u * 6.1, 0), -Y, u * 0.8)
		"scent":  # scent-stopper: a tall fluted pear
			turn(key, y, [[0.0, -u * 6.6], [u * 0.8, -u * 6.5], [u * 0.8, -u * 6.0], [u * 1.7, -u * 5.6], [u * 2.4, -u * 4.6], [u * 2.2, -u * 3.0], [u * 1.4, -u * 1.0], [u * 1.6, -u * 0.6], [u * 1.3, 0.0]], 8, sq, true)
		"nut":  # brazil nut
			loft(key, [[y - u * 3.0, 0, 0, u * 0.9, u * 0.6], [y - u * 2.7, 0, 0, u * 3.2, u * 1.1], [y - u * 1.5, 0, 0, u * 3.4, u * 1.25], [y, 0, 0, u * 1.4, u * 1.1]], 14, 2.4)
		"fishtail":
			plate(key, shape([Vector3(-u * 1.2, y, 1), Vector2(-u * 1.7, y - u * 2.6), Vector3(-u * 3.6, y - u * 5.6, 1), Vector2(0, y - u * 4.4), Vector3(u * 3.6, y - u * 5.6, 1), Vector2(u * 1.7, y - u * 2.6), Vector3(u * 1.2, y, 1)]), u * 1.25, {"bev": u * 0.55})
		"ring":
			ring(key, Vector3(0, y - u * 3.2, 0), Z, u * 2.4, u * 0.75, 7, 20)
			turn(key, y, [[u * 0.8, -u * 1.2], [u * 1.4, -u * 0.6], [u * 1.2, 0.0]], 12)
		"cap":
			turn(key, y, [[0.0, -u * 2.0], [u * 0.9, -u * 1.9], [u * 1.7, -u * 1.3], [u * 2.0, -u * 0.6], [u * 1.7, 0.0]], 12, sq)
		"lobed":  # five lobes on a bar
			loft(key, [[y - u * 1.6, 0, 0, u * 2.6, u * 1.15], [y - u * 0.4, 0, 0, u * 2.8, u * 1.25], [y, 0, 0, u * 1.8, u * 1.1]], 12, 3.0)
			for i in 5:
				var a := (i - 2) * 0.55
				ball(key, Vector3(sin(a) * u * 2.4, y - u * 1.5 - cos(a) * u * 1.3, 0), u * (1.25 if i == 2 else 1.0), 9)
		_:
			turn(key, y, [[0.0, -u * 5.4], [u * 0.6, -u * 5.3], [u * 0.7, -u * 4.9], [u * 1.6, -u * 4.6], [u * 2.4, -u * 3.6], [u * 2.45, -u * 2.7], [u * 1.7, -u * 1.5], [u * 1.1, -u * 1.0], [u * 1.35, -u * 0.6], [u * 1.2, 0.0]], 14, sq)


## A dragon's head along +Y (snout up), jaw opening toward +X. len is skull to
## nose. o: bone (key), horn (key), eye (glow), open (jaw angle), teeth (key).
func wyrm_head(p: Vector3, basis: Basis, len: float, o := {}) -> void:
	var key := str(o.get("bone", "wyrmbone"))
	var horn := str(o.get("horn", key))
	var tooth := str(o.get("teeth", "bone"))
	var open := float(o.get("open", 0.45))
	at(p, basis, func():
		var u := len
		# Cranium and upper jaw (toward -X is the top of the head).
		loft(key, [[-0.08 * u, 0, 0, 0.1 * u, 0.1 * u], [0.06 * u, -0.05 * u, 0, 0.2 * u, 0.21 * u], [0.24 * u, -0.07 * u, 0, 0.2 * u, 0.22 * u],
			[0.38 * u, -0.03 * u, 0, 0.14 * u, 0.16 * u], [0.6 * u, -0.01 * u, 0, 0.11 * u, 0.125 * u], [0.84 * u, -0.03 * u, 0, 0.115 * u, 0.12 * u],
			[0.96 * u, -0.01 * u, 0, 0.08 * u, 0.085 * u], [1.02 * u, 0.02 * u, 0, 0.02 * u, 0.03 * u]], 12, 2.5)
		both_z(func():
			# Brow, eye, nostril, cheek spur and two horns a side.
			tb(key, [Vector3(-0.2, 0.42, 0.12) * u, Vector3(-0.24, 0.28, 0.21) * u, Vector3(-0.2, 0.08, 0.24) * u], [[0, 0.02 * u], [0.5, 0.055 * u], [1, 0.03 * u]])
			if o.has("eye"):
				ball("glow_" + str(o.eye), Vector3(-0.1, 0.27, 0.19) * u, 0.05 * u, 8, Vector3(0.8, 1.3, 0.8), HI)
			stud(key, Vector3(-0.12, 0.88, 0.07) * u, Vector3(-1, 0.4, 0.6), 0.04 * u, 1.0)
			spike(horn, Vector3(0.02, 0.05, 0.2) * u, Vector3(0.1, -0.6, 1.0), 0.24 * u, 0.045 * u)
			tb(horn, [Vector3(-0.18, 0.06, 0.1) * u, Vector3(-0.34, -0.16, 0.2) * u, Vector3(-0.36, -0.46, 0.24) * u, Vector3(-0.24, -0.7, 0.2) * u], [[0, 0.07 * u], [1, 0.006 * u]], {"sides": 8})
			tb(horn, [Vector3(-0.08, 0.02, 0.18) * u, Vector3(-0.14, -0.16, 0.32) * u, Vector3(-0.08, -0.36, 0.38) * u], [[0, 0.05 * u], [1, 0.005 * u]])
			for i in 5:
				spike(tooth, Vector3(0.08, 0.46 + i * 0.11, 0.1 - 0.008 * i) * u, Vector3(1, 0.08, 0.1), (0.15 if i in [1, 4] else 0.09) * u, 0.022 * u, 5))
		for i in 4:
			spike(horn, Vector3(-0.22 + 0.03 * absf(i - 1.0), 0.1 + i * 0.13, 0) * u, Vector3(-1, -0.7, 0), (0.12 - i * 0.02) * u, 0.03 * u, 5)
		# Lower jaw.
		at(Vector3(0.12, 0.08, 0) * u, Basis(Z, -open), func():
			loft(key, [[-0.04 * u, 0, 0, 0.06 * u, 0.15 * u], [0.14 * u, 0.02 * u, 0, 0.075 * u, 0.16 * u], [0.45 * u, 0.02 * u, 0, 0.045 * u, 0.1 * u], [0.74 * u, 0.01 * u, 0, 0.05 * u, 0.085 * u], [0.86 * u, -0.01 * u, 0, 0.015 * u, 0.03 * u]], 10, 2.5)
			both_z(func():
				for i in 4:
					spike(tooth, Vector3(-0.02, 0.36 + i * 0.12, 0.085 - 0.006 * i) * u, Vector3(-1, 0.08, 0.1), (0.13 if i == 3 else 0.08) * u, 0.02 * u, 5))))


# --- finishing ------------------------------------------------------------------------

func triangles() -> int:
	var n := 0
	for k in bufs:
		n += bufs[k].v.size() / 3
	return n
