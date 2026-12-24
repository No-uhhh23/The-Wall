class_name BeyondNorthShapes
extends RefCounted
## What grows and stands north of the Hushback Mountains (BeyondScatter):
## the Nightfold's giant glowing fungi, the Saltmirror's salt chimneys and the
## Wreckers' Shore's sea stacks. Built with BeyondShapes' lathe and tube.
## Every builder returns an ArrayMesh with its foot at y = 0.


## A family of tall fungi: leaning ringed stems, a wide sagging cap with pale
## warts, and gills underneath that shine. `glow` lights the gills.
static func fungus(seed_value: int, skin: Material, glow: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := []
	var n := 1 + seed_value % 3
	for k in n:
		var size := 1.0 if k == 0 else rng.randf_range(0.28, 0.55)
		var a := rng.randf() * TAU
		var foot := Vector3.ZERO if k == 0 else Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.1, 2.0)
		_one_fungus(parts, rng, foot, size, skin, glow, seed_value * 7 + k)
	return BeyondShapes.compose(parts)


static func _one_fungus(parts: Array, rng: RandomNumberGenerator, foot: Vector3, size: float, skin: Material, glow: Material, seed_value: int) -> void:
	var h := rng.randf_range(5.0, 8.5) * size
	var r := h * rng.randf_range(0.055, 0.075)
	var lean := Vector2.from_angle(rng.randf() * TAU) * h * rng.randf_range(0.04, 0.16)
	var pale := Color(0.66, 0.62, 0.54)
	var dark := Color(0.27, 0.23, 0.21)
	var stem := []
	for i in 7:
		var t := i / 6.0
		# Bulbous at the foot, waisted, flaring again where it meets the cap.
		var w := r * (1.0 + 1.1 * pow(1.0 - t, 5.0) + 0.45 * pow(t, 6.0)) * (1.0 + 0.05 * sin(i * 2.4))
		stem.append([t * h - 0.3, w, dark.lerp(pale, 0.25 + 0.75 * t), lean * t * t])
	parts.append([BeyondShapes.lathe(stem, 8, seed_value, 0.16, 0, 0.0, false), foot, skin])
	# A torn ring of old veil round the stem.
	var ry := h * 0.72
	var off := lean * 0.5184
	parts.append([BeyondShapes.lathe([[ry + r * 0.5, r * 1.05, pale, off], [ry, r * 1.9, pale.darkened(0.15), off], [ry - r * 0.8, r * 2.35, pale.darkened(0.3), off]],
			8, seed_value + 3, 0.5, 0, 0.0, false, 0.3, false), foot, skin])
	# The cap: rim lowest, a little nipple on top, sagging unevenly.
	var cap := h * rng.randf_range(0.34, 0.46)
	var deep := Color(0.20, 0.16, 0.15).lerp(Color(0.33, 0.17, 0.15), rng.randf())
	var bright := Color(0.52, 0.47, 0.38).lerp(Color(0.60, 0.40, 0.33), rng.randf())
	var top := h - 0.3
	var rings := []
	for i in 6:
		var t := i / 5.0
		var ang := t * PI * 0.5
		rings.append([top + cap * (0.62 * sin(ang) - 0.2 * pow(1.0 - t, 2.0)), cap * maxf(cos(ang * 0.98), 0.05), bright.lerp(deep, smoothstep(0.0, 0.5, t)), lean])
	parts.append([BeyondShapes.lathe(rings, 16, seed_value + 11, 0.13, 0, 0.0, false), foot, skin])
	# Gills: from the rim in and up to the stem.
	var gills := []
	for i in 3:
		var t := i / 2.0
		gills.append([top - cap * 0.19 + cap * 0.3 * sin(t * PI * 0.5), lerpf(cap * 0.985, r * 1.2, t), Color(0.16, 0.16, 0.17).lerp(Color.WHITE, t * t), lean])
	parts.append([_flip(BeyondShapes.lathe(gills, 32, seed_value + 11, 0.13, 16, 0.035, false, 0.0, false)), foot, glow])
	# Warts.
	for k in 6:
		var ang := rng.randf_range(0.35, 1.3)
		var a := rng.randf() * TAU
		var at := foot + Vector3(lean.x + cos(a) * cap * cos(ang), top + cap * 0.62 * sin(ang) - 0.02 * h, lean.y + sin(a) * cap * cos(ang))
		var s := cap * rng.randf_range(0.04, 0.1)
		var bump := SphereMesh.new()
		bump.radius = s
		bump.height = s * 1.1
		bump.radial_segments = 5
		bump.rings = 2
		parts.append([_painted(bump, Color(0.76, 0.72, 0.62)), at, skin])


