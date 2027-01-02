class_name BeyondScatter
extends Node3D
## Trees, shrubs, boulders and rock spires across the land beyond.
##
## Everything is drawn with MultiMeshes grouped into 512 m cells (so far
## cells are culled), and collides through PhysicsServer3D bodies, one per
## cell, so tens of thousands of trunks cost no scene-tree nodes.
## Placement is deterministic from BeyondWorldGen.SEED.

const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const CELL := 512.0
const ACROSS := int(BeyondWorldGen.HALF * 2.0 / CELL)      # cells across the two squares
const GRID := 8.0            # one placement attempt per GRID x GRID metres
const REMAINS := preload("res://scripts/beyond/beyond_remains.gd")
const TREE_RANGE := 1500.0   # trees and shrubs fade out beyond this
const ROCK_RANGE := 2600.0
const IN_SIGHT := 200.0      # drawn to this many times its size

enum Kind { PINE, BROADLEAF, DEAD, CRYSTAL, SHRUB, BOULDER, SPIRE, SHARD, OUTCROP, LOG,
	HOODOO, SUCCULENT, BONES, BASALT, VENT, OBSIDIAN, GLASSTREE, POOL,
	FUNGUS, SALT, STACK }   # the last three only north of the mountains (BeyondNorthShapes)
## Region pieces built by BeyondShapes (beyond_shapes.gd): banded hoodoos,
## cacti and agaves, a giant's bones (Sunscar); basalt columns, lava vents
## and obsidian (Ashen); glass-leaved trees (Shimmerglass); murky pools with
## lily pads (Mirefen) and frozen ponds (Frostpeaks). SPIRE is a stacked stone
## pillar and SHARD an ice cluster.
const POOL_RADII := [6.0, 9.0, 13.0]

## Per biome: { Kind: chance per GRID cell }
const DENSITY := {
	BeyondWorldGen.Biome.VALE: {Kind.BROADLEAF: 0.024, Kind.SHRUB: 0.035, Kind.BOULDER: 0.004, Kind.LOG: 0.0015},
	BeyondWorldGen.Biome.DEEPWOOD: {Kind.BROADLEAF: 0.16, Kind.PINE: 0.13, Kind.SHRUB: 0.06, Kind.BOULDER: 0.006, Kind.LOG: 0.008},
	BeyondWorldGen.Biome.FROSTPEAKS: {Kind.PINE: 0.045, Kind.BOULDER: 0.009, Kind.SHARD: 0.0035, Kind.POOL: 0.03},
	BeyondWorldGen.Biome.BADLANDS: {Kind.DEAD: 0.004, Kind.SHRUB: 0.012, Kind.BOULDER: 0.006, Kind.HOODOO: 0.022,
		Kind.SUCCULENT: 0.08, Kind.BONES: 0.0012},
	BeyondWorldGen.Biome.MIREFEN: {Kind.DEAD: 0.04, Kind.SHRUB: 0.06, Kind.BROADLEAF: 0.02, Kind.LOG: 0.006, Kind.POOL: 0.4},
	BeyondWorldGen.Biome.ASHEN: {Kind.DEAD: 0.012, Kind.BOULDER: 0.006, Kind.OBSIDIAN: 0.011, Kind.BASALT: 0.016, Kind.VENT: 0.006},
	BeyondWorldGen.Biome.SHIMMER: {Kind.CRYSTAL: 0.02, Kind.GLASSTREE: 0.022, Kind.SHRUB: 0.01, Kind.BOULDER: 0.003},
	BeyondWorldGen.Biome.HIGHLANDS: {Kind.PINE: 0.045, Kind.SHRUB: 0.03, Kind.BOULDER: 0.012, Kind.SPIRE: 0.0015, Kind.LOG: 0.002},
	BeyondWorldGen.Biome.EVERFALL: {Kind.BROADLEAF: 0.17, Kind.PINE: 0.012, Kind.SHRUB: 0.05, Kind.LOG: 0.009, Kind.BOULDER: 0.005},
	BeyondWorldGen.Biome.SALTMIRROR: {Kind.SALT: 0.021, Kind.BONES: 0.0007, Kind.BOULDER: 0.0012},
	BeyondWorldGen.Biome.NIGHTFOLD: {Kind.FUNGUS: 0.055, Kind.DEAD: 0.035, Kind.GLASSTREE: 0.003, Kind.SHRUB: 0.045, Kind.OBSIDIAN: 0.002, Kind.BOULDER: 0.004},
	BeyondWorldGen.Biome.SHORE: {Kind.STACK: 0.006, Kind.BOULDER: 0.018, Kind.LOG: 0.018, Kind.DEAD: 0.006, Kind.SHRUB: 0.014, Kind.BONES: 0.0008},
}
## What breaks out of the ground does so along veins, thick here and missing there, not sprinkled.
const OUTBREAKS := [Kind.CRYSTAL, Kind.OBSIDIAN, Kind.BASALT, Kind.HOODOO, Kind.GLASSTREE]
const IN_STANDS := [BeyondWorldGen.Biome.BADLANDS, BeyondWorldGen.Biome.SALTMIRROR, BeyondWorldGen.Biome.NIGHTFOLD, BeyondWorldGen.Biome.SHORE]      # the same in the northern square
const GATHERED := [BeyondWorldGen.Biome.FROSTPEAKS, BeyondWorldGen.Biome.BADLANDS, BeyondWorldGen.Biome.ASHEN, BeyondWorldGen.Biome.NIGHTFOLD]
## Chance per GRID cell of a rock outcrop where the ground is steep: breaks
## up long bare slopes and sits rubble at the feet of cliffs.
const OUTCROP_CHANCE := 0.04

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var gen: BeyondWorldGen
var _bodies: Array[RID] = []
var _meshes := {}            # Kind -> Array of Mesh variants
var _mesh_counts: Array = []  # Kind -> how many variants (read by the planners)
var _frozen_pools: Array = []  # POOL variants with an icy surface (Frostpeaks)
var _shapes := {}            # key -> Shape3D (kept alive for the bodies)
var _rng := RandomNumberGenerator.new()
var _cluster := FastNoiseLite.new()
var instance_count := 0
const PlantField := preload("res://scripts/plants/plant_field.gd")
## Trees and shrubs: real branches and leaves near you, wind, and pushes.
var plants: PlantField
## The shared art style (res://art/art_style.gd), if present.
var _art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")

## [Vector2 centre, radius] of every pool, so ground cover keeps out of the water.
var pool_clearings: Array = []
## [Vector2 centre, radius] areas kept clear (spawns, landmarks).
var clearings: Array = []


## Cells far off wait here until you come near them (set by the scene). Without one all goes up at once.
var near: BuildWhenNear
var _from := Vector2.ZERO    # where you arrive
## How near the middle of a cell must be before it goes up: past where its parts
## are drawn (measured from the middle of each part, which with a few trees in one
## corner is 362 m from the cell's), and some seconds' ride more.
const ROCKS_FROM := ROCK_RANGE + 100.0 + CELL * 0.71 + 100.0
const REST_FROM := TREE_RANGE + 100.0 + CELL * 0.71 + 100.0
const ROCKS := [Kind.BOULDER, Kind.SPIRE, Kind.SHARD, Kind.CRYSTAL, Kind.OUTCROP, Kind.HOODOO, Kind.BASALT, Kind.VENT, Kind.OBSIDIAN, Kind.SALT, Kind.STACK]


func build(world: BeyondWorldGen, keep_clear: Array = [], arrival := Vector3.ZERO) -> void:
	_from = Vector2(arrival.x, arrival.z)
	gen = world
	clearings = keep_clear
	_rng.seed = BeyondWorldGen.SEED + 77
	_cluster.seed = BeyondWorldGen.SEED + 78
	_cluster.frequency = 1.0 / 180.0
	await _make_meshes()
	await Pace.rest("scatter: meshes")
	await _plant("Plants", _rows(0, ACROSS))


## The land north of the mountains, once you are out in the world.
func build_north() -> void:
	await _make_north_meshes()
	await _plant("PlantsNorth", _rows(-ACROSS, 0))


## The land round the two squares: every cell that has dry ground inside the rim.
func build_rim() -> void:
	var cells: Array[Vector2i] = []
	await Pace.on_worker(func() -> void: cells.assign(_rim_cells()), "scatter: rim cells")
	if not is_inside_tree():
		return
	clearings = clearings + preload("res://scripts/beyond/rim/rim_regions.gd").taken() + preload("res://scripts/beyond/rim/rim_elders.gd").taken() + RimHomes.taken()      # nothing grows through the great rocks
	await _plant("PlantsRim", cells)


