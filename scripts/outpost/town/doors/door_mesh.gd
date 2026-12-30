extends RefCounted
## Joinery: shapes cut from boards and plates, for art/shaders/door.gdshader.
## Everything is a flat outline in the door's own plane (x across, y up from
## the ground, +z to the street) given thickness and bevelled edges, plus
## tubes, studs and rings. One mesh, one material, one draw.

const KIND := {"wood": 1.0, "paint": 0.8, "iron": 0.6, "brass": 0.4, "glass": 0.2}
const COLS := 8
const ROWS := 6
const BANDS := 8.0

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var dice := RandomNumberGenerator.new()

## The piece being cut (set by the shape functions).
var _color := Color.WHITE
var _along := Vector2(0, 1)      # the way the grain runs
var _shift := Vector2.ZERO
var _motif := -1                 # cell of the motif sheet
var _frame := Rect2()            # where in the door that picture is
## Laid over every piece as it is cut: face_inside() turns the joiner round to the room's side.
var turn := Transform3D.IDENTITY


static func ink(c: Color, kind: String) -> Color:
	return Color(c.r, c.g, c.b, KIND[kind])


## From here on z = 0 is the plane at `z` seen from the room, +z into the room, x still between x0 and x1.
func face_inside(x0: float, x1: float, z := 0.0) -> void:
	turn = Transform3D(Basis(Vector3.UP, PI), Vector3(x0 + x1, 0, z))


