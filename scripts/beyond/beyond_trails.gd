extends Node3D
## The rough trails of the land beyond: a network that links the way-back
## arches, castles, sites and smaller places, worn by whoever still walks here.
##
## Routes come from AStarGrid2D over the generator's heights: steep ground and
## water cost a lot, a noise field makes them wander, and ground that already
## has a trail is cheap, so routes merge into shared roads. The cell paths are
## then turned into a graph (nodes = places, junctions; edges = polylines).
##
## Nothing is solved during play: the network ships ready-made in BAKED. Its
## key is a hash of where every place stands, so when the world changes the
## network is solved again once (about a second) and kept in user://.
##
## Drawing: a 2048 x 4096 two-channel mask (R signed metres from the trail's
## middle, G wear) read by terrain_pbr through trail_mask.gdshaderinc.
## Props (bridges, cairns, signposts, camps): beyond_trail_props.gd.
##
## Use:  trails.prepare() early (starts a worker), trails.build(beyond) after
## the places exist and before the scatter.
##   near_trail(x, z, margin)  static, cheap: keep things off the trail
##   edges / nodes / camps     for monsters, quests and the map
##   nearest(xz) -> {edge, s, dist}   point_at(edge, s) -> Vector2
##
## Re-bake the shipped file after moving places or changing the generator:
##   godot --headless --path . --script res://tests/trails_test.gd -- --bake

const VERSION := 4
const BAKED := "res://scripts/beyond/beyond_trails_baked.json"
const USER_FILE := "user://beyond_trails_v%d.json"
const USER_MASK := "user://beyond_trails_v%d.mask"
const PROPS := preload("res://scripts/beyond/beyond_trail_props.gd")

const CELL := 8.0                         # pathfinding grid (m)
const N := 512                            # cells from west to east
const NZ := 1024                          # and from north to south
const HALF := BeyondWorldGen.HALF
const NORTH := BeyondWorldGen.NORTH
const POINT_STEP := 4.0                   # metres between trail points
const MASK_N := 2048                      # texels from west to east (2 m each)
const MASK_NZ := 4096                     # and from north to south
const MASK_M := HALF * 2.0 / MASK_N
const BAND := 6.0                         # metres either side kept in the mask
const DEEP := -0.7                        # below this a crossing needs a bridge
const MAX_BRIDGE := 76.0                  # wider water: the trail just breaks off
const SAFE := 95.0                        # wanderers stop this far from an arch

## [{xz: Vector2, name: String, kind: String}]. Junctions have no name.
var nodes: Array = []
## [{a, b: node index, wear: 0..1, pts: PackedVector2Array, len: float,
##   cum: PackedFloat32Array, bridges: Array of [from, to], open: Vector2}]
## `open` is the stretch (metres from a) a squad may walk: clear of arches.
var edges: Array = []
## node index -> Array of edge indices
var links: Array = []
## Abandoned camps beside the trails: [{xz, edge, s, yaw}]
var camps: Array = []
## Other things in the way, hidden places mostly: [[xz, radius]]. Set before build().
var avoid: Array = []
var gen: BeyondWorldGen
var solved_in_ms := 0                     # 0 when the stored network was used
var mask_texture: ImageTexture
var material: ShaderMaterial

var _task := -1
var _loaded: Dictionary = {}              # written by the worker, read after joining it

static var _mask := PackedByteArray()
static var _map_edges: Array = []         # [[pts, wear]] for the map


# --- Loading ----------------------------------------------------------------

## Starts reading the stored network and its mask on a worker thread.
func prepare() -> void:
	if _task == -1 and _loaded.is_empty():
		_task = WorkerThreadPool.add_task(_load_job, false, "beyond trails")


func _join() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_join()


func _exit_tree() -> void:
	_join()
	if material:
		# The outpost shares this material: no trails over there.
		material.set_shader_parameter("trail_strength", 0.0)


func _load_job() -> void:
	var d := load_stored()
	if d.is_empty():
		_loaded = {"key": 0}
		return
	d["mask"] = _stored_mask(d)
	_loaded = d


## The stored network: the one solved on this PC if there is one, else BAKED.
static func load_stored() -> Dictionary:
	for path in [USER_FILE % VERSION, BAKED]:
		if not FileAccess.file_exists(path):
			continue
		var j = JSON.parse_string(FileAccess.get_file_as_string(path))
		if path != BAKED and (not j is Dictionary or String(j.get("beside", "")) != FileAccess.get_md5(BAKED)):
			continue      # solved here beside an older BAKED: its trails may run through what stands there now
		if j is Dictionary and int(j.get("version", -1)) == VERSION and int(j.get("world", -1)) == BeyondWorldGen.VERSION:
			return _unpack(j)
	return {}


