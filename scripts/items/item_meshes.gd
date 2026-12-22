class_name ItemMeshes
extends RefCounted
## Small procedural modelling kit for weapons and armour.
##
## Everything is appended into a Buf (one Buf per material), then turned
## into an ArrayMesh with Buf.commit(). Shapes:
##   blade()   a lofted blade from rows of (y, centre_x, half_width, half_thick)
##   tube()    a pipe along a 3D path with per-point radius (grips, hafts, limbs, strings)
##   lathe()   a solid of revolution around Y from (radius, y) points (pommels, heads, gems)
##   extrude() a flat 2D outline in XY given thickness in Z (axe heads, guards, shields)
##   box()     a box, optionally chamfered
## Facets are flat unless "smooth" is asked for: flat facets read well with
## the toon lighting and give metal its crisp planes.
##
## Vertex colour carries a light/dark multiplier (white = full base colour).
## toon_soft multiplies by it when use_vertex_color is on, which is how blade
## edges get their bright honed strip.

## Godot treats clockwise triangles as front faces. If a future engine
## change flips that, flip this.
const FRONT_CW := true


class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	## Applied to everything appended after it is set.
	var xf := Transform3D.IDENTITY

	## One triangle. out_dir says which side is the outside; winding and
	## the flat normal are derived from it. Pass smooth normals in na/nb/nc
	## (Vector3.ZERO = use the flat normal).
	func tri(a: Vector3, b: Vector3, cc: Vector3, out_dir: Vector3,
			ca := Color.WHITE, cb := Color.WHITE, ccol := Color.WHITE,
			na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO,
			ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
		var face := (b - a).cross(cc - a)
		if face.length_squared() < 1e-16:
			return
		var fn := face.normalized()
		if fn.dot(out_dir) < 0.0:
			fn = -fn
		# With FRONT_CW the geometric cross product must point inward.
		var swap := face.dot(out_dir) > 0.0
		if not ItemMeshes.FRONT_CW:
			swap = not swap
		if xf.basis.determinant() < 0.0:   # a mirrored copy turns every triangle round
			swap = not swap
		if swap:
			var t := b; b = cc; cc = t
			var tc := cb; cb = ccol; ccol = tc
			var tn := nb; nb = nc; nc = tn
			var tu := ub; ub = uc; uc = tu
		var nbasis := xf.basis.inverse().transposed()
		for k in 3:
			var p: Vector3 = [a, b, cc][k]
			var nn: Vector3 = [na, nb, nc][k]
			if nn == Vector3.ZERO:
				nn = fn
			v.append(xf * p)
			n.append((nbasis * nn).normalized())
			c.append([ca, cb, ccol][k])
			uv.append([ua, ub, uc][k])

	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, out_dir: Vector3, col := Color.WHITE) -> void:
		tri(a, b, cc, out_dir, col, col, col)
		tri(a, cc, d, out_dir, col, col, col)

	func is_empty() -> bool:
		return v.is_empty()

	func commit(mesh: ArrayMesh = null) -> ArrayMesh:
		if mesh == null:
			mesh = ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return mesh


