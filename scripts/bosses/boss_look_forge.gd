extends RefCounted
## Builds a boss's body out of raw triangles: armour plates, horns, chains,
## tattered cloth, crystals, blades. Pure data (no nodes, no resources), so a
## worker thread can run it; BossLook turns the result into meshes a few per
## frame. Everything sharing a pivot, material and stage ends up in one mesh.
##
##   use("torso", "body")        parts now go on pivot "torso", material body
##   use("torso", "metal", "-2") ... a piece that breaks off at phase 2
##   use("torso", "glow", "+3")  ... a piece that appears at phase 3
##   use("torso", "metal", "~")  ... small detail, hidden beyond ~45 m
##
## Materials: body (matte, vertex coloured), metal, cloth, glow, eye, crystal.
## `crack` (0..1) goes into vertex alpha: how much the glowing cracks of the
## boss_matter shader show on that part.

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

var bufs := {}                 # "pivot|mat|layer" -> Buf
var pivots: Array = []         # [key, parent, pos, rot, kind, data]
var xf := Transform3D.IDENTITY
var crack := 0.0
var rng := RandomNumberGenerator.new()
var _b: Buf
var _stack: Array = []


func use(pivot: String, mat := "body", layer := "") -> void:
	var k := "%s|%s|%s" % [pivot, mat, layer]
	if not bufs.has(k):
		bufs[k] = Buf.new()
	_b = bufs[k]


## Adds a pivot of our own under another one. kind: "fixed", "swing" (hangs
## and lags behind movement), "orbit" (spins, data.speed), "limb" (turns from
## rot to data.open when phase data.phase starts).
func pivot(key: String, parent: String, pos: Vector3, rot := Vector3.ZERO, kind := "fixed", data := {}) -> void:
	pivots.append([key, parent, pos, rot, kind, data])


func push(t: Transform3D) -> void:
	_stack.append(xf)
	xf = xf * t


func pop() -> void:
	xf = _stack.pop_back()


static func aim(dir: Vector3) -> Basis:
	var d := dir.normalized()
	if d.y < -0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, d))


## Basis whose +Z looks along n and whose +Y is as close to `up` as it can be.
static func face(n: Vector3, up := Vector3.UP) -> Basis:
	var z := n.normalized()
	var x := up.cross(z)
	if x.length() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	return Basis(x, z.cross(x), z)


func tris() -> int:
	var t := 0
	for k in bufs:
		t += (bufs[k] as Buf).i.size() / 3
	return t


func _vert(p: Vector3, n: Vector3, col: Color, uv := Vector2.ZERO) -> int:
	var wn := (xf.basis * n).normalized()
	_b.v.append(xf * p)
	_b.n.append(wn)
	# Baked shading: undersides darker, so parts read even in flat light.
	var s := 0.86 + 0.16 * wn.y
	_b.c.append(Color(col.r * s, col.g * s, col.b * s, crack))
	_b.uv.append(uv)
	return _b.v.size() - 1


func _tri(a: int, b: int, c: int) -> void:
	_b.i.append(a)
	_b.i.append(b)
	_b.i.append(c)


