@tool
class_name TownMesh
extends RefCounted
## Collects the geometry of one building (or prop cluster) and turns it into
## ONE MeshInstance3D (one surface per material) and ONE StaticBody3D.
## That keeps a whole furnished house at ~10 draw calls instead of hundreds
## of nodes.
##
## UVs are written in metres (planar per face; roofs and lathes write their
## own), which is what town_surface.gdshader expects, so stones, boards and
## shingles keep their real size on every wall.
##
## Use push()/pop() to place things in a local frame, like a scene tree.

const Herbs := preload("res://scripts/plants/herbs.gd")
const Pottery := preload("res://scripts/outpost/town/pottery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")

## > 1 rounds what follows: more sides, and soft goods (SOFT_GOODS) turned
## from hard rings into smooth shapes. For wares seen from a hand's breadth.
var fine := 1.0
## With `fine`, anything in a plain "cloth_..." key is drawn as the market's old
## woven cloth in that colour ("canvas"), so nothing among the wares looks new.
const SOFT_GOODS := ["sackcloth", "meat", "meat_dark", "bread", "crust", "flour", "apple", "apple_green", "garlic", "leather", "leather_dark", "bone",
	"fur", "fur_pale", "fur_dark", "clay", "cheese", "rope", "wax", "steel", "mail", "iron"]
const Underfoot := preload("res://scripts/polish/underfoot_tag.gd")

const SOFT := ["bark", "bark_pale", "glowcap", "mushroom_pale", "mushroom_parasol", "mushroom_cap", "lantern", "lantern_blue", "lantern_rose", "iron_soft"]

var _surfaces := {}       # mat key -> {v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array}
var _shapes: Array = []   # [Shape3D, Transform3D, material key: how it sounds to walk on]
var _last_key := ""       # the material drawn last
var rugs: Array = []      # [Transform3D, half size]: softer to walk on than the floor below
var pottery := Pottery.new()
## Set by part_stones(): hewn blocks are kept apart, each as it is and as a plain
## 12-triangle block, so commit() can draw the plain ones far off and in shadows.
var stones: TownMesh
var plain_stones: TownMesh
const STONES_RANGE := 80.0
var blocks_laid := 0      # so no two hewn blocks in a row look alike
var _stack: Array[Transform3D] = []
var xf := Transform3D.IDENTITY
## Shelves and cupboards that stand against a wall (building space), so no
## window is dressed behind them.
var tall: Array = []
## true: the thing casts its shadow from one plain shape instead of once per
## material (a house has 20 to 35, drawn again for every distance of the sun's
## shadow). The shape is a child of the mesh, "Shadow": what is done to the
## mesh's layers or visibility range has to be done to it as well.
var one_shadow := false
## Set to [] and TownProps lists trees and bushes here as [species, Transform3D,
## Color] for TownProps.grow() instead of modelling them.
var plants = null


var _poles: Array = []    # the last poles set: [points, radii], where they stand in the end


## A crooked pole has been set here: rope tied to it later asks on_pole() where it really is.
func note_pole(points: Array, radii: Array) -> void:
	_poles.append([points.map(func(p: Vector3) -> Vector3: return xf * p), radii])
	if _poles.size() > 64:
		_poles.pop_front()


## The one pole running along `axis` within `reach` of p, in the frame of now: [its heart there,
## which way it runs, its radius]. Empty when there is none, or several (a bundle is tied as one).
func on_pole(p: Vector3, axis: Vector3, reach := 0.13) -> Array:
	var c := xf * p
	var d := (xf.basis * axis).normalized()
	var found := []
	for pole: Array in _poles:
		var pts: Array = pole[0]
		for k in pts.size() - 1:
			var a: Vector3 = pts[k]
			var run: Vector3 = (pts[k + 1] as Vector3) - a
			var along := run.dot(d)
			if absf(along) < run.length() * 0.9:
				continue
			var t := (c - a).dot(d) / along
			if t < 0.0 or t > 1.0 or c.distance_to(a + run * t) > reach:
				continue
			if not found.is_empty():
				return []
			found = [a + run * t, run.normalized() * signf(along), lerpf(pole[1][k], pole[1][k + 1], t)]
			break
	if found.is_empty():
		return []
	var back := xf.affine_inverse()
	return [back * (found[0] as Vector3), (back.basis * (found[1] as Vector3)).normalized(), found[2]]


func push(t: Transform3D) -> void:
	_stack.append(xf)
	xf = xf * t


func push_at(pos: Vector3, yaw_deg: float = 0.0, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(yaw_deg + rot_deg.y), deg_to_rad(rot_deg.z)))
	push(Transform3D(b, pos))


func pop() -> void:
	xf = _stack.pop_back()


## The hours of the window being built (town_hours.gd), kept in the vertex
## colours of "pane". White = lit all night.
var glass := Color.WHITE
var _dyed := ""          # the cloth drawn last, and its dye
var _dye := Color.WHITE


## What is drawn from here on has stood outside for a lifetime: its wood grey, split and mossy (weathered_wood.gdshader),
## its beams, boards and poles rough hewn and broken (old_wood.gd, Kit.limb), its iron rusted. Pass false to stop.
func weather(on := true) -> void:
	aged = AGED if on else {}
const AGED := {"timber": "weathered_dark", "timber_old": "weathered", "timber_fresh": "weathered_new", "wood": "weathered", "wood_dark": "weathered_dark", "pole_grey": "weathered", "log": "weathered_new",
	"paint_red": "weathered_red", "paint_ochre": "weathered", "paint_cream": "weathered_new", "iron": "iron_rust"}
var aged := {}