func _rim_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var r := gen.rim.rect()
	var from := Vector2i(((r.position + Vector2.ONE * BeyondWorldGen.HALF) / CELL).round())
	var to := Vector2i(((r.end + Vector2.ONE * BeyondWorldGen.HALF) / CELL).round())
	for cz in range(from.y, mini(to.y, ACROSS)):
		for cx in range(from.x, to.x):
			if cx >= 0 and cx < ACROSS and cz >= -ACROSS:
				continue
			var o := Vector2(cx, cz) * CELL - Vector2.ONE * BeyondWorldGen.HALF
			var dry := false
			for k in 64:
				var p := o + Vector2(k % 8 + 0.5, k / 8 + 0.5) * CELL / 8.0
				if gen.on_land(p.x, p.y, 10.0) and gen.height_at(p.x, p.y) > 0.6:
					dry = true
					break
			if dry:
				cells.append(Vector2i(cx, cz))
	return cells


## The squares' cells, rows `first` up to `last` (row 0 starts at z = -HALF).
static func _rows(first: int, last: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cz in range(first, last):
		for cx in ACROSS:
			out.append(Vector2i(cx, cz))
	return out


func _plant(title: String, cells: Array[Vector2i]) -> void:
	plants = PlantField.new()
	plants.name = title
	plants.tree_range = TREE_RANGE
	plants.cell = CELL           # far trees are a handful of triangles each: fewer draws matter more than tight culling
	plants.ground = gen.height_at
	add_child(plants)
	# Where everything stands is worked out on all cores (each cell with its own
	# dice) and kept in user://cache; here only the nodes are made, a cell a slice.
	var keep := clearings.duplicate(true)
	var sizes: Array = []
	for kind in Kind.size():
		sizes.append((_meshes[kind] as Array).size() if _meshes.has(kind) else 1)
	_mesh_counts = sizes
	var stamp: Array = []
	await Pace.on_worker(func() -> void: stamp.assign([PLAN_VERSION, BeyondWorldGen.VERSION, BeyondWorldGen.SEED, ACROSS, _plain(keep), sizes, hash(TRAILS._mask)]), "scatter: stamp")
	if not is_inside_tree():
		return
	var plan: Variant = await Pace.cached("beyond_scatter" + String({"PlantsNorth": "_north", "PlantsRim": "_rim"}.get(title, "")),
			stamp,
			func() -> Variant:
				_find_feet()
				return _plan_all(cells), "scatter: plan")
	if plan == null:      # the game was ended while it was being worked out
		return
	for cell: Dictionary in plan:
		if not is_inside_tree():      # you left while the far half was still being planted
			return
		for key in cell.items:
			if key / 16 == Kind.POOL:
				for it: Array in cell.items[key]:
					var o: Vector3 = (it[0] as Transform3D).origin
					pool_clearings.append([Vector2(o.x, o.z), pool_radius(key, it[0]) * 0.85])
		if near == null:
			await _build_rocks(cell)
			await _build_rest(cell, plants)
			continue
		var middle := (Vector2(cell.cx, cell.cz) + Vector2(0.5, 0.5)) * CELL - Vector2.ONE * BeyondWorldGen.HALF
		near.add(middle, ROCKS_FROM, _build_rocks.bind(cell))
		near.add(middle, REST_FROM, _build_rest.bind(cell, plants))
	(plan as Array).clear()      # each cell goes when it is built: all of them at the end held up a frame
	if near:
		await near.whole(_from)


## The clearings without the nodes some of them carry: a node is a new object
## on every trip, and would make the stored plan look stale every time.
static func _plain(keep: Array) -> Array:
	var out: Array = []
	for c in keep:
		out.append((c as Array).filter(func(v) -> bool: return not v is Object) if c is Array else c)
	return out


func _exit_tree() -> void:
	for rid in _bodies:
		PhysicsServer3D.free_rid(rid)
	_bodies.clear()


## Bump when the placement rules below change (the plan is cached).
const PLAN_VERSION := 25


## Every cell's plan: {cx, cz, items: {mesh key: [[xf, colour]]}, plants:
## [[species, xf, colour]], shapes: [[shape key, scale, position, basis]]}.
## Pure data work: runs on the worker threads, one cell per task.
func _plan_all(cells: Array[Vector2i]) -> Variant:
	var out: Array = []
	out.resize(cells.size())
	var lock := Mutex.new()       # one array filled from many threads
	var job := func(idx: int) -> void:
		if Pace.closing:           # quitting: not ten seconds more for a land no one will see
			return
		var cell := _plan_cell(cells[idx].x, cells[idx].y)
		lock.lock()
		out[idx] = cell
		lock.unlock()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(Pace.primed(job, out.size(), "scatter plan"), out.size(), Pace.crew(), true, "scatter plan"))
	for cell: Variant in out:      # cut short by quitting: null is worked out again, a plan with holes would be kept for good
		if not cell is Dictionary or not cell.has("items"):
			return null
	_one_pool_each(out)
	return out