static func _unpack(j: Dictionary) -> Dictionary:
	var ns := []
	for n in j.nodes:
		ns.append({"xz": Vector2(n[0], n[1]), "name": String(n[2]), "kind": String(n[3])})
	var es := []
	for e in j.edges:
		var pts := PackedVector2Array()
		var raw: Array = e.p
		for i in range(0, raw.size(), 2):
			pts.append(Vector2(raw[i], raw[i + 1]) * 0.1)
		var br := []
		for b in e.b:
			br.append([Vector2(b[0], b[1]), Vector2(b[2], b[3])])
		es.append({"a": int(e.n[0]), "b": int(e.n[1]), "wear": float(e.w), "pts": pts, "bridges": br})
	return {"key": int(j.key), "nodes": ns, "edges": es}


static func _pack(d: Dictionary, beside := false) -> String:
	var ns := []
	for n in d.nodes:
		ns.append([snappedf(n.xz.x, 0.1), snappedf(n.xz.y, 0.1), n.name, n.kind])
	var es := []
	for e in d.edges:
		var raw := []
		for p: Vector2 in e.pts:
			raw.append(roundi(p.x * 10.0))
			raw.append(roundi(p.y * 10.0))
		var br := []
		for b in e.bridges:
			br.append([snappedf(b[0].x, 0.1), snappedf(b[0].y, 0.1), snappedf(b[1].x, 0.1), snappedf(b[1].y, 0.1)])
		es.append({"n": [e.a, e.b], "w": snappedf(e.wear, 0.01), "p": raw, "b": br})
	return JSON.stringify({"version": VERSION, "world": BeyondWorldGen.VERSION, "key": d.key, "beside": FileAccess.get_md5(BAKED) if beside else "", "nodes": ns, "edges": es})


## Tells one network from another by where its trails run (its key only knows the places they join).
static func _course(d: Dictionary) -> int:
	var h := int(d.key)
	for e in d.edges:
		h = hash([h, e.pts, e.wear])
	return h


static func _stored_mask(d: Dictionary) -> PackedByteArray:
	var path := USER_MASK % VERSION
	if FileAccess.file_exists(path):
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f and f.get_length() > 8 and f.get_64() == _course(d):
			var bytes := f.get_buffer(MASK_N * MASK_NZ * 2)
			if bytes.size() == MASK_N * MASK_NZ * 2:
				return bytes
	var mask := draw_mask(d.edges)
	var out := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if out:
		out.store_64(_course(d))
		out.store_buffer(mask)
	return mask


## Takes the places from the finished scene and puts the trails down. Call
## after the landmarks and structures exist, before the scatter.
func build(beyond: Node3D) -> void:
	gen = beyond.gen
	prepare()
	_join()
	var places := gather_places(beyond)
	var key := places_key(places)
	if int(_loaded.get("key", 0)) != key or not _loaded.has("nodes"):
		var t0 := Time.get_ticks_msec()
		var solved := {}
		var world := gen
		var keep_off := avoid
		# Pure data, so on a worker: a loading screen up meanwhile keeps moving.
		await preload("res://scripts/ui/loading/load_pace.gd").on_worker(func() -> void:
			var d := solve(world, places, keep_off)
			d["key"] = key
			# As it will be read back next time, rounded: the first trip's trails were a
			# hand's breadth off the later ones, and with them all that is placed beside them.
			d = _unpack(JSON.parse_string(_pack(d)))
			d["mask"] = draw_mask(d.edges)
			_store(d)
			solved.merge(d), "trails: solve")
		_loaded = solved
		solved_in_ms = Time.get_ticks_msec() - t0
	nodes = _loaded.nodes
	edges = _loaded.edges
	_mask = _loaded.mask
	_wear_paths(beyond)
	wear_sight_paths(gen, _mask)
	_loaded = {"key": key}
	_index()
	_map_edges = []
	for e in edges:
		_map_edges.append([e.pts, e.wear])
	var bytes := _mask
	var img: Array = []
	await preload("res://scripts/ui/loading/load_pace.gd").on_worker(func() -> void:
		var i := Image.create_from_data(MASK_N, MASK_NZ, false, Image.FORMAT_RG8, bytes)
		i.generate_mipmaps()
		img.append(i), "trails: mask picture")
	mask_texture = ImageTexture.create_from_image(img[0])
	if "terrain" in beyond and beyond.terrain:
		material = beyond.terrain.material as ShaderMaterial
	if material:
		material.set_shader_parameter("trail_mask", mask_texture)
		material.set_shader_parameter("trail_strength", 1.0)
	var props: Node3D = PROPS.new()
	props.name = "Props"
	add_child(props)
	props.plan(self)