func _surf(mat: String) -> Dictionary:
	mat = aged.get(mat, mat)
	_last_key = mat
	if not _surfaces.has(mat):
		_surfaces[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array()}
	return _surfaces[mat]


## Added to U on wood that is one hewn piece (posts, beams, rails, thin
## turned legs): town_surface.gdshader then draws one timber, no boards.
## (Small enough to keep sub-millimetre UV precision; real U stays under 4000.)
const SOLID_WOOD := 6144.0


static func planar_uv(p: Vector3, n: Vector3) -> Vector2:
	if absf(n.y) > 0.7:
		return Vector2(p.x, p.z)
	var t := Vector3(n.z, 0.0, -n.x).normalized()
	return Vector2(p.dot(t), p.y)


## One triangle in the CURRENT frame. Normals (na..nc) optional: flat if null.
## Winding is fixed up so the face points along the normal.
func tri(a: Vector3, b: Vector3, c: Vector3, mat: String, uvs: Array = [], normals: Array = []) -> void:
	var A := xf * a
	var B := xf * b
	var C := xf * c
	var fn := (B - A).cross(C - A)
	if fn.length_squared() < 1e-12:
		return
	fn = fn.normalized()
	var ns: Array = []
	if normals.size() == 3:
		for k in 3:
			ns.append((xf.basis * (normals[k] as Vector3)).normalized())
		var avg: Vector3 = ns[0] + ns[1] + ns[2]
		if avg.dot(fn) < 0.0:
			fn = -fn
	else:
		ns = [fn, fn, fn]
	var pts := [A, B, C]
	var tuv: Array = uvs if uvs.size() == 3 else [planar_uv(A, fn), planar_uv(B, fn), planar_uv(C, fn)]
	# Godot front faces are clockwise: cross(b-a, c-a) must point AWAY from the normal.
	var order := [0, 1, 2]
	if (B - A).cross(C - A).dot(fn) > 0.0:
		order = [0, 2, 1]
	if mat.begins_with("cloth_") or fine > 1.0 and mat == "sackcloth":
		if not _surf("canvas").has("c"):
			_surf("canvas").c = PackedColorArray()
		# (UV.y also carries the weave: 64 m for each)
		var low := minf(tuv[0].y, minf(tuv[1].y, tuv[2].y))
		var base := floorf(low) if low < 0.0 or low > 8.0 and low < 64.0 else 0.0
		if base != 0.0:
			tuv = tuv.map(func(q: Vector2) -> Vector2: return Vector2(q.x, q.y - base))
		if mat != _dyed:
			_dyed = mat
			_dye = TownMats.dye(mat)
		for k in 3:
			_surf("canvas").c.append(_dye)
		mat = "canvas"
	var s := _surf(mat)
	for k in order:
		s.v.append(pts[k])
		s.n.append(ns[k])
		s.uv.append(tuv[k])
	if mat == "pane":
		if not s.has("c"):
			s.c = PackedColorArray()
		for k in 3:
			s.c.append(glass)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: String, uvs: Array = [], normals: Array = []) -> void:
	if uvs.size() == 4:
		var n3a: Array = [] if normals.size() != 4 else [normals[0], normals[1], normals[2]]
		var n3b: Array = [] if normals.size() != 4 else [normals[0], normals[2], normals[3]]
		tri(a, b, c, mat, [uvs[0], uvs[1], uvs[2]], n3a)
		tri(a, c, d, mat, [uvs[0], uvs[2], uvs[3]], n3b)
	else:
		tri(a, b, c, mat, [], [] if normals.size() != 4 else [normals[0], normals[1], normals[2]])
		tri(a, c, d, mat, [], [] if normals.size() != 4 else [normals[0], normals[2], normals[3]])


## Axis-aligned (in the current frame, after rot) box centred at c.
func box(c: Vector3, size: Vector3, mat: String, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, skip_faces: int = 0) -> void:
	var b := Basis.from_euler(rot_deg * (PI / 180.0))
	var h := size * 0.5
	var corners := []
	for i in 8:
		var p := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
		corners.append(c + b * p)
	# faces: +x -x +y -y +z -z  (bit flags in skip_faces skip them)
	var faces := [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]
	var normals := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	# Wood grain follows the long side of each face: posts get upright grain,
	# beams run along their length (planar UVs would stack boards across a post).
	var grain := TownMats.is_grain(mat)
	for f in 6:
		if skip_faces & (1 << f):
			continue
		var q: Array = faces[f]
		var n: Vector3 = b * normals[f]
		var p0: Vector3 = corners[q[0]]
		var p1: Vector3 = corners[q[1]]
		var p2: Vector3 = corners[q[2]]
		var p3: Vector3 = corners[q[3]]
		if grain:
			var e1 := p1 - p0
			var e2 := p3 - p0
			if maxf(e1.length(), e2.length()) > 2.5 * minf(e1.length(), e2.length()):
				var au := (e1 if e1.length() > e2.length() else e2).normalized()
				var av := n.cross(au).normalized()
				var o := c.dot(au) * 0.37 + c.dot(av) * 0.21
				if minf(e1.length(), e2.length()) < 0.6:
					o += SOLID_WOOD
				var uvs := []
				for pp in [p0, p1, p2, p3]:
					uvs.append(Vector2((pp as Vector3).dot(au) + o, (pp as Vector3).dot(av)))
				quad(p0, p1, p2, p3, mat, uvs, [n, n, n, n])
				continue
		quad(p0, p1, p2, p3, mat, [], [n, n, n, n])
	if collide:
		_shapes.append([box_shape(size), xf * Transform3D(b, c), mat])


