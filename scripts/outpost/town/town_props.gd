@tool
class_name TownProps
extends RefCounted

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const PlantField := preload("res://scripts/plants/plant_field.gd")

## Outdoor pieces of the town, drawn into a TownMesh: trees, market stalls,
## lamp posts, bunting, bridges, fences, wells, tents, the shrine, the heart
## tree, the spring. Everything is placed on the ground height it is given.


# ---------------------------------------------------------------- trees

## A broadleaf tree with a gently curving trunk, a few branches and a cloud of
## canopy lumps. kind: oak, blossom, autumn, gold, silver, poplar, pine.
static func tree(tm: TownMesh, base: Vector3, rng: RandomNumberGenerator, kind: String = "oak", s: float = 1.0) -> void:
	if tm.plants != null:
		var look: Array = {"oak": ["oak", Color(0.36, 0.46, 0.2), Color(0.5, 0.52, 0.24)], "blossom": ["blossom", Color(0.62, 0.5, 0.5), Color(0.8, 0.62, 0.66)],
			"autumn": ["spreading", Color(0.62, 0.34, 0.14), Color(0.72, 0.5, 0.2)], "gold": ["elm", Color(0.66, 0.52, 0.2), Color(0.74, 0.62, 0.28)],
			"silver": ["aspen", Color(0.5, 0.58, 0.5), Color(0.62, 0.68, 0.6)], "poplar": ["poplar", Color(0.28, 0.38, 0.18), Color(0.38, 0.46, 0.22)],
			"pine": ["spruce", Color(0.18, 0.3, 0.18), Color(0.26, 0.36, 0.2)]}.get(kind, ["oak", Color(0.36, 0.46, 0.2), Color(0.5, 0.52, 0.24)])
		tm.plants.append([look[0], tm.xf * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s * 0.95), base), (look[1] as Color).lerp(look[2], rng.randf())])
		_trunk_shape(tm, base, 0.42 * s)
		return
	var leaf: String = {"oak": "leaf", "blossom": "leaf_blossom", "autumn": "leaf_autumn", "gold": "leaf_gold",
		"silver": "leaf_silver", "poplar": "leaf_dark", "pine": "leaf_dark"}.get(kind, "leaf")
	var bark := "bark_pale" if kind in ["silver", "blossom"] else "bark"
	if kind == "pine":
		var h := rng.randf_range(7.0, 10.0) * s
		tm.cyl(base + Vector3(0, -0.3, 0), 0.32 * s, h * 0.5, bark, 7, 0.2 * s)
		for k in 4:
			var y := h * (0.25 + k * 0.18)
			var r := (2.6 - k * 0.55) * s
			tm.lathe(base + Vector3(0, y, 0), [Vector2(0, -0.3), Vector2(r, 0.0), Vector2(r * 0.5, h * 0.2), Vector2(0, h * 0.34)], 9, leaf, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)))
		_trunk_shape(tm, base, 0.35 * s)
		return
	var height := rng.randf_range(3.2, 4.6) * s
	if kind == "poplar":
		height *= 1.3
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * s
	var pts := []
	var radii := []
	for k in 6:
		var t := k / 5.0
		pts.append(base + Vector3(0, -0.2, 0) + Vector3(0, height * t, 0) + lean * t * t + Vector3(sin(t * 5.0 + base.x) * 0.15, 0, cos(t * 4.0 + base.z) * 0.15) * s)
		radii.append(lerpf(0.42, 0.2, t) * s * (1.4 if k == 0 else 1.0))
	tm.tube(pts, radii, bark, 7)
	# root flare
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf()
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([base + Vector3(0, 0.5, 0) * s, base + d * 0.6 * s + Vector3(0, 0.12, 0), base + d * 1.1 * s + Vector3(0, -0.1, 0)], [0.22 * s, 0.14 * s, 0.05 * s], bark, 5)
	var top: Vector3 = pts[5]
	# branches
	var tips := [top]
	for k in rng.randi_range(2, 4):
		var a := TAU * k / 3.0 + rng.randf()
		var d := Vector3(cos(a), rng.randf_range(0.5, 0.9), sin(a)).normalized()
		var start: Vector3 = pts[3] + Vector3(0, rng.randf_range(-0.3, 0.3), 0)
		var tip := start + d * rng.randf_range(1.6, 2.4) * s
		tm.tube([start, (start + tip) / 2 + Vector3(0, 0.3, 0) * s, tip], [0.16 * s, 0.11 * s, 0.06 * s], bark, 5)
		tips.append(tip)
	# canopy: clustered lumps around the branch tips
	var narrow := 0.55 if kind == "poplar" else 1.0
	for tip in tips:
		for k in 3:
			var off := Vector3(rng.randf_range(-1, 1) * narrow, rng.randf_range(-0.3, 0.8), rng.randf_range(-1, 1) * narrow) * s
			var r := rng.randf_range(1.2, 1.9) * s
			tm.blob(tip + off + Vector3(0, 0.6 * s, 0), Vector3(r * narrow, r * (1.4 if kind == "poplar" else 0.8), r * narrow), leaf, 9, 5)
	_trunk_shape(tm, base, 0.45 * s)


