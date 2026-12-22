extends Node3D
## What stands beside the trails of the land beyond (beyond_trails.gd): plank
## bridges and stepping-stone fords, cairns, leaning milestones, broken
## signposts that still name the next places, wrecked carts, wheels, carcasses (beyond_remains.gd),
## and abandoned camps where wandering squads (mob_squads.gd) stop to rest.
##
## plan() only decides what goes where (a few ms). Meshes are built one per
## frame when the player comes within BUILD_AT and freed past DROP_AT, so
## nothing is added to the loading time. Built with TownMesh + BeyondMats.

const Carving := preload("res://scripts/polish/carving.gd")
const Remains := preload("res://scripts/beyond/beyond_remains.gd")
const BUILD_AT := 270.0
const DROP_AT := 340.0
const CAMP_EVERY := 430.0
const B := BeyondWorldGen.Biome
## Region look: [stone, cloth]
const LOOK := {
	B.VALE: ["stone", "cloth_red"], B.DEEPWOOD: ["stone_moss", "cloth_green"],
	B.FROSTPEAKS: ["stone_frost", "cloth_blue"], B.BADLANDS: ["stone_sand", "cloth_orange"],
	B.MIREFEN: ["stone_mire", "cloth_teal"], B.ASHEN: ["stone_black", "cloth_crimson"],
	B.SHIMMER: ["stone_lilac", "cloth_purple"], B.HIGHLANDS: ["stone_dark", "cloth_cream"],
	B.EVERFALL: ["stone_moss", "cloth_orange"], B.SALTMIRROR: ["stone_frost", "cloth_cream"],
	B.NIGHTFOLD: ["stone_black", "cloth_purple"], B.SHORE: ["stone_dark", "cloth_teal"],
}

## [{kind, xz, yaw, seed, ...}]; yaw turns local -Z along the trail.
var props: Array = []
var trails: Node3D
var gen: BeyondWorldGen
var _dead := {}           # biome -> how many carcasses it has so far
var _built := {}          # index -> Node3D
var _queue: Array = []
var _t := 0.0
var rng := RandomNumberGenerator.new()
var tm: TownMesh
var at: Vector3           # world position of the prop being built
var turn: Basis


func plan(owner_trails: Node3D) -> void:
	trails = owner_trails
	gen = trails.gen
	rng.seed = BeyondWorldGen.SEED + 4200
	props.clear()
	trails.camps.clear()
	_dead.clear()
	Remains.fetch()
	for i in trails.edges.size():
		var e: Dictionary = trails.edges[i]
		for b in e.bridges:
			var mid: Vector2 = (b[0] + b[1]) * 0.5
			props.append({"kind": "bridge", "xz": mid, "yaw": _yaw(b[1] - b[0]), "from": b[0], "to": b[1], "seed": rng.randi()})
		_fords(i, e)
		_roadside(i, e)
	_every_kind_once()
	for n in trails.nodes.size():
		if trails.links[n].size() >= 3 and trails.nodes[n].name == "":
			_signpost_at(n)


