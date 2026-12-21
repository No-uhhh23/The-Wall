class_name BeyondShapes
extends RefCounted

const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
## Hand-shaped, organic meshes for the regions beyond the Wall, built from
## code (no plain cylinders or cones): banded sandstone hoodoos, columnar
## basalt, crusted lava vents with glowing magma, desert succulents, a
## half-buried giant's ribcage, glass-leaved trees and stacked stone spires.
##
## Every builder returns an ArrayMesh; surfaces are keyed by the materials
## passed in, so BeyondScatter can swap them for the shared look later.
## Two helpers do the work: lathe() turns a wobbly profile around an axis
## (no two angles alike), tube() sweeps a tapering ring along a curve.


## Revolves `rings` ([y, radius, Color, optional Vector2 xz offset]) around
## the Y axis. `wobble` pushes each vertex in and out with 3D noise,
## `flutes`/`flute_amt` add vertical ribs (cactus), `faceted` keeps hard
## edges (rock). The top ring is closed with a low dome.
static func lathe(rings: Array, sides: int, seed_value: int, wobble := 0.12, flutes := 0, flute_amt := 0.0, faceted := true, jitter := 0.25, dome := true) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.55
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var angles: Array[float] = []
	for k in sides:
		angles.append((k + rng.randf_range(-jitter, jitter)) * TAU / sides)
	var grid: Array = []   # [ring][side] -> Vector3
	for ring: Array in rings:
		var y: float = ring[0]
		var r: float = ring[1]
		var off: Vector2 = ring[3] if ring.size() > 3 else Vector2.ZERO
		var row: Array = []
		for k in sides:
			var a := angles[k]
			var d := Vector3(cos(a), 0.0, sin(a))
			var rr := r * (1.0 + wobble * n.get_noise_3d(d.x * 2.0, y * 0.35, d.z * 2.0))
			if flutes > 0:
				rr *= 1.0 + flute_amt * cos(a * flutes)
			row.append(Vector3(off.x + d.x * rr, y, off.y + d.z * rr))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		var c0: Color = rings[i][2]
		var c1: Color = rings[i + 1][2]
		for k in sides:
			var k2 := (k + 1) % sides
			var a: Vector3 = grid[i][k]
			var b: Vector3 = grid[i][k2]
			var c: Vector3 = grid[i + 1][k2]
			var d: Vector3 = grid[i + 1][k]
			_tri(st, a, b, c, c0, c0, c1)
			_tri(st, a, c, d, c0, c1, c1)
	# Dome over the top ring.
	var top: Array = rings[rings.size() - 1]
	var tc: Color = top[2]
	var centre := Vector3.ZERO
	for v: Vector3 in grid[rings.size() - 1]:
		centre += v
	centre /= sides
	centre.y += float(top[1]) * 0.3
	for k in (sides if dome else 0):
		_tri(st, grid[rings.size() - 1][k], grid[rings.size() - 1][(k + 1) % sides], centre, tc, tc, tc)
	if not faceted:
		st.index()
	st.generate_normals()
	return st.commit()


## Sweeps a ring of `sides` along `pts`, radius `radii[i]` at each point.
## Ends are capped. Colours per point (or one colour for all).
static func tube(pts: Array, radii: Array, sides: int, color: Variant, seed_value := 0, wobble := 0.0) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in pts.size():
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side: Vector3
		if prev_side == Vector3.ZERO:
			var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			side = ref.cross(t).normalized()
		else:
			side = (prev_side - t * prev_side.dot(t)).normalized()   # carried along, no twist
		prev_side = side
		var up := t.cross(side).normalized()
		var row: Array = []
		for k in sides:
			var a := k * TAU / sides
			var dir := side * cos(a) + up * sin(a)
			var r: float = radii[i] * (1.0 + wobble * n.get_noise_3dv(p * 0.7 + dir))
			row.append(p + dir * r)
		rings.append(row)
	for i in pts.size() - 1:
		var c0: Color = color[i] if color is Array else color
		var c1: Color = color[i + 1] if color is Array else color
		for k in sides:
			var k2 := (k + 1) % sides
			_tri(st, rings[i][k], rings[i + 1][k2], rings[i][k2], c0, c1, c0)
			_tri(st, rings[i][k], rings[i + 1][k], rings[i + 1][k2], c0, c1, c1)
	var ce: Color = color[pts.size() - 1] if color is Array else color
	var cs: Color = color[0] if color is Array else color
	for k in sides:
		_tri(st, pts[pts.size() - 1], rings[pts.size() - 1][(k + 1) % sides], rings[pts.size() - 1][k], ce, ce, ce)
		_tri(st, pts[0], rings[0][k], rings[0][(k + 1) % sides], cs, cs, cs)
	st.index()
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