static func _trunk_shape(tm: TownMesh, base: Vector3, r: float) -> void:
	var cs := CylinderShape3D.new()
	cs.radius = r
	cs.height = 3.0
	tm.add_shape(cs, Transform3D(Basis(), base + Vector3(0, 1.5, 0)))


## Turns the plants a TownMesh listed into a PlantField under `parent`.
static func grow(parent: Node3D, plants: Array, ground := Callable()) -> Node3D:
	var f := PlantField.new()
	f.name = "Plants"
	f.toon = true
	f.tree_range = 700.0
	f.low_range = 160.0
	f.ground = ground
	f.litter = ground.is_valid()   # the town; castles and homesteads have other ground
	parent.add_child(f)
	for p in plants:
		if p[0] == "stone":      # nothing grows here, but leaves blow up against it
			if f.litter:
				LitterMap.stone(p[1].origin, p[2].r)
			continue
		f.add(p[0], p[1], p[2])
	await f.finish()
	return f


static func bush(tm: TownMesh, base: Vector3, rng: RandomNumberGenerator, s: float = 1.0, flowers: String = "") -> void:
	if tm.plants != null:
		var c := Color(0.3, 0.4, 0.18).lerp(Color(0.42, 0.46, 0.22), rng.randf())
		tm.plants.append(["flower_shrub" if flowers != "" else ("fern" if rng.randf() < 0.3 else "shrub"),
			tm.xf * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s * 1.1), base), c])
		return
	for k in rng.randi_range(2, 4):
		var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * s
		var r := rng.randf_range(0.5, 0.9) * s
		tm.blob(base + off + Vector3(0, r * 0.5, 0), Vector3(r, r * 0.75, r), "hedge", 8, 4)
		if flowers != "":
			for f in 3:
				tm.blob(base + off + Vector3(rng.randf_range(-r, r) * 0.6, r * 1.0, rng.randf_range(-r, r) * 0.6), Vector3(0.12, 0.1, 0.12), flowers, 5, 3)


static func rock(tm: TownMesh, base: Vector3, rng: RandomNumberGenerator, s: float = 1.0) -> void:
	if tm.plants != null:
		tm.plants.append(["stone", tm.xf * Transform3D(Basis(), base), Color(s, 0, 0)])
	tm.push_at(base, rng.randf() * 360.0, Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)))
	boulder(tm, Vector3(0, 0.15 * s, 0), Vector3(s, s * 0.62, s * 0.8), hash(base))
	if s > 0.4:
		boulder(tm, Vector3(0.85 * s, 0.04 * s, 0.35 * s), Vector3(s * 0.42, s * 0.3, s * 0.36), hash(base) + 1)
	tm.pop()


## A weathered boulder: a lump broken along a few planes, its edges worn round.
static func boulder(tm: TownMesh, c: Vector3, radii: Vector3, seed_value: int, mat: String = "boulder") -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var cuts: Array[Plane] = []
	for k in 9:
		var d := Vector3(r.randfn(), r.randfn() * 0.8, r.randfn()).normalized()
		cuts.append(Plane(d, r.randf_range(0.66, 0.9)))
	var ph := Vector3(r.randf(), r.randf(), r.randf()) * 20.0
	var size := maxf(radii.x, radii.z)
	var sides := 18 if size > 0.5 else 12
	var rings := 11 if size > 0.5 else 7
	var at := func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var b := -PI * 0.5 + PI * clampf(v, 0.0, 1.0)
		var d := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
		var far := 1.0 + 0.10 * sin(d.x * 3.7 + ph.x) * cos(d.z * 3.1 + ph.y) + 0.06 * sin(d.y * 6.0 + d.x * 4.0 + ph.z)
		for pl in cuts:
			var along := d.dot(pl.normal)
			if along > 0.05:
				var hit := pl.d / along
				far = minf(far, hit) - 0.05 * maxf(0.0, 1.0 - absf(far - hit) / 0.12)
		return c + d * far * radii
	var pts := []
	var nrm := []
	for j in rings + 1:
		for i in sides + 1:
			var u := float(i % sides) / sides
			var v := float(j) / rings
			pts.append(at.call(u, v))
			var vv := clampf(v, 0.02, 0.98)
			var du: Vector3 = at.call(u + 0.02, vv) - at.call(u - 0.02, vv)
			var dv: Vector3 = at.call(u, vv + 0.02) - at.call(u, vv - 0.02)
			nrm.append(dv.cross(du).normalized())
	for j in rings:
		for i in sides:
			var q := j * (sides + 1) + i
			var w := q + sides + 1
			var uv := func(n: int) -> Vector2:
				var p: Vector3 = pts[n]
				return Vector2(size * TAU * float(n % (sides + 1)) / sides, p.y * 1.3 + p.x * 0.2)
			tm.quad(pts[q], pts[q + 1], pts[w + 1], pts[w], mat, [uv.call(q), uv.call(q + 1), uv.call(w + 1), uv.call(w)], [nrm[q], nrm[q + 1], nrm[w + 1], nrm[w]])