## Where people walk inside a place itself: door to well, round the old
## stones. A landmark lists them in its "paths" meta: [[local points, wear]].
## Drawn over the finished mask each time, so no stored network changes.
func _wear_paths(beyond: Node3D) -> void:
	for l: Node3D in beyond.get_node("Landmarks").get_children():
		for path: Array in l.get_meta("paths", []):
			var pts := PackedVector2Array()
			for p: Vector2 in path[0]:
				pts.append(_flat(l.transform * Vector3(p.x, 0, p.y)))
			for k in pts.size() - 1:
				_stamp(_mask, pts[k], pts[k + 1], 128 + int(127.0 * float(path[1])))


## Trodden ways inside the sights before the gates: [ahead of the gate, to its right].
const SIGHT_PATHS := {
	&"glasswind_steppe": [[Vector2(33, 7.6), Vector2(41, 8.0), Vector2(48, 8.6), Vector2(55, 9.6), Vector2(61, 9.8)], [Vector2(55, 9.6), Vector2(58, 18), Vector2(60, 27)], [Vector2(48, 8.6), Vector2(55, 24), Vector2(58, 40), Vector2(62, 54)]],
	&"stonehorn_rise": [[Vector2(12, 0), Vector2(26, 2), Vector2(38, -5), Vector2(50, -16), Vector2(62, -26), Vector2(72, -30)], [Vector2(26, 2), Vector2(42, 14), Vector2(54, 24)]],
}

static func wear_sight_paths(world: BeyondWorldGen, mask: PackedByteArray) -> void:
	for spawn: StringName in SIGHT_PATHS:
		var at: Vector3 = world.arrivals[spawn][0]
		var face := Basis(Vector3.UP, float(world.arrivals[spawn][1]))
		for way: Array in SIGHT_PATHS[spawn]:
			for k in way.size() - 1:
				for i in 4:      # never quite straight
					var ends: Array[Vector2] = []
					for f: float in [i / 4.0, (i + 1) / 4.0]:
						var p: Vector2 = (way[k] as Vector2).lerp(way[k + 1], f)
						p.y += 0.5 * sin(p.x * 0.8)
						ends.append(_flat(at + face * Vector3(p.y, 0, -p.x)))
					_stamp(mask, ends[0], ends[1], 128 + 105)