func _plan_cell(cx: int, cz: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (BeyondWorldGen.SEED + 77) * 1009 + cz * 131 + cx
	var origin := Vector2(cx, cz) * CELL - Vector2(BeyondWorldGen.HALF, BeyondWorldGen.HALF)
	var cell := {"cx": cx, "cz": cz, "items": {}, "plants": [], "shapes": []}
	var steps := int(CELL / GRID)
	for j in steps:
		for i in steps:
			var x := origin.x + (i + rng.randf()) * GRID
			var z := origin.y + (j + rng.randf()) * GRID
			var roll := rng.randf()
			var b := gen.biome_at(x, z)
			if roll < OUTCROP_CHANCE:
				var ny := gen.normal_at(x, z).y
				# Never on a bare white face: from afar they sat there like peppercorns.
				if ny > (0.66 if gen.snow_at(x, z) and BeyondWorldGen.inside(x, z) else 0.3) and ny < 0.8 and gen.height_at(x, z) > 1.0:
					_place(rng, Kind.OUTCROP, b, x, z, cell)
					continue
			var table: Dictionary = DENSITY[b]
			var cluster := clampf(_cluster.get_noise_2d(x, z) * 1.6 + 1.0, 0.0, 2.0)
			# On the land round the squares things stand together, with open ground between.
			var grove := -1.0
			var vein := 0.25 + 2.6 * smoothstep(-0.02, 0.28, _cluster.get_noise_2d(x * 1.3 - 3100.0, z * 1.3)) if BeyondWorldGen.inside(x, z) else 1.0
			var wood := _wood(b, x, z) if BeyondWorldGen.inside(x, z) else 1.0
			if not BeyondWorldGen.inside(x, z):
				grove = 0.05 + 3.4 * smoothstep(0.10, 0.42, _cluster.get_noise_2d(x * 2.6 + 4000.0, z * 2.6))
			elif z < -BeyondWorldGen.HALF and IN_STANDS.has(b):      # sown evenly they read as chessmen from the next hill
				grove = 0.22 + 2.5 * smoothstep(0.04, 0.40, _cluster.get_noise_2d(x * 2.2 + 900.0, z * 2.2))
			var acc := 0.0
			for kind in table:
				var p: float = table[kind]
				if kind in [Kind.PINE, Kind.BROADLEAF, Kind.DEAD, Kind.SHRUB, Kind.CRYSTAL, Kind.SUCCULENT, Kind.GLASSTREE, Kind.POOL, Kind.HOODOO, Kind.BASALT, Kind.FUNGUS, Kind.SALT]:
					p *= cluster
				if kind == Kind.PINE or kind == Kind.BROADLEAF:
					p *= wood
				elif kind in OUTBREAKS and grove < 0.0:
					p *= vein
				if (GATHERED.has(b) or IN_STANDS.has(b)) and grove >= 0.0 and kind != Kind.POOL:
					p *= grove * (1.8 if kind == Kind.PINE else 1.0)
				acc += p
				if roll < acc:
					_place(rng, kind, b, x, z, cell)
					if kind == Kind.VENT:       # a family: small ones break out round the big one
						var turn := rng.randf() * TAU
						for k in rng.randi_range(1, 4):
							turn += rng.randf_range(0.8, 2.2)
							var at := Vector2(x, z) + Vector2.from_angle(turn) * rng.randf_range(9.0, 19.0)
							if gen.biome_at(at.x, at.y) == b:
								_place(rng, kind, b, at.x, at.y, cell, rng.randf_range(0.18, 0.5))
					elif kind == Kind.SPIRE and BeyondWorldGen.inside(x, z):      # what is left of a ridge: never one chimney alone
						var along := Vector2.from_angle(rng.randf() * TAU)
						for k in rng.randi_range(1, 3):
							var at := Vector2(x, z) + along * rng.randf_range(11.0, 17.0) * (k + 1) * (1.0 if k % 2 else -1.0)
							if gen.biome_at(at.x, at.y) == b:
								_place(rng, kind, b, at.x, at.y, cell, rng.randf_range(0.35, 0.9))
					break
	_settle_pools(cell)
	_fallen_rock(origin, cell)
	cell.items = _share_shapes(cell.items)
	_settle_rocks(cell)
	return cell


## How much further a rock may be let down so that no piece of it hangs over falling ground, at scale 1.
## Where that is not enough it is not there at all.
const SETTLE := {Kind.BOULDER: 0.6, Kind.OUTCROP: 1.1, Kind.SPIRE: 8.0, Kind.HOODOO: 5.0, Kind.BASALT: 2.5, Kind.SALT: 1.5}
var _feet := {}      # mesh key -> the lowest points of its pieces (BeyondRocks.Shell.feet)


func _find_feet() -> void:
	for kind: int in SETTLE:
		for v in (_meshes[kind] as Array).size() if _meshes.has(kind) else 0:
			_feet[kind * 16 + v] = (_meshes[kind][v] as Mesh).get_meta("feet", PackedVector3Array())


## Puts every rock down until each of its pieces, the ones fallen beside it too, is in the ground. Done once the
## shapes are shared out, because only then is it known which shape stands where. The colour's alpha tells the
## rock shader how even the ground is there: soil heaped round the foot at one height is a stripe on a slope.
func _settle_rocks(cell: Dictionary) -> void:
	if _feet.is_empty():
		return
	var moved := {}      # where it stands -> how far it came down (INF: gone)
	for key: int in cell.items.keys():
		var feet: PackedVector3Array = _feet.get(key, PackedVector3Array())
		if feet.is_empty():
			continue
		var kept: Array = []
		for it: Array in cell.items[key]:
			var xf: Transform3D = it[0]
			var hang := 0.0
			var into := 0.05 + (0.15 * xf.basis.y.length() if key / 16 in [Kind.BOULDER, Kind.OUTCROP] else 0.0)      # broad undersides: not just touching
			for p in feet:
				var w := xf * p
				hang = maxf(hang, w.y + into - gen.drawn_height_at(w.x, w.z))
			var at := Vector2(xf.origin.x, xf.origin.z)
			if hang > float(SETTLE[key / 16]) * xf.basis.y.length():
				moved[at] = INF
				continue
			if hang > 0.0:
				moved[at] = hang
				xf.origin.y -= hang
			var bare := 0.0      # how far its own ground line stands over the real ground
			for p in feet:
				var w := xf * Vector3(p.x, 0.0, p.z)
				bare = maxf(bare, w.y - gen.drawn_height_at(w.x, w.z))
			var color: Color = it[1]
			color.a = 1.0 - smoothstep(0.3, 0.9, bare)
			kept.append([xf, color])
		if kept.is_empty():
			cell.items.erase(key)
		else:
			cell.items[key] = kept
	cell.shapes = (cell.shapes as Array).filter(func(sh: Array) -> bool:
		var at: Vector3 = sh[2]
		var down: float = moved.get(Vector2(at.x, at.z), 0.0)
		sh[2] = at - Vector3.UP * (down if is_finite(down) else 0.0)
		return is_finite(down))


## Moves every pool into the nearest hollow that really holds it, and drops it where there is none. Done once
## the cell is planted, so nothing else in it moves.
func _settle_pools(cell: Dictionary) -> void:
	var settled := {}
	var taken: Array = []
	for key: int in cell.items.keys():
		if key / 16 != Kind.POOL:
			continue
		for it: Array in cell.items[key]:
			var xf: Transform3D = it[0]
			var found := BeyondFeatures.pool_near(gen, Vector2(xf.origin.x, xf.origin.z), _pool_free.bind(taken))
			if found.is_empty():
				continue
			var at: Vector2 = found[0]
			var r: float = found[1]
			taken.append([at, r])
			var size := 0 if r < 7.5 else 1 if r < 11.0 else 2
			var to := key - key % 8 + size
			if not settled.has(to):
				settled[to] = []
			settled[to].append([Transform3D(xf.basis.scaled(Vector3.ONE * r / POOL_RADII[size]), Vector3(at.x, found[2], at.y)), it[1]])
		cell.items.erase(key)
	cell.items.merge(settled)


func _pool_free(at: Vector2, r: float, taken: Array) -> bool:
	for t: Array in taken:
		if at.distance_to(t[0]) < (r + float(t[1])) * 1.35:
			return false
	for c in clearings:
		if at.distance_to(c[0]) < float(c[1]) + r:
			return false
	for k in 12:
		var p := at + Vector2.from_angle(k * TAU / 12.0) * r
		if TRAILS.near_trail(p.x, p.y, 3.0) or not gen.on_land(p.x, p.y, 7.0) or BeyondPlaces.WAVE.has_point(p):
			return false
	return not TRAILS.near_trail(at.x, at.y, 3.0)


## Two cells may have found the same hollow: the first keeps it.
static func _one_pool_each(plan: Array) -> void:
	var taken: Array = []
	for cell: Dictionary in plan:
		for key: int in cell.items.keys():
			if key / 16 != Kind.POOL:
				continue
			cell.items[key] = (cell.items[key] as Array).filter(func(it: Array) -> bool:
				var xf: Transform3D = it[0]
				var r := pool_radius(key, xf)
				var at := Vector2(xf.origin.x, xf.origin.z)
				for t: Array in taken:
					if at.distance_to(t[0]) < (r + float(t[1])) * 1.35:
						return false
				taken.append([at, r])
				return true)
			if (cell.items[key] as Array).is_empty():
				cell.items.erase(key)


static func pool_radius(key: int, xf: Transform3D) -> float:
	return POOL_RADII[key % 8] * xf.basis.x.length()


## A handful of one kind shares one shape: each shape of each square is a draw of
## its own, once more in every ring of shadow, and turned and sized as they are
## nobody tells five of the same stones apart. Two out of three crystals, vents
## and glass trees used to be a draw each.
const SHARE := 6      # as many to a shape, before the next one comes in

func _share_shapes(items: Dictionary) -> Dictionary:
	var out := {}
	var squares := {}      # [kind, cut, square] -> {mesh key: its items}
	for key: int in items:
		var kind := key / 16
		if kind == Kind.POOL:      # each has its own size
			out[key] = items[key]
			continue
		var cut := key % 16 / BeyondRocks.PER_CUT if kind == Kind.BOULDER else 0      # slabs stay slabs
		for item: Array in items[key]:
			var at: Vector3 = (item[0] as Transform3D).origin
			var square := Vector2i((Vector2(at.x, at.z) / FINE_SQUARE).floor()) if kind in FINE else Vector2i.ZERO
			(squares.get_or_add([kind, cut, square], {}) as Dictionary).get_or_add(key, []).append(item)
	for group: Dictionary in squares.values():
		var keys: Array = group.keys()
		keys.sort_custom(func(a: int, b: int) -> bool: return group[a].size() > group[b].size() or (group[a].size() == group[b].size() and a < b))
		var all := 0
		for key: int in keys:
			all += group[key].size()
		var stay := clampi(ceili(float(all) / SHARE), 1, keys.size())
		for i in keys.size():
			(out.get_or_add(keys[i % stay], []) as Array).append_array(group[keys[i]])
	return out


## In the squares' open regions trees stand in woods with meadow between them, and thin out
## upwards: spread evenly they looked like pins in a map from every hill.
func _wood(b: int, x: float, z: float) -> float:
	match b:
		BeyondWorldGen.Biome.DEEPWOOD:
			return 0.40 + 1.7 * smoothstep(-0.12, 0.16, _cluster.get_noise_2d(x * 1.5 + 2300.0, z * 1.5))
		BeyondWorldGen.Biome.VALE:
			return 0.40 + 6.0 * smoothstep(0.02, 0.24, _cluster.get_noise_2d(x * 1.5 + 2300.0, z * 1.5))
		BeyondWorldGen.Biome.HIGHLANDS:
			return 0.14 + 4.6 * smoothstep(0.08, 0.32, _cluster.get_noise_2d(x * 1.5 + 2300.0, z * 1.5))
		BeyondWorldGen.Biome.FROSTPEAKS:
			return (0.05 + 4.6 * smoothstep(0.08, 0.32, _cluster.get_noise_2d(x * 1.5 + 2300.0, z * 1.5))) * smoothstep(175.0, 95.0, gen.height_at(x, z))
	return 1.0


## The big stones of a cell, seen from farthest away.
func _build_rocks(cell: Dictionary) -> void:
	await _build_kinds(cell, true)


## Its trees, everything small, and what one bumps into.
func _build_rest(cell: Dictionary, field: PlantField) -> void:
	if not is_inside_tree():
		return
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	_bodies.append(body)
	var n_shapes := 0
	for sh: Array in cell.shapes:
		_add_shape(body, sh[0], sh[1], sh[2], sh[3])
		n_shapes += 1
		if n_shapes % 256 == 0:
			await Pace.rest("scatter: shapes")
			if not is_inside_tree():      # you left meanwhile, and the body went with the land
				return
	# Last: Jolt builds a body that is in the space anew for every shape it gets (thousands: 30 slow frames).
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	for pl: Array in cell.plants:
		field.add(pl[0], pl[1], pl[2])
	instance_count += cell.plants.size()
	await field.finish()
	await Pace.rest("scatter: plants")
	await _build_kinds(cell, false)


func _build_kinds(cell: Dictionary, rocks: bool) -> void:
	var cx: int = cell.cx
	var cz: int = cell.cz
	var items := {}
	for key: int in cell.items:
		if (key / 16 in ROCKS) == rocks:
			items[key] = cell.items[key]
	for part: Array in _portions(items):
		var key: int = part[0]
		var list: Array = part[1]
		var kind: int = key / 16
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var v: int = key % 16
		mm.mesh = _frozen_pools[v - 8] if kind == Kind.POOL and v >= 8 else _meshes[kind][v]
		mm.instance_count = list.size()
		await Pace.rest("scatter: kind")
		if not is_inside_tree():
			return
		var biggest := 0.0
		for n in list.size():
			mm.set_instance_transform(n, list[n][0])
			biggest = maxf(biggest, (list[n][0] as Transform3D).basis.get_scale().length())
			var col: Color = list[n][1]
			mm.set_instance_color(n, col.srgb_to_linear() if _art else col)
			if kind == Kind.FUNGUS:
				var stands: Transform3D = list[n][0]
				_fungus_light().add(stands.origin, stands.basis.get_scale().y, GreatFungus.GLOWS[v % 3])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Cell_%d_%d_%s_%d" % [cx, cz, Kind.keys()[kind], v]
		mmi.multimesh = mm
		var far := ROCK_RANGE if rocks else TREE_RANGE
		if kind == Kind.SUCCULENT or kind == Kind.POOL:
			far = 500.0
		# no farther than its biggest stone is still a few pixels high (0.58: length of a scale of 1, 1, 1)
		far = minf(far, (FINE_SQUARE if kind in FINE else CELL) * 0.71 + biggest * 0.58 * mm.mesh.get_aabb().size.length() * IN_SIGHT)
		mmi.visibility_range_end = far
		mmi.visibility_range_end_margin = 100.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind == Kind.FUNGUS:
			mmi.layers = GreatFungus.LAYER
		if kind in [Kind.SHRUB, Kind.LOG, Kind.SUCCULENT, Kind.POOL, Kind.VENT]:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi, true)
		instance_count += list.size()