static func mushrooms(tm: TownMesh, base: Vector3, rng: RandomNumberGenerator, glowing: bool) -> void:
	for k in rng.randi_range(3, 6):
		mushroom(tm, base + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)), rng.randf_range(0.15, 0.5), rng, glowing)


## One mushroom of height h, leaning a little, gills and all.
static func mushroom(tm: TownMesh, p: Vector3, h: float, rng: RandomNumberGenerator, glowing: bool) -> void:
	var lean := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16)) * h
	var foot := minf(0.05, h * 0.16) + h * 0.08
	tm.tube([p - Vector3(0, 0.14, 0), p + Vector3(0, h * 0.3, 0) + lean * 0.2, p + Vector3(0, h * 0.7, 0) + lean * 0.7, p + Vector3(0, h * 1.04, 0) + lean],
		[foot, foot * 0.62, foot * 0.5, foot * 0.6], "mushroom_stem", 10)
	var cr := h * rng.randf_range(0.42, 0.62)
	# gills, the curled rim, then a domed skin with a slight point
	tm.lathe(p + Vector3(0, h, 0) + lean, [Vector2(0.0, 0.05 * cr), Vector2(cr * 0.55, 0.0), Vector2(cr * 0.93, -0.16 * cr), Vector2(cr, -0.1 * cr), Vector2(cr * 0.94, 0.12 * cr),
		Vector2(cr * 0.74, 0.36 * cr), Vector2(cr * 0.42, 0.56 * cr), Vector2(cr * 0.14, 0.68 * cr), Vector2(0.0, 0.71 * cr)], 16, "glowcap" if glowing else "mushroom_cap")


# ---------------------------------------------------------------- street furniture

static func lamp_post(tm: TownMesh, base: Vector3, yaw: float, rng: RandomNumberGenerator, glow: String = "lantern") -> Vector3:
	## A crooked wooden post with an iron curl and a hanging lantern. Returns the lantern position.
	tm.push_at(base, yaw)
	var h := rng.randf_range(3.6, 4.2)
	var bend := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	tm.tube([Vector3(0, -0.3, 0), Vector3(0, h * 0.5, 0) + bend * 0.3, Vector3(0, h, 0) + bend], [0.14, 0.1, 0.08], "wood_dark", 6)
	tm.cyl(Vector3(0, -0.05, 0), 0.25, 0.35, "stone_dark", 7, 0.18)
	# curl: a little arc of iron out to the side
	var arc := []
	var rad := []
	for k in 7:
		var a := PI * k / 6.0
		arc.append(Vector3(0, h, 0) + bend + Vector3(sin(a) * 0.55, (1.0 - cos(a)) * 0.25 - 0.05 * k, 0))
		rad.append(0.035)
	tm.tube(arc, rad, "iron", 4)
	var lp := Vector3(0.55, h + 0.1, 0) + bend + Vector3(0.5, 0, 0)
	lp = (arc[6] as Vector3)
	TownFurniture.lantern(tm, lp, glow, 1.5)
	var world := tm.xf * (lp + Vector3(0, -0.6, 0))
	var cs := CylinderShape3D.new()
	cs.radius = 0.2
	cs.height = h
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, h / 2, 0)))
	tm.pop()
	return world