## A salt chimney: a fluted white column left standing by brine, bands of rose
## and grey where the wet years were, a crusted skirt and lesser stumps.
static func salt_chimney(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var white := Color(0.72, 0.69, 0.69)
	var rose := Color(0.70, 0.54, 0.53)
	var grey := Color(0.50, 0.50, 0.57)
	var parts := []
	for k in 3 + seed_value % 3:
		var size := 1.0 if k == 0 else rng.randf_range(0.2, 0.6)
		var h := rng.randf_range(5.0, 9.0) * size
		var a := rng.randf() * TAU
		var foot := Vector3.ZERO if k == 0 else Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.6, 3.0)
		var rings := []
		var lean := Vector2.from_angle(rng.randf() * TAU) * h * 0.06
		var bulge := rng.randf() * TAU
		for i in 14:
			var t := i / 13.0
			var w := h * (0.12 + 0.16 * pow(1.0 - t, 4.0)) * (1.0 + 0.13 * sin(t * 9.0 + bulge) + 0.09 * sin(t * 23.0 + bulge * 3.0)) * (1.0 - 0.7 * pow(t, 5.0)) * rng.randf_range(0.9, 1.1)
			var c := white.lerp(rose, clampf(sin(t * 17.0 + bulge) * 1.6 - 0.7, 0.0, 0.85)).lerp(grey, 0.35 * pow(1.0 - t, 3.0))
			rings.append([t * h - 0.4, w, c, lean * t])
		parts.append([BeyondShapes.lathe(rings, 15, seed_value * 5 + k, 0.35, 5, 0.09, true, 0.3), foot, mat])
	# The crust it stands in.
	parts.append([BeyondShapes.lathe([[-0.5, 3.6, grey], [-0.05, 2.9, white], [0.2, 2.2, white], [0.55, 1.2, white]], 13, seed_value + 77, 0.6, 0, 0.0, false), Vector3.ZERO, mat])
	return BeyondShapes.compose(parts)