## As many sides as something this thin can show: nobody counts the corners of
## a coin or a curtain ring, and a room holds hundreds of them.
static func sides_for(r: float, sides: int) -> int:
	if r < 0.006:
		return mini(sides, 4)
	if r < 0.013:
		return mini(sides, 5)
	if r < 0.03:
		return mini(sides, 8)
	if r < 0.06:
		return mini(sides, 11)
	return sides


var _ball := false      # blob() is at work: smooth along the profile too


## Surface of revolution around local Y, starting at base.
## profile: Array of Vector2(radius, height). bend: sideways offset applied
## at the top, growing with (height fraction)^2 (droopy hats, crooked chimneys).
func lathe(base: Vector3, profile: Array, sides: int, mat: String, bend: Vector3 = Vector3.ZERO, collide: bool = false, uv_scale: float = 1.0, phase: float = 0.0) -> void:
	var rounded := fine > 1.0 and mat in SOFT_GOODS
	if fine > 1.0:
		sides = ceili(sides * fine)
		if rounded and profile.size() > 3:
			profile = _round_off(profile)
	var widest := 0.0
	for q: Vector2 in profile:
		widest = maxf(widest, q.x)
	sides = sides_for(widest, sides)
	var top_h: float = (profile[profile.size() - 1] as Vector2).y
	var bottom_h: float = (profile[0] as Vector2).y
	var span := maxf(top_h - bottom_h, 0.001)
	var rings: Array = []
	var dist_along := 0.0
	var vs: Array = []
	for k in profile.size():
		var pr: Vector2 = profile[k]
		if k > 0:
			dist_along += pr.distance_to(profile[k - 1])
		vs.append(dist_along)
		var t := (pr.y - bottom_h) / span
		var off := bend * t * t
		var ring := []
		for i in sides + 1:
			var a := TAU * float(i) / sides + phase
			ring.append(base + off + Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x))
		rings.append(ring)
	var max_r := 0.0
	for pr in profile:
		max_r = maxf(max_r, (pr as Vector2).x)
	var circ := TAU * max_r
	var grain := TownMats.is_grain(mat)
	# Living things are round along the profile too; turned stone keeps its edges.
	var soft: Array[Vector2] = []
	if mat in SOFT or rounded or _ball:
		for k in profile.size():
			var q0: Vector2 = profile[maxi(k - 1, 0)]
			var q1: Vector2 = profile[mini(k + 1, profile.size() - 1)]
			soft.append(Vector2(q1.y - q0.y, -(q1.x - q0.x)).normalized())
	for k in profile.size() - 1:
		var r0: Array = rings[k]
		var r1: Array = rings[k + 1]
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()   # (radial, up) outward
		for i in sides:
			var a0 := TAU * float(i) / sides + phase
			var a1 := TAU * float(i + 1) / sides + phase
			var n0 := Vector3(cos(a0) * slope.x, slope.y, sin(a0) * slope.x)
			var n1 := Vector3(cos(a1) * slope.x, slope.y, sin(a1) * slope.x)
			var u0 := circ * float(i) / sides * uv_scale
			var u1 := circ * float(i + 1) / sides * uv_scale
			var v0: float = vs[k] * uv_scale
			var v1: float = vs[k + 1] * uv_scale
			var luv := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
			if grain:
				# wood: grain runs up the post / barrel staves, not around it
				var sw := SOLID_WOOD if circ < 1.6 else 0.0
				luv = [Vector2(v0 + sw, u0), Vector2(v0 + sw, u1), Vector2(v1 + sw, u1), Vector2(v1 + sw, u0)]
			if not soft.is_empty():
				var s0 := soft[k]
				var s1 := soft[k + 1]
				quad(r0[i], r0[i + 1], r1[i + 1], r1[i], mat, luv, [Vector3(cos(a0) * s0.x, s0.y, sin(a0) * s0.x), Vector3(cos(a1) * s0.x, s0.y, sin(a1) * s0.x),
					Vector3(cos(a1) * s1.x, s1.y, sin(a1) * s1.x), Vector3(cos(a0) * s1.x, s1.y, sin(a0) * s1.x)])
				continue
			quad(r0[i], r0[i + 1], r1[i + 1], r1[i], mat, luv, [n0, n1, n1, n0])
	if collide:
		_shapes.append([cyl_shape(max_r, span), xf * Transform3D(Basis(), base + Vector3(0, bottom_h + span / 2, 0)), mat])


## A profile with a point more between every two, on a curve through them.
static func _round_off(profile: Array) -> Array:
	var out := []
	var n := profile.size()
	for k in n - 1:
		var a: Vector2 = profile[k]
		var b: Vector2 = profile[k + 1]
		out.append(a)
		if a.distance_to(b) < 0.012 or a.x == 0.0 and a.y == b.y or b.x == 0.0 and a.y == b.y:
			continue        # a crisp lip, or the flat of a foot or lid
		var m := a.cubic_interpolate(b, profile[maxi(k - 1, 0)], profile[mini(k + 2, n - 1)], 0.5)
		out.append(Vector2(maxf(m.x, 0.0), m.y))
	out.append(profile[n - 1])
	return out


func cyl(base: Vector3, radius: float, height: float, mat: String, sides: int = 10, top_radius: float = -1.0, collide: bool = false, caps: bool = true) -> void:
	var tr := radius if top_radius < 0.0 else top_radius
	var prof := [Vector2(radius, 0), Vector2(tr, height)]
	if caps:
		prof = [Vector2(0, 0), Vector2(radius, 0)] + prof + [Vector2(0, height)]
	lathe(base, prof, sides, mat, Vector3.ZERO, collide)