static func _store(d: Dictionary) -> void:
	var f := FileAccess.open(USER_FILE % VERSION, FileAccess.WRITE)
	if f:
		f.store_string(_pack(d, true))
	var m := FileAccess.open_compressed(USER_MASK % VERSION, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if m:
		m.store_64(_course(d))
		m.store_buffer(d.mask)


## Lengths, links and the stretches squads may use.
func _index() -> void:
	links = []
	for i in nodes.size():
		links.append([])
	var arches: Array = []
	for n in nodes:
		if n.kind == "arch":
			arches.append(n.xz)
	for i in edges.size():
		var e: Dictionary = edges[i]
		var pts: PackedVector2Array = e.pts
		var cum := PackedFloat32Array()
		cum.resize(pts.size())
		var s := 0.0
		for k in pts.size():
			if k > 0:
				s += pts[k].distance_to(pts[k - 1])
			cum[k] = s
		e["cum"] = cum
		e["len"] = s
		links[e.a].append(i)
		if e.b != e.a:
			links[e.b].append(i)
		# Longest stretch that stays clear of every arch and of wide water.
		var best := Vector2(0, 0)
		var start := -1.0
		for k in pts.size():
			var ok := true
			for a: Vector2 in arches:
				if a.distance_squared_to(pts[k]) < SAFE * SAFE:
					ok = false
					break
			if ok and gen and gen.height_at(pts[k].x, pts[k].y) < DEEP and not _on_bridge(e, pts[k]):
				ok = false
			if ok and start < 0.0:
				start = cum[k]
			if start >= 0.0 and (not ok or k == pts.size() - 1):
				var stop := cum[k] if ok else cum[maxi(k - 1, 0)]
				if stop - start > best.y - best.x:
					best = Vector2(start, stop)
				if not ok:
					start = -1.0
		e["open"] = best


static func _on_bridge(e: Dictionary, p: Vector2) -> bool:
	for b in e.bridges:
		if Geometry2D.get_closest_point_to_segment(p, b[0], b[1]).distance_to(p) < 3.0:
			return true
	return false


# --- Queries -----------------------------------------------------------------

## True when (x, z) lies within `margin` metres (up to BAND) of a trail's middle.
static func near_trail(x: float, z: float, margin: float) -> bool:
	if _mask.is_empty():
		return false
	var xi := int((x + HALF) / MASK_M)
	var zi := int((z + NORTH) / MASK_M)
	if xi < 0 or zi < 0 or xi >= MASK_N or zi >= MASK_NZ:
		return false
	var o := (zi * MASK_N + xi) * 2
	return (_mask[o] != 128 or _mask[o + 1] != 128) and absf(_mask[o] - 128.0) * BAND / 127.0 < margin


## Trail lines for the map: [[PackedVector2Array, wear]]. Works before the
## land beyond has been visited (reads the stored network).
static func map_lines() -> Array:
	if _map_edges.is_empty():
		for e in load_stored().get("edges", []):
			_map_edges.append([e.pts, e.wear])
	return _map_edges


func point_at(edge: int, s: float) -> Vector2:
	var e: Dictionary = edges[edge]
	var cum: PackedFloat32Array = e.cum
	var pts: PackedVector2Array = e.pts
	if s <= 0.0:
		return pts[0]
	if s >= float(e.len):
		return pts[pts.size() - 1]
	var k := clampi(cum.bsearch(s), 1, cum.size() - 1)
	return pts[k - 1].lerp(pts[k], (s - cum[k - 1]) / maxf(cum[k] - cum[k - 1], 0.001))


## Direction of travel (towards b) at s.
func heading_at(edge: int, s: float) -> Vector2:
	return (point_at(edge, s + 2.0) - point_at(edge, s - 2.0)).normalized()


## Closest trail point: {edge, s, dist}.
func nearest(xz: Vector2, open_only := false) -> Dictionary:
	var best := {"edge": -1, "s": 0.0, "dist": INF}
	for i in edges.size():
		var e: Dictionary = edges[i]
		var pts: PackedVector2Array = e.pts
		for k in range(0, pts.size(), 2):
			var d := pts[k].distance_to(xz)
			if d < float(best.dist):
				var s: float = e.cum[k]
				if open_only and (s < e.open.x or s > e.open.y or e.open.y - e.open.x < 40.0):
					continue
				best = {"edge": i, "s": s, "dist": d}
	return best


func total_length() -> float:
	var t := 0.0
	for e in edges:
		t += float(e.len)
	return t


# --- Places ------------------------------------------------------------------

## Everything a trail should reach: [{xz (where the trail ends), centre, r
## (kept clear), name, kind, major}]
static func gather_places(beyond: Node3D) -> Array:
	var out := []
	for m in beyond.get_node("Spawns").get_children():
		if m.position.z < -HALF:
			continue      # the gates of the north were set beside the trails there are
		# An arch's crag (beyond_arch.gd) is a horseshoe about 70 m across with
		# its arms reaching past the spawn: the only way in is from the front.
		# From the first land's ledge a stair leads down (BeyondWorldGen.STAIR_TOP): there the trail starts at its foot.
		out.append({"xz": _flat(m.transform * (Vector3(8, 0, -35) if m.name == &"glasswind_steppe" else Vector3(0, 0, -24))), "centre": _flat(m.transform * Vector3(0, 0, 14)), "r": 36.0,
			"name": String(m.get_meta("title", m.name)), "kind": "arch", "major": true})
	for l in beyond.get_node("Landmarks").get_children():
		if not l.has_meta("landmark_name") or String(l.name).begins_with("FloatingIsland"):
			continue
		var kind := String(l.get_meta("landmark_kind", "site"))
		if kind == "town":
			continue   # they come from BeyondWorldGen.TOWNS, below
		var r := 24.0
		match kind:
			"castle": r = 70.0
			"circle": r = 18.0
			"arch": r = 44.0
			"beacon", "ribs": r = 34.0
			"colossus", "elder_tree", "giants_stair", "frozen_falls", "hamlet": r = 36.0
		# Castles and sites face local -Z: the trail comes to the gate.
		# (A castle's gate stands well inside the circle that holds its corner towers.)
		var gate: Vector3 = l.transform * Vector3(0, 0, -66.0 if kind == "castle" else -(r + 3.0))
		out.append({"xz": _flat(gate), "centre": _flat(l.position), "r": r,
			"name": String(l.get_meta("landmark_name")), "kind": kind, "major": true})
	var structures := beyond.get_node_or_null("Structures")
	if structures:
		for p in structures.get_children():
			if p.has_meta("poi_name"):
				out.append({"xz": _flat(p.position), "centre": _flat(p.position), "r": float(p.get_meta("poi_radius", 18.0)) * 0.8,
					"name": String(p.get_meta("poi_name")), "kind": String(p.get_meta("poi_kind", "camp")), "major": false,
					"late": p.position.z < -HALF})
	for t: String in BeyondWorldGen.TOWNS:
		var info: Array = BeyondWorldGen.TOWNS[t]
		var way_in := (info[0] as Vector2) + _flat(Basis(Vector3.UP, info[2]) * Vector3(0, 0, -70.0))
		out.append({"xz": way_in, "centre": info[0], "r": 66.0, "name": t, "kind": "town", "major": true, "late": true})
	for k: StringName in BeyondPlaces.PLACES:
		var place: Dictionary = BeyondPlaces.PLACES[k]
		if not place.get("trail", true):
			continue
		var road := BeyondPlaces.way_in(k)
		out.append({"xz": road, "centre": place.xz, "r": float(place.radius) * 0.7 if place.kind != "pass" else 0.0,
			"name": String(place.title), "kind": String(place.kind), "major": true, "late": true})
	# Worn trails, their mask and bridges know the two squares only: out on the new land everybody finds their own way.
	return out.filter(func(p: Dictionary) -> bool: return BeyondWorldGen.inside(p.xz.x, p.xz.y))


static func places_key(places: Array) -> int:
	var parts := PackedStringArray([str(VERSION), str(BeyondWorldGen.VERSION), str(BeyondWorldGen.SEED), BeyondWorldGen.passes_key()])
	for p in places:
		parts.append("%s:%d:%d" % [p.name, roundi(p.xz.x / 2.0), roundi(p.xz.y / 2.0)])
	return hash("|".join(parts))


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- Solving the network --------------------------------------------------------

static func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x + HALF) / CELL), 2, N - 3), clampi(int((p.y + NORTH) / CELL), 2, NZ - 3))