## Blade cross sections: points (x across the width, z across the thickness),
## scaled by half_width and half_thick. "edge" is how much each point is a
## honed edge (drives the bright strip).
const SECTIONS := {
	"diamond": {"pts": [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)],
		"edge": [1.0, 0.0, 1.0, 0.0]},
	"lens": {"pts": [Vector2(1, 0), Vector2(0.55, 0.8), Vector2(-0.55, 0.8), Vector2(-1, 0),
			Vector2(-0.55, -0.8), Vector2(0.55, -0.8)],
		"edge": [1.0, 0.1, 0.1, 1.0, 0.1, 0.1]},
	# Honed bevels, flats, and a groove (fuller) down the middle whose walls
	# and floor sit in their own shade.
	"fuller": {"pts": [Vector2(1, 0), Vector2(0.66, 0.42), Vector2(0.36, 0.72), Vector2(0.22, 0.4),
			Vector2(-0.22, 0.4), Vector2(-0.36, 0.72), Vector2(-0.66, 0.42), Vector2(-1, 0),
			Vector2(-0.66, -0.42), Vector2(-0.36, -0.72), Vector2(-0.22, -0.4), Vector2(0.22, -0.4),
			Vector2(0.36, -0.72), Vector2(0.66, -0.42)],
		"edge": [1.0, 0.1, 0.0, 0.0, 0.0, 0.0, 0.1, 1.0, 0.1, 0.0, 0.0, 0.0, 0.0, 0.1],
		"face": [1.0, 0.0, -0.2, -0.1, -0.2, 0.0, 1.0, 1.0, 0.0, -0.2, -0.1, -0.2, 0.0, 1.0]},
	# Single edge on +x, flat thick spine on -x (sabers, falchions, knives),
	# with a crisp honed bevel along the edge.
	"single": {"pts": [Vector2(1, 0), Vector2(0.62, 0.5), Vector2(0.15, 0.9), Vector2(-1, 0.9), Vector2(-1, -0.9),
			Vector2(0.15, -0.9), Vector2(0.62, -0.5)],
		"edge": [1.0, 0.1, 0.1, 0.0, 0.0, 0.1, 0.1],
		"face": [1.0, 0.0, 0.05, -0.12, 0.05, 0.0, 1.0]},
	# Diamond with a secondary honed bevel: the bright strip along each edge
	# is its own facet, so it stays crisp at any distance.
	"bevel": {"pts": [Vector2(1, 0), Vector2(0.64, 0.4), Vector2(0, 1), Vector2(-0.64, 0.4),
			Vector2(-1, 0), Vector2(-0.64, -0.4), Vector2(0, -1), Vector2(0.64, -0.4)],
		"edge": [1.0, 0.1, 0.0, 0.1, 1.0, 0.1, 0.0, 0.1],
		"face": [1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0]},
	# Square-ish spike (rondel, spear lugs, bolts).
	"square": {"pts": [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)],
		"edge": [0.4, 0.4, 0.4, 0.4]},
}


## rows: Array of Vector4(y, centre_x, half_width, half_thick), bottom to top.
## Use a half_width of ~0 on the last row for a point.
static func blade(buf: Buf, rows: Array, section := "diamond",
		edge_col := Color(1.0, 1.0, 1.0), flat_col := Color(0.78, 0.8, 0.84), cap_bottom := true) -> void:
	var sec: Dictionary = SECTIONS.get(section, SECTIONS["diamond"])
	var pts: Array = sec.pts
	var edge: Array = sec.edge
	var m := pts.size()
	var ring := []
	var cols := []
	for r in rows:
		var row: Vector4 = r
		var pr := []
		for j in m:
			var s: Vector2 = pts[j]
			pr.append(Vector3(row.y + s.x * row.z, row.x, s.y * row.w))
		ring.append(pr)
	for j in m:
		cols.append(flat_col.lerp(edge_col, float(edge[j])))
	# Per-facet tones (crisp bevels and grooves): 1 = edge colour, 0 = flat,
	# negative = flat darkened by that much.
	var faces: Array = sec.get("face", [])
	var fcols := []
	for j in faces.size():
		var tone := float(faces[j])
		fcols.append(flat_col.lerp(edge_col, tone) if tone >= 0.0 else flat_col * (1.0 + tone))
	for i in rows.size() - 1:
		var r0: Vector4 = rows[i]
		var r1: Vector4 = rows[i + 1]
		var centre := Vector3((r0.y + r1.y) * 0.5, (r0.x + r1.x) * 0.5, 0.0)
		for j in m:
			var j1 := (j + 1) % m
			var a: Vector3 = ring[i][j]
			var b: Vector3 = ring[i][j1]
			var c: Vector3 = ring[i + 1][j1]
			var d: Vector3 = ring[i + 1][j]
			var out := (a + b + c + d) * 0.25 - centre
			out.y *= 0.2
			if not fcols.is_empty():
				var fc: Color = fcols[j]
				fc.a = 1.0
				buf.tri(a, b, c, out, fc, fc, fc)
				buf.tri(a, c, d, out, fc, fc, fc)
			else:
				buf.tri(a, b, c, out, cols[j], cols[j1], cols[j1])
				buf.tri(a, c, d, out, cols[j], cols[j1], cols[j])
	if cap_bottom:
		var r0: Vector4 = rows[0]
		var ctr := Vector3(r0.y, r0.x, 0)
		for j in m:
			buf.tri(ctr, ring[0][j], ring[0][(j + 1) % m], Vector3.DOWN, flat_col, flat_col, flat_col)
	var rl: Vector4 = rows[rows.size() - 1]
	if rl.z > 0.002:
		var ctr := Vector3(rl.y, rl.x, 0)
		var last: Array = ring[rows.size() - 1]
		for j in m:
			buf.tri(ctr, last[j], last[(j + 1) % m], Vector3.UP, flat_col, flat_col, flat_col)