func _fungus_light() -> FungusLight:
	var out := get_node_or_null("FungusLight") as FungusLight
	if out == null:
		out = FungusLight.new()
		out.name = "FungusLight"
		add_child(out)
	return out


## [mesh key, its items] for every MultiMesh of a cell. One MultiMesh is drawn
## at one level of detail, that of its nearest corner. So the finely cut kinds
## go in smaller squares: only the square you stand in is drawn in full.
const FINE := [Kind.GLASSTREE, Kind.CRYSTAL, Kind.OBSIDIAN, Kind.FUNGUS]
const FINE_SQUARE := 256.0

func _portions(items: Dictionary) -> Array:
	var out := []
	for key: int in items:
		if not key / 16 in FINE:
			out.append([key, items[key]])
			continue
		var squares := {}
		for item: Array in items[key]:
			var at: Vector3 = (item[0] as Transform3D).origin
			squares.get_or_add(Vector2i((Vector2(at.x, at.z) / FINE_SQUARE).floor()), []).append(item)
		for sq: Vector2i in squares:
			out.append([key, squares[sq]])
	return out


## Rock that has come down lies along the foot of every high steep face.
func _fallen_rock(origin: Vector2, cell: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(origin.x) * 73856093 ^ int(origin.y) * 19349663
	for k in int(CELL * CELL / 420.0):
		var x := origin.x + rng.randf() * CELL
		var z := origin.y + rng.randf() * CELL
		var y := gen.height_at(x, z)
		var nrm := gen.normal_at(x, z)
		if y < 2.0 or nrm.y < 0.66 or nrm.y > 0.995:
			continue
		var up := Vector2(-nrm.x, -nrm.z).normalized() * 22.0
		if gen.height_at(x + up.x, z + up.y) - y < 19.0:
			continue
		_place(rng, Kind.BOULDER, gen.biome_at(x, z), x, z, cell)


## Would something this wide lie across a trail? The mask itself only knows the
## first few metres beside one.
static func _reaches_trail(x: float, z: float, r: float) -> bool:
	for k in 12:
		var d := Vector2.from_angle(TAU * k / 12.0)
		if TRAILS.near_trail(x + d.x * r, z + d.y * r, 2.5) or TRAILS.near_trail(x + d.x * r * 0.5, z + d.y * r * 0.5, 2.5):
			return true
	return false


## What a piece stands on, at scale 1: how far out its foot reaches, how deep it
## goes there, and how much further it may be let down to meet falling ground.
## Where that is not enough the ground is too steep, and nothing stands there.
const FEET := {
	Kind.BOULDER: [0.6, -0.3, 0.6], Kind.OUTCROP: [0.75, -0.42, 0.7], Kind.SPIRE: [4.3, -1.9, 8.0], Kind.HOODOO: [5.6, -2.4, 4.0],
	Kind.CRYSTAL: [2.5, -0.66, 2.4], Kind.SHARD: [2.5, -0.66, 2.4], Kind.OBSIDIAN: [2.5, -0.66, 2.4], Kind.SALT: [3.9, -0.36, 1.3],
	Kind.VENT: [9.9, -2.6, 1.5],
}


## How far the piece must come down so that no side of its foot hangs over the slope.
func _hang(kind: int, basis: Basis, s: float, at: Vector3) -> float:
	var foot: Array = FEET[kind]
	var most := 0.0
	for k in 12:
		var a := TAU * k / 12.0
		var p := at + basis * (Vector3(cos(a) * float(foot[0]), float(foot[1]), sin(a) * float(foot[0])) * s)
		most = maxf(most, p.y - gen.height_at(p.x, p.z))
	return most


## The fall of the ground under a wide piece: rise per metre along x and z.
func _fall(x: float, z: float, r: float) -> Vector2:
	var g := Vector2.ZERO
	for k in 12:
		var d := Vector2.from_angle(TAU * k / 12.0)
		g += d * gen.height_at(x + d.x * r, z + d.y * r)
	return g / (6.0 * r)


func _place(_rng: RandomNumberGenerator, kind: int, b: int, x: float, z: float, cell: Dictionary, size := 0.0) -> void:
	if BeyondPlaces.WAVE.has_point(Vector2(x, z)) or not gen.on_land(x, z, 7.0):
		return
	for c in clearings:
		if Vector2(x, z).distance_to(c[0]) < c[1]:
			return
	# Rough trails stay open: big rocks keep further off than trunks and shrubs.
	if TRAILS.near_trail(x, z, 11.5 if kind == Kind.VENT else 5.8 if kind in [Kind.BOULDER, Kind.SPIRE, Kind.OUTCROP, Kind.LOG, Kind.CRYSTAL, Kind.OBSIDIAN, Kind.HOODOO, Kind.BASALT] else 3.0):
		return
	var y := gen.height_at(x, z)
	var nrm := gen.normal_at(x, z)
	var rock_color := BeyondWorldGen.ROCK_COLORS[b] as Color
	var is_plant := kind in [Kind.PINE, Kind.BROADLEAF, Kind.DEAD, Kind.SHRUB, Kind.LOG]
	if kind == Kind.STACK:
		if y > 9.0 or y < -14.0:   # out in the surf, or just above it
			return
	elif y < (-1.6 if kind == Kind.DEAD else 0.6):      # drowned trees stand in the shallows, not out on the lake
		return
	if is_plant and (nrm.y < 0.78 or y > 230.0):
		return
	if kind == Kind.BOULDER and size == 0.0 and nrm.y < 0.70 and BeyondWorldGen.inside(x, z) and gen.snow_at(x, z):
		return      # snow slides off a face that steep, and so do stones
	if kind in [Kind.CRYSTAL, Kind.GLASSTREE, Kind.BASALT, Kind.VENT, Kind.BONES, Kind.FUNGUS, Kind.SALT] and nrm.y < 0.75:
		return
	if kind == Kind.HOODOO and nrm.y < 0.62:
		return
	if kind == Kind.SUCCULENT and nrm.y < 0.82:
		return
	var pool_variant := -1
	if kind == Kind.POOL:
		# Only in a real hollow: the biggest pool that has a rim to hold it.
		var level := NAN
		pool_variant = POOL_RADII.size()
		while is_nan(level) and pool_variant > 0:
			pool_variant -= 1
			level = BeyondFeatures.pool_level(gen, Vector2(x, z), POOL_RADII[pool_variant])
		if is_nan(level):
			return
		for other: int in cell.items:       # one sheet of water to a hollow
			if other / 16 == Kind.POOL:
				for it: Array in cell.items[other]:
					var o: Vector3 = (it[0] as Transform3D).origin
					if Vector2(o.x - x, o.z - z).length() < (POOL_RADII[other % 8] + POOL_RADII[pool_variant]) * 1.3:
						return
		y = level
		if b == BeyondWorldGen.Biome.FROSTPEAKS:
			pool_variant += 8   # frozen over (BeyondScatter._frozen_pools)
	var yaw := _rng.randf() * TAU
	var s := 1.0
	var color := Color.WHITE
	var tall := 1.0      # height against girth
	var basis := Basis(Vector3.UP, yaw)
	var shape_key := ""
	match kind:
		Kind.PINE:
			s = _rng.randf_range(0.8, 1.6)
			color = Color(0.17, 0.28, 0.17).lerp(Color(0.27, 0.36, 0.2), _rng.randf())
			shape_key = "trunk"
		Kind.BROADLEAF:
			s = _rng.randf_range(0.8, 1.5)
			color = Color(0.32, 0.43, 0.2).lerp(Color(0.5, 0.52, 0.22), _rng.randf())
			if b == BeyondWorldGen.Biome.DEEPWOOD:
				color = color.darkened(0.3)
			elif b == BeyondWorldGen.Biome.MIREFEN:
				color = Color(0.35, 0.42, 0.2)
			elif b == BeyondWorldGen.Biome.EVERFALL:
				# Groves turn together: gold, then orange, then blood red.
				var turn := clampf(_cluster.get_noise_2d(x * 0.7 + 900.0, z * 0.7) * 1.7 + 0.5 + _rng.randf_range(-0.22, 0.22), 0.0, 1.0)
				color = Color(0.68, 0.53, 0.21).lerp(Color(0.63, 0.33, 0.14), smoothstep(0.1, 0.5, turn)).lerp(Color(0.44, 0.15, 0.11), smoothstep(0.55, 0.95, turn))
				if _rng.randf() < 0.16:      # some hold on to summer, some are nearly bare brown
					color = Color(0.40, 0.43, 0.19) if _rng.randf() < 0.6 else Color(0.40, 0.29, 0.18)
			shape_key = "trunk"
		Kind.DEAD:
			s = _rng.randf_range(0.7, 1.4)
			color = Color(0.35, 0.3, 0.27) if b != BeyondWorldGen.Biome.ASHEN else Color(0.12, 0.1, 0.1)
			if b == BeyondWorldGen.Biome.NIGHTFOLD:
				color = Color(0.13, 0.13, 0.2)
			shape_key = "trunk"
		Kind.SHRUB:
			s = _rng.randf_range(0.6, 1.4)
			color = (BeyondWorldGen.GROUND_COLORS[b] as Color).darkened(0.25).lerp(Color(0.32, 0.42, 0.2), 0.4)
			if b == BeyondWorldGen.Biome.EVERFALL:
				color = Color(0.50, 0.25, 0.14).lerp(Color(0.50, 0.42, 0.19), _rng.randf())
			elif b == BeyondWorldGen.Biome.NIGHTFOLD:
				color = Color(0.13, 0.24, 0.23).lerp(Color(0.22, 0.17, 0.26), _rng.randf())
		Kind.CRYSTAL:
			s = _rng.randf_range(0.6, 2.4)
			color = Color.from_hsv(_rng.randf_range(0.5, 0.92), 0.14, _rng.randf_range(0.78, 1.0))
			basis = basis * Basis(Vector3.RIGHT, _rng.randf_range(-0.35, 0.35))
			shape_key = "crystal"
		Kind.BOULDER:
			s = _rng.randf_range(1.0, 4.5) * (1.8 if _rng.randf() < 0.1 else 1.0)
			color = rock_color.lightened(_rng.randf_range(-0.1, 0.15) + (0.16 if b == BeyondWorldGen.Biome.SHORE else 0.0))
			if b == BeyondWorldGen.Biome.DEEPWOOD:
				color = color.lerp(Color(0.25, 0.4, 0.2), 0.4)
			# Settled into the slope it lies on, a little askew.
			basis = BeyondGroundCover._basis_up(Vector3.UP.lerp(nrm, 0.7).normalized()) * Basis.from_euler(
				Vector3(_rng.randf_range(-0.3, 0.3), yaw, _rng.randf_range(-0.3, 0.3)))
			shape_key = "boulder"
		Kind.SPIRE:
			s = size if size > 0.0 else _rng.randf_range(0.8, 2.0)
			color = rock_color.lightened(_rng.randf_range(-0.08, 0.1))
			if BeyondWorldGen.inside(x, z):      # some stand tall, some are stumps, and they lean as they like
				basis = basis * Basis.from_euler(Vector3(_rng.randf_range(-0.07, 0.07), 0, _rng.randf_range(-0.07, 0.07)))
				tall = _rng.randf_range(0.55, 1.05)
				if _reaches_trail(x, z, 7.0 * s):
					return
			shape_key = "spire" if tall > 0.8 else "stump"
		Kind.OUTCROP:
			# Tilted with the slope and sunk well in, like bedrock breaking through.
			s = _rng.randf_range(2.0, 5.5)
			color = rock_color.lightened(_rng.randf_range(-0.12, 0.06))
			basis = BeyondGroundCover._basis_up(Vector3.UP.lerp(nrm, 0.7).normalized()) * Basis(Vector3.UP, yaw)
			shape_key = "outcrop"
		Kind.LOG:
			# A fallen, mossy trunk lying along the ground.
			s = _rng.randf_range(0.8, 1.3)
			color = Color(0.36, 0.27, 0.19).lerp(Color(0.3, 0.4, 0.2), _rng.randf() * 0.7)
			basis = BeyondGroundCover._basis_up(nrm) * Basis(Vector3.UP, yaw)
			shape_key = "log"
		Kind.SHARD, Kind.OBSIDIAN:
			s = _rng.randf_range(0.9, 2.4)
			basis = basis * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3)) * Basis(Vector3.FORWARD, _rng.randf_range(-0.25, 0.25))
			shape_key = "crystal"
		Kind.HOODOO:
			s = _rng.randf_range(0.7, 1.3)
			color = Color(0.94, 1.16, 1.36)   # takes the shout out of the red photo
			shape_key = "hoodoo"
		Kind.SUCCULENT:
			s = _rng.randf_range(0.7, 1.3)
		Kind.BONES:
			s = _rng.randf_range(0.9, 1.4)
			basis = BeyondGroundCover._basis_up(nrm) * Basis(Vector3.UP, yaw)
		Kind.BASALT:
			s = _rng.randf_range(0.8, 1.4)
			color = Color(0.90, 0.95, 0.98)   # the photo is brown; basalt is grey
			# The columns stay upright, their feet, tops and fallen drums follow the slope.
			# Not all the way on a steep one, or the tops turn into blades: _settle_rocks lets it down for the rest.
			var lie := _fall(x, z, 4.0 * s).limit_length(0.5)
			basis = Basis(Vector3(1, lie.x, 0), Vector3.UP, Vector3(0, lie.y, 1)) * basis
			shape_key = "basalt"
		Kind.VENT:
			s = size if size > 0.0 else lerpf(0.55, 1.7, pow(_rng.randf(), 1.6))
			while s > 0.2 and _reaches_trail(x, z, 8.5 * s):
				s *= 0.75
			# Its flanks follow the slope, its throat stays upright; on a steep one nothing piles up.
			var fall := _fall(x, z, 8.0 * s)
			if fall.length() > 0.5:
				return
			basis = Basis(Vector3(1, fall.x, 0), Vector3.UP, Vector3(0, fall.y, 1)) * basis
			shape_key = "vent"
		Kind.GLASSTREE:
			s = _rng.randf_range(0.8, 1.35)
			color = Color.from_hsv(_rng.randf_range(0.08, 0.6), 0.05, _rng.randf_range(0.85, 1.0))
			shape_key = "trunk"
		Kind.POOL:
			s = 1.0   # the level was read off the ground for this very size
		Kind.FUNGUS:
			s = _rng.randf_range(0.35, 1.0) * (1.9 if _rng.randf() < 0.10 else 1.0)
			if _rng.randf() < 0.07:
				s = _rng.randf_range(2.0, 3.0)      # one that has stood since before the dark: seen over the hills
			color = Color.WHITE.lerp(Color(0.8, 0.9, 1.0), _rng.randf())
			shape_key = "fungus" if s > 1.4 else "trunk"
		Kind.SALT:
			s = _rng.randf_range(0.5, 1.5)
			shape_key = "salt"
		Kind.STACK:
			s = _rng.randf_range(0.6, 1.35)
			color = rock_color.darkened(_rng.randf_range(0.0, 0.2))
			shape_key = "stack"
	var sink := 0.3 * s
	if kind == Kind.OUTCROP:
		sink = 0.45 * s
	elif kind == Kind.BOULDER and b == BeyondWorldGen.Biome.FROSTPEAKS:
		sink = 0.62 * s  # snowed in
	elif kind in [Kind.LOG, Kind.SUCCULENT, Kind.POOL]:
		sink = 0.0 if kind == Kind.POOL else 0.1
	elif kind == Kind.BONES:
		sink = 0.3 * s   # the spine and ribs dive into the sand themselves
	elif kind == Kind.GLASSTREE:
		sink = 0.2
	if FEET.has(kind):
		var hang := _hang(kind, basis, s, Vector3(x, y - sink, z))
		if hang > float(FEET[kind][2]) * s:
			return
		y -= hang
	var xf := Transform3D(basis.scaled(Vector3.ONE * s) * Basis.from_scale(Vector3(1, tall, 1)), Vector3(x, y - sink, z))
	var key: int = kind * 16 + (pool_variant if pool_variant >= 0 else _rng.randi() % _mesh_counts[kind])
	if kind == Kind.BOULDER:
		key = kind * 16 + BeyondRocks.variant_for(b, hash(Vector2i(int(x), int(z))) & 0xffff)
	var species := _species(kind, b, key % 16)
	if species != "":
		xf.origin.y = y - 0.08 * s
		cell.plants.append([species, xf, color])
	else:
		if not cell.items.has(key):
			cell.items[key] = []
		cell.items[key].append([xf, color])
	if shape_key != "":
		cell.shapes.append([shape_key, s, Vector3(x, y, z), basis])