static func _yaw(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


## Shallow crossings get stepping stones.
func _fords(_i: int, e: Dictionary) -> void:
	var run := PackedVector2Array()
	for p: Vector2 in e.pts:
		var h := gen.height_at(p.x, p.y)
		if h < 0.15 and h > trails.DEEP:
			run.append(p)
		elif not run.is_empty():
			if run.size() >= 2 and run.size() < 14 and not trails._on_bridge(e, run[0]):
				props.append({"kind": "ford", "xz": run[run.size() / 2], "yaw": 0.0, "pts": run, "seed": rng.randi()})
			run = PackedVector2Array()


func _roadside(i: int, e: Dictionary) -> void:
	var s := rng.randf_range(45.0, 110.0)
	while s < float(e.len) - 30.0:
		var p: Vector2 = trails.point_at(i, s)
		var d: Vector2 = trails.heading_at(i, s)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var step := rng.randf_range(80.0, 150.0)
		if _can_camp(p, d, side, i, s):
			s += step
			continue
		var roll := rng.randf()
		var kind := "cairn"
		var off := 2.7
		if roll > 0.42:
			kind = "milestone"
		if roll > 0.62:
			kind = "wheel"
		if roll > 0.72:
			kind = "bones"
			off = 3.4
		if roll > 0.82:
			kind = "cart"
			off = 4.2
		if roll > 0.91:
			kind = "pole"
		var q := p + d.orthogonal() * side * off
		if _dry(q) and _open_ground(q, 8.0):
			var prop := {"kind": kind, "xz": q, "yaw": _yaw(d) + rng.randf_range(-0.3, 0.3), "seed": rng.randi(), "by": [p, d, side]}
			if kind == "bones" and not _lay_out(prop, p, d, side):
				prop.kind = "cairn"
			props.append(prop)
		s += step


## The dice leave some regions without a carcass: there a cairn or a stone makes way for one.
func _every_kind_once() -> void:
	for biome: int in Remains.LIVED:
		if _dead.has(biome):
			continue
		for prop in props:
			if prop.kind in ["cairn", "milestone", "wheel"] and gen.biome_at(prop.xz.x, prop.xz.y) == biome \
					and _lay_out(prop, prop.by[0], prop.by[1], prop.by[2], true):
				prop.kind = "bones"
				break


## Picks whose carcass lies here and moves it clear of the trail. The creature
## that belongs to the region comes first and every other time after that. False
## when nothing fits: too steep, too bumpy or too near another trail.
func _lay_out(prop: Dictionary, p: Vector2, d: Vector2, side: float, only_its_own := false) -> bool:
	var biome: int = gen.biome_at(prop.xz.x, prop.xz.y)
	var kin: Array = Remains.LIVED[biome]
	var n: int = _dead.get(biome, 0)
	var own := RandomNumberGenerator.new()
	own.seed = int(prop.seed)
	for t in (1 if only_its_own else kin.size()):
		var who: String = kin[([0, 1, 0, 2][n % 4] + t) % kin.size()]
		var size := own.randf_range(0.94, 1.12)
		var room: Vector2 = Remains.ROOM[who] * size
		for s: float in [side, -side]:
			var q := p + d.orthogonal() * s * (room.x + 3.0)
			var yaw: float = prop.yaw + (PI if own.randf() < 0.5 else 0.0)
			if _dry(q) and _open_ground(q, 10.0) and _lies_well(q, yaw, room):
				prop.merge({"xz": q, "yaw": yaw, "who": who, "size": size, "biome": biome}, true)
				_dead[biome] = n + 1
				return true
	return false


func _lies_well(q: Vector2, yaw: float, room: Vector2) -> bool:
	var ground := func(x: float, z: float) -> float:
		var o := q + Vector2(x, z).rotated(-yaw)
		return gen.height_at(o.x, o.y)
	for i in [-1.0, 0.0, 1.0]:
		for j in [-1.0, 0.0, 1.0]:
			var o := q + Vector2(i * room.x, j * room.y).rotated(-yaw)
			if trails.near_trail(o.x, o.y, 1.9):
				return false
	return Remains.roughness(room, ground) < 0.28


## Where no tree or boulder may stand: [Vector2 centre, radius].
func clearings() -> Array:
	var out := []
	for p in props:
		if p.kind == "bones":
			out.append([p.xz, (Remains.ROOM[p.who] as Vector2).y * float(p.size) + 0.6])
	return out


## An abandoned camp on flat ground beside the trail, if none is near.
func _can_camp(p: Vector2, d: Vector2, side: float, edge: int, s: float) -> bool:
	if trails.edges[edge].open.x > s or trails.edges[edge].open.y < s:
		return false
	var q := p + d.orthogonal() * side * 10.5
	for c in trails.camps:
		if c.xz.distance_to(q) < CAMP_EVERY:
			return false
	if not _open_ground(q, 90.0) or not _dry(q):
		return false
	var h := gen.height_at(q.x, q.y)
	for k in 8:
		var o := q + Vector2.from_angle(k * TAU / 8.0) * 5.5
		var hh := gen.height_at(o.x, o.y)
		if absf(hh - h) > 1.3 or hh < 0.8 or trails.near_trail(o.x, o.y, 2.0):
			return false
	var yaw := _yaw(p - q)
	trails.camps.append({"xz": q, "edge": edge, "s": s, "yaw": yaw})
	props.append({"kind": "camp", "xz": q, "yaw": yaw, "seed": rng.randi()})
	return true


func _dry(q: Vector2) -> bool:
	return gen.height_at(q.x, q.y) > 0.9 and gen.normal_at(q.x, q.y).y > 0.86


## Not inside (or within `margin` of) a place or too near an arch.
func _open_ground(q: Vector2, margin: float) -> bool:
	for n in trails.nodes:
		if n.name != "" and n.xz.distance_to(q) < maxf(margin, 22.0):
			return false
	return true


## A post at a fork whose arms name the next place down each trail.
func _signpost_at(n: int) -> void:
	var xz: Vector2 = trails.nodes[n].xz
	var arms := []
	for i: int in trails.links[n]:
		var e: Dictionary = trails.edges[i]
		var out := 14.0 if e.a == n else float(e.len) - 14.0
		var dir: Vector2 = ((trails.point_at(i, out) as Vector2) - xz).normalized()
		var title := _next_place(n, i)
		if title != "" and arms.size() < 4:
			arms.append([dir, title])
	if arms.size() < 2:
		return
	# Stand in the widest gap between the trails.
	var angles := []
	for a in arms:
		angles.append((a[0] as Vector2).angle())
	angles.sort()
	var gap := 0.0
	var mid := 0.0
	for k in angles.size():
		var g: float = fposmod(angles[(k + 1) % angles.size()] - angles[k], TAU)
		if g > gap:
			gap = g
			mid = angles[k] + g * 0.5
	var q := xz + Vector2.from_angle(mid) * 3.4
	for p in props:
		if p.kind == "signpost" and p.xz.distance_to(q) < 60.0:
			return
	if _dry(q):
		props.append({"kind": "signpost", "xz": q, "yaw": 0.0, "arms": arms, "seed": rng.randi()})


## First named place reached by leaving node n along edge i.
func _next_place(n: int, i: int) -> String:
	var came := {n: true}
	var here: int = trails.edges[i].b if trails.edges[i].a == n else trails.edges[i].a
	var edge: Array = [[0.0, here]]
	while not edge.is_empty():
		edge.sort_custom(func(a, b) -> bool: return a[0] < b[0])
		var cur: Array = edge.pop_front()
		if came.has(cur[1]):
			continue
		came[cur[1]] = true
		if trails.nodes[cur[1]].name != "":
			return trails.nodes[cur[1]].name
		for j: int in trails.links[cur[1]]:
			var e: Dictionary = trails.edges[j]
			edge.append([cur[0] + float(e.len), e.b if e.a == cur[1] else e.a])
	return ""


# --- Streaming ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not _queue.is_empty():
		var i: int = _queue.pop_front()
		if not _built.has(i):
			_build(i)
	_t -= delta
	if _t > 0.0 or trails == null:
		return
	_t = 0.6
	var cam := get_viewport().get_camera_3d()
	if cam:
		update_near(Vector2(cam.global_position.x, cam.global_position.z))


func update_near(here: Vector2) -> void:
	_queue.clear()
	var near := []
	for i in props.size():
		var d: float = props[i].xz.distance_to(here)
		if _built.has(i):
			if d > DROP_AT:
				_built[i].queue_free()
				_built.erase(i)
		elif d < BUILD_AT:
			near.append([d, i])
	near.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for n in near:
		_queue.append(n[1])


## Builds prop i now (also used by tests). Returns its root.
func _build(i: int) -> Node3D:
	var p: Dictionary = props[i]
	rng.seed = int(p.seed)
	var root := Node3D.new()
	root.name = "%s_%d" % [String(p.kind).capitalize(), i]
	at = Vector3(p.xz.x, gen.height_at(p.xz.x, p.xz.y), p.xz.y)
	turn = Basis(Vector3.UP, p.yaw)
	root.transform = Transform3D(turn, at)
	add_child(root)
	_built[i] = root
	tm = TownMesh.new()
	var look: Array = LOOK[gen.biome_at(p.xz.x, p.xz.y)]
	match String(p.kind):
		"bridge": _bridge(p)
		"ford": _ford(p, look)
		"cairn": _cairn(look)
		"milestone": _milestone(look)
		"wheel": _wheel_and_crate()
		"bones": Remains.lay(root, p.who, p.biome, _g, DROP_AT - 10.0, p.size)
		"cart": _cart()
		"pole": _pole(look)
		"camp": _camp(look)
		"signpost": _signpost(p, root)
	var mi := BeyondMats.commit(tm, root, "Mesh", p.kind in ["bridge", "camp", "cart", "signpost"])
	if mi:
		mi.visibility_range_end = DROP_AT - 10.0
	return root


## Ground at local (x, z) relative to the prop's root.
func _g(x: float, z: float) -> float:
	var w := at + turn * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - at.y


func _on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, _g(x, z) + up, z)