## Flat triangle / quad (clockwise seen from outside, like Godot's front faces).
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var l := col.srgb_to_linear()
	_tri(_vert(a, n, l), _vert(b, n, l, Vector2(1, 0)), _vert(c, n, l, Vector2(1, 1)))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a) + (d - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	var l := col.srgb_to_linear()
	var i := _vert(a, n, l)
	_vert(b, n, l, Vector2(1, 0))
	_vert(c, n, l, Vector2(1, 1))
	_vert(d, n, l, Vector2(0, 1))
	_tri(i, i + 1, i + 2)
	_tri(i, i + 2, i + 3)


## Stitches a (rows x cols) grid of vertices that starts at index i0.
func _grid(i0: int, rows: int, cols: int, flip := false) -> void:
	for r in rows - 1:
		for c in cols - 1:
			var a := i0 + r * cols + c
			var b := a + 1
			var d := a + cols
			var e := d + 1
			if flip:
				_tri(a, d, b)
				_tri(b, d, e)
			else:
				_tri(a, b, d)
				_tri(b, e, d)


## A round limb through pts. radii: one per point. o: sides, smooth (extra
## points per span), rough (0..1 lumpiness), ridge (alternate rings swell),
## tip (colour at the far end), flatten (Vector2 scale of the cross-section).
func tube(pts: Array, radii: Array, col: Color, o := {}) -> void:
	var sides: int = o.get("sides", 7)
	var sub: int = o.get("smooth", 2)
	var rough: float = o.get("rough", 0.0)
	var ridge: float = o.get("ridge", 0.0)
	var flat: Vector2 = o.get("flatten", Vector2.ONE)
	var c0 := col.srgb_to_linear()
	var c1: Color = (o.get("tip", col) as Color).srgb_to_linear()
	var ps: Array[Vector3] = []
	var rs: Array[float] = []
	var m := pts.size()
	for i in m - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, m - 1)]
		for s in sub:
			var t := float(s) / sub
			ps.append(p1.cubic_interpolate(p2, p0, p3, t) if sub > 1 else p1)
			rs.append(lerpf(radii[i], radii[i + 1], t))
	ps.append(pts[m - 1])
	rs.append(radii[m - 1])
	var rows := ps.size()
	var ref := Vector3.UP if absf((ps[1] - ps[0]).normalized().y) < 0.9 else Vector3.BACK
	var i0 := _b.v.size()
	var x := ref.cross(ps[1] - ps[0]).normalized()
	for r in rows:
		var d := (ps[mini(r + 1, rows - 1)] - ps[maxi(r - 1, 0)]).normalized()
		x = (x - d * x.dot(d)).normalized()
		var y := d.cross(x)
		var rr := rs[r]
		# Lean the normals where the limb gets thicker or thinner.
		var r0 := maxi(r - 1, 0)
		var r1 := mini(r + 1, rows - 1)
		var lean := d * clampf((rs[r1] - rs[r0]) / maxf(ps[r1].distance_to(ps[r0]), 0.0001), -2.5, 2.5)
		if ridge > 0.0 and r % 2 == 1:
			rr *= 1.0 + ridge
		var f := float(r) / (rows - 1)
		var cc := c0.lerp(c1, f)
		if ridge > 0.0 and r % 2 == 0:
			cc = cc.darkened(0.25)
		for k in sides + 1:
			var a := TAU * float(k % sides) / sides
			var ca := cos(a)
			var sa := sin(a)
			var q := rr
			if rough > 0.0:
				q *= 1.0 + rough * (sin(a * 3.0 + r * 1.7) * 0.5 + sin(a * 5.0 - r * 2.9 + 1.0) * 0.5)
			var nn := (x * ca / flat.x + y * sa / flat.y).normalized() - lean
			_vert(ps[r] + x * ca * q * flat.x + y * sa * q * flat.y, nn, cc, Vector2(float(k) / sides, f))
	_grid(i0, rows, sides + 1, true)
	for e in [[0, -1.0], [rows - 1, 1.0]]:
		if rs[e[0]] > 0.004:
			var n: Vector3 = (ps[1] - ps[0]).normalized() * -1.0 if e[0] == 0 else (ps[rows - 1] - ps[rows - 2]).normalized()
			var ci := _vert(ps[e[0]] + n * rs[e[0]] * 0.35, n, c0 if e[0] == 0 else c1)
			for k in sides:
				var a: int = i0 + e[0] * (sides + 1) + k
				if e[0] == 0:
					_tri(ci, a, a + 1)
				else:
					_tri(ci, a + 1, a)


