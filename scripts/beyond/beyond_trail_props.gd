extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## What stands beside the trails of the land beyond (beyond_trails.gd): plank
## bridges and stepping-stone fords, cairns, leaning milestones, broken
## signposts that still name the next places, wrecked carts, wheels, carcasses (beyond_remains.gd),
## and abandoned camps where wandering squads (mob_squads.gd) stop to rest.
##
## plan() only decides what goes where (a few ms). The things themselves
## (trail_pieces.gd) are made one at a time when the player comes within
## BUILD_AT and freed past DROP_AT, so nothing is added to the loading time.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const Pieces := preload("res://scripts/beyond/trail_pieces.gd")
const Remains := preload("res://scripts/beyond/beyond_remains.gd")
const BUILD_AT := 270.0
const DROP_AT := 340.0
const CAMP_EVERY := 430.0
const B := BeyondWorldGen.Biome
## Region look: [stone, cloth]
const LOOK := {
	B.VALE: ["stone", "cloth_wine"], B.DEEPWOOD: ["stone_moss", "cloth_moss"],
	B.FROSTPEAKS: ["stone_frost", "cloth_slate"], B.BADLANDS: ["stone_sand", "cloth_rust"],
	B.MIREFEN: ["stone_mire", "cloth_slate"], B.ASHEN: ["stone_black", "cloth_wine"],
	B.SHIMMER: ["stone_lilac", "cloth_oat"], B.HIGHLANDS: ["stone_dark", "cloth_cream"],
	B.EVERFALL: ["stone_moss", "cloth_rust"], B.SALTMIRROR: ["stone_frost", "cloth_cream"],
	B.NIGHTFOLD: ["stone_black", "cloth_oat"], B.SHORE: ["stone_dark", "cloth_slate"],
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
var _busy := false        # one prop at a time is being shaped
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
	if not _queue.is_empty() and not _busy:
		var i: int = _queue.pop_front()
		if not _built.has(i):
			_build(i, true)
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


## Behind the loading screen: every prop within `reach` of the arrival is
## built before the land counts as whole, so no signpost or cart appears in
## front of the player once the curtain is gone.
func build_close(here: Vector2, reach := 150.0) -> void:
	var near := []
	for i in props.size():
		var d: float = props[i].xz.distance_to(here)
		if d < reach:
			near.append([d, i])
	near.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for n in near:
		var i: int = n[1]
		var tree := get_tree()
		while _busy and is_inside_tree():   # one at a time: `at` and `turn` are shared
			await tree.process_frame
		if not is_inside_tree():
			return
		if _built.has(i):
			# the streamer may have it half way (its shape still on a worker)
			var held: Node3D = _built[i]
			while is_instance_valid(held) and held.is_inside_tree() and not held.get_meta("up", true):
				await tree.process_frame
			continue
		var p: Dictionary = props[i]
		if p.kind == "bones":
			_build(i, false)
			await Pace.rest("trail prop: bones")
			continue
		rng.seed = int(p.seed)
		var root := Node3D.new()
		root.name = "%s_%d" % [String(p.kind).capitalize(), i]
		at = Vector3(p.xz.x, gen.height_at(p.xz.x, p.xz.y), p.xz.y)
		turn = Basis(Vector3.UP, p.yaw)
		root.transform = Transform3D(turn, at)
		root.set_meta("up", false)
		add_child(root)
		_built[i] = root
		var biome: int = gen.biome_at(p.xz.x, p.xz.y)
		var piece = Pieces.plan(gen, root.transform, biome, LOOK[biome], int(p.seed))
		_busy = true
		await Pace.on_worker(piece.shape.bind(p), "trail prop: shape", false, get_instance_id())
		_busy = false
		if not is_instance_valid(root) or not root.is_inside_tree():
			return
		await _stand(root, piece)
		if is_instance_valid(root):
			root.set_meta("up", true)
		await Pace.rest("trail prop: near")


## Builds prop i now (also used by tests). Returns its root. In play the shapes
## are worked out on another thread, so a cart coming into sight costs no frame.
func _build(i: int, aside := false) -> Node3D:
	var p: Dictionary = props[i]
	rng.seed = int(p.seed)
	var root := Node3D.new()
	root.name = "%s_%d" % [String(p.kind).capitalize(), i]
	at = Vector3(p.xz.x, gen.height_at(p.xz.x, p.xz.y), p.xz.y)
	turn = Basis(Vector3.UP, p.yaw)
	root.transform = Transform3D(turn, at)
	root.set_meta("up", not aside)
	add_child(root)
	_built[i] = root
	if p.kind == "bones":
		root.set_meta("up", true)
		Remains.lay(root, p.who, p.biome, _g, DROP_AT - 10.0, p.size)
		return root
	var biome: int = gen.biome_at(p.xz.x, p.xz.y)
	var piece = Pieces.plan(gen, root.transform, biome, LOOK[biome], int(p.seed))
	if aside:
		_raise(root, piece, p)
	else:
		piece.shape(p)
		_stand(root, piece)
	return root


func _raise(root: Node3D, piece: RefCounted, p: Dictionary) -> void:
	_busy = true
	var id := PaceJobs.add_task(piece.shape.bind(p), false, "trail prop")
	while not PaceJobs.task_done(id):
		await get_tree().process_frame
	PaceJobs.task_wait(id)
	_busy = false
	if is_instance_valid(root) and not root.is_queued_for_deletion():
		Pace.build_in_play()       # a few milliseconds a frame, not all in one
		await _stand(root, piece)
		Pace.built_in_play()
		if is_instance_valid(root):
			root.set_meta("up", true)


func _stand(root: Node3D, piece: RefCounted) -> void:
	await piece.finish(root)
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	for c in root.get_children():
		if c is GeometryInstance3D:
			c.visibility_range_end = minf(c.visibility_range_end, DROP_AT - 10.0)
	for w: Array in piece.words:
		await Carving.cut_paced(root, w[0], w[1], w[2], "wood", 90.0)
		await Pace.rest("trail prop: a word")
		if not is_instance_valid(root) or not root.is_inside_tree():
			return
	if not piece.finds.is_empty():
		await PlaceFinds.fill(root, piece.finds, {"kind": "camp"})


## Ground at local (x, z) relative to the prop's root.
func _g(x: float, z: float) -> float:
	var w := at + turn * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - at.y