# --- The pieces ------------------------------------------------------------------

## Planks on posts with a rope-and-pole rail, a board or two missing.
func _bridge(p: Dictionary) -> void:
	var half: float = p.from.distance_to(p.to) * 0.5 + 1.2
	var y0 := _g(0, half)          # `from` is behind (+Z)
	var y1 := _g(0, -half)
	var floor_y := maxf(BeyondWorldGen.SEA_LEVEL + 0.75 - at.y, minf(y0, y1) + 0.05)
	var deck := func(z: float) -> float:
		var t := (half - z) / (half * 2.0)
		var y := lerpf(y0, y1, t) + 0.06
		# Level over the water, easing down to both banks.
		return lerpf(y, maxf(floor_y, y), smoothstep(0.0, 0.14, minf(t, 1.0 - t)))
	var n := int(ceil(half * 2.0 / 0.62))
	var gone := rng.randi_range(int(n * 0.3), int(n * 0.7))
	for k in n:
		if k == gone or rng.randf() < 0.035:
			continue
		var z := half - (k + 0.5) * half * 2.0 / n
		tm.box(Vector3(rng.randf_range(-0.07, 0.07), float(deck.call(z)) + rng.randf_range(-0.02, 0.02), z),
			Vector3(rng.randf_range(2.25, 2.6), 0.09, 0.5), "boards_grey" if rng.randf() < 0.7 else "boards",
			Vector3(0, rng.randf_range(-4, 4), rng.randf_range(-1.5, 1.5)), false)
	# Walkable slabs and beams under the planks, posts and rails at the sides.
	var bays := maxi(2, int(ceil(half * 2.0 / 4.0)))
	for k in bays:
		var za := half - k * half * 2.0 / bays
		var zb := half - (k + 1) * half * 2.0 / bays
		var ya: float = deck.call(za)
		var yb: float = deck.call(zb)
		var run := za - zb
		var slab := BoxShape3D.new()
		slab.size = Vector3(2.5, 0.3, sqrt(run * run + (yb - ya) * (yb - ya)) + 0.1)
		tm.add_shape(slab, Transform3D(Basis(Vector3.RIGHT, atan2(yb - ya, run)), Vector3(0, (ya + yb) * 0.5 - 0.11, (za + zb) * 0.5)), "=bridge")
		for sx: float in [-1.0, 1.0]:
			tm.tube([Vector3(sx * 0.9, ya - 0.16, za), Vector3(sx * 0.9, yb - 0.16, zb)], [0.1, 0.1], "log", 5)
			var bed := minf(_g(sx * 1.15, za), ya)
			var tall := 1.05 if rng.randf() < 0.85 else 0.35
			tm.tube([Vector3(sx * 1.2, bed - 0.6, za), Vector3(sx * 1.16, ya + tall, za)], [0.1, 0.07], "log", 5)
			if tall > 1.0 and rng.randf() < 0.75:
				tm.tube([Vector3(sx * 1.16, ya + 0.95, za), Vector3(sx * 1.2, (ya + yb) * 0.5 + 0.72, (za + zb) * 0.5), Vector3(sx * 1.16, yb + 0.95, zb)],
					[0.035, 0.03, 0.035], "timber", 4)