## Rounded lump (bushes, canopies, stones, flower heads).
func blob(c: Vector3, radii: Vector3, mat: String, sides: int = 8, rings: int = 5) -> void:
	var prof := []
	if fine > 1.0:
		rings = ceili(rings * fine)
	if maxf(radii.x, radii.y) < 0.03:
		rings = mini(rings, 4)
	for k in rings + 1:
		var a := -PI / 2 + PI * float(k) / rings
		prof.append(Vector2(cos(a) * radii.x, sin(a) * radii.y))
	push(Transform3D(Basis().scaled(Vector3(1, 1, radii.z / maxf(radii.x, 0.001))), c))
	_ball = true      # round whatever it is made of: flat rings showed as bands of light and shade
	lathe(Vector3.ZERO, prof, sides, mat)
	_ball = false
	pop()


## Gable roof over a w x d footprint (ridge along local X), eaves at y0.
## pitch = rise / half-depth. sag pulls the ridge down in the middle, flare
## lifts the eave corners: both make it look hand-built.
func gable_roof(c: Vector3, w: float, d: float, y0: float, pitch: float, mat: String, overhang: float = 0.6,
		sag: float = 0.15, flare: float = 0.2, thick: float = 0.22, gable_mat: String = "", collide: bool = true, tuck := Vector2.ZERO) -> float:
	## tuck: past x = tuck.x the eaves reach only tuck.y out (rooms stand under there).
	var hw := w / 2 + overhang
	var hd := d / 2 + overhang
	var rise := (d / 2) * pitch
	var at := []      # where the columns stand
	for i in 9:
		at.append([-hw + 2.0 * hw * i / 8.0, 0.0 if tuck.y == 0.0 or -hw + 2.0 * hw * i / 8.0 < tuck.x else 1.0 - tuck.y / hd])
	if tuck.y > 0.0:
		at.append_array([[tuck.x, 0.0], [tuck.x, 1.0 - tuck.y / hd]])
		at.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or p[0] == q[0] and p[1] < q[1])
	var segs_x := at.size() - 1
	var segs_s := 5
	var slope_len := sqrt(hd * hd + (rise + overhang * pitch) * (rise + overhang * pitch))
	var hull_pts := PackedVector3Array()
	for side in [-1.0, 1.0]:
		var grid := []
		for i in segs_x + 1:
			var x: float = at[i][0]
			var tx := (x + hw) / (2.0 * hw)
			var ridge_y := y0 + rise - sag * sin(PI * tx)
			var row := []
			for j in segs_s + 1:
				var s := lerpf(at[i][1], 1.0, float(j) / segs_s)          # 0 at the eave, 1 at the ridge
				var z: float = side * hd * (1.0 - s)
				var eave_y := y0 - overhang * pitch + flare * pow(absf(tx * 2.0 - 1.0), 3.0)
				# Slight concave curve: steeper near the ridge, flatter at the eave.
				var y := lerpf(eave_y, ridge_y, s * s * 0.35 + s * 0.65)
				row.append(c + Vector3(x, y, z))
			grid.append(row)
		for i in segs_x:
			for j in segs_s:
				var a: Vector3 = grid[i][j]
				var b: Vector3 = grid[i + 1][j]
				var cc: Vector3 = grid[i + 1][j + 1]
				var dd: Vector3 = grid[i][j + 1]
				var u0: float = at[i][0]
				var u1: float = at[i + 1][0]
				if u0 == u1:
					continue
				var v0 := slope_len * float(j) / segs_s
				var v1 := slope_len * float(j + 1) / segs_s
				var up := (b - a).cross(dd - a).normalized()
				if up.y < 0.0:
					up = -up
				quad(a, b, cc, dd, mat, [Vector2(u0 * side, v0), Vector2(u1 * side, v0), Vector2(u1 * side, v1), Vector2(u0 * side, v1)], [up, up, up, up])
				# underside (ceiling), plain boards
				var dn := Vector3(0, -thick, 0)
				quad(a + dn, dd + dn, cc + dn, b + dn, "wood_dark", [], [-up, -up, -up, -up])
		# eave fascia
		for i in segs_x:
			var a: Vector3 = grid[i][0]
			var b: Vector3 = grid[i + 1][0]
			var out := Vector3(0, 0, side) if at[i][0] != at[i + 1][0] else Vector3.RIGHT
			quad(a, b, b + Vector3(0, -thick, 0), a + Vector3(0, -thick, 0), "wood_dark", [], [out, out, out, out])
		for i in [0, segs_x]:
			for j in segs_s + 1:
				hull_pts.append(xf * (grid[i][j] as Vector3))
		# verge boards at the gable ends
		for i in [0, segs_x]:
			var out := Vector3(-1 if i == 0 else 1, 0, 0)
			for j in segs_s:
				var a: Vector3 = grid[i][j]
				var b: Vector3 = grid[i][j + 1]
				quad(a, b, b + Vector3(0, -thick, 0), a + Vector3(0, -thick, 0), "wood_dark", [], [out, out, out, out])
	# Gable triangles closing the attic.
	if gable_mat != "":
		for sx in [-1.0, 1.0]:
			var x: float = sx * w / 2
			var out := Vector3(sx, 0, 0)
			var tx := (x + hw) / (2.0 * hw)
			var top := y0 + rise - sag * sin(PI * tx)
			var foot := y0 - overhang * pitch + flare * pow(absf(tx * 2.0 - 1.0), 3.0)
			# Under the slope's own curve, or the wall shows through the roof.
			var edge := []
			var s0 := overhang / hd
			for j in segs_s + 1:
				var s := lerpf(s0, 1.0, float(j) / segs_s)
				# the slope is straight between its rows, so read it between them
				var row := minf(floorf(s * segs_s), segs_s - 1.0)
				var a := row / segs_s
				var e := (row + 1.0) / segs_s
				var y := lerpf(lerpf(foot, top, a * a * 0.35 + a * 0.65), lerpf(foot, top, e * e * 0.35 + e * 0.65), (s - a) * segs_s)
				edge.append(Vector2(hd * (1.0 - s), maxf(y0, y - 0.08)))
			for side: float in [-1.0, 1.0]:
				for j in segs_s:
					var a: Vector2 = edge[j]
					var b: Vector2 = edge[j + 1]
					var q := [c + Vector3(x, y0, side * a.x), c + Vector3(x, y0, side * b.x), c + Vector3(x, b.y, side * b.x), c + Vector3(x, a.y, side * a.x)]
					quad(q[0], q[1], q[2], q[3], gable_mat, [], [out, out, out, out])
					var in_ := Vector3(-sx * 0.3, 0, 0)
					quad(q[0] + in_, q[1] + in_, q[2] + in_, q[3] + in_, "plaster", [], [-out, -out, -out, -out])
	if collide:
		_shapes.append([hull_shape(hull_pts), Transform3D.IDENTITY, mat])
	return y0 + rise