static func _cell_xz(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL - Vector2(HALF, NORTH)


static func solve(world: BeyondWorldGen, places: Array, avoid: Array) -> Dictionary:
	var weights := _cell_weights(world, places, avoid)
	var star := AStarGrid2D.new()
	star.region = Rect2i(0, 0, N, NZ)
	star.cell_size = Vector2(CELL, CELL)
	star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	star.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	star.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	star.update()
	for z in NZ:
		for x in N:
			star.set_point_weight_scale(Vector2i(x, z), weights[z * N + x])

	var uses := {}          # cell -> how many routes run over it
	var adj := {}           # cell -> {neighbour cell: true}
	var goals := {}         # cell -> place index
	var walk := func(from: Vector2i, to: Vector2i) -> void:
		var path := star.get_id_path(from, to)
		for i in path.size():
			var c: Vector2i = path[i]
			if not uses.has(c):
				uses[c] = 0
				adj[c] = {}
				star.set_point_weight_scale(c, maxf(1.0, weights[c.y * N + c.x] * 0.3))
			uses[c] += 1
			if i > 0:
				adj[c][path[i - 1]] = true
				adj[path[i - 1]][c] = true

	# The main roads: a minimum spanning tree over arches and landmarks, plus a
	# few more links wherever the tree makes neighbours a very long way round.
	# The places added in Dec 2026 ("late") come after the others, so that the
	# older trails run where they always have.
	var majors := []
	var late := []
	for i in places.size():
		if places[i].major:
			(late if places[i].get("late", false) else majors).append(i)
	var pairs := _links_between(places, majors)
	if not late.is_empty():
		var near := majors.filter(func(i: int) -> bool:
			return late.any(func(j: int) -> bool: return places[i].xz.distance_to(places[j].xz) < 1000.0))
		for pair in _links_between(places, late + near):
			if places[pair[0]].get("late", false) or places[pair[1]].get("late", false):
				pairs.append(pair)
	for pair in pairs:
		var a := _cell_of(places[pair[0]].xz)
		var b := _cell_of(places[pair[1]].xz)
		goals[a] = pair[0]
		goals[b] = pair[1]
		walk.call(a, b)
	# Smaller places: a spur from the nearest trail (so it leads somewhere).
	var rng := RandomNumberGenerator.new()
	rng.seed = BeyondWorldGen.SEED + 4100
	var minor_cells := []
	var order := range(places.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return [int(places[a].get("late", false)), a] < [int(places[b].get("late", false)), b])
	for i: int in order:
		var p: Dictionary = places[i]
		if p.major:
			continue
		var from := _nearest_cell(uses, p.centre)
		if from.x < 0:
			continue
		var dir := (_cell_xz(from) - (p.centre as Vector2)).normalized()
		p["xz"] = (p.centre as Vector2) + dir * (float(p.r) + 4.0)
		var goal := _cell_of(p.xz)
		goals[goal] = i
		walk.call(goal, from)
		# Some go on to a neighbour as well, which makes loops to wander.
		if rng.randf() < 0.45:
			var other := Vector2i(-1, -1)
			var bd := 620.0
			for m in minor_cells:
				var d := _cell_xz(m).distance_to(p.xz)
				if d < bd:
					bd = d
					other = m
			if other.x >= 0:
				walk.call(goal, other)
		minor_cells.append(goal)
	return _trace(world, places, goals, adj, uses)


## How hard each 8 m cell is to cross (1 = easiest).
static func _cell_weights(world: BeyondWorldGen, places: Array, avoid: Array) -> PackedFloat32Array:
	var wander := FastNoiseLite.new()
	wander.seed = BeyondWorldGen.SEED + 4001
	wander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wander.frequency = 1.0 / 110.0
	wander.fractal_octaves = 2
	var w := PackedFloat32Array()
	w.resize(N * NZ)
	var h := world.heights
	var size := BeyondWorldGen.SIZE
	for z in NZ:
		for x in N:
			var i := (z * 2 + 1) * size + x * 2 + 1
			var here := h[i]
			var dx := (h[i + 1] - h[i - 1]) / 8.0
			var dz := (h[i + size] - h[i - size]) / 8.0
			# The steepest 4 m step in the cell counts, so no ledge slips through.
			var slope := maxf(sqrt(dx * dx + dz * dz), maxf(
				maxf(absf(h[i + 1] - here), absf(here - h[i - 1])),
				maxf(absf(h[i + size] - here), absf(here - h[i - size]))) * 0.25)
			var c := 2.6 + slope * slope * 46.0
			if slope > 0.62:
				c += 220.0       # cliffs: only when there is no way round
			if slope > 0.8 or _steepest(h, i) > 0.95:
				c += 900.0       # too steep to climb, or right beside it
			if here < 0.3:
				c += 14.0        # wet feet
				if here < DEEP:
					c += 16.0    # a bridge
				if here < -3.6:
					c += 60.0    # open water
			if here > 170.0:
				c += (here - 170.0) * 0.08
			c *= 1.0 + 0.55 * wander.get_noise_2d(x * CELL, (z - (NZ - N)) * CELL)
			if z > NZ - 14 or x < 8 or z < 8 or x > N - 9:
				c += 200.0       # the Wall's foot and the edge mountains
			w[z * N + x] = c
	# Go round the places themselves, not through them, and round the hidden
	# ones too (no trail leads to those).
	var solid := places.duplicate()
	for a in avoid:
		solid.append({"centre": a[0], "r": a[1], "kind": "hidden"})
	for p in places:
		if p.kind == "castle":      # past its gate, but never through its walls
			solid.append({"centre": p.centre, "r": 56.0, "kind": "walls"})
	for k: StringName in world.arrivals:      # the crags of the northern gates, which are no places here
		var at: Vector3 = world.arrivals[k][0]
		if at.z < -HALF:
			solid.append({"centre": _flat(at + Basis(Vector3.UP, float(world.arrivals[k][1])) * Vector3(0, 0, 14)), "r": 36.0, "kind": "arch"})
	# And the cliffs and giants that stand before a gate, foot by foot.
	for q: Vector2 in load("res://scripts/beyond/gate_sights.gd").footing(world):
		var c := _cell_of(q)
		w[c.y * N + c.x] = maxf(w[c.y * N + c.x], 700.0)
	for p in solid:
		var r := float(p.r)
		var c := _cell_of(p.centre)
		var rc := int(ceil(r / CELL)) + 1
		for dz in range(-rc, rc + 1):
			for dx in range(-rc, rc + 1):
				var q := c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= N or q.y >= NZ:
					continue
				if _cell_xz(q).distance_to(p.centre) < r:
					w[q.y * N + q.x] += 120.0 if p.kind == "castle" else 900.0
	return w


## Steepest step (rise per metre) among the nine samples around sample i.
static func _steepest(h: PackedFloat32Array, i: int) -> float:
	var size := BeyondWorldGen.SIZE
	var worst := 0.0
	for o in [i - size, i, i + size]:
		worst = maxf(worst, maxf(absf(h[o + 1] - h[o]), absf(h[o] - h[o - 1])))
	for o in [i - 1, i, i + 1]:
		worst = maxf(worst, maxf(absf(h[o + size] - h[o]), absf(h[o] - h[o - size])))
	return worst / BeyondWorldGen.SPACING


## Which of the main places to join: [[i, j]], a spanning tree plus shortcuts.
static func _links_between(places: Array, ids: Array) -> Array:
	var n := ids.size()
	var out := []
	var graph := []
	for i in n:
		graph.append({})
	var in_tree := {0: true}
	while in_tree.size() < n:
		var best := [-1, -1, INF]
		for i in in_tree:
			for j in n:
				if in_tree.has(j):
					continue
				var d: float = places[ids[i]].xz.distance_to(places[ids[j]].xz)
				if d < best[2]:
					best = [i, j, d]
		in_tree[best[1]] = true
		graph[best[0]][best[1]] = best[2]
		graph[best[1]][best[0]] = best[2]
		out.append([ids[best[0]], ids[best[1]]])
	var pairs := []
	for i in n:
		for j in range(i + 1, n):
			var d: float = places[ids[i]].xz.distance_to(places[ids[j]].xz)
			if d < 1150.0 and not graph[i].has(j):
				pairs.append([d, i, j])
	pairs.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for p in pairs:
		if _walk_length(graph, p[1], p[2]) > float(p[0]) * 2.1:
			graph[p[1]][p[2]] = p[0]
			graph[p[2]][p[1]] = p[0]
			out.append([ids[p[1]], ids[p[2]]])
	return out


static func _walk_length(graph: Array, from: int, to: int) -> float:
	var dist := {from: 0.0}
	var done := {}
	while true:
		var u := -1
		var best := INF
		for k in dist:
			if not done.has(k) and dist[k] < best:
				best = dist[k]
				u = k
		if u == -1 or u == to:
			return best
		done[u] = true
		for v in graph[u]:
			dist[v] = minf(dist.get(v, INF), best + float(graph[u][v]))
	return INF


static func _nearest_cell(cells: Dictionary, p: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := INF
	for c: Vector2i in cells:
		var d := _cell_xz(c).distance_squared_to(p)
		if d < bd:
			bd = d
			best = c
	return best


## Cells and their links -> nodes (places, forks) and smooth polyline edges.
static func _trace(world: BeyondWorldGen, places: Array, goals: Dictionary, adj: Dictionary, uses: Dictionary) -> Dictionary:
	# Drop the long side of one-cell triangles, left where two routes meet.
	for c: Vector2i in adj:
		for n: Vector2i in adj[c].keys():
			if (n - c).length_squared() != 2:
				continue
			for m: Vector2i in adj[c]:
				if m != n and adj[m].has(n) and (m - c).length_squared() == 1 and (m - n).length_squared() == 1:
					adj[c].erase(n)
					adj[n].erase(c)
					break
	var ns := []
	var index := {}
	for c: Vector2i in adj:
		if adj[c].size() == 2 and not goals.has(c):
			continue
		index[c] = ns.size()
		if goals.has(c):
			var p: Dictionary = places[goals[c]]
			ns.append({"xz": p.xz, "name": p.name, "kind": p.kind})
		else:
			ns.append({"xz": _cell_xz(c), "name": "", "kind": "fork"})
	var wiggle := FastNoiseLite.new()
	wiggle.seed = BeyondWorldGen.SEED + 4002
	wiggle.frequency = 1.0 / 34.0
	var es := []
	var seen := {}
	for start: Vector2i in index:
		for first: Vector2i in adj[start]:
			if seen.has([start, first]):
				continue
			var chain: Array[Vector2i] = [start, first]
			var use := 0.0
			while not index.has(chain[-1]):
				var here := chain[-1]
				use += float(uses[here])
				var nxt := Vector2i(-1, -1)
				for q: Vector2i in adj[here]:
					if q != chain[-2]:
						nxt = q
				if nxt.x < 0:
					break
				chain.append(nxt)
			seen[[start, first]] = true
			seen[[chain[-1], chain[-2]]] = true
			if not index.has(chain[-1]):
				continue
			var a: int = index[start]
			var b: int = index[chain[-1]]
			use = use / (chain.size() - 2) if chain.size() > 2 else float(uses[start])
			var pts := _smooth(chain, ns[a].xz, ns[b].xz, wiggle)
			var e := {"a": a, "b": b, "wear": clampf(0.34 + 0.17 * use, 0.4, 1.0), "pts": pts, "bridges": []}
			_cross_water(world, e)
			es.append(e)
	return {"nodes": ns, "edges": es}


static func _smooth(chain: Array[Vector2i], from: Vector2, to: Vector2, wiggle: FastNoiseLite) -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in chain:
		p.append(_cell_xz(c))
	p[0] = from
	p[p.size() - 1] = to
	# Round off the grid's corners.
	for pass_i in 4:
		var q := p.duplicate()
		for i in range(1, p.size() - 1):
			q[i] = p[i] * 0.5 + (p[i - 1] + p[i + 1]) * 0.25
		p = q
	var curve := Curve2D.new()
	for i in p.size():
		var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]) / 6.0
		curve.add_point(p[i], -t, t)
	curve.bake_interval = 2.0
	var total := curve.get_baked_length()
	var n := maxi(2, int(round(total / POINT_STEP)))
	var out := PackedVector2Array()
	for i in n + 1:
		var s := total * i / n
		var pos := curve.sample_baked(s)
		# Feet never walk a ruled line: a slow sideways sway, none at the ends.
		var d := (curve.sample_baked(minf(s + 1.5, total)) - curve.sample_baked(maxf(s - 1.5, 0.0))).normalized()
		var ease_in := smoothstep(0.0, 24.0, minf(s, total - s))
		out.append(pos + d.orthogonal() * wiggle.get_noise_2d(pos.x, pos.y) * 3.2 * ease_in)
	return out


