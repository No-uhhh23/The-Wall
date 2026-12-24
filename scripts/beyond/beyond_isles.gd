class_name BeyondIsles
extends RefCounted
## Floating islands over the Shimmerglass Wilds.
##
## Each island is one procedural rock: an irregular, gently domed grass top
## with an earth lip, and a heavy, lumpy underside of layered rock that
## breaks into several hanging lobes and stalactites (not a cone). On top:
## silver-leaf trees, glowing crystal clusters, sometimes a small ruin; off
## the rim a waterfall that frays into mist. Islands bob very slowly.
## Unreachable for now (no collision), pure wonder.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const FALLS_SHADER := preload("res://scenes/beyond/materials/beyond_falls.gdshader")

static var _rock_mat: ShaderMaterial
static var _grass_mat: ShaderMaterial
static var _falls_mat: ShaderMaterial


## Builds `count` islands over biome `biome` (BeyondWorldGen.Biome) under parent.
static func build(parent: Node3D, gen: BeyondWorldGen, rng: RandomNumberGenerator, count: int = 9) -> Array:
	_make_mats()
	var out: Array = []
	var tries := 0
	while out.size() < count and tries < 6000:
		tries += 1
		var x := rng.randf_range(-1800, 1800)
		var z := rng.randf_range(-1800, 1600)
		if gen.biome_at(x, z) != BeyondWorldGen.Biome.SHIMMER:
			continue
		var too_close := false
		for o: Node3D in out:
			if Vector2(o.position.x, o.position.z).distance_to(Vector2(x, z)) < 180.0:
				too_close = true
		if too_close:
			continue
		var big := out.size() < 2
		var r := rng.randf_range(34.0, 52.0) if big else rng.randf_range(14.0, 34.0)
		var root := Node3D.new()
		root.name = "FloatingIsland%d" % (out.size() + 1)
		root.add_to_group("beyond_landmarks")
		root.set_meta("landmark_name", "Floating Isle")
		root.position = Vector3(x, gen.height_at(x, z) + rng.randf_range(80.0, 200.0) + r, z)
		root.rotation.y = rng.randf() * TAU
		parent.add_child(root)
		await build_one(root, r, rng.randi(), big)
		out.append(root)
		# Little satellite rocks drifting around the big ones.
		if r > 26.0:
			for k in rng.randi_range(2, 4):
				var sat := Node3D.new()
				sat.name = "Shard%d" % k
				var a := rng.randf() * TAU
				sat.position = Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(1.4, 2.1) + Vector3(0, rng.randf_range(-r * 0.8, r * 0.3), 0)
				root.add_child(sat)
				await build_one(sat, rng.randf_range(3.0, 7.0), rng.randi(), false, true)
	return out


static func _make_mats() -> void:
	if _rock_mat:
		return
	_rock_mat = ArtStyle.toon(Color(1, 1, 1), {"use_vertex_color": true, "paint_strength": 0.18, "paint_scale": 0.12})
	_grass_mat = ArtStyle.toon(Color(1, 1, 1), {"use_vertex_color": true, "paint_strength": 0.2, "paint_scale": 0.25})
	_falls_mat = ShaderMaterial.new()
	_falls_mat.shader = FALLS_SHADER