func _ford(p: Dictionary, look: Array) -> void:
	var pts: PackedVector2Array = p.pts
	for k in pts.size() - 1:
		for j in 3:
			var q := pts[k].lerp(pts[k + 1], (j + rng.randf() * 0.4) / 3.0) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			var local := turn.inverse() * (Vector3(q.x, 0, q.y) - Vector3(at.x, 0, at.z))
			var r := rng.randf_range(0.4, 0.65)
			var top := maxf(BeyondWorldGen.SEA_LEVEL + 0.1 - at.y, _g(local.x, local.z) + 0.1)
			tm.blob(Vector3(local.x, top - 0.28, local.z), Vector3(r, 0.34, r * 0.85), look[0], 7, 4)
			var sh := CylinderShape3D.new()
			sh.radius = r * 0.8
			sh.height = 0.6
			tm.add_shape(sh, Transform3D(Basis(), Vector3(local.x, top - 0.3, local.z)))


func _cairn(look: Array) -> void:
	var y := _g(0, 0) - 0.1
	var r := rng.randf_range(0.45, 0.7)
	for k in rng.randi_range(4, 6):
		var h := r * rng.randf_range(0.32, 0.45)
		tm.blob(Vector3(rng.randf_range(-0.07, 0.07), y + h, rng.randf_range(-0.07, 0.07)), Vector3(r, h, r * rng.randf_range(0.75, 1.0)), look[0], 7, 4)
		y += h * 1.6
		r *= rng.randf_range(0.68, 0.82)
	for k in 4:
		var a := rng.randf() * TAU
		tm.blob(_on(cos(a) * 0.95, sin(a) * 0.95, 0.04), Vector3(0.2, 0.13, 0.17), look[0], 6, 3)
	if rng.randf() < 0.4:      # a traveller's strip of cloth
		tm.tube([Vector3(0.1, y - 0.2, 0), Vector3(0.25, y + 0.9, 0)], [0.035, 0.025], "timber", 4)
		_rag(Vector3(0.24, y + 0.85, 0), 0.55, look[1])
	var sh := CylinderShape3D.new()
	sh.radius = 0.5
	sh.height = 1.2
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, 0.6, 0)))