## Egg / boulder / muscle. rough lumps the surface; faceted = flat shading.
func blob(at: Vector3, r: Vector3, col: Color, o := {}) -> void:
	var seg: int = o.get("seg", 12)
	var rings: int = o.get("rings", 7)
	var rough: float = o.get("rough", 0.0)
	var sd: float = o.get("seed", rng.randf() * 20.0)
	var b: Basis = o.get("basis", Basis.IDENTITY)
	var l := col.srgb_to_linear()
	var pts: Array[Vector3] = []
	for j in rings + 1:
		var v := PI * j / rings
		for k in seg + 1:
			var a := TAU * (k % seg) / seg
			var n := Vector3(sin(v) * cos(a), cos(v), sin(v) * sin(a))
			var q := 1.0
			if rough > 0.0:
				q += rough * (sin(n.x * 5.0 + sd) * sin(n.y * 6.0 + sd * 1.3) + 0.6 * sin(n.z * 9.0 + sd * 2.1 + n.y * 4.0))
			pts.append(at + b * (n * q * r))
	push(Transform3D.IDENTITY)
	if o.get("faceted", false):
		for j in rings:
			for k in seg:
				var p := j * (seg + 1) + k
				var shade := 0.9 + 0.2 * rng.randf()
				var cc := Color(col.r * shade, col.g * shade, col.b * shade)
				quad(pts[p], pts[p + seg + 1], pts[p + seg + 2], pts[p + 1], cc)
	else:
		var i0 := _b.v.size()
		for j in rings + 1:
			for k in seg + 1:
				var p := j * (seg + 1) + k
				var n := b * ((b.inverse() * (pts[p] - at)) / (r * r))
				if rough > 0.0:
					var e := pts[mini(p + 1, pts.size() - 1)] if k < seg else pts[j * (seg + 1) + 1]
					var w := pts[p - 1] if k > 0 else pts[j * (seg + 1) + seg - 1]
					var u := pts[p - seg - 1] if j > 0 else pts[p]
					var d := pts[p + seg + 1] if j < rings else pts[p]
					var nn := (d - u).cross(e - w)
					if nn.length_squared() > 1e-10:
						nn = nn.normalized()
						n = nn if nn.dot(n) > 0.0 else -nn
				_vert(pts[p], n, l, Vector2(float(k) / seg, float(j) / rings))
		_grid(i0, rings + 1, seg + 1, true)
	pop()