## A pipe along path with one radius per point. squash scales the ring
## (x along the frame normal, y along the binormal) for oval or flat
## sections. ref is the direction the first ring's "x" leans toward.
static func tube(buf: Buf, path: PackedVector3Array, radii: PackedFloat32Array, sides := 8,
		smooth := true, caps := true, col := Color.WHITE, squash := Vector2.ONE,
		ref := Vector3.FORWARD) -> void:
	var cnt := path.size()
	if cnt < 2:
		return
	var tangents: Array[Vector3] = []
	for i in cnt:
		var t := path[mini(i + 1, cnt - 1)] - path[maxi(i - 1, 0)]
		tangents.append(t.normalized())
	var nrm := ref - tangents[0] * ref.dot(tangents[0])
	if nrm.length_squared() < 1e-6:
		nrm = Vector3.RIGHT - tangents[0] * tangents[0].x
	nrm = nrm.normalized()
	var rings := []
	var rnorm := []
	for i in cnt:
		var t := tangents[i]
		nrm = (nrm - t * nrm.dot(t)).normalized()
		var bin := t.cross(nrm).normalized()
		var pr := []
		var nr := []
		for j in sides:
			var a := TAU * float(j) / sides
			var dx := cos(a) * squash.x
			var dy := sin(a) * squash.y
			pr.append(path[i] + (nrm * dx + bin * dy) * radii[i])
			# Normal of an ellipse: scale by the inverse squash.
			nr.append((nrm * cos(a) / squash.x + bin * sin(a) / squash.y).normalized())
		rings.append(pr)
		rnorm.append(nr)
	for i in cnt - 1:
		for j in sides:
			var j1 := (j + 1) % sides
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][j1]
			var c: Vector3 = rings[i + 1][j1]
			var d: Vector3 = rings[i + 1][j]
			var out: Vector3 = (rnorm[i][j] + rnorm[i][j1]) * 0.5
			if smooth:
				buf.tri(a, b, c, out, col, col, col, rnorm[i][j], rnorm[i][j1], rnorm[i + 1][j1])
				buf.tri(a, c, d, out, col, col, col, rnorm[i][j], rnorm[i + 1][j1], rnorm[i + 1][j])
			else:
				buf.tri(a, b, c, out, col, col, col)
				buf.tri(a, c, d, out, col, col, col)
	if caps:
		for e: int in [0, cnt - 1]:
			if radii[e] < 0.0005:
				continue
			var out := -tangents[0] if e == 0 else tangents[cnt - 1]
			for j in sides:
				buf.tri(path[e], rings[e][j], rings[e][(j + 1) % sides], out, col, col, col)