func _rag(p: Vector3, w: float, cloth: String) -> void:
	var a := p
	var b := p + Vector3(w, -0.12, 0.1)
	var c := p + Vector3(w * 0.85, -0.42, 0.14)
	var d := p + Vector3(0, -0.3, 0)
	tm.quad(a, b, c, d, cloth)
	tm.quad(d, c, b, a, cloth)


func _milestone(look: Array) -> void:
	var lean := Vector3(rng.randf_range(-14, 14), rng.randf_range(-20, 20), rng.randf_range(-12, 12))
	var h := rng.randf_range(0.9, 1.5)
	tm.box(_on(0, 0, h * 0.4), Vector3(0.5, h, 0.28), look[0], lean)
	tm.blob(_on(0, 0, h * 0.86), Vector3(0.27, 0.2, 0.16), look[0], 7, 4)
	for k in 3:
		var a := rng.randf() * TAU
		tm.blob(_on(cos(a) * 0.5, sin(a) * 0.5), Vector3(0.18, 0.12, 0.15), look[0], 6, 3)


func _wheel_and_crate() -> void:
	tm.push_at(_on(0, 0, 0.06), rng.randf() * 360.0, Vector3(82, 0, 0))
	_wheel(Vector3.ZERO)
	tm.pop()
	for k in rng.randi_range(1, 3):
		var s := rng.randf_range(0.45, 0.7)
		tm.box(_on(rng.randf_range(-1.8, 1.8), rng.randf_range(0.8, 1.8), s * 0.35), Vector3(s, s, s), "boards_grey",
			Vector3(rng.randf_range(-20, 20), rng.randf() * 90.0, rng.randf_range(-25, 25)))