## Straightens the trail over deep water and notes where bridges go.
static func _cross_water(world: BeyondWorldGen, e: Dictionary) -> void:
	var pts: PackedVector2Array = e.pts
	var i := 1
	while i < pts.size() - 1:
		if world.height_at(pts[i].x, pts[i].y) >= DEEP:
			i += 1
			continue
		var a := i
		var b := i
		while a > 0 and world.height_at(pts[a].x, pts[a].y) < 0.7:
			a -= 1
		while b < pts.size() - 1 and world.height_at(pts[b].x, pts[b].y) < 0.7:
			b += 1
		if pts[a].distance_to(pts[b]) <= MAX_BRIDGE and world.height_at(pts[a].x, pts[a].y) > 0.1 \
				and world.height_at(pts[b].x, pts[b].y) > 0.1:
			for k in range(a, b + 1):
				pts[k] = pts[a].lerp(pts[b], float(k - a) / (b - a)) if k != b else pts[b]
			e.bridges.append([pts[a], pts[b]])
		i = b + 1
	e["pts"] = pts


# --- The mask --------------------------------------------------------------------

## R: signed metres from the middle (128 = on it, +-127 = +-BAND). G: wear
## (128 = none, 255 = full), which comes and goes along the way and all but
## vanishes in places. Wear stops short of the band's edge, so filtering
## never mixes it with the untouched (128, 128) texels beyond.
static func draw_mask(es: Array) -> PackedByteArray:
	var fade := FastNoiseLite.new()
	fade.seed = BeyondWorldGen.SEED + 4003
	fade.frequency = 1.0 / 70.0
	fade.fractal_octaves = 2
	var out := PackedByteArray()
	out.resize(MASK_N * MASK_NZ * 2)
	out.fill(128)
	var order := es.duplicate()
	order.sort_custom(func(a, b) -> bool: return a.wear > b.wear)
	for e in order:
		var pts: PackedVector2Array = e.pts
		var wear: float = e.wear
		for k in pts.size() - 1:
			var lost := smoothstep(-0.42, 0.0, fade.get_noise_2dv(pts[k]))
			_stamp(out, pts[k], pts[k + 1], 128 + int(127.0 * clampf(wear * lerpf(0.12 + 0.45 * wear, 1.0, lost), 0.05, 1.0)))
	return out