## The collision for one planted thing (main thread: shapes are shared).
func _add_shape(body: RID, shape_key: String, s: float, at: Vector3, basis: Basis) -> void:
	var x := at.x
	var y := at.y
	var z := at.z
	var shape_xf := Transform3D.IDENTITY
	var shape: Shape3D
	match shape_key:
		"trunk":
			shape = _shape("trunk", func():
				var c := CylinderShape3D.new(); c.radius = 0.45; c.height = 8.0; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 4.0 * s - 0.3 * s, z))
		"fungus":
			var q := snappedf(s, 0.2)
			shape = _shape("fungus_%s" % q, func():
				var c := CylinderShape3D.new(); c.radius = 0.55 * q; c.height = 6.0 * q; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 2.7 * q, z))
		"crystal", "spire", "stump":
			var q := snappedf(s, 0.2)
			var base_h := 9.0 if shape_key == "crystal" else 30.0 if shape_key == "spire" else 20.0
			var base_r := 1.2 if shape_key == "crystal" else 3.9
			shape = _shape("%s_%s" % [shape_key, q], func():
				var c := CylinderShape3D.new(); c.radius = base_r * q; c.height = base_h * q; return c)
			shape_xf = Transform3D(basis.orthonormalized(), Vector3(x, y, z)) * Transform3D(Basis.IDENTITY, Vector3(0, base_h * q * 0.5 - 0.3 * q, 0))
		"hoodoo":
			var q := snappedf(s, 0.2)
			shape = _shape("hoodoo_%s" % q, func():
				var c := CylinderShape3D.new(); c.radius = 2.4 * q; c.height = 16.0 * q; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 8.0 * q - 0.3 * q, z))
		"basalt":
			var q := snappedf(s, 0.2)
			shape = _shape("basalt_%s" % q, func():
				var c := CylinderShape3D.new(); c.radius = 3.0 * q; c.height = 8.0 * q; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 0.7 * q, z))
		"salt":
			var q := snappedf(s, 0.2)
			shape = _shape("salt_%s" % q, func():
				var c := CylinderShape3D.new(); c.radius = 1.5 * q; c.height = 7.0 * q; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 3.2 * q, z))
		"stack":
			var q := snappedf(s, 0.2)
			shape = _shape("stack_%s" % q, func():
				var c := CylinderShape3D.new(); c.radius = 5.0 * q; c.height = 34.0 * q; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y + 10.0 * q, z))
		"vent":
			var q := snappedf(s, 0.1)
			shape = _shape("vent_%s" % q, func():
				var c := ConcavePolygonShape3D.new()
				c.set_faces(Transform3D(Basis.from_scale(Vector3.ONE * q), Vector3.ZERO) * BeyondFeatures.vent_faces())
				return c)
			shape_xf = Transform3D(Basis(Vector3.UP, 0.0), Vector3(x, y - 0.3 * s, z))
		"outcrop":
			var q := snappedf(s, 0.5)
			shape = _shape("outcrop_%s" % q, func():
				var c := SphereShape3D.new(); c.radius = q * 1.1; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y - 0.45 * s, z))
		"log":
			shape = _shape("log", func():
				var c := CylinderShape3D.new(); c.radius = 0.38; c.height = 6.0; return c)
			shape_xf = Transform3D(basis.orthonormalized() * Basis(Vector3.FORWARD, PI * 0.5), Vector3(x, y - 0.1, z) + basis.orthonormalized().y * 0.38)
		"boulder":
			var q := snappedf(s, 0.25)
			shape = _shape("boulder_%s" % q, func():
				var c := SphereShape3D.new(); c.radius = q * 0.85; return c)
			shape_xf = Transform3D(Basis.IDENTITY, Vector3(x, y - 0.3 * s, z))
	PhysicsServer3D.body_add_shape(body, shape.get_rid(), shape_xf)