## A curved armour plate facing +Z of `t`, hanging down from its top edge.
## w/h half-width and height, bulge = how far the middle stands out, taper =
## width at the bottom (x top), point = extra length in the middle of the hem.
## o: trim (colour of the beaded edge), thick, ridge (raised centre line),
## rivets (count per side, fine layer), nick (chewed edge 0..1), cols, rows.
func plate(t: Transform3D, w: float, h: float, bulge: float, col: Color, o := {}) -> void:
	var cols: int = o.get("cols", 6)
	var rows: int = o.get("rows", 4)
	var taper: float = o.get("taper", 0.8)
	var point: float = o.get("point", 0.0)
	var thick: float = o.get("thick", minf(w, h) * 0.09)
	var ridge: float = o.get("ridge", 0.0)
	var nick: float = o.get("nick", 0.0)
	var curl: float = o.get("curl", 0.0)
	push(t)
	var l := col.srgb_to_linear()
	var P: Array[Vector3] = []
	for r in rows + 1:
		var v := float(r) / rows
		for c in cols + 1:
			var u := -1.0 + 2.0 * c / cols
			var hw := w * lerpf(1.0, taper, v)
			var y := -v * (h + point * (1.0 - absf(u)))
			if nick > 0.0 and (r == rows or c == 0 or c == cols):
				y += rng.randf_range(0.0, nick) * h * 0.3
				hw *= 1.0 - rng.randf_range(0.0, nick) * 0.15
			var z := bulge * (1.0 - u * u) * (0.55 + 0.45 * sin(v * PI)) + curl * v * v
			if ridge > 0.0:
				z += ridge * maxf(0.0, 1.0 - absf(u) * 3.0)
			P.append(Vector3(u * hw, y, z))
	var cc := cols + 1
	for back in [false, true]:
		var i0 := _b.v.size()
		for r in rows + 1:
			for c in cc:
				var p := r * cc + c
				var du := P[r * cc + mini(c + 1, cols)] - P[r * cc + maxi(c - 1, 0)]
				var dv := P[maxi(r - 1, 0) * cc + c] - P[mini(r + 1, rows) * cc + c]
				var n := du.cross(dv).normalized()
				if n.z < 0.0:
					n = -n
				if back:
					_vert(P[p] - n * thick, -n, l.darkened(0.45))
				else:
					_vert(P[p], n, l, Vector2(float(c) / cols, float(r) / rows))
		_grid(i0, rows + 1, cc, back)
	var edge: Array[Vector3] = []
	for c in cc:
		edge.append(P[c])
	for r in range(1, rows + 1):
		edge.append(P[r * cc + cols])
	for c in range(cols - 1, -1, -1):
		edge.append(P[rows * cc + c])
	for r in range(rows - 1, 0, -1):
		edge.append(P[r * cc])
	if o.has("trim"):
		edge.append(edge[0])
		var rr := []
		for e in edge:
			rr.append(thick * 0.75)
		var pts := []
		for e in edge:
			pts.append(e - Vector3(0, 0, thick * 0.3))
		tube(pts, rr, o.trim, {"sides": 4, "smooth": 1})
	else:
		for k in edge.size():
			var a := edge[k]
			var b := edge[(k + 1) % edge.size()]
			quad(a, a - Vector3(0, 0, thick), b - Vector3(0, 0, thick), b, col.lightened(0.12))
	var rv: int = o.get("rivets", 0)
	if rv > 0:
		var keep := _b
		var fine: String = o.get("fine", "")
		if fine != "":
			use(fine.get_slice("|", 0), fine.get_slice("|", 1), "~")
		for side in [0, cols]:
			for k in rv:
				var r := clampi(roundi(float(k + 0.5) / rv * rows), 0, rows)
				var p := P[r * cc + side]
				stud(Vector3(p.x * 0.84, p.y * 0.92 - h * 0.04, p.z + bulge * 0.22), Vector3(0, 0, 1), thick * 0.9, o.get("trim", col.lightened(0.25)))
		_b = keep
	pop()


## A rivet: a low five-sided dome.
func stud(at: Vector3, n: Vector3, r: float, col: Color) -> void:
	spike(at, n, r, r * 0.9, col, {"sides": 5})


## A spike / tooth / claw. o: sides, bend (Vector3 added at the tip), tip colour.
func spike(at: Vector3, dir: Vector3, r: float, length: float, col: Color, o := {}) -> void:
	var sides: int = o.get("sides", 6)
	var bend: Vector3 = o.get("bend", Vector3.ZERO)
	var d := dir.normalized()
	if bend == Vector3.ZERO:
		var b := aim(d)
		var l := col.srgb_to_linear()
		var lt: Color = (o.get("tip", col.lightened(0.15)) as Color).srgb_to_linear()
		var i0 := _b.v.size()
		for k in sides:
			var a := TAU * k / sides
			var n := b * Vector3(cos(a), r / maxf(length, 0.001), sin(a))
			_vert(at + b * Vector3(cos(a) * r, 0, sin(a) * r), n, l)
		for k in sides:
			var a := TAU * (k + 0.5) / sides
			var ti := _vert(at + d * length, b * Vector3(cos(a), r / maxf(length, 0.001), sin(a)), lt, Vector2(0, 1))
			_tri(i0 + k, i0 + (k + 1) % sides, ti)
		return
	tube([at, at + d * length * 0.5 + bend * 0.25, at + d * length + bend], [r, r * 0.62, 0.0], col,
		{"sides": sides, "smooth": 2, "tip": o.get("tip", col.lightened(0.15))})