## Conical / witch-hat roof. bend tips the point over (droop), flare kicks the eave out.
func cone_roof(c: Vector3, radius: float, height: float, mat: String, sides: int = 12, bend: Vector3 = Vector3.ZERO, flare: float = 0.35) -> void:
	var prof := [Vector2(0.0, -0.2), Vector2(radius + flare, -0.2), Vector2(radius + flare, 0.0)]
	for k in range(1, 9):
		var t := float(k) / 8.0
		var r := (radius + flare * (1.0 - t) * (1.0 - t) * 2.0 - flare) * pow(1.0 - t, 0.9) + flare * pow(1.0 - t, 3.0)
		prof.append(Vector2(maxf(r, 0.0), height * t))
	lathe(c, prof, sides, mat, bend, false, 1.0)


## Smooth curving tube along points (tree trunks, branches, vines, iron scrolls).
## Ends thicker than a finger are closed (open: leave them, there is something inside to see).
func tube(points: Array, radii: Array, mat: String, sides: int = 7, open := false) -> void:
	var grain := TownMats.is_grain(mat) or mat.begins_with("boards")
	if fine > 1.0:
		sides = ceili(sides * fine)
	sides = sides_for((radii.max() as float), sides)
	var n := points.size()
	var prev_ring: Array = []
	var prev_v := 0.0
	var v := 0.0
	var ref := Vector3.RIGHT
	for k in n:
		var p: Vector3 = points[k]
		var dir: Vector3
		if k == 0:
			dir = (points[1] as Vector3) - p
		elif k == n - 1:
			dir = p - (points[k - 1] as Vector3)
		else:
			dir = (points[k + 1] as Vector3) - (points[k - 1] as Vector3)
		dir = dir.normalized()
		if absf(dir.dot(ref)) > 0.9:
			ref = Vector3.FORWARD
		var side := dir.cross(ref).normalized()
		var up := side.cross(dir).normalized()
		ref = up
		if k > 0:
			v += p.distance_to(points[k - 1])
		var ring := []
		for i in sides + 1:
			var a := TAU * float(i) / sides
			var nrm := side * cos(a) + up * sin(a)
			ring.append([p + nrm * float(radii[k]), nrm])
		if k > 0:
			var circ := TAU * float(radii[0] if "bark" in mat else radii[k])   # bark narrows with the limb, without steps
			for i in sides:
				var a0: Array = prev_ring[i]
				var a1: Array = prev_ring[i + 1]
				var b1: Array = ring[i + 1]
				var b0: Array = ring[i]
				var tuv := [Vector2(circ * i / sides, prev_v), Vector2(circ * (i + 1) / sides, prev_v), Vector2(circ * (i + 1) / sides, v), Vector2(circ * i / sides, v)]
				if grain:
					var sw := SOLID_WOOD
					tuv = [Vector2(prev_v + sw, circ * i / sides), Vector2(prev_v + sw, circ * (i + 1) / sides), Vector2(v + sw, circ * (i + 1) / sides), Vector2(v + sw, circ * i / sides)]
				quad(a0[0], a1[0], b1[0], b0[0], mat, tuv, [a0[1], a1[1], b1[1], b0[1]])
		if not open and k in [0, n - 1] and float(radii[k]) > 0.015 and (points[0] as Vector3).distance_to(points[n - 1]) > float(radii[k]) * 0.5:
			var out := -dir if k == 0 else dir
			var flat := func(q: Array) -> Vector2: return Vector2((SOLID_WOOD if grain else 0.0) + v + (q[1] as Vector3).dot(side) * float(radii[k]), (q[1] as Vector3).dot(up) * float(radii[k]))
			for i in range(1, sides - 1):
				tri(ring[0][0], ring[i][0], ring[i + 1][0], mat, [flat.call(ring[0]), flat.call(ring[i]), flat.call(ring[i + 1])], [out, out, out])
		prev_ring = ring
		prev_v = v