## Joins [mesh, Transform3D or Vector3, material] parts, one surface per material.
static func compose(parts: Array) -> ArrayMesh:
	var by_mat := {}
	var order: Array = []
	for part in parts:
		var mat: Material = part[2]
		if not by_mat.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[mat] = st
			order.append(mat)
		var xf: Transform3D = part[1] if part[1] is Transform3D else Transform3D(Basis.IDENTITY, part[1])
		(by_mat[mat] as SurfaceTool).append_from(part[0], 0, xf)
	var out := ArrayMesh.new()
	for mat in order:
		out = (by_mat[mat] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


# --- Sunscar Badlands ------------------------------------------------------

const SAND_BANDS := [Color(0.93, 0.62, 0.38), Color(0.98, 0.84, 0.64), Color(0.78, 0.38, 0.24), Color(0.9, 0.7, 0.5), Color(0.7, 0.32, 0.22)]


## A hoodoo: a pinched, banded column of soft sandstone with a wider cap
## rock it has not yet worn away. About 10-20 m tall.
static func hoodoo(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := rng.randf_range(10.0, 19.0)
	var rings: Array = []
	var y := -1.5
	var base := rng.randf_range(2.6, 3.6)
	var lean := Vector2(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
	var band := rng.randi() % SAND_BANDS.size()
	rings.append([y, base * 1.25, SAND_BANDS[band]])
	while y < h:
		var t := clampf(y / h, 0.0, 1.0)
		# Soft layers bulge, hard ones pinch: the profile steps in and out.
		var r := lerpf(base, base * 0.42, pow(t, 0.8)) * rng.randf_range(0.82, 1.12)
		var step := rng.randf_range(0.9, 2.2)
		band = (band + 1 + rng.randi() % 2) % SAND_BANDS.size()
		rings.append([y, r, SAND_BANDS[band], lean * y])
		rings.append([y + step * 0.55, r * rng.randf_range(0.86, 0.97), SAND_BANDS[band], lean * (y + step * 0.55)])
		y += step
	# Neck, then the cap rock overhanging it.
	var neck := base * 0.36
	var top := lean * h
	rings.append([h, neck, SAND_BANDS[2], top])
	var cap := rng.randf_range(1.8, 2.8)
	var cap_c := Color(0.62, 0.46, 0.4)
	rings.append([h + 0.2, cap, cap_c, top])
	rings.append([h + rng.randf_range(1.0, 1.8), cap * 1.05, cap_c, top])
	rings.append([h + rng.randf_range(2.0, 2.8), cap * 0.6, cap_c, top])
	return compose([[lathe(rings, 9, seed_value, 0.16), Vector3.ZERO, mat]])


## A tall fluted cactus with up-curving arms, a cluster of barrel cacti, or a
## spiky rosette (agave). Desert green with a few pink blooms.
static func succulent(kind: int, seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var green := Color(0.2, 0.36, 0.18)
	var pale := Color(0.34, 0.46, 0.22)
	var bloom := Color(0.95, 0.45, 0.6)
	var parts: Array = []
	match kind:
		0:
			var h := rng.randf_range(3.2, 4.6)
			var r := 0.34
			parts.append([lathe([[-0.3, r, green], [h * 0.5, r * 1.04, green], [h * 0.92, r * 0.9, pale], [h, r * 0.6, pale]], 12, seed_value, 0.03, 12, 0.14, true, 0.0), Vector3.ZERO, mat])
			for a in rng.randi_range(1, 3):
				var yaw := rng.randf() * TAU
				var d := Vector3(cos(yaw), 0.0, sin(yaw))
				var y0 := rng.randf_range(1.2, h * 0.6)
				var out := rng.randf_range(0.95, 1.35)
				var up := rng.randf_range(1.2, 2.2)
				var pts := [d * 0.1 + Vector3.UP * y0, d * (out * 0.7) + Vector3.UP * (y0 + 0.05), d * out + Vector3.UP * (y0 + 0.4),
					d * out + Vector3.UP * (y0 + up)]
				parts.append([tube(pts, [0.2, 0.21, 0.22, 0.17], 10, green, seed_value + a), Vector3.ZERO, mat])
				parts.append([lathe([[0, 0.08, bloom], [0.12, 0.1, bloom]], 5, seed_value + a, 0.3), d * out + Vector3.UP * (y0 + up + 0.12), mat])
			parts.append([lathe([[0, 0.1, bloom], [0.14, 0.12, bloom]], 5, seed_value, 0.3), Vector3.UP * (h + 0.08), mat])
		1:
			for b in rng.randi_range(3, 6):
				var r := rng.randf_range(0.25, 0.5)
				var at := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
				parts.append([lathe([[-0.2, r * 0.9, green], [r * 0.6, r * 1.1, green], [r * 1.3, r * 0.8, pale], [r * 1.6, r * 0.3, pale]], 14, seed_value + b, 0.02, 14, 0.15, true, 0.0), at, mat])
				if rng.randf() < 0.6:
					parts.append([lathe([[0, 0.07, bloom], [0.1, 0.09, bloom]], 5, b, 0.3), at + Vector3.UP * (r * 1.7), mat])
		_:
			var leaves := rng.randi_range(11, 16)
			for l in leaves:
				var yaw := l * TAU / leaves + rng.randf_range(-0.2, 0.2)
				var d := Vector3(cos(yaw), 0.0, sin(yaw))
				var rise := rng.randf_range(0.5, 1.3)
				var len := rng.randf_range(0.9, 1.5)
				var pts := [Vector3.UP * 0.1, d * len * 0.35 + Vector3.UP * (0.25 + rise * 0.4), d * len * 0.7 + Vector3.UP * (0.3 + rise * 0.75), d * len + Vector3.UP * (0.2 + rise)]
				parts.append([tube(pts, [0.12, 0.1, 0.06, 0.005], 4, [green, green, pale, pale]), Vector3.ZERO, mat])
	return compose(parts)


## Bones of something enormous, half sunk in the sand: an arched spine and
## curling ribs. `ribs` pairs.
static func ribcage(seed_value: int, ribs: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bone := Color(0.74, 0.68, 0.56)
	var old := Color(0.6, 0.5, 0.38)
	var grime := Color(0.42, 0.33, 0.24)
	var length := 3.0 * ribs + 6.0
	var spine: Array = []
	var radii: Array = []
	var cols: Array = []
	# The spine arches out of the sand and dives back in at both ends.
	for i in 15:
		var t := i / 14.0
		var z := (t - 0.5) * length
		spine.append(Vector3(sin(t * 3.0) * 0.8, -0.6 + sin(t * PI) * 4.6, z))
		radii.append(lerpf(0.62, 0.26, t) * (0.85 + 0.15 * sin(t * PI)))
		cols.append(bone.lerp(old, rng.randf() * 0.6))
	var parts: Array = [[tube(spine, radii, 9, cols, seed_value, 0.14), Vector3.ZERO, mat]]
	# Knuckled vertebrae with short spurs along the spine.
	for i in range(1, 14):
		var p: Vector3 = spine[i]
		var r: float = radii[i]
		parts.append([lathe([[-0.35, r * 1.35, bone], [0.0, r * 1.6, bone], [0.38, r * 0.85, old]], 7, seed_value + i, 0.2),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p), mat])
		parts.append([tube([p, p + Vector3(0, r * 2.4, 0.15), p + Vector3(0, r * 3.2, 0.4)], [r * 0.45, r * 0.3, r * 0.08], 5, old), Vector3.ZERO, mat])
	for i in ribs:
		var t := (i + 1.0) / (ribs + 1.0)
		var idx := int(t * 14.0)
		var root: Vector3 = spine[idx]
		var span := lerpf(4.6, 2.4, absf(t - 0.4) * 1.6) * rng.randf_range(0.9, 1.1)
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.12:
				continue   # a rib long since carried off
			var pts: Array = []
			var rr: Array = []
			var cc: Array = []
			var broken := rng.randf() < 0.25
			var steps := 6 if broken else 10
			for k in steps:
				var u := k / 9.0
				var a := u * PI * 0.9
				# Out and down in a curl, ending buried below the sand.
				pts.append(root + Vector3(side * sin(a) * span, (root.y + 1.0) * (cos(a) - 1.0) * 0.6 - u * 0.8, -u * 1.4))
				rr.append(lerpf(0.4, 0.16, u) * (1.15 if k == 0 else 1.0))
				cc.append(bone.lerp(grime, clampf(u * 1.3 - 0.2, 0.0, 1.0)))
			parts.append([tube(pts, rr, 7, cc, seed_value + i * 7, 0.16), Vector3.ZERO, mat])
	return compose(parts)


# --- Ashen Reach -----------------------------------------------------------

## Packed columns of black basalt, each its own height with a tilted,
## broken top (like a giant's causeway breaking out of the ash).
static func basalt(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts: Array = []
	var dark := Color(0.2, 0.19, 0.2)
	var radius := rng.randf_range(2.6, 4.6)
	var tall := rng.randf_range(3.5, 8.0)
	var pitch := 1.32
	var lean := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
	var n := 0
	for j in range(-5, 6):
		for i in range(-5, 6):
			var at := Vector3((i + (j & 1) * 0.5) * pitch, 0.0, j * pitch * 0.866)
			var d := Vector2(at.x, at.z).length()
			if d > radius * rng.randf_range(0.8, 1.1):
				continue
			n += 1
			# Tallest a little off centre, stepping down to the edge.
			var off := Vector2(at.x, at.z) / radius - lean
			var h := tall * pow(clampf(1.0 - off.length() * 0.75, 0.05, 1.0), 0.8) * rng.randf_range(0.7, 1.05) + rng.randf_range(0.2, 0.8)
			var r := pitch * 0.5 * rng.randf_range(0.9, 0.98)
			var rings: Array = [[-1.2, r, dark]]
			# Drums: each joint is a slight notch where the column cracked as it cooled.
			var y := 0.0
			while y < h - 0.8:
				y += rng.randf_range(0.9, 2.0)
				if y >= h - 0.3:
					break
				rings.append([y - 0.08, r, dark])
				rings.append([y, r * 0.9, dark.darkened(0.25)])
				rings.append([y + 0.08, r, dark])
			rings.append([h, r * rng.randf_range(0.92, 0.98), dark.lightened(0.1)])
			var mesh := lathe(rings, 6, seed_value * 31 + n, 0.035, 0, 0.0, true, 0.05)
			# Tilt the top so it reads as a broken face, not a lid.
			var tilt := Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
			var st := SurfaceTool.new()
			st.create_from(mesh, 0)
			var arr := st.commit_to_arrays()
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for k in v.size():
				if v[k].y > h - 0.05:
					v[k].y += v[k].x * tilt.x + v[k].z * tilt.y
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = null
			var st2 := SurfaceTool.new()
			st2.create_from_arrays(arr)
			st2.generate_normals()
			parts.append([st2.commit(), Transform3D(Basis(Vector3.UP, rng.randi_range(0, 5) * 0.12), at), mat])
	return compose(parts)


## A lava vent: a crusted cone of slag around a pool of glowing magma, with
## glowing cracks running down its flanks. `glow` is the magma material.
static func lava_vent(seed_value: int, crust: Material, glow: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var c := Color(0.16, 0.13, 0.13)
	var w := rng.randf_range(0.85, 1.3)
	var rim := rng.randf_range(3.2, 5.0)
	var mound := lathe([[-0.8, 7.5 * w, c], [0.3, 6.6 * w, c], [rim * 0.45, 4.6 * w, c], [rim * 0.85, 3.0 * w, c],
		[rim, 2.5 * w, c.lightened(0.05)], [rim + 0.12, 2.2 * w, c.lightened(0.12)], [rim - 0.4, 1.95 * w, c], [rim - 1.1, 1.7 * w, c]],
		12, seed_value, 0.22, 0, 0.0, true, 0.25, false)
	var hot := Color(1.0, 0.55, 0.2)
	var pool := lathe([[rim - 1.2, 1.9 * w, hot], [rim - 0.75, 1.75 * w, hot]], 12, seed_value + 1, 0.12, 0, 0.0, false, 0.25)
	var parts: Array = [[mound, Vector3.ZERO, crust], [pool, Vector3.ZERO, glow]]
	# A tongue of lava spilling over the lowest notch of the lip and pooling below.
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), 0.0, sin(a))
	var side := Vector3(-d.z, 0.0, d.x)
	var tongue: Array = []
	var tr: Array = []
	for s in 7:
		var u := s / 6.0
		var rad := lerpf(1.9, 7.4, u) * w
		var prof := [rim + 0.05, rim * 0.95, rim * 0.85, rim * 0.55, rim * 0.3, 0.25, 0.05]
		tongue.append(d * rad + side * sin(u * 4.0) * 0.6 + Vector3.UP * (float(prof[s]) - 0.05))
		tr.append(lerpf(0.3, 0.5, u))
	parts.append([tube(tongue, tr, 6, hot, seed_value, 0.25), Vector3.ZERO, glow])
	parts.append([lathe([[-0.2, 1.9, hot], [0.12, 1.6, hot]], 9, seed_value + 2, 0.3, 0, 0.0, false, 0.25), d * 8.4 * w + side * sin(4.0) * 0.6, glow])
	# Cracks: thin glowing seams from the lip down the slope.
	for k in rng.randi_range(4, 7):
		var ca := rng.randf() * TAU
		var cd := Vector3(cos(ca), 0.0, sin(ca))
		var cs := Vector3(-cd.z, 0.0, cd.x)
		var pts: Array = []
		for s in 5:
			var u := s / 4.0
			var rad := lerpf(2.6, 6.6, u) * w
			var t := (rad / w - 2.5) / 5.0
			var y := lerpf(rim, 0.3, clampf(t, 0.0, 1.0)) + 0.06
			pts.append(cd * rad + cs * sin(u * 5.0 + k) * 0.35 + Vector3.UP * y)
		parts.append([tube(pts, [0.12, 0.1, 0.09, 0.06, 0.02], 4, hot), Vector3.ZERO, glow])
	return compose(parts)


# --- Shimmerglass Wilds ----------------------------------------------------

## A glass-leaved tree: a pale, twisting trunk splitting into limbs, each
## ending in a spray of crystal (CrystalCluster) instead of leaves.
static func glass_tree(seed_value: int, bark: Material, crystal: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pale := Color(0.82, 0.84, 0.9)
	var h := rng.randf_range(5.0, 7.5)
	var trunk: Array = []
	var tr: Array = []
	var swirl := rng.randf() * TAU
	for i in 7:
		var t := i / 6.0
		trunk.append(Vector3(sin(t * 3.0 + swirl) * 0.35 * t, t * h - 0.4, cos(t * 2.4 + swirl) * 0.3 * t))
		tr.append(lerpf(0.42, 0.18, t))
	var parts: Array = [[tube(trunk, tr, 8, pale, seed_value, 0.1), Vector3.ZERO, bark]]
	# Flared roots.
	for k in 4:
		var a := k * TAU / 4.0 + rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), 0, sin(a))
		parts.append([tube([Vector3.UP * 0.6, d * 0.5 + Vector3.UP * 0.1, d * 1.1 + Vector3.DOWN * 0.2], [0.2, 0.14, 0.05], 5, pale), Vector3.ZERO, bark])
	var limbs := rng.randi_range(3, 5)
	for l in limbs:
		var a := l * TAU / limbs + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var base: Vector3 = trunk[rng.randi_range(3, 5)]
		var reach := rng.randf_range(1.4, 2.6)
		var tip := base + d * reach + Vector3.UP * rng.randf_range(1.0, 2.2)
		parts.append([tube([base, base.lerp(tip, 0.5) + Vector3.UP * 0.3, tip], [0.16, 0.11, 0.06], 6, pale), Vector3.ZERO, bark])
		var spray := CrystalCluster.build(seed_value * 7 + l, rng.randf_range(1.6, 2.6), 0.95)
		parts.append([spray, Transform3D(Basis(d.cross(Vector3.UP).normalized() if d.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT, -0.3), tip - Vector3.UP * 0.3), crystal])
	var crown := CrystalCluster.build(seed_value * 13, rng.randf_range(2.2, 3.2), 0.9)
	parts.append([crown, trunk[6] - Vector3.UP * 0.2, crystal])
	return compose(parts)


# --- Stonehorn Highlands ---------------------------------------------------

## A weathered stone stack: lumpy, leaning layers of rock piled into a
## pillar (replaces the old plain tapered spire). 26-34 m tall.
static func stone_stack(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rings: Array = []
	var h := rng.randf_range(24.0, 32.0)
	var y := -1.0
	var drift := Vector2.ZERO
	var w := Color.WHITE
	rings.append([y, 4.0, w])
	while y < h:
		var t := y / h
		var r := lerpf(3.4, 1.3, t) * rng.randf_range(0.85, 1.15)
		drift += Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25))
		rings.append([y, r, w, drift])
		var step := rng.randf_range(1.6, 3.6)
		rings.append([y + step * 0.75, r * rng.randf_range(0.72, 0.9), w, drift])
		y += step
	rings.append([h + 1.2, 1.7, w, drift])
	rings.append([h + 2.4, 1.0, w, drift])
	return compose([[lathe(rings, 8, seed_value, 0.22), Vector3.ZERO, mat]])


# --- Pools -----------------------------------------------------------------

## A flat, ragged-edged pool surface (lay it a hand above the ground in a
## hollow). With `pads`, lily pads float on it in a second surface.
static func pool(seed_value: int, radius: float, water: Material, pad_mat: Material = null, pads := 0, bank := Color(0, 0, 0, 0)) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var sides := 22
	var ring: Array = []
	for k in sides:
		var a := k * TAU / sides
		var d := Vector3(cos(a), 0.0, sin(a))
		ring.append(d * radius * (1.0 + 0.35 * n.get_noise_2d(d.x, d.z)))
	for k in sides:
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		var b: Vector3 = ring[(k + 1) % sides]
		var a2: Vector3 = ring[k]
		st.set_uv(Vector2(b.x, b.z) / radius * 0.5 + Vector2(0.5, 0.5))
		st.add_vertex(b)
		st.set_uv(Vector2(a2.x, a2.z) / radius * 0.5 + Vector2(0.5, 0.5))
		st.add_vertex(a2)
	var parts: Array = [[st.commit(), Vector3.ZERO, water]]
	if pad_mat and bank.a > 0.0:
		# A muddy bank sloping from just above the water down into the ground,
		# so a pool on not-quite-level ground never shows a floating edge.
		var sk := SurfaceTool.new()
		sk.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wet := bank.darkened(0.3)
		for k in sides:
			var a0: Vector3 = ring[k]
			var a1: Vector3 = ring[(k + 1) % sides]
			var i0 := a0 * 0.97 + Vector3.UP * 0.03
			var i1 := a1 * 0.97 + Vector3.UP * 0.03
			var o0 := a0 * 1.22 + Vector3.DOWN * 0.45
			var o1 := a1 * 1.22 + Vector3.DOWN * 0.45
			_tri(sk, i0, o1, i1, wet, bank, wet)
			_tri(sk, i0, o0, o1, wet, bank, bank)
		sk.generate_normals()
		parts.append([sk.commit(), Vector3.ZERO, pad_mat])
	if pad_mat and pads > 0:
		var green := Color(0.3, 0.45, 0.2)
		for p in pads:
			var a := rng.randf() * TAU
			var at := Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.35, 0.85) + Vector3.UP * 0.03
			var r := rng.randf_range(0.25, 0.55)
			# A notched disc: a lathe ring left open on one side.
			var pad := lathe([[0.0, r, green.lerp(Color(0.45, 0.5, 0.22), rng.randf())], [0.02, r * 0.97, green]], 9, seed_value + p, 0.1, 0, 0.0, true, 0.1, true)
			parts.append([pad, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, 0.3, 1)), at), pad_mat])
			if rng.randf() < 0.3:
				parts.append([lathe([[0.0, 0.08, Color(0.98, 0.9, 0.95)], [0.1, 0.12, Color(1, 0.75, 0.85)]], 6, p, 0.3), at + Vector3.UP * 0.02, pad_mat])
	return compose(parts)