## A long ringed horn that curls: turns `turn` radians round `axis` on the way.
func horn(at: Vector3, dir: Vector3, length: float, r: float, axis: Vector3, turn: float, col: Color, o := {}) -> void:
	var n: int = o.get("steps", 10)
	var pts := []
	var rr := []
	var p := at
	var d := dir.normalized()
	for k in n + 1:
		pts.append(p)
		rr.append(r * pow(1.0 - float(k) / (n + 0.4), 0.75))
		p += d * length / n
		d = d.rotated(axis.normalized(), turn / n)
	tube(pts, rr, col, {"sides": o.get("sides", 8), "smooth": 1 if o.get("ridge", 0.14) <= 0.0 else 2, "ridge": o.get("ridge", 0.14), "tip": o.get("tip", col.darkened(0.45))})


## A chamfered block: stone, ingots, hammer heads, rune slabs.
func slab(t: Transform3D, s: Vector3, col: Color, chamfer := 0.12, jitter := 0.0) -> void:
	push(t)
	var h := s * 0.5
	var c := minf(h.x, minf(h.y, h.z)) * chamfer * 2.0
	var j := {}
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				j[Vector3i(sx, sy, sz)] = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter * minf(h.x, minf(h.y, h.z))
	var P := func(sx: int, sy: int, sz: int, ax: int) -> Vector3:
		var v := Vector3(sx * h.x, sy * h.y, sz * h.z) + (j[Vector3i(sx, sy, sz)] as Vector3)
		var q := Vector3(sx, sy, sz) * c
		q[ax] = 0.0
		return v - q
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for sg in [-1, 1]:
			var f := []
			for uv: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				var s3 := Vector3i.ZERO
				s3[ax] = sg
				s3[u] = uv.x
				s3[w] = uv.y
				f.append(P.call(s3.x, s3.y, s3.z, ax))
			if sg > 0:
				quad(f[0], f[1], f[2], f[3], col)
			else:
				quad(f[3], f[2], f[1], f[0], col)
		# The four edges that run along this axis.
		var lit := col.lightened(0.14)
		for a in [-1, 1]:
			for b in [-1, 1]:
				var lo := Vector3i.ZERO
				lo[ax] = -1
				lo[u] = a
				lo[w] = b
				var hi := lo
				hi[ax] = 1
				var e := [P.call(lo.x, lo.y, lo.z, u), P.call(lo.x, lo.y, lo.z, w), P.call(hi.x, hi.y, hi.z, w), P.call(hi.x, hi.y, hi.z, u)]
				if a * b > 0:
					quad(e[0], e[3], e[2], e[1], lit)
				else:
					quad(e[0], e[1], e[2], e[3], lit)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var a: Vector3 = P.call(sx, sy, sz, 0)
				var b: Vector3 = P.call(sx, sy, sz, 1)
				var d: Vector3 = P.call(sx, sy, sz, 2)
				if sx * sy * sz > 0:
					tri(a, d, b, col.lightened(0.14))
				else:
					tri(a, b, d, col.lightened(0.14))
	pop()


## A faceted crystal with a slanted point.
func crystal(at: Vector3, dir: Vector3, r: float, length: float, col: Color, o := {}) -> void:
	var sides: int = o.get("sides", 6)
	push(Transform3D(aim(dir) * Basis(Vector3.UP, rng.randf() * TAU), at))
	var tip := Vector3(rng.randf_range(-0.35, 0.35) * r, length, rng.randf_range(-0.35, 0.35) * r)
	var top: Color = o.get("tip", col.lightened(0.3))
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var y0 := length * (0.72 + 0.1 * sin(a0 * 2.0))
		var y1 := length * (0.72 + 0.1 * sin(a1 * 2.0))
		var cc := col.lerp(top, 0.5 * (k % 2))
		quad(d1 * r * 0.65, d1 * r + Vector3(0, y1, 0), d0 * r + Vector3(0, y0, 0), d0 * r * 0.65, cc)
		tri(d1 * r + Vector3(0, y1, 0), tip, d0 * r + Vector3(0, y0, 0), top.lerp(cc, 0.3))
	pop()