## Where the pan has buckled: broken plates of salt shoved up on edge, leaning
## on each other, rose and grey in section like the ground they came from.
static func salt_plates(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge := rng.randf() * TAU
	for k in 6 + seed_value % 4:
		var tall := rng.randf_range(2.6, 5.4) * (1.0 if k < 3 else 0.5)
		var wide := tall * rng.randf_range(0.7, 1.1)
		var thick := rng.randf_range(0.18, 0.32)
		var along := (k - 1.0) * 1.1 if k < 3 else rng.randf_range(-3.6, 3.6)
		var off := rng.randf_range(-0.4, 0.4) if k < 3 else rng.randf_range(-1.8, 1.8)
		var foot := Vector3(cos(ridge) * along - sin(ridge) * off, -0.5, sin(ridge) * along + cos(ridge) * off)
		var turn := Basis(Vector3.UP, -ridge + rng.randf_range(-0.45, 0.45)) * Basis(Vector3.RIGHT, rng.randf_range(0.25, 0.85) * (1.0 if k % 2 else -1.0)) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
		# Its outline: a cracked cell of the pan, four to six sharp corners, the edges between them chipped.
		var corners := []
		var sides := 4 + rng.randi() % 3
		var spin := rng.randf() * TAU
		for i in sides:
			var a := spin + TAU * (i + rng.randf_range(-0.28, 0.28)) / sides
			corners.append(Vector2(cos(a) * wide * 0.56, 0.5 * tall + sin(a) * tall * 0.62) * Vector2(rng.randf_range(0.85, 1.1), 1.0))
		var rim := []
		for i in sides:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % sides]
			rim.append(a)
			for t: float in [0.35, 0.62]:
				rim.append(a.lerp(b, t) + (Vector2(0, 0.5 * tall) - a.lerp(b, 0.5)) * rng.randf_range(-0.03, 0.09))
		var n := rim.size()
		var bands := [[-0.5, 0.975, Color(0.52, 0.48, 0.52)], [-0.36, 1.0, Color(0.66, 0.53, 0.52)], [0.05, 0.985, Color(0.50, 0.48, 0.54)], [0.36, 1.0, Color(0.70, 0.67, 0.67)], [0.5, 0.975, Color(0.74, 0.71, 0.71)]]
		var mid := Vector2(0, 0.5 * tall)
		var at := func(b: Array, i: int) -> Vector3:
			var q: Vector2 = mid + ((rim[i % n] as Vector2) - mid) * float(b[1])
			return foot + turn * Vector3(q.x, q.y, float(b[0]) * thick)
		var tri := func(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
			var nor := (c - a).cross(b - a).normalized()
			for v: Vector3 in [a, b, c]:
				st.set_normal(nor)
				st.set_color(col)
				st.add_vertex(v)
		for i in n:
			for j in bands.size() - 1:
				var c: Color = bands[j + 1][2]
				var p0: Vector3 = at.call(bands[j], i)
				var p1: Vector3 = at.call(bands[j], i + 1)
				var p2: Vector3 = at.call(bands[j + 1], i)
				var p3: Vector3 = at.call(bands[j + 1], i + 1)
				tri.call(p0, p2, p1, c)
				tri.call(p1, p2, p3, c)
			for face: Array in [[bands[0], false], [bands[4], true]]:
				var inner := [face[0][0] * (1.0 + 0.07 * sin(i * 2.1 + k)), 0.5, face[0][2]]
				var next := [face[0][0] * (1.0 + 0.07 * sin(((i + 1) % n) * 2.1 + k)), 0.5, face[0][2]]
				var c: Color = (face[0][2] as Color).darkened(0.04 * absf(sin(i * 1.7 + k)))
				var a0: Vector3 = at.call(face[0], i)
				var a1: Vector3 = at.call(face[0], i + 1)
				var b0: Vector3 = at.call(inner, i)
				var b1: Vector3 = at.call(next, i + 1)
				var heart: Vector3 = foot + turn * Vector3(mid.x, mid.y, float(face[0][0]) * thick)
				if face[1]:
					tri.call(a0, b0, a1, c); tri.call(a1, b0, b1, c); tri.call(b0, heart, b1, c)
				else:
					tri.call(a0, a1, b0, c); tri.call(a1, b1, b0, c); tri.call(b0, b1, heart, c)
	st.index()
	var crust := BeyondShapes.lathe([[-0.35, 4.4, Color(0.55, 0.53, 0.58)], [0.02, 3.6, Color(0.70, 0.67, 0.67)], [0.16, 2.2, Color(0.72, 0.69, 0.69)], [0.26, 0.8, Color(0.72, 0.69, 0.69)]], 17, seed_value + 5, 0.6)
	return BeyondShapes.compose([[st.commit(), Vector3.ZERO, mat], [crust, Vector3.ZERO, mat]])


## Sea stacks: what the waves left of a cliff, 20 to 34 m tall. A wall of rock seen
## from its end: broad one way, thin the other, split by joints, stepped back in a few
## great ledges at uneven heights, undercut at the waterline, with what has come down
## lying round its foot and now and then a lesser stack beside it.
static func sea_stack(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var parts := []
	var h := rng.randf_range(20.0, 34.0)
	_one_stack(parts, rng, Vector3.ZERO, h, mat, seed_value)
	if seed_value % 5 > 1:
		var a := rng.randf() * TAU
		_one_stack(parts, rng, Vector3(cos(a), 0, sin(a)) * h * rng.randf_range(0.3, 0.42), h * rng.randf_range(0.25, 0.55), mat, seed_value + 40)
	for k in 5:      # fallen from it
		var a := rng.randf() * TAU
		var s := h * rng.randf_range(0.05, 0.11)
		parts.append([BeyondShapes.lathe([[-s, s * 0.8, Color.WHITE.darkened(0.2)], [-s * 0.1, s * 1.1, Color.WHITE.darkened(0.1)], [s * 0.7, s * 0.7, Color.WHITE]], 6, seed_value + 60 + k, 0.5, 0, 0.0, true, 0.35), Vector3(cos(a), 0, sin(a)) * h * rng.randf_range(0.24, 0.36), mat])
	return BeyondShapes.compose(parts)


static func _one_stack(parts: Array, rng: RandomNumberGenerator, foot: Vector3, h: float, mat: Material, seed_value: int) -> void:
	var r := h * rng.randf_range(0.19, 0.25)
	var lean := Vector2.from_angle(rng.randf() * TAU) * h * rng.randf_range(0.03, 0.10)
	var rings := []
	var y := -7.0
	var w := 1.18
	while y < h * 0.97:
		var t := clampf(y / h, 0.0, 1.0)
		var notch := 1.0 - 0.17 * exp(-pow((y - 1.6) / 1.5, 2.0))      # the sea's own
		var shade := Color.WHITE.darkened(rng.randf_range(0.0, 0.14))
		rings.append([y, r * w * notch * rng.randf_range(0.96, 1.05), shade, lean * t * t])
		if t > 0.12 and rng.randf() < 0.3:      # a ledge
			w *= rng.randf_range(0.74, 0.88)
			rings.append([y + h * 0.012, r * w, shade.lightened(0.05), lean * t * t])
		else:
			w *= rng.randf_range(0.93, 1.0)
		y += h * rng.randf_range(0.05, 0.13)
	rings.append([h * 0.985, r * w * 0.8, Color.WHITE, lean])
	rings.append([h, r * w * 0.35, Color.WHITE, lean])
	var mesh := BeyondShapes.lathe(rings, 15, seed_value, 0.36, 4 + seed_value % 3, 0.10, true, 0.45)
	# Wide one way, thin the other.
	var a := mesh.surface_get_arrays(0)
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	var flat := Vector3(1.22, 1.0, rng.randf_range(0.60, 0.78))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = turn * (v[i] * flat)
		n[i] = (turn * (n[i] / flat)).normalized()
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	parts.append([out, foot, mat])


static func _painted(mesh: Mesh, c: Color) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var cols := PackedColorArray()
	cols.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(c)
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = null
	a[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## Turns a surface inside out, to be seen from below.
static func _flip(mesh: ArrayMesh) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		var t := idx[i]
		idx[i] = idx[i + 1]
		idx[i + 1] = t
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in nrm.size():
		nrm[i] = -nrm[i]
	a[Mesh.ARRAY_INDEX] = idx
	a[Mesh.ARRAY_NORMAL] = nrm
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out