## A living fire (art/shaders/flame.gdshader): foot at `at`, one card that turns
## to the viewer. Material keys "flame" or, for the gates, "g_flame".
func flame(at: Vector3, width: float, height: float, mat := "flame") -> void:
	var s := _surf(mat)
	var p := xf * at
	var w := width * 0.5
	for c: Vector2 in [Vector2(-w, 0), Vector2(-w, height), Vector2(w, height), Vector2(-w, 0), Vector2(w, height), Vector2(w, 0)]:
		s.v.append(p)
		s.n.append(Vector3.UP)
		s.uv.append(c)
	if height >= BIG_FIRE and mat == "flame":
		_fires.append([p + Vector3(0, height * 0.5, 0), maxf(w * 0.8, 0.2), height])


## Flames from this size on hide a face: they get a body nobody bumps into, for whoever looks for a clear view (TalkView).
const BIG_FIRE := 0.45
var _fires: Array = []

## A clay pot standing at `at` (pottery.gd: shapes, options). Every seed is a
## different pot. Tall ones can be bumped into.
func pot(kind: String, at: Vector3, seed_value: int, size := 1.0, opts := {}, yaw := 0.0, lean_deg := Vector3.ZERO) -> void:
	var d := Pottery.design(kind, seed_value, opts)
	pottery.add(kind, xf * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_euler(lean_deg * (PI / 180.0)) * Basis.from_scale(Vector3.ONE * size), at), seed_value, opts)
	var tall: float = d.h * size
	if d.plant != "":
		var r: float = Pottery._at(d.p, d.h * 0.9).x * size
		var k := clampf(r / 0.2, 0.55, 1.5)
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_value
		herb(d.plant, at + Vector3(0, tall * 0.80, 0), k * (0.85 if d.plant == "bush" else 1.0), yaw, Herbs.petal(dice))
		if r > 0.2 and d.plant != "bush":
			for q in 3:
				var a := yaw + TAU * q / 3.0
				herb(d.plant if q else "flowers", at + Vector3(cos(a) * r * 0.5, tall * 0.80, sin(a) * r * 0.5), k * 0.8, a, Herbs.petal(dice))
	if opts.get("collide", true) and tall > 0.5 and not opts.has("lying") and opts.get("broken", 0.0) < 0.6:
		var wide := 0.0
		for q: Vector2 in d.p:
			wide = maxf(wide, q.x)
		add_shape(cyl_shape(wide * size * 0.9, tall), Transform3D(Basis(), at + Vector3(0, tall * 0.5, 0)))


## box() for stone: real hewn blocks with uneven edges (stones.gd), one or a
## whole pier of them. mat is the wall's key ("stone", "ancient"...).
func hewn(c: Vector3, size: Vector3, mat: String, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, crumble := 0.0) -> void:
	Stones.solid(self, c, size, mat, rot_deg, collide, crumble)


## mat: what it is made of, for footsteps (ground_underfoot.gd). Left out, it is
## what was drawn last. "=bridge" names the sound itself.
## shape: a Shape3D, or what box_shape() and the others give off the main thread.
func add_shape(shape: Variant, local: Transform3D, mat := "") -> void:
	_shapes.append([shape, xf * local, mat if mat != "" else _last_key])


# --- Collision shapes ------------------------------------------------------------
# A mesh may be drawn on a worker (a castle while the loading screen plays), but
# the physics server makes shapes on the main thread only. Off it these give a
# note of the shape, and real_shape() makes it when the mesh is committed.

static func _aside() -> bool:
	return OS.get_thread_caller_id() != OS.get_main_thread_id()


static func box_shape(size: Vector3) -> Variant:
	if _aside():
		return ["box", size]
	var s := BoxShape3D.new()
	s.size = size
	return s


static func cyl_shape(radius: float, height: float) -> Variant:
	if _aside():
		return ["cyl", radius, height]
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return s


static func hull_shape(points: PackedVector3Array) -> Variant:
	if _aside():
		return ["hull", points]
	var s := ConvexPolygonShape3D.new()
	s.points = points
	return s


static func real_shape(s: Variant) -> Shape3D:
	if s is Shape3D:
		return s
	match String(s[0]):
		"box": return box_shape(s[1])
		"cyl": return cyl_shape(s[1], s[2])
		_: return hull_shape(s[1])


## Every commit of these meshes ends its rugs here.
func commit_rugs(parent: Node) -> void:
	for r: Array in rugs:
		Underfoot.patch(parent, r[0], r[1], "carpet")
	rugs.clear()


func is_empty() -> bool:
	return _surfaces.is_empty() and _shapes.is_empty() and pottery.is_empty()


## Builds the nodes. Returns the MeshInstance3D (or null if no geometry).
## Little garden plants (scripts/plants/herbs.gd), placed in the current frame
## and added to the scene by commit().
var herbs := Herbs.new()

func herb(kind: String, at: Vector3, size := 1.0, yaw := 0.0, tint := Color(0.95, 0.62, 0.72)) -> void:
	herbs.add(kind, xf * Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), tint)


func _add_surface(am: ArrayMesh, key: String, s: Dictionary, colors := PackedColorArray()) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = s.v
	arr[Mesh.ARRAY_NORMAL] = s.n
	arr[Mesh.ARRAY_TEX_UV] = s.uv
	if not colors.is_empty():
		arr[Mesh.ARRAY_COLOR] = colors
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(am.get_surface_count() - 1, _mats_ready[key] if _mats_ready.has(key) else TownMats.get_mat(key))
	am.surface_set_name(am.get_surface_count() - 1, key)


func _add_merged(am: ArrayMesh, name: String, keys: Array) -> void:
	var all := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array()}
	var colors := PackedColorArray()
	for key: String in keys:
		if _surfaces.has(key):
			var s: Dictionary = _surfaces[key]
			for part: String in ["v", "n", "uv"]:
				all[part].append_array(s[part])
			var c := PackedColorArray()
			c.resize(s.v.size())
			c.fill(TownMats.look_color(key))
			colors.append_array(c)
	if not colors.is_empty():
		_add_surface(am, name, all, colors)