func _species(kind: int, b: int, variant: int) -> String:
	match kind:
		Kind.PINE:
			if b == BeyondWorldGen.Biome.HIGHLANDS:
				return ["pine", "pine", "spruce"][variant]
			return ["spruce", "fir", "pine" if b == BeyondWorldGen.Biome.DEEPWOOD else "spruce"][variant]
		Kind.BROADLEAF:
			if b == BeyondWorldGen.Biome.VALE:
				return ["oak", "aspen", "spreading"][variant]
			if b == BeyondWorldGen.Biome.MIREFEN:
				return "spreading"
			if b == BeyondWorldGen.Biome.EVERFALL:
				return ["oak", "aspen", "spreading"][variant]
			return ["oak", "elm", "spreading"][variant]
		Kind.DEAD:
			return "mossy" if b == BeyondWorldGen.Biome.MIREFEN else "dead"
		Kind.SHRUB:
			if b in [BeyondWorldGen.Biome.DEEPWOOD, BeyondWorldGen.Biome.MIREFEN, BeyondWorldGen.Biome.NIGHTFOLD] and variant == 0:
				return "fern"
			return "flower_shrub" if b in [BeyondWorldGen.Biome.VALE, BeyondWorldGen.Biome.HIGHLANDS] and variant == 1 else "shrub"
	return ""


func _shape(key: String, make: Callable) -> Shape3D:
	if not _shapes.has(key):
		_shapes[key] = make.call()
	return _shapes[key]


# --- Meshes -------------------------------------------------------------