## One island of radius r at root's origin (origin = middle of the grass top).
static func build_one(root: Node3D, r: float, seed_value: int, big: bool, bare: bool = false) -> void:
	_make_mats()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 1.0
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var sides := 56 if r > 20.0 else 28
	# Outline of the top: irregular, a couple of bays and points.
	var outline := PackedFloat32Array()
	for i in sides:
		await Pace.rest("isle: build_one")
		var a := TAU * i / sides
		var c := Vector2(cos(a), sin(a))
		var k := 1.0 + 0.2 * n.get_noise_2d(c.x * 1.3, c.y * 1.3) + 0.08 * n.get_noise_2d(c.x * 4.0 + 9.0, c.y * 4.0)
		outline.append(r * k)
	var depth := r * rng.randf_range(1.5, 2.1)
	# The rim dips and climbs, or from below every isle is a plate; level only where the water leaves it.
	var brim := PackedFloat32Array()
	var spring := 0
	for i in sides:
		if outline[i] < outline[spring]:
			spring = i
	for i in sides:
		var c := Vector2.from_angle(TAU * i / sides)
		var off := absf(angle_difference(TAU * i / sides, TAU * spring / sides))
		brim.append(r * (0.15 * n.get_noise_2d(c.x * 1.7 + 31.0, c.y * 1.7) + 0.07 * n.get_noise_2d(c.x * 5.0, c.y * 5.0 + 17.0)) * smoothstep(0.35, 0.9, off))

	var st_top := SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rock := SurfaceTool.new()
	st_rock.begin(Mesh.PRIMITIVE_TRIANGLES)

	# --- grass top: concentric rings, domed, with soft bumps -----------------
	var rings := 6
	var top_grid: Array = []
	for k in rings + 1:
		await Pace.rest("isle: build_one")
		var t := float(k) / rings
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var rr := outline[i] * t
			var p := Vector3(cos(a) * rr, 0, sin(a) * rr)
			p.y = (1.0 - t * t) * r * 0.06 + n.get_noise_2d(p.x * 0.08, p.z * 0.08) * r * 0.025 - t * t * t * r * 0.02 + brim[i] * pow(t, 4.0)
			row.append(p)
		top_grid.append(row)
	var grass := Color(0.42, 0.6, 0.32) if not bare else Color(0.44, 0.43, 0.49)
	var grass2 := Color(0.58, 0.68, 0.4) if not bare else Color(0.52, 0.51, 0.56)
	for k in rings:
		await Pace.rest("isle: build_one")
		for i in sides:
			var j := (i + 1) % sides
			var a: Vector3 = top_grid[k][i]
			var b: Vector3 = top_grid[k][j]
			var c: Vector3 = top_grid[k + 1][j]
			var d: Vector3 = top_grid[k + 1][i]
			var col := grass.lerp(grass2, 0.5 + 0.5 * n.get_noise_2d(a.x * 0.05 + 50.0, a.z * 0.05))
			_tri(st_top, a, c, b, col)
			_tri(st_top, a, d, c, col)

	# --- earth lip and rock underside ----------------------------------------
	# Ring 0 is the grass edge; then an earth band; then rock rings shrinking
	# toward the bottom with lumps, so the silhouette is a ragged root mass.
	var under: Array = []
	var levels := 12
	for k in levels + 1:
		await Pace.rest("isle: build_one")
		var t := float(k) / levels
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var base_r: float = outline[i]
			var y: float
			var rr: float
			if k == 0:
				y = (top_grid[rings][i] as Vector3).y
				rr = base_r
			else:
				y = -depth * pow(t, 1.15) + brim[i] * pow(1.0 - t, 3.0)
				# Bulge out just under the lip, then taper with a ragged profile.
				var taper := pow(1.0 - t, 0.62) * (1.0 + 0.1 * sin(t * PI))
				var lump := 1.0 + 0.32 * n.get_noise_2d(cos(a) * 2.0 + t * 3.0, sin(a) * 2.0 - t * 2.0) \
					+ 0.12 * n.get_noise_2d(a * 3.0, t * 9.0)
				rr = base_r * taper * lump
			row.append(Vector3(cos(a) * rr, y, sin(a) * rr))
		under.append(row)
	# Bottom point, off centre.
	var tip := Vector3(rng.randf_range(-0.2, 0.2) * r, -depth * 1.08, rng.randf_range(-0.2, 0.2) * r)
	for k in levels:
		await Pace.rest("isle: build_one")
		for i in sides:
			var j := (i + 1) % sides
			var a: Vector3 = under[k][i]
			var b: Vector3 = under[k][j]
			var c: Vector3 = under[k + 1][j]
			var d: Vector3 = under[k + 1][i]
			var col := _strata(a.y, r, n, a)
			if k == 0:
				col = Color(0.36, 0.26, 0.2) if not bare else col
			_tri(st_rock, a, c, b, col)
			_tri(st_rock, a, d, c, col)
	for i in sides:
		await Pace.rest("isle: build_one")
		var j := (i + 1) % sides
		_tri(st_rock, under[levels][i], tip, under[levels][j], _strata(tip.y, r, n, tip))

	# --- hanging lobes and stalactites ------------------------------------
	var lobes := rng.randi_range(3, 6) if not bare else 1
	for l in lobes:
		await Pace.rest("isle: build_one")
		var a := rng.randf() * TAU
		var dist := rng.randf_range(0.25, 0.6) * r
		var top_y := -depth * rng.randf_range(0.25, 0.5)
		var lr := r * rng.randf_range(0.18, 0.32)
		var ld := depth * rng.randf_range(0.5, 0.85)
		_lobe(st_rock, Vector3(cos(a) * dist, top_y, sin(a) * dist), lr, ld, n, r, rng)
	var spikes := int(r * 0.6)
	for s in spikes:
		await Pace.rest("isle: build_one")
		var i := rng.randi() % sides
		var p: Vector3 = (under[rng.randi_range(1, 3)][i] as Vector3) * 0.92
		_lobe(st_rock, p, r * rng.randf_range(0.04, 0.08), r * rng.randf_range(0.25, 0.6), n, r, rng, 5)

	await Pace.rest("isle: build_one")
	st_top.generate_normals()
	await Pace.rest("isle: build_one")
	st_rock.generate_normals()
	var top_mi := MeshInstance3D.new()
	top_mi.name = "Top"
	top_mi.mesh = st_top.commit()
	top_mi.material_override = _grass_mat
	root.add_child(top_mi)
	var rock_mi := MeshInstance3D.new()
	rock_mi.name = "Rock"
	rock_mi.mesh = st_rock.commit()
	rock_mi.material_override = _rock_mat
	root.add_child(rock_mi)

	if not bare:
		await Pace.rest("isle: build_one")
		await _decorate(root, r, outline, sides, top_grid[rings], rng, big)
	root.set_meta("nothing_to_find", true)   # nobody can stand up there
	# Slow bob, each island on its own phase.
	var bob := root.create_tween() if root.is_inside_tree() else null
	if bob:
		var y0 := root.position.y
		bob.set_loops()
		bob.set_trans(Tween.TRANS_SINE)
		var amp := 1.2 + r * 0.04
		var period := rng.randf_range(7.0, 12.0)
		bob.tween_property(root, "position:y", y0 + amp, period * 0.5)
		bob.tween_property(root, "position:y", y0 - amp * 0.4, period * 0.5)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# Godot front faces are clockwise seen from the front.
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