func part_stones() -> TownMesh:
	stones = TownMesh.new()
	plain_stones = TownMesh.new()
	return self


func commit_stones(parent: Node, node_name: String, see_to: float) -> void:
	if stones == null or stones._surfaces.is_empty():
		return
	var near := stones.commit(parent, node_name + "Stones", false)
	near.visibility_range_end = STONES_RANGE
	var far := plain_stones.commit(parent, node_name + "Plain", false)
	far.visibility_range_begin = STONES_RANGE
	far.visibility_range_end = see_to
	far.custom_aabb = near.mesh.get_aabb()      # so they change places at the same moment
	var shade := MeshInstance3D.new()
	shade.name = node_name + "Shade"
	shade.mesh = far.mesh
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.visibility_range_end = see_to
	parent.add_child(shade)


## Shaders whose surfaces can share one shadow: opaque, one-sided, standing still.
const SOLID := ["town_surface", "town_surfaces", "toon_soft", "pottery", "door", "drystone", "monument", "unfallen_soil", "lantern_glass", "wares",
	"great_bark", "weathered_wood", "log_end", "heart_bark", "rock_prop_pbr", "cave_rock", "croft"]

static func _is_solid(m: Material) -> bool:
	return m is ShaderMaterial and m.shader != null and m.shader.resource_path.get_file().get_basename() in SOLID


## Gives a mesh made of `surfaces` (as in a TownMesh, each named after its key)
## one plain shape to cast its shadow with. See one_shadow.
static func cast_as_one(mi: MeshInstance3D, surfaces: Dictionary) -> void:
	var from := mi.mesh as ArrayMesh
	var all := PackedVector3Array()
	var joined := 0
	var own: Array[int] = []            # those that must cast as they are (cloth, leaves)
	var has_metals := false
	for i in from.get_surface_count():
		has_metals = has_metals or from.surface_get_name(i) == "metals"
	for i in from.get_surface_count():
		var key := from.surface_get_name(i)
		if key == "goods" or key in TownMats.JOINED:
			for k: String in surfaces:
				var with := TownMats.joined(k) if surfaces[k].get("c", PackedColorArray()).is_empty() else ""
				if with == key or key == "goods" and with == "metals" and not has_metals:
					all.append_array(surfaces[k].v)
			joined += 1
		elif _is_solid(from.surface_get_material(i)):
			all.append_array(surfaces[key].v)
			joined += 1
		else:
			own.append(i)
	if joined == 0 or joined + own.size() < 2 and surfaces.size() < 2:
		return
	if _shade == null:
		_shade = StandardMaterial3D.new()
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = all
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, _shade)
	for i in own:
		var s: Dictionary = surfaces[from.surface_get_name(i)]
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		arr[Mesh.ARRAY_COLOR] = s.c if s.has("c") and s.c.size() == s.v.size() else null
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, from.surface_get_material(i))
	var twin := MeshInstance3D.new()
	twin.name = "Shadow"
	twin.mesh = am
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(twin)

static var _shade: StandardMaterial3D

## commit() for things spread over the whole town (lamps, street props): one
## mesh per square of `cell` metres, so only the squares in view are drawn and
## only the near ones cast a shadow.
func commit_in_squares(parent: Node, node_name: String, cell: float, see_to := 0.0, fine_to := 0.0) -> void:
	var parts := _into_squares(cell, fine_to)
	for sq: Vector2i in parts:
		_commit_square(parent, "%s_%d_%d" % [node_name, sq.x, sq.y], parts[sq], see_to, fine_to)
	commit(parent, node_name)      # what is left: shapes, plants, pots


## commit_in_squares(), sorted on a worker and set down a square at a time while a loading screen is up.
func commit_in_squares_paced(parent: Node, node_name: String, cell: float, see_to := 0.0, fine_to := 0.0) -> void:
	var out: Array = [{}]
	await Pace.on_worker(func() -> void: out[0] = _into_squares(cell, fine_to), "town mesh: squares")
	for sq: Vector2i in out[0]:
		if not is_instance_valid(parent):
			return
		_commit_square(parent, "%s_%d_%d" % [node_name, sq.x, sq.y], out[0][sq], see_to, fine_to)
		await Pace.rest("town mesh: square")
	if is_instance_valid(parent):
		commit(parent, node_name)


## Square -> [its TownMesh, the little things in it (TownMesh, or null)]. Pure work.
func _into_squares(cell: float, fine_to: float) -> Dictionary:
	var parts := {}      # Vector2i -> TownMesh
	for key: String in _surfaces:
		var s: Dictionary = _surfaces[key]
		var v: PackedVector3Array = s.v
		var n: PackedVector3Array = s.n
		var uv: PackedVector2Array = s.uv
		var c: PackedColorArray = s.get("c", PackedColorArray())
		var runs := {}      # square -> its triangles, first corners
		for t in range(0, v.size(), 3):
			var sq := Vector2i(floori(v[t].x / cell), floori(v[t].z / cell))
			if not runs.has(sq):
				runs[sq] = PackedInt32Array()
			runs[sq].append(t)
		for sq: Vector2i in runs:
			if not parts.has(sq):
				parts[sq] = TownMesh.new()
				(parts[sq] as TownMesh).one_shadow = true
			var o := (parts[sq] as TownMesh)._surf(key)
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var pu := PackedVector2Array()
			var pc := PackedColorArray()
			for t: int in runs[sq]:
				for k in 3:
					pv.append(v[t + k])
					pn.append(n[t + k])
					pu.append(uv[t + k])
					if t + k < c.size():
						pc.append(c[t + k])
			o.v = pv
			o.n = pn
			o.uv = pu
			if not pc.is_empty():
				o.c = pc
	_surfaces.clear()
	for sq: Vector2i in parts:
		var whole: TownMesh = parts[sq]
		var fine: TownMesh = whole._take_fine() if fine_to > 0.0 else null
		parts[sq] = [whole, fine if fine and not fine._surfaces.is_empty() else null]
	return parts