## A forest lamp: a crooked sapling set beside the trail, its own bough bent over
## to carry a lantern. The bough reaches along +X; returns where the light hangs.
static func trail_lamp(tm: TownMesh, rng: RandomNumberGenerator) -> Vector3:
	var h := rng.randf_range(2.35, 2.6)
	var w := [rng.randf_range(-0.09, 0.09), rng.randf_range(-0.09, 0.09), rng.randf_range(-0.07, 0.07)]
	var spine := [Vector3(-0.03, -0.3, 0), Vector3(0, 0.02, 0), Vector3(w[0] * 0.4, h * 0.16, w[1] * 0.4), Vector3(w[0], h * 0.36, w[1]), Vector3(w[2], h * 0.56, w[0]), Vector3(-0.04, h * 0.76, w[1] * 0.5),
		Vector3(0.01, h * 0.92, 0), Vector3(0.12, h * 1.04, 0), Vector3(0.30, h * 1.10, 0.01), Vector3(0.49, h * 1.095, 0), Vector3(0.64, h * 1.05, -0.01), Vector3(0.73, h * 1.075, -0.01)]
	tm.tube(spine, [0.17, 0.135, 0.09, 0.078, 0.082, 0.068, 0.062, 0.056, 0.047, 0.038, 0.026, 0.008], "bark", 9)
	# roots that grip, a knot, two snapped twigs
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.5, 0.5)
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.04 + Vector3(0, 0.24, 0), d * 0.13 + Vector3(0, 0.07, 0), d * rng.randf_range(0.26, 0.38) + Vector3(0, -0.06, 0)], [0.06, 0.05, 0.015], "bark", 6)
	tm.blob((spine[4] as Vector3) + Vector3(0.0, 0.05, 0.05), Vector3(0.06, 0.075, 0.05), "bark", 8, 5)
	for k in 2:
		var at: Vector3 = spine[4 + k * 2]
		var d := Vector3(rng.randf_range(-1.0, -0.2), 0.9, rng.randf_range(-0.8, 0.8)).normalized()
		tm.tube([at, at + d * 0.13, at + d * 0.13 + Vector3(d.x, 1.4, d.z).normalized() * rng.randf_range(0.08, 0.2)], [0.035, 0.024, 0.007], "bark", 5)
	# a strap of iron and a short chain
	var hang: Vector3 = spine[9]
	TownFurniture._hoop(tm, hang, 0.047, 0.012, true)
	for k in 3:
		TownFurniture._hoop(tm, hang + Vector3(0, -0.075 - k * 0.045, 0), 0.026, 0.006, k % 2 == 0)
	TownFurniture.lantern(tm, hang + Vector3(0, -0.185, 0), "lantern", 1.25)
	return hang + Vector3(0, -0.6, 0)


static func bunting(tm: TownMesh, a: Vector3, b: Vector3, rng: RandomNumberGenerator, sag: float = 1.2) -> void:
	var cols := ["cloth_red", "cloth_gold", "cloth_blue", "cloth_green", "cloth_cream", "cloth_purple", "cloth_rose", "cloth_teal"]
	var n := int(a.distance_to(b) / 0.55)
	var pts := []
	var rad := []
	for k in n + 1:
		var t := float(k) / n
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
		rad.append(0.012)
	tm.tube(pts, rad, "wood_dark", 3)
	var off := rng.randi()
	for k in range(1, n):
		if k % 1 != 0:
			continue
		var p: Vector3 = pts[k]
		var q: Vector3 = pts[k + 1] if k + 1 <= n else p
		var mid := (p + q) / 2
		var col: String = cols[(k + off) % cols.size()]
		var dir := (q - p).normalized() * 0.2
		tm.tri(p + dir * 0.1, q - dir * 0.1, mid + Vector3(0, -0.38, 0), col, [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])


static func fence(tm: TownMesh, pts: Array, ground: TownGround, rng: RandomNumberGenerator, collide: bool = true) -> void:
	## Split-rail fence along a polyline (world xz in Vector2), following the ground.
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := maxi(1, int(a.distance_to(b) / 2.4))
		for i in n:
			var p0 := a.lerp(b, float(i) / n)
			var p1 := a.lerp(b, float(i + 1) / n)
			var y0 := ground.height(p0.x, p0.y)
			var y1 := ground.height(p1.x, p1.y)
			var A := Vector3(p0.x, y0, p0.y)
			var B := Vector3(p1.x, y1, p1.y)
			tm.box(A + Vector3(0, 0.55, 0), Vector3(0.14, 1.2, 0.14), "wood_dark", Vector3(rng.randf_range(-4, 4), rng.randf() * 90, rng.randf_range(-4, 4)), false)
			for hy in [0.45, 0.9]:
				var m := (A + B) / 2 + Vector3(0, hy + rng.randf_range(-0.05, 0.05), 0)
				var d := B - A
				var yaw := rad_to_deg(atan2(d.x, d.z))
				var pitch := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
				tm.box(m, Vector3(0.08, 0.1, d.length() + 0.2), "wood", Vector3(-pitch, yaw, 0), false)
			if collide:
				var s := BoxShape3D.new()
				s.size = Vector3(0.2, 1.2, A.distance_to(B))
				var d := B - A
				tm.add_shape(s, Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (A + B) / 2 + Vector3(0, 0.6, 0)))