func _make_meshes() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.32, 0.22, 0.15)
	bark.roughness = 1.0
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.vertex_color_is_srgb = true
	leaf.roughness = 1.0
	leaf.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	# Separate placeholders so each can get its own texture (NatureMats).
	var needle := leaf.duplicate() as StandardMaterial3D
	var shrub := leaf.duplicate() as StandardMaterial3D
	var deadwood := leaf.duplicate() as StandardMaterial3D
	var pinebark := bark.duplicate() as StandardMaterial3D
	var logwood := StandardMaterial3D.new()
	logwood.vertex_color_use_as_albedo = true
	logwood.vertex_color_is_srgb = true
	logwood.roughness = 1.0
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.roughness = 0.95

	# Conifers: tiers of drooping, slightly ragged cones on a short trunk.
	await Pace.rest("scatter: meshes")
	_meshes[Kind.PINE] = [
		_conifer([2.8, 2.35, 1.9, 1.45, 1.0, 0.55], 1.55, 3.0, pinebark, needle, 21),   # spruce
		_conifer([2.1, 1.8, 1.5, 1.2, 0.9, 0.6, 0.35], 1.5, 3.4, pinebark, needle, 22),  # tall fir
		_conifer([3.3, 2.7, 2.0, 1.2], 1.7, 2.6, pinebark, needle, 23),                  # broad old pine
	]
	# Broadleaf: a forked trunk under a cloud of overlapping crown lumps.
	await Pace.rest("scatter: meshes")
	_meshes[Kind.BROADLEAF] = [
		_compose([
			[_cyl(0.22, 0.42, 4.2, 7), Vector3(0, 2.1, 0), bark],
			[_cyl(0.08, 0.18, 2.6, 5), Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(0.7, 4.0, 0)), bark],
			[_cyl(0.08, 0.16, 2.4, 5), Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, 3.9, -0.7)), bark],
			[_lumpy(_ellipsoid(2.5, 4.0, 9, 6), 0.3, 11), Vector3(0, 5.9, 0), leaf],
			[_lumpy(_ellipsoid(1.9, 3.0, 8, 5), 0.3, 12), Vector3(1.6, 5.0, 0.5), leaf],
			[_lumpy(_ellipsoid(1.7, 2.8, 8, 5), 0.3, 31), Vector3(-1.3, 5.2, -0.9), leaf],
			[_lumpy(_ellipsoid(1.5, 2.4, 8, 5), 0.3, 32), Vector3(0.2, 6.9, 1.1), leaf],
		]),
		# Tall oval crown (an elm or beech).
		_compose([
			[_cyl(0.2, 0.4, 5.5, 7), Vector3(0, 2.75, 0), bark],
			[_lumpy(_ellipsoid(2.2, 6.0, 9, 7), 0.28, 33), Vector3(0, 7.0, 0), leaf],
			[_lumpy(_ellipsoid(1.6, 3.2, 8, 5), 0.3, 34), Vector3(1.1, 5.6, -0.6), leaf],
			[_lumpy(_ellipsoid(1.4, 2.8, 8, 5), 0.3, 35), Vector3(-1.0, 6.0, 0.8), leaf],
		]),
		# Wide, low spreading crown on a leaning trunk.
		_compose([
			[_cyl(0.25, 0.45, 3.4, 7), Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(0.2, 1.7, 0)), bark],
			[_cyl(0.1, 0.2, 3.0, 5), Transform3D(Basis(Vector3.FORWARD, 1.0), Vector3(1.3, 3.4, 0)), bark],
			[_cyl(0.1, 0.2, 3.0, 5), Transform3D(Basis(Vector3.FORWARD, -0.95), Vector3(-1.0, 3.3, 0.3)), bark],
			[_lumpy(_ellipsoid(3.2, 2.6, 10, 5), 0.3, 36), Vector3(0.3, 4.9, 0), leaf],
			[_lumpy(_ellipsoid(2.2, 2.0, 8, 4), 0.3, 37), Vector3(2.3, 4.4, 0.6), leaf],
			[_lumpy(_ellipsoid(2.0, 1.9, 8, 4), 0.3, 38), Vector3(-2.0, 4.5, -0.5), leaf],
		]),
	]
	# Dead trees: bare trunks and crooked limbs.
	await Pace.rest("scatter: meshes")
	_meshes[Kind.DEAD] = [
		_compose([
			[_cyl(0.1, 0.35, 6.0, 5), Vector3(0, 3.0, 0), deadwood],
			[_cyl(0.05, 0.15, 3.0, 4), Transform3D(Basis(Vector3.FORWARD, 0.9), Vector3(0.8, 4.2, 0)), deadwood],
			[_cyl(0.05, 0.12, 2.4, 4), Transform3D(Basis(Vector3.FORWARD, -0.8), Vector3(-0.6, 3.4, 0.2)), deadwood],
		]),
		_compose([
			[_lumpy(_cyl(0.12, 0.45, 4.2, 6, 3), 0.12, 39), Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 2.1, 0)), deadwood],
			[_cyl(0.04, 0.12, 2.6, 4), Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3(0, 3.6, 0.9)), deadwood],
			[_cyl(0.04, 0.1, 2.0, 4), Transform3D(Basis(Vector3.FORWARD, -1.1), Vector3(-0.8, 3.0, 0)), deadwood],
			[_cyl(0.03, 0.08, 1.6, 4), Transform3D(Basis(Vector3.FORWARD, 0.6), Vector3(0.4, 4.4, 0.2)), deadwood],
		]),
	]
	await Pace.rest("scatter: meshes")
	_meshes[Kind.SHRUB] = [
		_compose([[_lumpy(_sphere(1.0, 7, 4), 0.35, 13), Vector3(0, 0.5, 0), shrub]]),
		_compose([
			[_lumpy(_ellipsoid(0.9, 1.3, 7, 4), 0.35, 40), Vector3(0, 0.45, 0), shrub],
			[_lumpy(_ellipsoid(0.7, 1.0, 6, 4), 0.35, 41), Vector3(0.8, 0.3, 0.3), shrub],
			[_lumpy(_ellipsoid(0.6, 0.9, 6, 4), 0.35, 42), Vector3(-0.6, 0.25, -0.5), shrub],
		]),
	]
	# Crystal clusters: nine different druses (CrystalCluster), in violet,
	# teal and blue, each with its own count, tilts, tips and fallen shards.
	var crystal_meshes := []
	var palettes := ["violet", "teal", "blue"]
	# grown on a worker, all of them: [seed, spread]
	var druses := []
	for k in 9:
		druses.append([7301 + k * 17, [0.15, 0.55, 0.95][k % 3]])
	for k in 3:
		druses.append([5101 + k * 23, [0.35, 0.7, 1.0][k]])
	for k in 3:
		druses.append([5203 + k * 29, [0.5, 0.8, 1.0][k]])
	var grown := []
	await Pace.on_worker(func() -> void:
		for d: Array in druses:
			grown.append(CrystalCluster.build(d[0], 9.0, d[1])), "scatter: crystals")
	for k in 9:
		var cm: ArrayMesh = grown[k]
		cm.surface_set_material(0, CrystalCluster.material(palettes[(k / 3 + k) % 3]))
		crystal_meshes.append(cm)
		await Pace.rest("scatter: crystals")
	await Pace.rest("scatter: meshes")
	_meshes[Kind.CRYSTAL] = crystal_meshes
	# Boulders and outcrops (BeyondRocks): every cut of stone, three sculpts each.
	var boulders := []
	for cut in BeyondRocks.Cut.size():
		for k in BeyondRocks.PER_CUT:
			await Pace.rest("scatter: rocks")
			boulders.append(BeyondRocks.boulder(140 + cut * 10 + k, cut, stone))
	_meshes[Kind.BOULDER] = boulders
	var outcrops := []
	for k in 4:
		await Pace.rest("scatter: rocks")
		outcrops.append(BeyondRocks.outcrop(180 + k, stone))
	_meshes[Kind.OUTCROP] = outcrops
	# Fallen log: a lying trunk with a snapped branch.
	await Pace.rest("scatter: meshes")
	_meshes[Kind.LOG] = [_compose([
		[_lumpy(_cyl(0.32, 0.42, 6.0, 7, 3), 0.08, 50), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.38, 0)), logwood],
		[_cyl(0.06, 0.12, 1.4, 5), Transform3D(Basis(Vector3.RIGHT, -0.8), Vector3(0.8, 0.7, -0.45)), logwood],
	])]
	# Spire: a weathered stack of leaning stone layers.
	await Pace.rest("scatter: meshes")
	_meshes[Kind.SPIRE] = [BeyondRocks.stack(15, stone), BeyondRocks.stack(16, stone), BeyondRocks.stack(17, stone)]
	# Shard: clusters of ice (Frostpeaks) and obsidian (Ashen), CrystalCluster druses.
	var gloss := stone.duplicate() as StandardMaterial3D
	gloss.roughness = 0.25
	gloss.metallic = 0.3
	var ice := []
	var obsidian := []
	for k in 3:
		var im: ArrayMesh = grown[9 + k]
		im.surface_set_material(0, CrystalCluster.material("ice", 0.3))
		ice.append(im)
		var om: ArrayMesh = grown[12 + k]
		om.surface_set_material(0, CrystalCluster.material("obsidian", 0.12))
		obsidian.append(om)
		await Pace.rest("scatter: crystals")
	_meshes[Kind.SHARD] = ice
	_meshes[Kind.OBSIDIAN] = obsidian
	# Region pieces (BeyondShapes): vertex-coloured, so one material each.
	var painted := StandardMaterial3D.new()                     # bone, cactus, glass bark
	painted.vertex_color_use_as_albedo = true
	painted.vertex_color_is_srgb = true
	painted.roughness = 0.9
	var columns := stone.duplicate() as StandardMaterial3D      # basalt
	await Pace.rest("scatter: meshes")
	var hoodoos := []
	for k in 5:
		hoodoos.append(BeyondFeatures.hoodoo(61 + k, BeyondFeatures.material("hoodoo")))
		await Pace.rest("scatter: rocks")
	_meshes[Kind.HOODOO] = hoodoos
	var fleshy := []
	for k in 8:
		fleshy.append(BeyondFeatures.succulent([0, 0, 0, 1, 1, 2, 2, 3][k], 64 + k, BeyondFeatures.material("flesh")))
		await Pace.rest("scatter: meshes")
	_meshes[Kind.SUCCULENT] = fleshy
	_meshes[Kind.BONES] = REMAINS.giants(BeyondWorldGen.Biome.BADLANDS)
	await Pace.rest("scatter: meshes")
	var basalts := []
	for k in 5:
		basalts.append(BeyondRocks.basalt(71 + k, columns))
		await Pace.rest("scatter: rocks")
	_meshes[Kind.BASALT] = basalts
	await Pace.rest("scatter: meshes")
	var vents := []
	for k in 4:
		vents.append(BeyondFeatures.lava_vent(74 + k, BeyondFeatures.material("vent")))
		await Pace.rest("scatter: rocks")
	_meshes[Kind.VENT] = vents
	var glass_trees := []
	for k in 4:
		glass_trees.append(BeyondFeatures.glass_tree(76 + k, BeyondFeatures.material("glass_bark"), CrystalCluster.material(["teal", "violet", "blue", "rose"][k], 0.35)))
		await Pace.rest("scatter: crystals")
	_meshes[Kind.GLASSTREE] = glass_trees
	await Pace.rest("scatter: meshes")
	# Bog pools (lily pads, reeds) and frozen ponds: POOL_RADII each.
	_meshes[Kind.POOL] = []
	_frozen_pools = []
	for k in POOL_RADII.size():
		_meshes[Kind.POOL].append(BeyondFeatures.pool(80 + k, POOL_RADII[k] * 1.35, BeyondFeatures.material("murk"), BeyondFeatures.material("flesh")))
		_frozen_pools.append(BeyondFeatures.pool(90 + k, POOL_RADII[k] * 1.35, BeyondFeatures.material("ice")))
	await Pace.rest("scatter: meshes")
	if NatureMats.available():
		# Photo-textured bark, leaves and rock (art/nature_mats.gd).
		var rock := NatureMats.rock()
		_restyle({bark: NatureMats.bark("oak"), pinebark: NatureMats.bark("pine"), leaf: NatureMats.leaves("broadleaf"),
			needle: NatureMats.leaves("needles"), shrub: NatureMats.leaves("shrub"),
			deadwood: NatureMats.bark("dead"), logwood: NatureMats.bark("dead"),
			stone: BeyondRocks.material("boulder"), columns: BeyondRocks.material("basalt"), gloss: _art.from_standard(gloss) if _art else gloss,
			painted: _art.from_standard(painted) if _art else painted})
	elif _art:
		_restyle({bark: _art.toon(_art.PALETTE.wood_dark), pinebark: _art.toon(_art.PALETTE.wood_dark),
			leaf: _art.foliage(Color.WHITE, Color(1.12, 1.12, 1.0), {"use_vertex_color": true, "tip_height": 9.0}),
			needle: _art.foliage(Color.WHITE, Color(1.12, 1.12, 1.0), {"use_vertex_color": true, "tip_height": 9.0}),
			shrub: _art.foliage(Color.WHITE, Color(1.12, 1.12, 1.0), {"use_vertex_color": true, "tip_height": 9.0}),
			deadwood: _art.foliage(Color.WHITE, Color(1.12, 1.12, 1.0), {"use_vertex_color": true, "tip_height": 9.0}),
			logwood: _art.from_standard(logwood),
			stone: _art.from_standard(stone), columns: _art.from_standard(columns), gloss: _art.from_standard(gloss),
			painted: _art.from_standard(painted)})