## An outline as it looks from the other side.
static func turned(shape: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(shape.size() - 1, -1, -1):
		out.append(Vector2(x0 + x1 - shape[k].x, shape[k].y))
	return out


func _corner(p: Vector3, nn: Vector3, wear: float, u2 := Vector2(-1, 0)) -> void:
	v.append(turn * p)
	n.append(turn.basis * nn)
	col.append(_color)
	var q := Vector2(p.x, p.y) if absf(nn.z) > 0.3 else (Vector2(p.z, p.y) if absf(nn.x) > absf(nn.y) else Vector2(p.x, p.z))
	uv.append(Vector2(q.dot(_along), q.dot(Vector2(-_along.y, _along.x))) + _shift)
	if u2.x < 0.0 and _motif >= 0 and nn.z > 0.9:
		var f := (Vector2(p.x, p.y) - _frame.position) / _frame.size
		f = Vector2(clampf(f.x, 0.012, 0.988), clampf(1.0 - f.y, 0.012, 0.988))
		u2 = (Vector2(_motif % COLS, _motif / COLS) + f) / Vector2(COLS, ROWS)
	uv2.append(u2 if u2.x >= 0.0 else Vector2(-1, wear))


## A triangle facing `out` (roughly); fixes the winding.
func _tri(a: Array, b: Array, c: Array, out: Vector3) -> void:
	var fn: Vector3 = ((b[0] as Vector3) - (a[0] as Vector3)).cross((c[0] as Vector3) - (a[0] as Vector3))
	if fn.length_squared() < 1e-14:
		return
	for k: Array in ([a, c, b] if fn.dot(out) > 0.0 else [a, b, c]):
		_corner(k[0], k[1], k[2], k[3] if k.size() > 3 else Vector2(-1, 0))


func _quad(a: Array, b: Array, c: Array, d: Array, out: Vector3) -> void:
	_tri(a, b, c, out)
	_tri(a, c, d, out)


static func _clean(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		if out.is_empty() or out[-1].distance_to(p) > 0.004:
			out.append(p)
	while out.size() > 1 and out[0].distance_to(out[-1]) < 0.004:
		out.remove_at(out.size() - 1)
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


## An outline cut from a board: front face at z1, back at z0, both edges
## bevelled. grain: the way the wood runs. motif: a picture carved into the face.
func slab(shape: PackedVector2Array, z0: float, z1: float, color: Color, bevel := 0.008, grain := Vector2(0, 1), motif := -1, frame := Rect2(), back := true) -> void:
	var p := _clean(shape)
	var m := p.size()
	if m < 3:
		return
	_color = color
	_along = grain.normalized()
	_shift = Vector2(dice.randf() * 40.0, dice.randf() * 40.0)
	_motif = motif
	_frame = frame
	var inner := PackedVector2Array()
	var side: Array = []
	for i in m:
		var a := (p[i] - p[(i + m - 1) % m]).normalized()
		var b := (p[(i + 1) % m] - p[i]).normalized()
		var na := Vector2(a.y, -a.x)       # outward, for a counter-clockwise outline
		var nb := Vector2(b.y, -b.x)
		var mid := (na + nb).normalized() if (na + nb).length() > 0.1 else na
		inner.append(p[i] - mid * bevel / maxf(mid.dot(na), 0.45))
		side.append(nb)
	var tris := Geometry2D.triangulate_polygon(inner)
	if tris.is_empty():
		inner = p
		tris = Geometry2D.triangulate_polygon(inner)
	var f := Vector3(0, 0, 1)
	for i in range(0, tris.size(), 3):
		var t: Array = []
		for k in 3:
			t.append(inner[tris[i + k]])
		_tri([_at(t[0], z1), f, 0.0], [_at(t[1], z1), f, 0.0], [_at(t[2], z1), f, 0.0], f)
		if back:
			_tri([_at(t[0], z0), -f, 0.0], [_at(t[1], z0), -f, 0.0], [_at(t[2], z0), -f, 0.0], -f)
	var be := minf(bevel, (z1 - z0) * 0.45)
	for i in m:
		var j := (i + 1) % m
		var s := Vector3(side[i].x, side[i].y, 0)
		var up := (s + f).normalized()
		_quad([_at(inner[i], z1), up, 0.5], [_at(inner[j], z1), up, 0.5], [_at(p[j], z1 - be), up, 1.0], [_at(p[i], z1 - be), up, 1.0], up)
		if back:
			var dn := (s - f).normalized()
			_quad([_at(p[i], z1 - be), s, 0.6], [_at(p[j], z1 - be), s, 0.6], [_at(p[j], z0 + be), s, 0.6], [_at(p[i], z0 + be), s, 0.6], s)
			_quad([_at(inner[i], z0), dn, 0.5], [_at(inner[j], z0), dn, 0.5], [_at(p[j], z0 + be), dn, 1.0], [_at(p[i], z0 + be), dn, 1.0], dn)
		else:
			_quad([_at(p[i], z1 - be), s, 0.6], [_at(p[j], z1 - be), s, 0.6], [_at(p[j], z0), s, 0.0], [_at(p[i], z0), s, 0.0], s)
	_motif = -1


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## The same, trimmed to an outline (a board that has to fit an arched door).
func cut(shape: PackedVector2Array, within: PackedVector2Array, z0: float, z1: float, color: Color, bevel := 0.008, grain := Vector2(0, 1), motif := -1, frame := Rect2(), back := true) -> void:
	for part in Geometry2D.intersect_polygons(shape, within):
		if not Geometry2D.is_polygon_clockwise(part) and _area(part) > 0.0004:
			slab(part, z0, z1, color, bevel, grain, motif, frame, back)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5


static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func disc(c: Vector2, r: float, sides := 24, squash := 1.0, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in sides:
		var a := TAU * k / sides + turn
		out.append(c + Vector2(cos(a), sin(a) * squash) * r)
	return out


## A bar from a to b.
static func bar(a: Vector2, b: Vector2, wide: float, wide_b := -1.0) -> PackedVector2Array:
	var s := (b - a).normalized().orthogonal() * 0.5
	var wb := wide if wide_b < 0.0 else wide_b
	return PackedVector2Array([a - s * wide, a + s * wide, b + s * wb, b - s * wb])


## A carved border along a line of points (its middle), lying on the face at z.
## The carving keeps its own proportions: one tile is eight widths long.
func border(line: PackedVector2Array, wide: float, z: float, row: int, color: Color, rim := 0.012) -> void:
	_color = color
	_along = Vector2(0, 1)
	_shift = Vector2(dice.randf() * 40.0, dice.randf() * 40.0)
	var m := line.size()
	var run := dice.randf()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in m:
		var a := (line[i] - line[maxi(i - 1, 0)]).normalized() if i > 0 else (line[1] - line[0]).normalized()
		var b := (line[mini(i + 1, m - 1)] - line[i]).normalized() if i < m - 1 else a
		var s := (a + b).normalized().orthogonal()
		var k := wide * 0.5 / maxf(s.dot(a.orthogonal()), 0.6)
		left.append(line[i] + s * k)
		right.append(line[i] - s * k)
	var f := Vector3(0, 0, 1)
	var v0 := (row + 0.02) / BANDS
	var v1 := (row + 0.98) / BANDS
	for i in m - 1:
		var step := line[i].distance_to(line[i + 1]) / (wide * 8.0)
		_along = (line[i + 1] - line[i]).normalized()
		_quad([_at(left[i], z), f, 0.0, Vector2(2.0 + run, v0)], [_at(left[i + 1], z), f, 0.0, Vector2(2.0 + run + step, v0)],
			[_at(right[i + 1], z), f, 0.0, Vector2(2.0 + run + step, v1)], [_at(right[i], z), f, 0.0, Vector2(2.0 + run, v1)], f)
		if rim > 0.0:
			for e: Array in [[left, 1.0], [right, -1.0]]:
				var o: PackedVector2Array = e[0]
				var sd := (line[i + 1] - line[i]).normalized().orthogonal() * float(e[1])
				var nn := Vector3(sd.x, sd.y, 0.6).normalized()
				_quad([_at(o[i], z), nn, 1.0], [_at(o[i + 1], z), nn, 1.0], [_at(o[i + 1] + sd * rim * 0.4, z - rim), nn, 0.3], [_at(o[i] + sd * rim * 0.4, z - rim), nn, 0.3], nn)
		run += step


## A round-headed nail or boss standing on the face.
func stud(p: Vector2, z: float, r: float, color: Color, sides := 8, tall := 0.6) -> void:
	_color = color
	_along = Vector2(0, 1)
	_shift = p * 7.0
	var rings := [[1.0, 0.0], [0.82, 0.55], [0.42, 0.9], [0.0, 1.0]]
	for i in rings.size() - 1:
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			var q := []
			for e: Array in [[rings[i], a], [rings[i], b], [rings[i + 1], b], [rings[i + 1], a]]:
				var rr: float = e[0][0]
				var h: float = e[0][1]
				var dir := Vector3(cos(e[1]), sin(e[1]), 0)
				q.append([_at(p, z) + dir * r * rr + Vector3(0, 0, h * r * tall), (dir * rr + Vector3(0, 0, h + 0.15)).normalized(), h])
			_quad(q[0], q[1], q[2], q[3], (q[0][1] as Vector3) + (q[2][1] as Vector3))


## A bent rod through points. radii: one number or one per point.
func rod(points: Array, radii: Variant, color: Color, sides := 7, closed := false) -> void:
	_color = color
	_along = Vector2(0, 1)
	_shift = Vector2(dice.randf() * 9.0, dice.randf() * 9.0)
	var m := points.size()
	var rings: Array = []
	var ref := Vector3(0, 0, 1)
	for i in m:
		var a: Vector3 = points[(i + m - 1) % m] if closed or i > 0 else points[i]
		var b: Vector3 = points[(i + 1) % m] if closed or i < m - 1 else points[i]
		var t := (b - a).normalized()
		var s := t.cross(ref)
		if s.length() < 0.15:
			s = t.cross(Vector3(0, 1, 0) if absf(t.y) < 0.9 else Vector3(1, 0, 0))
		s = s.normalized()
		var u := s.cross(t).normalized()
		var r: float = radii[i] if radii is Array else radii
		var ring := []
		for k in sides:
			var ang := TAU * k / sides
			var d := s * cos(ang) + u * sin(ang)
			ring.append([(points[i] as Vector3) + d * r, d, 0.6])
		rings.append(ring)
	for i in (m if closed else m - 1):
		var p: Array = rings[i]
		var q: Array = rings[(i + 1) % m]
		for k in sides:
			var j := (k + 1) % sides
			_quad(p[k], p[j], q[j], q[k], (p[k][1] as Vector3) + (p[j][1] as Vector3))
	if not closed:
		for e: Array in [[rings[0], points[0], (points[0] as Vector3) - (points[1] as Vector3)], [rings[-1], points[-1], (points[-1] as Vector3) - (points[-2] as Vector3)]]:
			var out := (e[2] as Vector3).normalized()
			for k in sides:
				_tri([e[1], out, 0.6], [e[0][k][0], out, 0.6], [e[0][(k + 1) % sides][0], out, 0.6], out)


## A ring facing `axis`.
func ring(c: Vector3, r: float, thick: float, color: Color, axis := Vector3(0, 0, 1), sides := 18, around := 7, squash := 1.0) -> void:
	var s := axis.cross(Vector3(0, 1, 0) if absf(axis.y) < 0.9 else Vector3(1, 0, 0)).normalized()
	var u := axis.cross(s).normalized()
	var pts := []
	for k in sides:
		var a := TAU * k / sides
		pts.append(c + s * cos(a) * r + u * sin(a) * r * squash)
	rod(pts, thick, color, around, true)


## A turned knob: profile of [out from the face, radius].
func knob(p: Vector2, z: float, profile: Array, color: Color, sides := 14) -> void:
	_color = color
	_along = Vector2(0, 1)
	_shift = p * 3.0
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var slope := Vector2(b.x - a.x, b.y - a.y)
		for k in sides:
			var q := []
			for e: Array in [[a, k], [a, k + 1], [b, k + 1], [b, k]]:
				var ang := TAU * float(e[1]) / sides
				var d := Vector3(cos(ang), sin(ang), 0)
				q.append([_at(p, z) + d * (e[0] as Vector2).y + Vector3(0, 0, (e[0] as Vector2).x), (d * slope.x + Vector3(0, 0, -slope.y)).normalized(), 0.7])
			_quad(q[0], q[1], q[2], q[3], (q[0][1] as Vector3) + (q[1][1] as Vector3))


func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	if v.is_empty():
		return am
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.index()
	st.commit(am)
	am.surface_set_name(0, "door")
	am.surface_set_material(0, load("res://scripts/outpost/town/town_mats.gd").get_mat("door"))
	return am
