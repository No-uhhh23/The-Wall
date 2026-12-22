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
	var pale := Color(0.62, 0.66, 0.74)
	var dark := Color(0.24, 0.25, 0.38)
	var stem := []
	for i in 10:
		var t := i / 9.0
		# Bulbous at the foot, waisted, flaring again where it meets the cap.
		var w := r * (1.0 + 1.1 * pow(1.0 - t, 5.0) + 0.45 * pow(t, 6.0)) * (1.0 + 0.05 * sin(i * 2.4))
		stem.append([t * h - 0.3, w, dark.lerp(pale, 0.25 + 0.75 * t), lean * t * t])
	parts.append([BeyondShapes.lathe(stem, 11, seed_value, 0.16, 0, 0.0, false), foot, skin])
	# A torn ring of old veil round the stem.
	var ry := h * 0.72
	var off := lean * 0.5184
	parts.append([BeyondShapes.lathe([[ry + r * 0.5, r * 1.05, pale, off], [ry, r * 1.9, pale.darkened(0.15), off], [ry - r * 0.8, r * 2.35, pale.darkened(0.3), off]],
			13, seed_value + 3, 0.5, 0, 0.0, false, 0.3, false), foot, skin])
	# The cap: rim lowest, a little nipple on top, sagging unevenly.
	var cap := h * rng.randf_range(0.34, 0.46)
	var deep := Color(0.13, 0.12, 0.3).lerp(Color(0.32, 0.14, 0.34), rng.randf())
	var bright := Color(0.3, 0.46, 0.66).lerp(Color(0.6, 0.34, 0.66), rng.randf())
	var top := h - 0.3
	var rings := []
	for i in 9:
		var t := i / 8.0
		var ang := t * PI * 0.5
		rings.append([top + cap * (0.62 * sin(ang) - 0.2 * pow(1.0 - t, 2.0)), cap * maxf(cos(ang * 0.98), 0.05), bright.lerp(deep, smoothstep(0.0, 0.5, t)), lean])
	parts.append([BeyondShapes.lathe(rings, 20, seed_value + 11, 0.13, 0, 0.0, false), foot, skin])
	# Gills: from the rim in and up to the stem.
	var gills := []
	for i in 5:
		var t := i / 4.0
		gills.append([top - cap * 0.19 + cap * 0.3 * sin(t * PI * 0.5), lerpf(cap * 0.985, r * 1.2, t), Color.WHITE, lean])
	parts.append([_flip(BeyondShapes.lathe(gills, 40, seed_value + 11, 0.13, 20, 0.035, false, 0.0, false)), foot, glow])
	# Warts.
	for k in 9:
		var ang := rng.randf_range(0.35, 1.3)
		var a := rng.randf() * TAU
		var at := foot + Vector3(lean.x + cos(a) * cap * cos(ang), top + cap * 0.62 * sin(ang) - 0.02 * h, lean.y + sin(a) * cap * cos(ang))
		var s := cap * rng.randf_range(0.04, 0.1)
		var bump := SphereMesh.new()
		bump.radius = s
		bump.height = s * 1.1
		bump.radial_segments = 7
		bump.rings = 3
		parts.append([_painted(bump, Color(0.75, 0.82, 0.9)), at, skin])


## A salt chimney: a fluted white column left standing by brine, bands of rose
## and grey where the wet years were, a crusted skirt and lesser stumps.
static func salt_chimney(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var white := Color(0.95, 0.93, 0.92)
	var rose := Color(0.9, 0.72, 0.7)
	var grey := Color(0.72, 0.72, 0.78)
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
			var w := h * (0.13 + 0.22 * pow(1.0 - t, 4.0)) * (1.0 + 0.16 * sin(t * 9.0 + bulge)) * (1.0 - 0.55 * pow(t, 4.0))
			var c := white.lerp(rose, clampf(sin(t * 17.0 + bulge) * 1.6 - 0.7, 0.0, 0.85)).lerp(grey, 0.35 * pow(1.0 - t, 3.0))
			rings.append([t * h - 0.4, w, c, lean * t])
		parts.append([BeyondShapes.lathe(rings, 15, seed_value * 5 + k, 0.35, 5, 0.09, true, 0.3), foot, mat])
	# The crust it stands in.
	parts.append([BeyondShapes.lathe([[-0.35, 4.6, grey], [0.12, 3.9, white], [0.3, 2.9, white], [0.42, 1.2, white]], 19, seed_value + 77, 0.5), Vector3.ZERO, mat])
	return BeyondShapes.compose(parts)


## A sea stack: what the waves left of a cliff, undercut at the waterline and
## broken into ledges, 20 to 34 m tall.
static func sea_stack(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := rng.randf_range(20.0, 34.0)
	var r := h * rng.randf_range(0.17, 0.23)
	var lean := Vector2.from_angle(rng.randf() * TAU) * h * rng.randf_range(0.02, 0.09)
	var rings := []
	var y := -7.0
	var step := 0.0
	while y < h:
		var t := clampf(y / h, 0.0, 1.0)
		var w := r * (1.12 - 0.42 * t - 0.2 * pow(t, 6.0))
		w *= 1.0 - 0.16 * exp(-pow((y - 1.6) / 1.5, 2.0))      # the sea's own notch
		w *= 1.0 + (0.09 if int(step) % 2 == 0 else -0.05) * rng.randf_range(0.6, 1.4)
		rings.append([y, w, Color.WHITE.darkened(rng.randf_range(0.0, 0.16)), lean * t])
		y += rng.randf_range(0.5, 1.0) if int(step) % 2 == 0 else rng.randf_range(1.5, 3.4)
		step += 1.0
	rings.append([h, r * 0.36, Color.WHITE, lean])
	return BeyondShapes.compose([[BeyondShapes.lathe(rings, 17, seed_value, 0.42, 0, 0.0, true, 0.35), Vector3.ZERO, mat]])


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