## Market stall facing local +Z: counter, posts, a sagging striped awning, and
## the wares of its trade (see TownWares.stall_wares).
static func stall(tm: TownMesh, pos: Vector3, yaw: float, cloth: String, wares: String, rng: RandomNumberGenerator) -> void:
	tm.push_at(pos, yaw, Vector3(0, rng.randf_range(-3, 3), 0))
	var w := rng.randf_range(3.4, 4.2)
	# the counter: a hidden core, upright boards of uneven widths nailed across
	# its front, and a thick slab of a top, its front edge worn round
	tm.box(Vector3(0, 0.5, 0.88), Vector3(w - 0.06, 1.0, 0.7), "boards", Vector3.ZERO, true)
	var bx := -w / 2
	while bx < w / 2 - 0.05:
		var bw := minf(rng.randf_range(0.17, 0.3), w / 2 - bx)
		var bh := rng.randf_range(0.93, 1.0)
		tm.box(Vector3(bx + bw * 0.5, bh * 0.5, 1.25 + rng.randf_range(-0.008, 0.008)), Vector3(bw - 0.012, bh, 0.035), "boards",
			Vector3(rng.randfn(0, 0.4), 0, rng.randfn(0, 0.8)), false)
		bx += bw
	for ry in [0.22, 0.8]:
		tm.box(Vector3(0, ry, 1.29), Vector3(w - 0.1, 0.1, 0.04), "timber", Vector3(0, 0, rng.randfn(0, 0.5)), false)
	tm.box(Vector3(0, 1.04, 0.95), Vector3(w + 0.1, 0.08, 0.95), "timber", Vector3(rng.randfn(0, 0.4), 0, rng.randfn(0, 0.4)), false)
	tm.push(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(-w / 2 - 0.05, 1.04, 1.4)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.045, w + 0.1), Vector2(0, w + 0.1)], 6, "timber")
	tm.pop()
	tm.box(Vector3(0, 1.1, -1.1), Vector3(w, 2.2, 0.3), "boards_grey", Vector3.ZERO, true)
	for x in [-w / 2, w / 2]:
		tm.box(Vector3(x, 1.4, 1.25), Vector3(0.14, 2.8, 0.14), "timber", Vector3(0, 0, rng.randf_range(-3, 3)), false)
		tm.box(Vector3(x, 1.65, -1.25), Vector3(0.14, 3.3, 0.14), "timber", Vector3.ZERO, false)
	# awning: sagging cloth from back (high) to front (low) with a scalloped valance
	var nx := 8
	var nz := 4
	var back_y := 3.3
	var front_y := 2.75
	for i in nx:
		for j in nz:
			var corners := []
			var uvs := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var tx: float = float(c[0]) / nx
				var tz: float = float(c[1]) / nz
				var x := -w / 2 - 0.15 + (w + 0.3) * tx
				var z := -1.35 + 3.0 * tz
				var y := lerpf(back_y, front_y, tz) - sin(tx * PI) * 0.18 * sin(tz * PI)
				corners.append(Vector3(x, y, z))
				uvs.append(Vector2(tx, tz * 0.9))
			tm.quad(corners[0], corners[1], corners[2], corners[3], cloth, uvs, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	for i in nx:
		var x0 := -w / 2 - 0.15 + (w + 0.3) * float(i) / nx
		var x1 := -w / 2 - 0.15 + (w + 0.3) * float(i + 1) / nx
		var y := front_y
		tm.quad(Vector3(x0, y, 1.65), Vector3(x1, y, 1.65), Vector3(x1, y - 0.35, 1.66), Vector3(x0, y - 0.35, 1.66), cloth,
			[Vector2(0, 0.9), Vector2(1, 0.9), Vector2(1, 1.0), Vector2(0, 1.0)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		tm.tri(Vector3(x0, y - 0.35, 1.66), Vector3(x1, y - 0.35, 1.66), Vector3((x0 + x1) / 2, y - 0.55, 1.66), cloth,
			[Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 1)], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# the back shelves, and what this merchant sells (TownWares)
	for i in 3:
		tm.box(Vector3(-1.1 + i * 1.1, 1.5, -0.85), Vector3(0.6, 0.06, 0.4), "wood", Vector3.ZERO, false)
	var wrng := RandomNumberGenerator.new()
	wrng.seed = hash(wares) + int(pos.x * 10.0)
	TownWares.stall_wares(tm, wares, w, wrng)
	TownWares.stall_stock(tm, wares, w, wrng)
	TownFurniture.crate(tm, Vector3(w / 2 + 0.6, 0, -0.5), 0.75, rng.randf_range(0, 40))
	if rng.randf() < 0.6:
		TownFurniture.barrel(tm, Vector3(-w / 2 - 0.6, 0, 0.2))
	TownFurniture.lantern(tm, Vector3(w / 2, 2.8, 1.4), "lantern", 1.0)
	tm.pop()


## The town well. It stands on a footing dug into the street: a ring of flags
## level on top and sunk past the lowest ground under it, whatever the slope.
## height: Callable(x, z) -> ground height; base.y is not used.
static func well(tm: TownMesh, base: Vector3, height: Callable) -> void:
	const FOOT := 1.95
	var rng := RandomNumberGenerator.new()
	rng.seed = 1405
	var lo := 1e9
	var hi := -1e9
	for i in 24:
		for r: float in [0.6, 1.3, FOOT]:
			var g: float = height.call(base.x + cos(TAU * i / 24.0) * r, base.z + sin(TAU * i / 24.0) * r)
			lo = minf(lo, g)
			hi = maxf(hi, g)
	base.y = hi + 0.07                      # top of the footing
	var deep := base.y - lo + 0.35
	tm.push_at(base, 8.0)
	# footing: flags cut to the ring, with a packed core
	tm.lathe(Vector3(0, -deep, 0), [Vector2(FOOT - 0.12, 0), Vector2(FOOT - 0.12, deep - 0.05), Vector2(0.9, deep - 0.05)], 20, "stone_cut", Vector3.ZERO, false)
	var flags := 13
	for i in flags:
		var a := TAU * (i + rng.randf_range(-0.06, 0.06)) / flags
		var out := FOOT + rng.randf_range(-0.05, 0.06)
		var size := Vector3(TAU * 1.62 / flags * rng.randf_range(0.95, 1.02), 0.24, out - 1.12)
		tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3.ZERO))
		TownMesh.Stones.block(tm, Vector3(0, -0.12 + rng.randf_range(-0.012, 0.01), (out + 1.12) * 0.5), size, "stone_cut",
			Vector3(rng.randfn(0, 0.7), rng.randfn(0, 1.2), rng.randfn(0, 0.6)), 3, 0.035, 0.0)
		tm.pop()
	# the drum, course by course, and a worn coping
	var y := 0.0
	for c: Array in [[0.33, 11, 1.0, 0.30, "stone_cut"], [0.29, 12, 0.99, 0.28, "stone_cut"], [0.26, 11, 0.985, 0.28, "stone_cut"], [0.15, 9, 1.02, 0.42, "stone_big_cut"]]:
		var n: int = c[1]
		var turn := rng.randf()
		for i in n:
			var a := TAU * (i + turn) / n
			tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3.ZERO))
			TownMesh.Stones.block(tm, Vector3(0, y + float(c[0]) * 0.5, float(c[2])), Vector3(TAU * (float(c[2]) + 0.10) / n - 0.012, float(c[0]) - 0.012, float(c[3]) + rng.randf_range(-0.02, 0.02)),
				c[4], Vector3(rng.randfn(0, 0.8), rng.randfn(0, 1.0), rng.randfn(0, 0.5)), 3)
			tm.pop()
		y += c[0]
	tm.lathe(Vector3(0, 0, 0), [Vector2(0.80, y - 0.06), Vector2(0.84, 0.0), Vector2(0.84, -deep)], 18, "stone", Vector3.ZERO, false)   # the shaft's lining
	tm.cyl(Vector3(0, 0.22, 0), 0.86, 0.02, "water", 18)
	var cs := CylinderShape3D.new()
	cs.radius = 1.22
	cs.height = y + deep
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, (y - deep) * 0.5, 0)))
	var step := CylinderShape3D.new()      # sides low enough to walk onto
	step.radius = FOOT
	step.height = deep
	tm.add_shape(step, Transform3D(Basis(), Vector3(0, -deep * 0.5, 0)), "cobble")
	# posts let into the coping, braced to the roof
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 1.02, y + 0.78, 0), Vector3(0.16, 1.72, 0.16), "timber", Vector3(0, 0, sx * 1.2), false)
		tm.box(Vector3(sx * 1.02, y + 1.30, 0.28), Vector3(0.09, 0.62, 0.09), "timber", Vector3(42, 0, 0), false)
		tm.box(Vector3(sx * 1.02, y + 1.30, -0.28), Vector3(0.09, 0.62, 0.09), "timber", Vector3(-42, 0, 0), false)
	tm.gable_roof(Vector3.ZERO, 2.2, 2.0, 2.6, 0.9, "shingle_wood", 0.3, 0.05, 0.1, 0.12, "", false)
	# windlass: drum, rope, crank, and the bucket hanging over the water
	var ax := y + 0.72
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-1.0, ax, 0)))
	tm.cyl(Vector3.ZERO, 0.11, 2.0, "log", 10)
	tm.pop()
	for i in 6:
		var x := -0.16 + i * 0.055
		tm.tube([Vector3(x, ax - 0.13, 0), Vector3(x + 0.01, ax, -0.13), Vector3(x + 0.02, ax + 0.13, 0), Vector3(x + 0.04, ax, 0.13), Vector3(x + 0.055, ax - 0.13, 0)], [0.026, 0.026, 0.026, 0.026, 0.026], "rope", 5)
	tm.tube([Vector3(1.0, ax, 0), Vector3(1.24, ax, 0), Vector3(1.27, ax - 0.10, 0.05), Vector3(1.28, ax - 0.30, 0.12), Vector3(1.32, ax - 0.33, 0.13), Vector3(1.52, ax - 0.33, 0.13)], [0.025, 0.025, 0.025, 0.025, 0.025, 0.028], "iron", 7)
	var by := y - 0.12
	tm.cyl(Vector3(0.14, by + 0.46, 0.13), 0.014, ax - by - 0.46, "rope", 5)
	tm.tube([Vector3(-0.05, by + 0.30, 0.13), Vector3(0.0, by + 0.43, 0.13), Vector3(0.14, by + 0.48, 0.13), Vector3(0.28, by + 0.43, 0.13), Vector3(0.33, by + 0.30, 0.13)], [0.012, 0.012, 0.014, 0.012, 0.012], "iron", 5)
	tm.lathe(Vector3(0.14, by, 0.13), [Vector2(0, 0.0), Vector2(0.15, 0.0), Vector2(0.20, 0.32), Vector2(0.175, 0.32), Vector2(0.14, 0.05), Vector2(0, 0.05)], 12, "wood")
	for h: float in [0.06, 0.24]:
		tm.lathe(Vector3(0.14, by + h, 0.13), [Vector2(0.158 + h * 0.15, 0), Vector2(0.172 + h * 0.15, 0.0), Vector2(0.176 + h * 0.15, 0.03), Vector2(0.158 + h * 0.15, 0.03)], 12, "iron")
	tm.tube([Vector3(-0.98, 2.30, 0), Vector3(-0.98, 2.36, 0.22), Vector3(-0.97, 2.30, 0.42), Vector3(-0.97, 2.17, 0.46)], [0.016, 0.016, 0.014, 0.012], "iron", 6)
	TownFurniture.lantern(tm, Vector3(-0.97, 2.18, 0.46), "lantern", 0.8)
	tm.pop()