## A spoked wheel in the XY plane.
func _wheel(c: Vector3, r := 0.62) -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c))
	tm.lathe(Vector3(0, -0.045, 0), [Vector2(r - 0.09, 0), Vector2(r, 0), Vector2(r, 0.09), Vector2(r - 0.09, 0.09), Vector2(r - 0.09, 0)], 14, "wood_dark")
	tm.cyl(Vector3(0, -0.09, 0), 0.1, 0.18, "wood", 7)
	tm.pop()
	for k in 4:
		tm.box(c, Vector3(0.055, r * 1.85, 0.05), "wood", Vector3(0, 0, k * 45.0 + 10.0), false)


## A cart down on one axle, its load long gone.
func _cart() -> void:
	tm.push_at(_on(0, 0), rng.randf_range(-25, 25), Vector3(rng.randf_range(-5, 5), 0, 13))
	tm.box(Vector3(0, 0.62, 0), Vector3(1.5, 0.1, 2.5), "boards_grey")
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 0.75, 0.86, 0.1), Vector3(0.07, 0.42, 2.2), "boards", Vector3(0, 0, sx * -7.0), false)
	tm.box(Vector3(0, 0.86, 1.2), Vector3(1.5, 0.4, 0.07), "boards", Vector3(-12, 0, 0), false)
	tm.box(Vector3(0, 0.5, 0.2), Vector3(1.9, 0.1, 0.12), "timber", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.5, 0.6, -1.2), Vector3(sx * 0.42, 0.3, -2.9)], [0.05, 0.04], "timber", 4)
	tm.push_at(Vector3(0.98, 0.55, 0.2), 90.0)
	_wheel(Vector3.ZERO)
	tm.pop()
	tm.pop()
	tm.push_at(_on(-1.7, 0.6, 0.08), 30.0, Vector3(84, 0, 0))
	_wheel(Vector3.ZERO)
	tm.pop()
	for k in 2:
		var s := rng.randf_range(0.4, 0.6)
		tm.box(_on(rng.randf_range(-2.2, -0.6), rng.randf_range(1.6, 2.6), s * 0.4), Vector3(s, s, s), "boards", Vector3(0, rng.randf() * 90.0, 20))


func _pole(look: Array) -> void:
	tm.tube([_on(0, 0, -0.4), _on(0.12, 0.05, 2.9)], [0.07, 0.05], "log", 5)
	tm.box(_on(0.1, 0.05, 2.55), Vector3(0.9, 0.06, 0.06), "timber", Vector3(0, 0, 6), false)
	_rag(_on(0.12, 0.05, 2.5), 0.45, look[1])
	_rag(_on(-0.3, 0.05, 2.46), 0.3, look[1])
	tm.blob(_on(0.1, 0.05, 2.98), Vector3(0.13, 0.15, 0.16), "bone", 6, 4)
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		tm.blob(_on(cos(a) * 0.28, sin(a) * 0.28), Vector3(0.2, 0.16, 0.18), look[0], 6, 3)