## Solid of revolution around +Y. profile: Array of Vector2(radius, y),
## listed along the outline (either direction; the outside is worked out
## from the outline's winding). smooth gives soft normals along the profile.
static func lathe(buf: Buf, profile: Array, sides := 10, smooth := true, col := Color.WHITE,
		squash := Vector2.ONE) -> void:
	var cnt := profile.size()
	if cnt < 2:
		return
	# Winding of the closed outline (profile + back along the axis) tells
	# which side of each segment is outside.
	var area := 0.0
	var poly: Array = profile.duplicate()
	poly.append(Vector2(0.0, (profile[cnt - 1] as Vector2).y))
	poly.append(Vector2(0.0, (profile[0] as Vector2).y))
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		area += p.x * q.y - q.x * p.y
	var flip := 1.0 if area > 0.0 else -1.0
	var seg_n: Array[Vector2] = []
	for i in cnt - 1:
		var d: Vector2 = (profile[i + 1] as Vector2) - (profile[i] as Vector2)
		seg_n.append((Vector2(d.y, -d.x) * flip).normalized())
	var pt_n: Array[Vector2] = []
	for i in cnt:
		var a := seg_n[maxi(i - 1, 0)]
		var b := seg_n[mini(i, cnt - 2)]
		pt_n.append((a + b).normalized() if (a + b).length() > 0.001 else b)
	for i in cnt - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		for j in sides:
			var a0 := TAU * float(j) / sides
			var a1 := TAU * float(j + 1) / sides
			var r0 := Vector3(sin(a0), 0, cos(a0))
			var r1 := Vector3(sin(a1), 0, cos(a1))
			var d0 := Vector3(r0.x * squash.x, 0, r0.z * squash.y)
			var d1 := Vector3(r1.x * squash.x, 0, r1.z * squash.y)
			var p00 := d0 * a.x + Vector3(0, a.y, 0)
			var p01 := d1 * a.x + Vector3(0, a.y, 0)
			var p10 := d0 * b.x + Vector3(0, b.y, 0)
			var p11 := d1 * b.x + Vector3(0, b.y, 0)
			var sn := seg_n[i]
			var mid := (r0 + r1).normalized()
			var out := mid * sn.x + Vector3.UP * sn.y
			if smooth:
				var n00 := (r0 * pt_n[i].x + Vector3.UP * pt_n[i].y).normalized()
				var n01 := (r1 * pt_n[i].x + Vector3.UP * pt_n[i].y).normalized()
				var n10 := (r0 * pt_n[i + 1].x + Vector3.UP * pt_n[i + 1].y).normalized()
				var n11 := (r1 * pt_n[i + 1].x + Vector3.UP * pt_n[i + 1].y).normalized()
				buf.tri(p00, p01, p11, out, col, col, col, n00, n01, n11)
				buf.tri(p00, p11, p10, out, col, col, col, n00, n11, n10)
			else:
				buf.tri(p00, p01, p11, out, col, col, col)
				buf.tri(p00, p11, p10, out, col, col, col)
	# Cap open ends (radius > 0 at the first or last point).
	for e: int in [0, cnt - 1]:
		var p: Vector2 = profile[e]
		if p.x < 0.0005:
			continue
		var other: Vector2 = profile[1 if e == 0 else cnt - 2]
		var out := Vector3.UP if p.y >= other.y else Vector3.DOWN
		for j in sides:
			var a0 := TAU * float(j) / sides
			var a1 := TAU * float(j + 1) / sides
			buf.tri(Vector3(0, p.y, 0),
				Vector3(sin(a0) * squash.x, 0, cos(a0) * squash.y) * p.x + Vector3(0, p.y, 0),
				Vector3(sin(a1) * squash.x, 0, cos(a1) * squash.y) * p.x + Vector3(0, p.y, 0), out, col, col, col)