static func tent(tm: TownMesh, base: Vector3, yaw: float, cloth: String, rng: RandomNumberGenerator) -> void:
	## A-frame canvas tent, open at the front (+Z), with a bedroll inside.
	tm.push_at(base, yaw)
	var w := rng.randf_range(2.6, 3.4)
	var l := rng.randf_range(3.2, 4.0)
	var h := rng.randf_range(2.2, 2.6)
	for sx in [-1, 1]:
		var a := Vector3(sx * w / 2, 0, -l / 2)
		var b := Vector3(sx * w / 2, 0, l / 2)
		var c := Vector3(0, h, l / 2 + 0.2)
		var d := Vector3(0, h, -l / 2)
		# canvas: the ridge dips between the poles, the sides belly in, the hem is pegged
		var skin := func(u: float, t: float) -> Vector3:
			var q := a.lerp(b, u).lerp(d.lerp(c, u), t)
			var slack := sin(PI * u)
			q.y -= slack * 0.17 * t + sin(PI * t) * 0.07
			q.x -= sx * (sin(PI * t) * (0.10 + 0.10 * slack) + sin(u * 19.0 + t * 5.0) * 0.014 * sin(PI * t))
			q.x += sx * 0.07 * pow(1.0 - t, 4.0) * absf(cos(u * PI * 3.0))
			return q
		for i in 12:
			for j in 8:
				var q: Array = []
				var uvq: Array = []
				var nq: Array = []
				for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var u := e.x / 12.0
					var t := e.y / 8.0
					q.append(skin.call(u, t))
					uvq.append(Vector2(u, 1.0 - t))
					var du: Vector3 = skin.call(u + 0.02, t) - skin.call(u - 0.02, t)
					var dt: Vector3 = skin.call(u, t + 0.02) - skin.call(u, t - 0.02)
					var nn := du.cross(dt).normalized()
					nq.append(nn if nn.x * sx > 0.0 else -nn)
				tm.quad(q[0], q[1], q[2], q[3], cloth, uvq, nq)
		# guy ropes and pegs
		for u: float in [0.0, 0.34, 0.67, 1.0]:
			var hem: Vector3 = skin.call(u, 0.0)
			tm.cyl(hem + Vector3(sx * 0.06, -0.08, 0), 0.022, 0.2, "wood_dark", 5)
			if u == 0.0 or u == 1.0:
				var peg := Vector3(sx * (w / 2 + 0.75), 0.0, hem.z + (0.55 if u > 0.5 else -0.55))
				tm.cyl(peg - Vector3(0, 0.08, 0), 0.025, 0.24, "wood_dark", 5)
				tm.tube([peg + Vector3(0, 0.1, 0), Vector3(0, h, hem.z)], [0.011, 0.011], "straw", 4)
	tm.tri(Vector3(-w / 2, 0, -l / 2), Vector3(w / 2, 0, -l / 2), Vector3(0, h, -l / 2), cloth, [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)])
	# flaps tied open
	for sx in [-1, 1]:
		tm.tri(Vector3(sx * w / 2, 0, l / 2), Vector3(sx * w * 0.08, h * 0.82, l / 2 + 0.16), Vector3(sx * (w / 2 + 0.5), 0.2, l / 2 + 0.5), cloth, [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)])
	tm.cyl(Vector3(0, 0, l / 2 + 0.25), 0.05, h + 0.3, "wood_dark", 5)
	tm.cyl(Vector3(0, 0, -l / 2 - 0.05), 0.05, h + 0.2, "wood_dark", 5)
	tm.box(Vector3(0, 0.08, -0.3), Vector3(0.9, 0.14, 2.0), ["rug_red", "rug_blue", "rug_green"][rng.randi() % 3], Vector3.ZERO, false)
	tm.blob(Vector3(0, 0.2, -1.1), Vector3(0.35, 0.1, 0.2), "cloth_bed", 6, 3)
	TownFurniture.chest(tm, Vector3(w / 2 - 0.6, 0, -l / 2 + 0.5), 0)
	tm.pop()