static func _stamp(out: PackedByteArray, from: Vector2, to: Vector2, g: int) -> void:
	# In texels, so the inner loop stays short.
	var p := (from + Vector2(HALF, NORTH)) / MASK_M - Vector2(0.5, 0.5)
	var q := (to + Vector2(HALF, NORTH)) / MASK_M - Vector2(0.5, 0.5)
	var pq := q - p
	var len2 := maxf(pq.length_squared(), 1e-4)
	var inv_len := 1.0 / sqrt(len2)
	var r := BAND / MASK_M
	var x0 := maxi(0, int(floorf(minf(p.x, q.x) - r)))
	var x1 := mini(MASK_N - 1, int(ceilf(maxf(p.x, q.x) + r)))
	var z0 := maxi(0, int(floorf(minf(p.y, q.y) - r)))
	var z1 := mini(MASK_NZ - 1, int(ceilf(maxf(p.y, q.y) + r)))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var vx := x - p.x
			var vz := z - p.y
			var t := clampf((vx * pq.x + vz * pq.y) / len2, 0.0, 1.0)
			var ex := vx - pq.x * t
			var ez := vz - pq.y * t
			var d := sqrt(ex * ex + ez * ez)
			if d >= r:
				continue
			var signed := (d if t <= 0.0 or t >= 1.0 else absf(pq.x * vz - pq.y * vx) * inv_len)
			if pq.x * vz - pq.y * vx < 0.0:
				signed = -signed
			var v := clampi(128 + int(round(signed / r * 127.0)), 1, 255)
			var o := (z * MASK_N + x) * 2
			var empty := out[o] == 128 and out[o + 1] == 128
			if empty or absi(v - 128) < absi(out[o] - 128):
				out[o] = v
				if d < r * 0.78:
					out[o + 1] = g