## A flat 2D outline (XY) pushed out to +-half_thick in Z. half_thick is a
## float or a PackedFloat32Array with one value per outline point, which is
## how blades get a thick spine and a thin edge. edge_col colours points
## thinner than edge_below.
static func extrude(buf: Buf, poly: PackedVector2Array, half_thick: Variant, col := Color.WHITE,
		edge_col := Color.WHITE, edge_below := -1.0) -> void:
	var cnt := poly.size()
	if cnt < 3:
		return
	var th := PackedFloat32Array()
	for i in cnt:
		th.append(half_thick if (half_thick is float or half_thick is int) else (half_thick as PackedFloat32Array)[i])
	var cols: Array[Color] = []
	for i in cnt:
		cols.append(edge_col if th[i] < edge_below else col)
	var area := 0.0
	for i in cnt:
		var p := poly[i]
		var q := poly[(i + 1) % cnt]
		area += p.x * q.y - q.x * p.y
	var ccw := area > 0.0
	var tris := Geometry2D.triangulate_polygon(poly)
	for k in range(0, tris.size(), 3):
		var i0 := tris[k]; var i1 := tris[k + 1]; var i2 := tris[k + 2]
		for side: float in [1.0, -1.0]:
			var a := Vector3(poly[i0].x, poly[i0].y, th[i0] * side)
			var b := Vector3(poly[i1].x, poly[i1].y, th[i1] * side)
			var c := Vector3(poly[i2].x, poly[i2].y, th[i2] * side)
			buf.tri(a, b, c, Vector3(0, 0, side), cols[i0], cols[i1], cols[i2])
	for i in cnt:
		var j := (i + 1) % cnt
		var d := poly[j] - poly[i]
		var o2 := Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
		var out := Vector3(o2.x, o2.y, 0)
		var a := Vector3(poly[i].x, poly[i].y, th[i])
		var b := Vector3(poly[j].x, poly[j].y, th[j])
		var c := Vector3(poly[j].x, poly[j].y, -th[j])
		var e := Vector3(poly[i].x, poly[i].y, -th[i])
		buf.tri(a, b, c, out, cols[i], cols[j], cols[j])
		buf.tri(a, c, e, out, cols[i], cols[j], cols[i])


## Axis-aligned box centred at centre. chamfer > 0 cuts the four long
## edges along `axis` (0=x, 1=y, 2=z), which reads as forged metal.
static func box(buf: Buf, centre: Vector3, size: Vector3, col := Color.WHITE, chamfer := 0.0, axis := 2) -> void:
	var h := size * 0.5
	if chamfer <= 0.0:
		var p := [
			Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
		var faces := [[0, 1, 2, 3, Vector3.FORWARD], [5, 4, 7, 6, Vector3.BACK], [4, 0, 3, 7, Vector3.LEFT],
			[1, 5, 6, 2, Vector3.RIGHT], [3, 2, 6, 7, Vector3.UP], [4, 5, 1, 0, Vector3.DOWN]]
		for f in faces:
			buf.quad(centre + p[f[0]], centre + p[f[1]], centre + p[f[2]], centre + p[f[3]], f[4], col)
		return
	# Chamfered: an octagon outline extruded along the chosen axis.
	var u := [h.x, h.y, h.z]
	var a0: int = (axis + 1) % 3
	var a1: int = (axis + 2) % 3
	var w: float = u[a0]
	var t: float = u[a1]
	var ch := minf(chamfer, minf(w, t) * 0.9)
	var oct := PackedVector2Array([Vector2(w - ch, -t), Vector2(w, -t + ch), Vector2(w, t - ch), Vector2(w - ch, t),
		Vector2(-w + ch, t), Vector2(-w, t - ch), Vector2(-w, -t + ch), Vector2(-w + ch, -t)])
	var old := buf.xf
	var basis := Basis()
	# Map extrude space (x=a0, y=a1, z=axis) onto the box axes.
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var unit := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	cols[0] = unit[a0]; cols[1] = unit[a1]; cols[2] = unit[axis]
	basis = Basis(cols[0], cols[1], cols[2])
	buf.xf = old * Transform3D(basis, centre)
	extrude(buf, oct, float(u[axis]), col)
	buf.xf = old


## A cut gem: a short double cone with a flat table.
static func gem(buf: Buf, centre: Vector3, radius: float, height: float, sides := 6, col := Color.WHITE) -> void:
	var old := buf.xf
	buf.xf = old * Transform3D(Basis(), centre)
	lathe(buf, [Vector2(0, -height * 0.6), Vector2(radius, 0.0), Vector2(radius * 0.62, height * 0.35),
		Vector2(0.0, height * 0.4)], sides, false, col)
	buf.xf = old


## Points along a quadratic curve, handy for guards, limbs and claws.
static func curve(a: Vector3, ctrl: Vector3, b: Vector3, steps := 8) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps + 1:
		var t := float(i) / steps
		out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return out


static func radii_taper(count: int, r0: float, r1: float, power := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in count:
		out.append(lerpf(r0, r1, pow(float(i) / maxf(count - 1, 1), power)))
	return out