## A bevelled blade in the XY plane of `t`, growing along +Y. rows: Array of
## [y, left x, right x]; the first and last rows may be a point.
func blade(t: Transform3D, rows: Array, thick: float, col: Color, edge_col: Color) -> void:
	push(t)
	for s in [-1.0, 1.0]:
		for r in rows.size() - 1:
			var A: Array = rows[r]
			var B: Array = rows[r + 1]
			var f := func(R: Array, u: float) -> Vector3:
				var inner := absf(u - 0.5) < 0.4
				return Vector3(lerpf(R[1], R[2], u), R[0], s * (thick * 0.5 if inner else 0.0))
			var us := [0.0, 0.22, 0.78, 1.0]
			for k in 3:
				var cc := col if k == 1 else edge_col
				if s > 0.0:
					quad(f.call(A, us[k]), f.call(B, us[k]), f.call(B, us[k + 1]), f.call(A, us[k + 1]), cc)
				else:
					quad(f.call(A, us[k + 1]), f.call(B, us[k + 1]), f.call(B, us[k]), f.call(A, us[k]), cc)
	pop()


## A ring or part of one, in the XZ plane of `t`.
func ring(t: Transform3D, R: float, r: float, col: Color, o := {}) -> void:
	push(t)
	var seg: int = o.get("seg", 18)
	var a0: float = o.get("from", 0.0)
	var arc: float = o.get("arc", TAU)
	var pts := []
	var rr := []
	for k in seg + 1:
		var a := a0 + arc * k / seg
		pts.append(Vector3(cos(a) * R, 0, sin(a) * R))
		rr.append(r)
	tube(pts, rr, col, {"sides": o.get("sides", 6), "smooth": 1, "flatten": o.get("flatten", Vector2.ONE)})
	pop()


## A hanging chain of real links from a to b.
func chain(a: Vector3, b: Vector3, sag: float, link: float, col: Color) -> void:
	var n := clampi(int(a.distance_to(b) * 1.08 / (link * 1.35)), 2, 40)
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		var d := p - prev
		if d.length() > 0.0001:
			var bb := aim(d) * Basis(Vector3.UP, PI * 0.5 * (k % 2)) * Basis(Vector3.RIGHT, PI * 0.5)
			ring(Transform3D(bb.scaled_local(Vector3(0.62, 1.0, 1.0)), (p + prev) * 0.5), link * 0.8, link * 0.2, col, {"seg": 7, "sides": 3})
		prev = p


## Torn cloth: `strips` ribbons side by side, each its own length and frayed
## to a point. Hangs along -Y of `t`, spread over width w, waving in z.
## UV.y runs to 1 at the hem (the cloth shader flutters there).
func cloth(t: Transform3D, w0: float, w1: float, length: float, strips: int, col: Color, o := {}) -> void:
	push(t)
	var l := col.srgb_to_linear()
	var rows: int = o.get("rows", 6)
	var curve: float = o.get("curve", 0.15)      # wraps round the body
	var flare: float = o.get("flare", 0.12)      # swings out at the hem
	var ragged: float = o.get("ragged", 0.45)
	for s in strips:
		var u0 := -1.0 + 2.0 * s / strips
		var u1 := u0 + 2.0 / strips
		var ln := length * (1.0 - ragged * rng.randf())
		var tw := rng.randf_range(-0.4, 0.4)
		var i0 := _b.v.size()
		for r in rows + 1:
			var v := float(r) / rows
			var hw := lerpf(w0, w1, v * ln / length)
			var pinch := 1.0 if v < 0.72 else lerpf(1.0, 0.12, (v - 0.72) / 0.28)
			var um := (u0 + u1) * 0.5
			for k in 3:
				var u := lerpf(u0, u1, k * 0.5)
				u = lerpf(um, u, pinch * 1.06)
				var z := -curve * u * u + flare * v * v + sin(u * 9.0 + v * 4.0) * 0.02 * length + tw * (k - 1) * 0.06 * v * w0
				var shade := 1.0 - 0.3 * absf(k - 1) * (0.5 + v * 0.5)
				_vert(Vector3(u * hw, -v * ln, z), Vector3(u * 0.5, 0.1, 1.0), l * shade, Vector2(k * 0.5, v))
		_grid(i0, rows + 1, 3, false)
	pop()