func _commit_square(parent: Node, node_name: String, part: Array, see_to: float, fine_to: float) -> void:
	for k in [1, 0]:
		if part[k] == null:
			continue
		var mi := (part[k] as TownMesh).commit(parent, node_name + ("Fine" if k == 1 else ""))
		if mi:
			mi.visibility_range_end = fine_to if k == 1 else see_to
			if mi.has_node("Shadow"):
				(mi.get_node("Shadow") as MeshInstance3D).visibility_range_end = mi.visibility_range_end


## Takes out every material there is little of (a rope, a ring, a book: under FINE square metres of it all
## told). Each costs a draw of its own however small it is, and from across the town none of it shows.
func _take_fine() -> TownMesh:
	const FINE := 2.6
	var out := TownMesh.new()
	out.one_shadow = true
	for key: String in _surfaces.keys():
		var v: PackedVector3Array = _surfaces[key].v
		var area := 0.0
		for t in range(0, v.size(), 3):
			area += (v[t + 1] - v[t]).cross(v[t + 2] - v[t]).length() * 0.5
			if area > FINE:
				break
		if area <= FINE:
			out._surfaces[key] = _surfaces[key]
			_surfaces.erase(key)
	return out


## goods_range > 0: small wares (TownMats.GOODS, SMALL) go into a second mesh,
## node_name + "Goods", without shadows and not drawn beyond that distance.
func commit(parent: Node, node_name: String, cast_shadows: bool = true, goods_range := 0.0) -> MeshInstance3D:
	return _commit_nodes(parent, node_name, cast_shadows, goods_range, _meshes(goods_range) if not _surfaces.is_empty() else [])


## commit(), with the meshes made on a worker while a loading screen is up
## (a furnished house is a long piece of work). Await it.
func commit_paced(parent: Node, node_name: String, cast_shadows: bool = true, goods_range := 0.0) -> MeshInstance3D:
	var made: Array = []
	if not _surfaces.is_empty():
		# materials are looked up here: TownMats fills its table as it goes
		for key: String in _surfaces:
			_mats_ready[key] = TownMats.get_mat(key)
		for name: String in ["goods"] + TownMats.JOINED:
			_mats_ready[name] = TownMats.get_mat(name)
		var out: Array = [[]]
		await Pace.on_worker(func() -> void: out[0] = _meshes(goods_range), "town mesh: surfaces")
		made = out[0]
		_mats_ready.clear()
	if is_instance_valid(parent) and not pottery.pots.is_empty():
		TownMats.get_mat("pottery")
		await pottery.flush(parent, node_name)
	if not is_instance_valid(parent):
		_surfaces.clear()
		_shapes.clear()
		return null
	return _commit_nodes(parent, node_name, cast_shadows, goods_range, made)


const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var _mats_ready := {}   # key -> material, looked up before a worker builds the meshes


## The meshes alone (pure work, safe on a worker): [main, small goods].
func _meshes(goods_range: float) -> Array:
	var am := ArrayMesh.new()
	var small := ArrayMesh.new() if goods_range > 0.0 else am
	var joined := {}      # material -> the surfaces it draws at once
	for key: String in _surfaces:
		var with := TownMats.joined(key) if _surfaces[key].get("c", PackedColorArray()).is_empty() else ""
		if with == "metals" and small == am:
			with = "goods"
		if with == "":
			_add_surface(small if key in TownMats.SMALL else am, key, _surfaces[key], _surfaces[key].get("c", PackedColorArray()))
		elif not joined.has(with):
			joined[with] = [key]
		else:
			joined[with].append(key)
	for with: String in joined:
		_add_merged(small if with == "goods" else am, with, joined[with])
	return [am, small]


func _commit_nodes(parent: Node, node_name: String, cast_shadows: bool, goods_range: float, made: Array) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	if not made.is_empty():
		var am: ArrayMesh = made[0]
		var small: ArrayMesh = made[1]
		mi = MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif one_shadow:
			cast_as_one(mi, _surfaces)
		parent.add_child(mi)
		if small != am and small.get_surface_count() > 0:
			var gi := MeshInstance3D.new()
			gi.name = node_name + "Goods"
			gi.mesh = small
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.visibility_range_end = goods_range
			parent.add_child(gi)
	if not _shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		for sh in _shapes:
			var cs := CollisionShape3D.new()
			cs.shape = real_shape(sh[0])
			cs.transform = sh[1]
			Underfoot.tag(cs, sh[2])
			body.add_child(cs)
		parent.add_child(body)
	if not _fires.is_empty():
		var fires := StaticBody3D.new()
		fires.name = node_name + "Flames"
		fires.collision_layer = TalkView.FIRE
		fires.collision_mask = 0
		for f: Array in _fires:
			var cs := CollisionShape3D.new()
			cs.shape = cyl_shape(f[1], f[2])
			cs.position = f[0]
			fires.add_child(cs)
		parent.add_child(fires)
		_fires.clear()
	commit_rugs(parent)
	herbs.commit(parent)
	pottery.commit(parent, node_name)
	_surfaces.clear()
	_shapes.clear()
	return mi