## The pieces only the far north has.
func _make_north_meshes() -> void:
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	var rock: Material = BeyondRocks.material("boulder") if NatureMats.available() else plain
	var salt: Material = BeyondRocks.material("salt") if NatureMats.available() else plain
	# made beside the game: one family of fungi alone held a frame for 28 ms
	var glows: Array = range(3).map(func(k: int) -> Material: return GreatFungus.material(GreatFungus.GLOWS[k]))
	var fungi := []
	for k in 6:
		await Pace.on_worker(func() -> void: fungi.append(GreatFungus.family(301 + k, glows[k % 3])), "scatter: fungi")
	_meshes[Kind.FUNGUS] = fungi
	var chimneys := []
	for k in 5:
		await Pace.on_worker(func() -> void:
			chimneys.append(BeyondNorthShapes.salt_chimney(330 + k, salt))
			chimneys.append(BeyondNorthShapes.salt_plates(360 + k, salt)), "scatter: salt")
	_meshes[Kind.SALT] = chimneys
	var stacks := []
	for k in 5:
		await Pace.on_worker(func() -> void: stacks.append(BeyondNorthShapes.sea_stack(350 + k, rock)), "scatter: sea stacks")
	_meshes[Kind.STACK] = stacks


## A conifer: `radii` are the tier widths from the bottom up. Each tier is a
## slightly ragged cone, turned a little from the one below.
func _conifer(radii: Array, step: float, trunk_h: float, bark: Material, leaf: Material, seed_offset: int) -> ArrayMesh:
	var parts := [[_cyl(0.2, 0.42, trunk_h + 1.0, 7), Vector3(0, (trunk_h + 1.0) * 0.5, 0), bark]]
	var y := trunk_h
	for t in radii.size():
		var r: float = radii[t]
		var h := r * 1.25 + 0.9
		var cone := _lumpy(_cyl(0.0, r, h, 9, 2), 0.14, seed_offset * 10 + t)
		parts.append([cone, Transform3D(Basis(Vector3.UP, t * 0.7), Vector3(0, y + h * 0.5, 0)), leaf])
		y += step
	return _compose(parts)


## Swaps placeholder materials for the shared toon ones on every scatter mesh.
func _restyle(swap: Dictionary) -> void:
	for kind in _meshes:
		for mesh: ArrayMesh in _meshes[kind] + (_frozen_pools if kind == Kind.POOL else []):
			for i in mesh.get_surface_count():
				var m := mesh.surface_get_material(i)
				if swap.has(m):
					mesh.surface_set_material(i, swap[m])


static func _cyl(top: float, bottom: float, height: float, sides: int, rings: int = 1) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = rings
	return m


static func _ellipsoid(radius: float, height: float, sides: int, rings: int) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = sides
	m.rings = rings
	return m


static func _sphere(radius: float, sides: int, rings: int) -> Mesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = sides
	m.rings = rings
	return m


## Faceted, noise-displaced copy of a primitive.
static func _lumpy(mesh: Mesh, amount: float, seed_offset: int) -> Mesh:
	var n := FastNoiseLite.new()
	n.seed = BeyondWorldGen.SEED + seed_offset
	n.frequency = 0.6
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.deindex()
	var arrays := st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var size := mesh.get_aabb().size
	var scale := maxf(size.x, size.z) * 0.5
	for i in verts.size():
		var v := verts[i]
		var d := n.get_noise_3dv(v / maxf(scale, 0.01) * 1.5)
		var radial := Vector3(v.x, 0.0, v.z)
		if mesh is SphereMesh:
			radial = v
		verts[i] = v + radial.normalized() * d * amount * scale if radial.length() > 0.001 else v
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st2 := SurfaceTool.new()
	st2.create_from_arrays(arrays)
	st2.generate_normals()
	return st2.commit()


## Joins [mesh, Vector3 offset or Transform3D, material] parts into one
## mesh with one surface per material.
static func _compose(parts: Array) -> ArrayMesh:
	var by_mat := {}
	for part in parts:
		var mat: Material = part[2]
		if not by_mat.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[mat] = st
		var xf: Transform3D = part[1] if part[1] is Transform3D else Transform3D(Basis.IDENTITY, part[1])
		(by_mat[mat] as SurfaceTool).append_from(part[0], 0, xf)
	var out := ArrayMesh.new()
	for mat in by_mat:
		var st: SurfaceTool = by_mat[mat]
		out = st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out