## Teeth along an arc in the XZ plane, pointing along `dir`.
func teeth(at: Vector3, rx: float, rz: float, from: float, to: float, count: int, r: float, length: float, dir: Vector3, col: Color, o := {}) -> void:
	for k in count:
		var f := float(k) / maxf(count - 1, 1)
		var a := lerpf(from, to, f)
		var p := at + Vector3(sin(a) * rx, 0, -cos(a) * rz)
		var big := 1.0 + 0.7 * float((k * 7) % 3 == 0) * float(o.get("uneven", 1.0))
		spike(p, dir + Vector3(sin(a), 0, -cos(a)) * 0.15, r, length * big * rng.randf_range(0.8, 1.15), col, {"sides": 5})


## A rib: an arc that bows outward from the spine (back) to the front.
func rib(spine: Vector3, front: Vector3, out: float, side: float, r: float, col: Color, tip := 0.35) -> void:
	var m := (spine + front) * 0.5 + Vector3(side * out, 0, 0)
	tube([spine, spine.lerp(m, 0.6) + Vector3(side * out * 0.35, 0, 0), m, m.lerp(front, 0.6) + Vector3(side * out * 0.3, 0, 0), front],
		[r, r, r * 0.95, r * 0.8, r * tip], col, {"sides": 5, "smooth": 2, "flatten": Vector2(1.0, 0.7)})


## Branching twigs (antlers, roots, frozen lightning). Returns the tips.
func branch(at: Vector3, dir: Vector3, length: float, r: float, col: Color, depth: int, o := {}) -> Array:
	var d := dir.normalized()
	var spread: float = o.get("spread", 0.75)
	var lift: float = o.get("lift", 0.15)
	var tips := []
	var mid := at + d * length * 0.5 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)) * length * 0.1
	var end := at + d * length + Vector3(0, lift * length, 0)
	var last := depth <= 0
	tube([at, mid, end], [r, r * 0.8, 0.0 if last else r * 0.55], col, {"sides": 4 if last else o.get("sides", 6), "smooth": 2, "rough": o.get("rough", 0.12), "tip": o.get("tip", col)})
	if last:
		return [end]
	var kids: int = o.get("kids", 2)
	for k in kids:
		var ax := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
		var nd := d.rotated(ax, rng.randf_range(0.4, 1.0) * spread * (1.0 if k % 2 == 0 else -1.0))
		var from := end if k < 2 else mid
		tips.append_array(branch(from, nd, length * rng.randf_range(0.55, 0.78), r * 0.55, col, depth - 1, o))
	return tips


## Runs `make(point, normal, index)` at random spots on an ellipsoid.
func scatter(at: Vector3, r: Vector3, count: int, make: Callable, min_y := -0.3, max_z := 1.0) -> void:
	var done := 0
	var guard := 0
	while done < count and guard < count * 25:
		guard += 1
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if n.length() < 0.2 or n.length() > 1.0:
			continue
		n = n.normalized()
		if n.y < min_y or n.z > max_z:
			continue
		make.call(at + n * r, (n / r).normalized(), done)
		done += 1