## Layered rock colour: warm earth under the lip, banded lilac-grey strata,
## darker and cooler toward the bottom.
static func _strata(y: float, r: float, n: FastNoiseLite, p: Vector3) -> Color:
	var d := clampf(-y / (r * 2.0), 0.0, 1.0)
	var band := 0.5 + 0.5 * sin(y * 0.55 + n.get_noise_2d(p.x * 0.05, p.z * 0.05) * 4.0)
	var c := Color(0.5, 0.43, 0.4).lerp(Color(0.42, 0.40, 0.46), band * 0.6)
	c = c.lerp(Color(0.27, 0.27, 0.32), d * 0.85)
	if band > 0.86:
		c = c.lerp(Color(0.60, 0.60, 0.68), 0.4)  # a glassy vein
	return c


## A downward, lumpy rock lobe (or stalactite) hanging from `top`.
static func _lobe(st: SurfaceTool, top: Vector3, radius: float, length: float, n: FastNoiseLite, r: float, rng: RandomNumberGenerator, sides: int = 9) -> void:
	var rings := 5
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)) * length
	var grid: Array = []
	for k in rings:
		var t := float(k) / rings
		var row: Array = []
		var c := top + Vector3(0, -length * t, 0) + lean * t * t
		var rr := radius * pow(1.0 - t, 0.7) * (1.0 + 0.25 * sin(t * PI))
		for i in sides:
			var a := TAU * i / sides
			var lump := 1.0 + 0.25 * n.get_noise_2d(c.x * 0.3 + cos(a), c.z * 0.3 + sin(a) + t * 4.0)
			row.append(c + Vector3(cos(a), 0, sin(a)) * rr * lump)
		grid.append(row)
	var tip := top + Vector3(0, -length, 0) + lean
	for k in rings - 1:
		for i in sides:
			var j := (i + 1) % sides
			var col := _strata((grid[k][i] as Vector3).y, r, n, grid[k][i])
			_tri(st, grid[k][i], grid[k + 1][j], grid[k][j], col)
			_tri(st, grid[k][i], grid[k + 1][i], grid[k + 1][j], col)
	for i in sides:
		var j := (i + 1) % sides
		_tri(st, grid[rings - 1][i], tip, grid[rings - 1][j], _strata(tip.y, r, n, tip))
	# its shoulder: where the island tapers in above, the top stands clear of it
	var peak := top + Vector3(0, radius * 0.7, 0)
	for i in sides:
		_tri(st, peak, grid[0][i], grid[0][(i + 1) % sides], _strata(peak.y, r, n, peak))


