extends RefCounted
## Puts a whole drawing into one mesh that stays sharp at every zoom (ink_lines.gdshader): fills lie in metres of the
## world, pen strokes keep their width on the screen, and small stamps (art/map/stamps.png: trees, tufts) stand
## between them in the order they were drawn. Plain data until mesh() is called, so a worker can draw.
##
## In the mesh: UV is how far a corner is pushed aside, in units of the pen (a stroke one unit wide is a fine line on
## any screen). A UV past 50 is a place in the stamps' picture instead, past 150 one in the houses'.

const FINE := 0.42      # strokes thinner than this fade out when the sheet is small (the shader knows them by it)
const STAMP_ROWS := 12.0

var v := PackedVector2Array()
var uv := PackedVector2Array()
var c := PackedColorArray()
var idx := PackedInt32Array()


func _corner(p: Vector2, push: Vector2, col: Color) -> void:
	v.append(p)
	uv.append(push)
	c.append(col)


func fill(pts: PackedVector2Array, col: Color) -> void:
	var b := v.size()
	var tri := PackedInt32Array([0, 1, 2, 0, 2, 3]) if pts.size() == 4 else (PackedInt32Array([0, 1, 2]) if pts.size() == 3 else Geometry2D.triangulate_polygon(pts))
	for p in pts:
		_corner(p, Vector2.ZERO, col)
	for t in tri:
		idx.append(b + t)


func disc(at: Vector2, r: float, col: Color, grow := 0.0) -> void:
	var n := clampi(int(r * 4.0) + 10, 12, 56)
	var b := v.size()
	_corner(at, Vector2.ZERO, col)
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		_corner(at + d * r, d * grow, col)
		idx.append_array([b, b + 1 + i, b + 1 + (i + 1) % n])


## A band as wide as it is in the world (`wide` metres) plus `grow` units of the pen on each side: a road, and, drawn
## below it in ink with some `grow`, the road's two edges. wides: its width at every point, where that changes.
func band(pts: PackedVector2Array, wide: float, col: Color, grow := 0.0, caps := true, wides := PackedFloat32Array()) -> void:
	if pts.size() < 2:
		return
	var b := v.size()
	for i in pts.size():
		var d := _across(pts, i)
		if not wides.is_empty():
			wide = wides[i]
		_corner(pts[i] + d * wide * 0.5, d * grow, col)
		_corner(pts[i] - d * wide * 0.5, -d * grow, col)
		if i > 0:
			var q := b + i * 2
			idx.append_array([q - 2, q - 1, q, q, q - 1, q + 1])
	if caps:
		disc(pts[0], wide * 0.5, col, grow)
		disc(pts[-1], wide * 0.5, col, grow)


## A stroke of the pen, `w` units wide. lift: how much thinner its ends are (1: to a point).
func line(pts: PackedVector2Array, col: Color, w := 1.0, lift := 0.0) -> void:
	if pts.size() < 2:
		return
	var b := v.size()
	var n := pts.size() - 1
	for i in pts.size():
		var t := float(i) / n
		var d := _across(pts, i) * w * 0.5 * (1.0 - lift * absf(t * 2.0 - 1.0))
		_corner(pts[i], d, col)
		_corner(pts[i], -d, col)
		if i > 0:
			var q := b + i * 2
			idx.append_array([q - 2, q - 1, q, q, q - 1, q + 1])


func stroke(a: Vector2, z: Vector2, col: Color, w := 1.0) -> void:
	var long := a.distance_to(z)
	if w < FINE or long < 1.2:
		line(PackedVector2Array([a, z]), col, w)
		return
	var off := (z - a).orthogonal() * (fposmod(a.x * 7.13 + z.y * 3.71, 1.0) - 0.5) * minf(0.05, 0.22 / long)      # no ruler
	line(PackedVector2Array([a, a.lerp(z, 0.35) + off, a.lerp(z, 0.7) + off * 0.7, z]), col, w, 0.25)


func ring(at: Vector2, r: float, col: Color, w := 1.0) -> void:
	var pts := PackedVector2Array()
	var n := clampi(int(r * 4.0) + 10, 12, 56)
	for i in n + 1:
		pts.append(at + Vector2.from_angle(TAU * i / n) * r)
	line(pts, col, w)


func outline(pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	if pts.size() > 5:
		var q := pts.duplicate()
		q.append(pts[0])
		line(q, col, w)
		return
	for i in pts.size():      # side by side, each a little past its corner
		var a := pts[i]
		var z := pts[(i + 1) % pts.size()]
		var on := (z - a).normalized() * minf(0.12, a.distance_to(z) * 0.06)
		stroke(a - on, z + on, col, w)


func dashes(a: Vector2, z: Vector2, col: Color, w: float, on: float) -> void:
	var long := a.distance_to(z)
	var s := 0.0
	while s < long:
		stroke(a.lerp(z, s / long), a.lerp(z, minf(s + on, long) / long), col, w)
		s += on * 2.0


## One of the small drawings, its foot on `at`, `tall` metres high. leaf: what it is washed with.
func stamp(at: Vector2, tall: float, row: int, col: int, leaf: Color, flip := false) -> void:
	var b := v.size()
	for q: Vector2 in [Vector2(0.01, 0.01), Vector2(0.99, 0.01), Vector2(0.99, 0.99), Vector2(0.01, 0.99)]:
		_corner(at + Vector2(q.x - 0.5, q.y - 0.94) * tall, Vector2((120.0 if flip else 100.0) + (col + (1.0 - q.x if flip else q.x)) / 8.0, 100.0 + (row + q.y) / STAMP_ROWS), leaf)
	idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])


## One of the drawings on the sheet of houses: `over` in the world, `on` from 0 to 1 on that sheet.
func picture(over: Rect2, on: Rect2) -> void:
	var b := v.size()
	for q: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
		_corner(over.position + over.size * q, Vector2(200, 200) + on.position + on.size * q, Color.WHITE)
	idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])


static func _across(pts: PackedVector2Array, i: int) -> Vector2:
	var a := (pts[i] - pts[maxi(i - 1, 0)]).normalized()
	var z := (pts[mini(i + 1, pts.size() - 1)] - pts[i]).normalized()
	if pts[0].is_equal_approx(pts[-1]) and pts.size() > 2:      # closed
		if i == 0:
			a = (pts[0] - pts[-2]).normalized()
		elif i == pts.size() - 1:
			z = (pts[1] - pts[0]).normalized()
	var m := (a + z).normalized() if a.dot(z) > -0.9 else z
	if m == Vector2.ZERO:
		m = Vector2.RIGHT
	return m.orthogonal() * clampf(1.0 / maxf(m.dot(z if z != Vector2.ZERO else a), 0.5), 1.0, 1.6)


func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	return a


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if not v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(), [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return m