## Cold fire ring, log seats, a slumped lean-to and what was left behind.
## The fire stays clear in the middle: squads light it when they stop here.
func _camp(look: Array) -> void:
	for k in 9:
		var a := TAU * k / 9.0
		tm.blob(_on(cos(a) * 0.72, sin(a) * 0.72, 0.05), Vector3(0.2, 0.15, 0.18), look[0], 6, 3)
	tm.blob(_on(0, 0, -0.02), Vector3(0.6, 0.08, 0.6), "obsidian", 8, 3)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		tm.tube([_on(cos(a) * 0.5, sin(a) * 0.5, 0.08), _on(0, 0, 0.3)], [0.07, 0.05], "log", 5)
	for a: float in [2.2, 4.0]:       # seats
		var c := _on(cos(a) * 2.3, sin(a) * 2.3, 0.2)
		var along := Vector3(-sin(a), 0, cos(a)) * 0.95
		tm.tube([c - along, c + along], [0.23, 0.2], "log", 7)
	# Lean-to at the back (+Z), one side fallen in.
	var z := 4.4
	var y := _g(0, z)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 1.5, y - 0.2, z - 0.9), Vector3(sx * 1.45, y + (1.75 if sx < 0.0 else 1.05), z - 0.9)], [0.07, 0.05], "log", 5)
	var front_l := Vector3(-1.6, y + 1.75, z - 0.95)
	var front_r := Vector3(1.6, y + 1.05, z - 0.95)
	var back_l := _on(-1.7, z + 1.1, 0.05)
	var back_r := _on(1.7, z + 1.1, 0.05)
	tm.quad(front_l, front_r, back_r, back_l, look[1])
	tm.quad(back_l, back_r, front_r, front_l, look[1])
	tm.tube([front_l, front_r], [0.05, 0.05], "timber", 4)
	tm.box(_on(-0.4, z, 0.06), Vector3(0.8, 0.1, 1.7), "thatch", Vector3(0, 12, 0), false)
	tm.box(_on(3.3, 1.0, 0.3), Vector3(0.7, 0.6, 0.6), "boards_grey", Vector3(0, 35, 0))
	tm.lathe(_on(3.2, 2.1, 0.28), [Vector2(0, -0.45), Vector2(0.28, -0.45), Vector2(0.34, 0), Vector2(0.28, 0.45), Vector2(0, 0.45)], 8, "boards", Vector3.ZERO, true)
	tm.box(_on(-3.1, 0.8, 0.5), Vector3(0.08, 1.2, 0.08), "timber", Vector3(0, 0, 10), false)   # a drying rack
	tm.box(_on(-3.1, 2.2, 0.5), Vector3(0.08, 1.2, 0.08), "timber", Vector3(0, 0, 6), false)
	tm.box(_on(-3.15, 1.5, 1.05), Vector3(0.06, 0.06, 1.7), "timber", Vector3.ZERO, false)


func _signpost(p: Dictionary, root: Node3D) -> void:
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	tm.tube([_on(0, 0, -0.5), _on(0, 0, 1.3) + lean * 0.5, _on(0, 0, 2.75) + lean], [0.1, 0.085, 0.07], "log", 6)
	var sh := CylinderShape3D.new()
	sh.radius = 0.14
	sh.height = 2.6
	tm.add_shape(sh, Transform3D(Basis(), _on(0, 0, 1.3)))
	var y := 2.45
	var fallen := rng.randi() % maxi(p.arms.size(), 1) if rng.randf() < 0.5 else -1
	for k in p.arms.size():
		var dir: Vector2 = p.arms[k][0]
		var title: String = p.arms[k][1]
		var length := clampf(0.5 + title.length() * 0.075, 1.0, 2.1)
		var yaw := atan2(-dir.y, dir.x)        # local +X points down the trail
		var xf: Transform3D
		if k == fallen:
			xf = Transform3D(Basis(Vector3.UP, yaw + 0.5) * Basis(Vector3.RIGHT, -1.35), _on(0.7, 0.6, 0.1))
		else:
			xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, rng.randf_range(-0.16, 0.2)), _on(0, 0, y) + lean * (y / 2.75))
			y -= 0.36
		tm.push(xf)
		tm.box(Vector3(length * 0.5, 0, 0.09), Vector3(length, 0.26, 0.05), "signboard", Vector3.ZERO, false)
		tm.box(Vector3(length + 0.02, 0, 0.09), Vector3(0.19, 0.19, 0.045), "signboard", Vector3(0, 0, 45), false)
		tm.pop()
		for face in ([0.117, 0.063] if k != fallen else [0.117]):
			var flip := Basis() if face > 0.1 else Basis(Vector3.UP, PI)
			Carving.cut(root, xf * Transform3D(flip, Vector3(length * 0.5, 0, face)), title, Vector2(length - 0.14, 0.15), "wood", 28.0)