## Trees, crystals, a ruin on the big ones, and a waterfall off the rim.
static func _decorate(root: Node3D, r: float, outline: PackedFloat32Array, sides: int, rim: Array, rng: RandomNumberGenerator, big: bool) -> void:
	var tm := TownMesh.new()
	var trees := int(r * 0.22) + 1
	var grown := []
	for t in trees:
		await Pace.rest("isle: decorate")
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r * 0.7
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = (1.0 - pow(d / r, 2.0)) * r * 0.06 - 0.3
		var h := rng.randf_range(5.0, 11.0)
		var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * h * 0.12
		var silver := rng.randf() < 0.6
		for k in 15:
			rng.randf()      # (keeps the rest of every isle the way it was)
		grown.append(["aspen" if silver else "blossom", Transform3D(Basis(Vector3.UP, bend.x * 5.0).scaled(Vector3.ONE * h / (9.0 if silver else 7.0)), p + Vector3(0, 0.25, 0)),
				Color(0.55, 0.64, 0.56) if silver else Color(0.78, 0.6, 0.66)])
	# Crystal clusters (the Shimmerglass's own glass).
	var clusters := int(r * 0.12) + 1
	for c in clusters:
		await Pace.rest("isle: decorate")
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.2, 0.85) * r
		var p := Vector3(cos(a) * d, (1.0 - pow(d / r, 2.0)) * r * 0.06 - 0.4, sin(a) * d)
		for k in rng.randi_range(3, 6):
			var len := rng.randf_range(2.0, 6.5) * (1.4 if big else 1.0)
			var dir := Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(-0.5, 0.5)).normalized()
			_crystal(tm, p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), dir, len * 0.16, len,
				"prism" if rng.randf() < 0.6 else "prism_teal")
	# A broken colonnade on the big isles: somebody lived up here once.
	if big:
		var ring_r := r * 0.28
		var cols := 8
		var c0 := Vector3(rng.randf_range(-0.2, 0.2) * r, r * 0.06 - 0.2, rng.randf_range(-0.2, 0.2) * r)
		tm.cyl(c0 + Vector3(0, -0.6, 0), ring_r + 1.6, 0.8, "marble", 24)
		for i in cols:
			if rng.randf() < 0.25:
				tm.blob(c0 + Vector3(cos(TAU * i / cols) * ring_r, 0.4, sin(TAU * i / cols) * ring_r), Vector3(0.9, 0.5, 0.7), "marble", 6, 3)
				continue
			var p := c0 + Vector3(cos(TAU * i / cols) * ring_r, 0, sin(TAU * i / cols) * ring_r)
			var h := 6.5 if rng.randf() < 0.6 else rng.randf_range(2.0, 5.0)
			tm.cyl(p, 0.55, h, "marble", 10, 0.48)
			tm.box(p + Vector3(0, h + 0.2, 0), Vector3(1.5, 0.4, 1.5), "marble", Vector3.ZERO, false)
		_crystal(tm, c0, Vector3.UP, 1.2, 7.0, "prism")
	await Pace.rest("isle: decorate")
	BeyondMats.commit(tm, root, "Dressing", true)
	if not grown.is_empty():
		await TownProps.grow(root, grown)
	for child in root.get_children():
		await Pace.rest("isle: decorate")
		if child is StaticBody3D:
			child.queue_free()  # out of reach: no collision needed

	# Waterfall off the lowest point of the rim, fraying into mist.
	if r > 18.0:
		var best := 0
		for i in sides:
			if outline[i] < outline[best]:
				best = i
		var i0 := best
		var a := TAU * i0 / sides
		var edge: Vector3 = rim[i0]
		var dir := Vector3(cos(a), 0, sin(a))
		var fall := MeshInstance3D.new()
		fall.name = "Waterfall"
		fall.mesh = _falls_mesh(edge + dir * 0.6, dir, r * 0.16 + 2.0, r * 4.0)
		fall.material_override = _falls_mat
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fall)
		# A small spring pool feeding it.
		var pool := TownMesh.new()
		pool.cyl(edge - dir * (r * 0.18) + Vector3(0, -0.15, 0), r * 0.13, 0.25, "water", 14)
		await Pace.rest("isle: decorate")
		BeyondMats.commit(pool, root, "Spring", false)


static func _crystal(tm: TownMesh, at: Vector3, dir: Vector3, radius: float, length: float, mat: String) -> void:
	CrystalCluster.into_town_mesh(tm, at, dir, radius, length, CrystalCluster.palette_for(mat), int(at.x * 131.0 + at.z * 17.0 + length * 7.0))


## A ribbon that leaves the lip, arcs out and falls, widening as it goes.
static func _falls_mesh(start: Vector3, out: Vector3, width: float, drop: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := out.cross(Vector3.UP).normalized()
	var steps := 18
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for k in steps + 1:
		var t := float(k) / steps
		var y := -drop * t
		var o := out * (2.5 * sqrt(t) + t * 6.0)
		var w := width * (1.0 + t * 1.6)
		var c := start + o + Vector3(0, y, 0)
		var l := c - side * w * 0.5
		var rr := c + side * w * 0.5
		if k > 0:
			for q in [[prev_l, 0.0, t - 1.0 / steps], [prev_r, 1.0, t - 1.0 / steps], [rr, 1.0, t],
					[prev_l, 0.0, t - 1.0 / steps], [rr, 1.0, t], [l, 0.0, t]]:
				st.set_uv(Vector2(q[1], q[2]))
				st.set_normal(out)
				st.add_vertex(q[0])
		prev_l = l
		prev_r = rr
	return st.commit()