static func campfire(tm: TownMesh, base: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(base)
	for i in 9:
		var a := TAU * i / 9.0
		rock(tm, base + Vector3(cos(a) * 0.92, 0.0, sin(a) * 0.92), rng, rng.randf_range(0.2, 0.28))
	for i in 3:
		tm.box(base + Vector3(0, 0.15, 0), Vector3(1.2, 0.14, 0.14), "log", Vector3(0, i * 60.0, 10), false)
	tm.blob(base + Vector3(0, 0.1, 0), Vector3(0.5, 0.08, 0.5), "fire", 10, 3)
	tm.flame(base + Vector3(0, 0.16, 0), 1.4, 1.5)
	# logs to sit on
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		tm.push(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, PI / 2), base + Vector3(cos(a) * 2.6, 0.3, sin(a) * 2.6) + Vector3(-sin(a), 0, cos(a)) * 0.0))
		tm.cyl(Vector3(0, -0.9, 0), 0.3, 1.8, "great_bark", 14, 0.28, false, false)
		for e: float in [-0.91, 0.9]:
			tm.cyl(Vector3(0, e, 0), 0.285, 0.01, "log", 14)
		tm.pop()


static func bridge(tm: TownMesh, a: Vector3, b: Vector3, width: float, stone: bool) -> void:
	## Arched bridge from a to b (both on the banks). Walkable.
	var d := b - a
	var length := d.length()
	var yaw := atan2(d.x, d.z)
	tm.push(Transform3D(Basis(Vector3.UP, yaw), a))
	var n := 10
	var rise := 0.9
	var prev := Vector3.ZERO
	for k in n + 1:
		var t := float(k) / n
		var p := Vector3(0, rise * sin(PI * t), length * t)
		if k > 0:
			var mid := (prev + p) / 2
			var seg := p - prev
			var pitch := atan2(seg.y, seg.z)
			tm.box(mid + Vector3(0, -0.1, 0), Vector3(width, 0.24, seg.length() + 0.05), "cobble" if stone else "boards", Vector3(-rad_to_deg(pitch), 0, 0), true)
			if not stone:
				tm._shapes[-1][2] = "=bridge"      # boards over a gap ring hollow
			for sx in [-1, 1]:
				if stone:
					tm.box(mid + Vector3(sx * (width / 2 + 0.15), 0.35, 0), Vector3(0.3, 0.7, seg.length() + 0.05), "stone", Vector3(-rad_to_deg(pitch), 0, 0), true)
				else:
					tm.box(mid + Vector3(sx * (width / 2 - 0.05), 0.95, 0), Vector3(0.1, 0.1, seg.length() + 0.05), "wood", Vector3(-rad_to_deg(pitch), 0, 0), false)
					tm.box(prev + Vector3(sx * (width / 2 - 0.05), 0.5, 0), Vector3(0.14, 1.0, 0.14), "wood_dark", Vector3.ZERO, false)
					var s := BoxShape3D.new()
					s.size = Vector3(0.2, 1.1, seg.length())
					tm.add_shape(s, Transform3D(Basis(Vector3.RIGHT, -pitch), mid + Vector3(sx * (width / 2), 0.55, 0)))
		prev = p
	if stone:
		# the arch underneath
		for k in 9:
			var t := float(k) / 8.0
			tm.box(Vector3(0, rise * sin(PI * t) - 0.55, length * t), Vector3(width + 0.4, 0.5, length / 8.0 + 0.1), "stone_big", Vector3.ZERO, false)
	tm.pop()


static func shrine_ring(tm: TownMesh, base: Vector3, radius: float, mat: String) -> void:
	## A thin ring of rune stones, drawn flat (spun by TownAnim on its own node).
	var n := 12
	for k in n:
		var a := TAU * k / n
		tm.box(base + Vector3(cos(a) * radius, 0, sin(a) * radius), Vector3(0.25, 0.35, 0.08), mat, Vector3(0, rad_to_deg(-a) + 90, 0), false)
