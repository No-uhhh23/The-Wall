class_name BeyondGroundCover
extends Node3D
## Dense, small ground cover around the player in the land beyond: grass
## tufts, wildflowers, ferns, reeds by the water, mushrooms and pebbles.
##
## Too dense to place over the whole 4 km map, so it lives in 24 m cells in
## a ring around the viewer: cells are built as they come into range (a few
## per frame) and dropped when they fall out of it. Placement is seeded by
## the cell, so a cell always looks the same when it comes back. No
## collision: it is all ankle- to knee-high.
##
## Added by beyond.gd once the world is ready: BeyondGroundCover.attach(scene, clearings)

const PlantMesh := preload("res://scripts/plants/plant_mesh.gd")
const TurfMesh := preload("res://scripts/plants/turf_mesh.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const CELL := 24.0
const RADIUS := 84.0          # cells whose centre is within this are shown
const DROP_RADIUS := 108.0    # and are freed beyond this
const STEP := 1.4             # one placement attempt per STEP x STEP metres
const ROWS_PER_FRAME := 6      # of the 17 rows in a cell
const TURF_BLADES := 108
const TURF_FAR_BLADES := 20    # the far mesh has the first of them, as plain triangles
const TURF_NEAR := 42.0        # cells nearer than this get the full mesh

const PEBBLE_NEAR := 26.0      # stones in cells nearer than this get the full sculpt
const REED_STANDS := 5
const VARIANT := 16            # an item key is Item + VARIANT * which sculpt

const MUSHROOMS := 6          # troops of their own; every third is red

const SPROUTS := 6            # crystal shoots pushing up through the Shimmerglass

enum Item { GRASS, GRASS_TALL, FLOWER_Y, FLOWER_W, FLOWER_V, FERN, REEDS, MUSHROOM, GLOWCAP, PEBBLE, SPROUT, WEED }

## What grows for each flower: [Herbs kind, petal colour]. One kind holds a patch, with a few strays from
## the others (_kind_at), so a meadow changes as you walk and never by the square.
const FLOWERS := {
	Item.FLOWER_Y: [["meadow", Color(0.98, 0.76, 0.14)], ["poppy", Color(0.86, 0.15, 0.08)], ["daisy", Color(0.97, 0.80, 0.28)],
		["spire", Color(0.95, 0.80, 0.30)], ["meadow", Color(0.95, 0.52, 0.16)], ["globe", Color(0.96, 0.70, 0.12)]],
	Item.FLOWER_W: [["daisy", Color(0.88, 0.87, 0.80)], ["umbel", Color(0.86, 0.85, 0.75)], ["globe", Color(0.92, 0.60, 0.70)],
		["bells", Color(0.88, 0.90, 0.95)], ["carpet", Color(0.86, 0.86, 0.84)], ["daisy", Color(0.94, 0.76, 0.84)]],
	Item.FLOWER_V: [["bells", Color(0.52, 0.42, 0.90)], ["spire", Color(0.74, 0.34, 0.66)], ["carpet", Color(0.34, 0.46, 0.92)],
		["globe", Color(0.62, 0.30, 0.72)], ["meadow", Color(0.46, 0.52, 0.93)], ["spire", Color(0.40, 0.42, 0.88)]],
}
## Tall grasses, a stand of each: see _tall_grass().
const TALL := ["fescue", "oat", "broad", "foxtail", "rush"]
const TALL_FAR := [Color(1.0, 0.98, 0.72), Color(1.15, 1.02, 0.72), Color(0.8, 0.95, 0.6), Color(1.0, 0.95, 0.66), Color(0.80, 0.93, 0.62)]      # their colours past PEBBLE_NEAR
## Where only some of them grow: nothing lush on dry ground.
const TALL_IN := {BeyondWorldGen.Biome.BADLANDS: [0, 1, 3], BeyondWorldGen.Biome.EVERFALL: [0, 1, 2, 3], BeyondWorldGen.Biome.HIGHLANDS: [0, 1, 2, 3]}
const WEEDS := ["dock", "nettle", "dock", "nettle"]

const B := BeyondWorldGen.Biome
## Per biome: { Item: chance per attempt }
const DENSITY := {
	B.VALE: {Item.GRASS: 0.75, Item.GRASS_TALL: 0.10, Item.FLOWER_Y: 0.085, Item.FLOWER_W: 0.085, Item.FLOWER_V: 0.07, Item.WEED: 0.05, Item.PEBBLE: 0.03},
	B.DEEPWOOD: {Item.GRASS: 0.35, Item.FERN: 0.22, Item.WEED: 0.03, Item.MUSHROOM: 0.025, Item.PEBBLE: 0.015},
	B.FROSTPEAKS: {Item.GRASS: 0.25, Item.PEBBLE: 0.018},
	B.BADLANDS: {Item.GRASS: 0.14, Item.GRASS_TALL: 0.03, Item.PEBBLE: 0.07},
	B.MIREFEN: {Item.GRASS: 0.45, Item.GRASS_TALL: 0.25, Item.FERN: 0.05, Item.MUSHROOM: 0.01},
	B.ASHEN: {Item.GRASS: 0.04, Item.PEBBLE: 0.12},
	B.SHIMMER: {Item.GRASS: 0.6, Item.FLOWER_V: 0.09, Item.FLOWER_W: 0.04, Item.PEBBLE: 0.01, Item.SPROUT: 0.07},
	B.HIGHLANDS: {Item.GRASS: 0.7, Item.GRASS_TALL: 0.08, Item.FLOWER_Y: 0.04, Item.FLOWER_W: 0.03, Item.FLOWER_V: 0.05, Item.WEED: 0.02, Item.PEBBLE: 0.03},
	B.EVERFALL: {Item.GRASS: 0.32, Item.GRASS_TALL: 0.06, Item.FERN: 0.09, Item.MUSHROOM: 0.03, Item.PEBBLE: 0.012},
	B.SALTMIRROR: {Item.PEBBLE: 0.018},
	B.NIGHTFOLD: {Item.GRASS: 0.42, Item.FLOWER_V: 0.05, Item.FLOWER_W: 0.02, Item.GLOWCAP: 0.10, Item.FERN: 0.05, Item.PEBBLE: 0.012},
	B.SHORE: {Item.GRASS: 0.5, Item.GRASS_TALL: 0.24, Item.FLOWER_W: 0.02, Item.PEBBLE: 0.07},
}

const NO_REEDS := [B.ASHEN, B.FROSTPEAKS, B.SALTMIRROR, B.SHORE]

var scene: Node3D
var gen: BeyondWorldGen
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SIGHTS := preload("res://scripts/beyond/gate_sights.gd")
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")

var clearings: Array = []     # [Vector2 centre, radius, short grass' own radius (optional), landmark that keeps only its own footprint bare (optional)]
var _built := {}              # Vector2i, whole metres -> does something stand there (asked only around landmarks)
var _meshes := {}             # Item -> Mesh
var _cells := {}              # Vector2i -> Node3D
var _recheck := 0.0
var _job := {}                # the cell being built: its key and state
var _refreshing := 0          # refresh_now() still going over several frames
var _turf_far: Mesh
var _far := {}         # item key -> the plain mesh for a distance, shared by kinds that look alike from there
var _dye := {}         # item key -> the colour that shared mesh takes
var _turf_mat: ShaderMaterial
var _turf_rim: ShaderMaterial      # the same turf on the ground round the squares (BeyondRimLand)
var _art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null


static func attach(beyond: Node3D, keep_clear: Array = []) -> BeyondGroundCover:
	var g := BeyondGroundCover.new()
	g.name = "GroundCover"
	g.scene = beyond
	g.gen = beyond.gen
	g.clearings = keep_clear
	beyond.add_child(g)
	return g


func _ready() -> void:
	refresh_now()


## Builds every cell in range right away (use after teleporting).
func refresh_now() -> void:
	if not _job.is_empty():
		_rows(_job, 1000)
		_finish(_job)
		_job = {}
	var want := _wanted(_viewer_pos())
	_drop_far(_viewer_pos())
	_refreshing += 1
	if _meshes.is_empty():
		await _make_meshes()
		if not is_inside_tree():
			return
	for c in want:
		if not _cells.has(c):
			_build_cell(c)
			# a cell a slice while a loading screen is up
			await Pace.rest("ground cover cell")
			if not is_inside_tree():
				break
	_refreshing -= 1


func _process(delta: float) -> void:
	if _refreshing > 0:
		return
	_recheck -= delta
	if _recheck > 0.0:
		return
	_recheck = 0.2
	var pos := _viewer_pos()
	_drop_far(pos)
	if _job.is_empty():
		for c in _wanted(pos):
			if not _cells.has(c):
				_job = _begin(c)
				break
	if _job.is_empty():
		return
	_recheck = 0.0   # more to do: carry on next frame
	if _rows(_job, ROWS_PER_FRAME):
		_finish(_job)
		_job = {}


func _viewer_pos() -> Vector3:
	var p = scene.get("player")
	if p is Node3D and is_instance_valid(p):
		return p.global_position
	return Vector3.ZERO


## Cells in range, nearest first.
func _wanted(pos: Vector3) -> Array:
	var here := Vector2(pos.x, pos.z)
	var r := int(ceil(RADIUS / CELL))
	var c0 := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	var out := []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dz)
			var centre := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
			var d := centre.distance_to(here)
			if d <= RADIUS:
				out.append([c, d])
	out.sort_custom(func(a, b): return a[1] < b[1])
	return out.map(func(e): return e[0])


func _drop_far(pos: Vector3) -> void:
	var here := Vector2(pos.x, pos.z)
	for c in _cells.keys():
		var centre := (Vector2(c) + Vector2(0.5, 0.5)) * CELL
		if centre.distance_to(here) > DROP_RADIUS:
			_cells[c].queue_free()
			_cells.erase(c)


func _build_cell(c: Vector2i) -> void:
	var job := _begin(c)
	_rows(job, 1000)
	_finish(job)


## A cell takes about 7 ms, so it is built a few rows at a time.
func _begin(c: Vector2i) -> Dictionary:
	if _meshes.is_empty():
		_make_meshes()
	var root := Node3D.new()
	root.name = "GC_%d_%d" % [c.x, c.y]
	add_child(root)
	_cells[c] = root
	var origin := Vector2(c) * CELL
	var steps := int(CELL / STEP)
	var outside := not gen.on_land(origin.x + CELL * 0.5, origin.y + CELL * 0.5, 8.0 - CELL)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, BeyondWorldGen.SEED))
	# Only the clearings that reach into this cell.
	var near: Array = clearings.filter(func(cl: Array) -> bool: return (cl[0] as Vector2).distance_to(origin + Vector2(CELL, CELL) * 0.5) < cl[1] + CELL)
	return {"near": near, "root": root, "origin": origin, "rng": rng, "row": steps if outside else 0, "items": {}}


## Places the next rows; true when the cell is complete.
func _rows(job: Dictionary, count: int) -> bool:
	var origin: Vector2 = job.origin
	var rng: RandomNumberGenerator = job.rng
	var items: Dictionary = job.items   # Item -> Array of [Transform3D, Color]
	var steps := int(CELL / STEP)
	var from: int = job.row
	job.row = mini(from + count, steps)
	for j in range(from, job.row):
		for i in steps:
			var x := origin.x + (i + rng.randf()) * STEP
			var z := origin.y + (j + rng.randf()) * STEP
			var roll := rng.randf()
			if not gen.on_land(x, z, 8.0):
				continue
			if Unfallen.paved(x, z) and roll > 0.12:
				continue   # a few tufts between the old stones, no meadow on them
			var b := gen.biome_at(x, z)
			var table: Dictionary = DENSITY[b]
			var y := gen.height_at(x, z)
			# Reeds crowd every shore, whatever the biome (not on snow or ash).
			var shore := y > -0.9 and y < (1.4 if z > -BeyondWorldGen.HALF else 0.5) and not b in NO_REEDS
			var acc := 0.0
			var pick := -1
			var reeds := 0.35
			if shore and not BeyondWorldGen.inside(x, z):      # the lakes: in clumps, in the quiet bays between the rocks
				reeds = 0.6 * smoothstep(0.02, 0.22, gen._n_detail.get_noise_2d(x * 1.3 + 250.0, z * 1.3)) * (1.0 - 0.85 * BeyondRim.rocky_at(gen, x, z))
			if shore and roll < reeds:
				pick = Item.REEDS
			else:
				for item in table:
					acc += table[item] * (1.0 if item == Item.GRASS else _drift(item, x, z))
					if roll < acc:
						pick = item
						break
			# Turf is a carpet under everything else, not one choice among many.
			if pick != Item.REEDS and rng.randf() < float(table.get(Item.GRASS, 0.0)) * 1.35:
				_place(Item.GRASS, b, x, y, z, rng, items, job.near)
			if pick >= 0 and pick != Item.GRASS:
				_place(pick, b, x, y, z, rng, items, job.near)
				_company(pick, b, x, z, rng, items, job.near)
	return job.row >= steps


## Seedlings stand by the plant they came from, chips by the stone they broke off.
func _company(item: int, b: int, x: float, z: float, rng: RandomNumberGenerator, items: Dictionary, near: Array) -> void:
	var n := 0
	var reach := 0.7
	if item in FLOWERS:
		n = rng.randi_range(0, 4)
	elif item == Item.GRASS_TALL:
		n = rng.randi_range(0, 2)
	elif item == Item.PEBBLE:
		n = int(6.0 * pow(rng.randf(), 1.6))
		reach = 0.9
	for k in n:
		var a := rng.randf() * TAU
		var d := reach * (0.35 + rng.randf())
		var px := x + cos(a) * d
		var pz := z + sin(a) * d
		_place(item, b, px, gen.height_at(px, pz), pz, rng, items, near, rng.randf_range(0.35, 0.8))


## Does a wall, floor or stone of a landmark cover this square metre? Asked of
## the solid shapes, once a square, as the cells near you are planted.
func _is_built(place: Node3D, p: Vector2, y: float) -> bool:
	var key := Vector2i(p.floor())
	if _built.has(key):
		return _built[key]
	var hit := false
	for b: Array in place.get_meta("bare", []):   # what has no solid shape of its own: [local x and z, radius]
		var at: Vector3 = place.global_transform * Vector3(b[0].x, 0, b[0].y)
		if Vector2(at.x, at.z).distance_to(p) < b[1]:
			hit = true
	if not hit:
		var c := Vector2(key) + Vector2(0.5, 0.5)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(c.x, y + 2.2, c.y), Vector3(c.x, y - 0.4, c.y))
		ray.hit_from_inside = true
		var found := get_world_3d().direct_space_state.intersect_ray(ray)
		hit = not found.is_empty() and found.collider != null and place.is_ancestor_of(found.collider)
	_built[key] = hit
	return hit


## Flowers, ferns and pebbles keep company: 0 on bare stretches, about 3 in
## the thick of a patch, 1 on average. Every kind has its own patches.
static var _drifts: FastNoiseLite

static func _drift(item: int, x: float, z: float) -> float:
	if _drifts == null:
		_drifts = FastNoiseLite.new()
		_drifts.seed = BeyondWorldGen.SEED
		_drifts.frequency = 0.075
		_drifts.fractal_octaves = 2
	var n := _drifts.get_noise_2d(x + item * 911.0, z - item * 577.0)
	if item == Item.GRASS_TALL or item in FLOWERS:
		return smoothstep(-0.04, 0.24, n) * 4.4      # drifts you can see from afar, and open lawn between them
	return smoothstep(-0.12, 0.42, n) * 3.0


## Which of `count` kinds holds the ground here: ragged patches some 15 m wide.
static var _patches: FastNoiseLite

static func _kind_at(item: int, x: float, z: float, count: int) -> int:
	if _patches == null:
		_patches = FastNoiseLite.new()
		_patches.seed = BeyondWorldGen.SEED + 9
		_patches.noise_type = FastNoiseLite.TYPE_CELLULAR
		_patches.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		_patches.frequency = 0.065
		_patches.fractal_type = FastNoiseLite.FRACTAL_NONE
		_patches.domain_warp_enabled = true
		_patches.domain_warp_amplitude = 9.0
		_patches.domain_warp_frequency = 0.09
	return posmod(int((_patches.get_noise_2d(x + item * 313.0, z + item * 701.0) + 1.0) * 5000.0), count)


## Every kind in a square is a draw of its own: the two most common of each sort stay, and the odd ones
## out become the commonest.
static func _few_kinds(items: Dictionary) -> Dictionary:
	var sorts := {}
	for key: int in items:
		sorts.get_or_add(key % VARIANT, []).append(key)
	for keys: Array in sorts.values():
		keys.sort_custom(func(a: int, b: int) -> bool: return items[a].size() > items[b].size() or (items[a].size() == items[b].size() and a < b))
		for k in range(1, keys.size()):
			if k > 1 or items[keys[k]].size() < 4:
				items[keys[0]].append_array(items[keys[k]])
				items.erase(keys[k])
	return items


func _finish(job: Dictionary) -> void:
	if not is_instance_valid(job.root):
		return   # walked away from it meanwhile
	var root: Node3D = job.root
	var items: Dictionary = _few_kinds(job.items)
	var afar := {}      # plain mesh -> what it stands in for: from a distance the kinds of a square share theirs
	for item in items:
		var list: Array = items[item]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[item]
		mm.instance_count = list.size()
		for n in list.size():
			mm.set_instance_transform(n, list[n][0])
			var col: Color = list[n][1]
			mm.set_instance_color(n, col.srgb_to_linear() if _art else col)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Fade out before the ring edge so cells never pop in.
		mmi.visibility_range_end = RADIUS - 6.0
		mmi.visibility_range_end_margin = 14.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(mmi)
		if _far.has(item):
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mmi.visibility_range_end = PEBBLE_NEAR
			mmi.visibility_range_end_margin = 0.0
			if not afar.has(_far[item]):
				afar[_far[item]] = []
			var dye: Color = _dye.get(item, Color.WHITE)
			var petals: bool = FLOWERS.has(item % VARIANT)      # their stems stay green (plant_card_body)
			for e: Array in list:
				afar[_far[item]].append([e[0], e[1], dye] if petals else [e[0], e[1] * dye])
		if item == Item.GRASS and _turf_far:
			var round_it := _rim_turf_for(job.origin)
			mmi.material_override = round_it
			# The turf shader thins and sinks it, so no fades here.
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mmi.visibility_range_end = TURF_NEAR
			mmi.visibility_range_end_margin = 0.0
			var fm := MultiMesh.new()
			fm.transform_format = MultiMesh.TRANSFORM_3D
			fm.use_colors = true
			fm.mesh = _turf_far
			fm.instance_count = mm.instance_count
			for n in list.size():
				fm.set_instance_transform(n, list[n][0])
				fm.set_instance_color(n, (list[n][1] as Color).srgb_to_linear())
			var far := MultiMeshInstance3D.new()
			far.multimesh = fm
			far.material_override = round_it
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far.visibility_range_begin = TURF_NEAR
			root.add_child(far)
	for mesh: Mesh in afar:
		var few := MultiMesh.new()
		few.transform_format = MultiMesh.TRANSFORM_3D
		few.use_colors = true
		few.use_custom_data = afar[mesh][0].size() > 2
		few.mesh = mesh
		few.instance_count = afar[mesh].size()
		for n in few.instance_count:
			few.set_instance_transform(n, afar[mesh][n][0])
			few.set_instance_color(n, (afar[mesh][n][1] as Color).srgb_to_linear())
			if few.use_custom_data:
				few.set_instance_custom_data(n, (afar[mesh][n][2] as Color).srgb_to_linear())
		var away := MultiMeshInstance3D.new()
		away.multimesh = few
		away.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		away.visibility_range_begin = PEBBLE_NEAR
		away.visibility_range_end = RADIUS - 6.0
		root.add_child(away)


func _place(item: int, b: int, x: float, y: float, z: float, rng: RandomNumberGenerator, items: Dictionary, near: Array, share := 1.0) -> void:
	var p := Vector2(x, z)
	for cl in near:
		if cl.size() > 3:
			if p.distance_to(cl[0]) < cl[1] and (_is_built(cl[3], p, y) or (item == Item.GRASS and TRAILS.near_trail(x, z, 0.8 + rng.randf() * 0.6))):
				return   # the paths people wore here show their earth
			continue
		# Short turf grows right up to the gate you arrive by.
		if p.distance_to(cl[0]) < (cl[2] if item != Item.PEBBLE and cl.size() > 2 else cl[1] * 0.85):
			return
	if item != Item.PEBBLE and item != Item.GRASS and TRAILS.near_trail(x, z, 1.2 + rng.randf() * 0.7):
		return   # worn bare; the edge stays ragged
	if item != Item.PEBBLE and rng.randf() < SIGHTS.spoils(x, z):
		return   # burned by what sits there
	if item != Item.REEDS and y < 0.4:
		return
	if b == B.SHORE and item != Item.PEBBLE and rng.randf() > smoothstep(5.5, 10.0, y):
		return   # the black beaches are bare
	var nrm := gen.normal_at(x, z)
	if nrm.y < (0.6 if item == Item.PEBBLE else 0.8):
		return
	var g := _ground_color(x, z)
	# Snow cover: nothing grows, only stones poke through.
	if g.v > 0.85 and g.s < 0.12 and item != Item.PEBBLE:
		return
	var s := 1.0
	var col := Color.WHITE
	# Plants lean with the slope a little, then stand mostly upright.
	var up := Vector3.UP.lerp(nrm, 0.35).normalized()
	var basis := _basis_up(up) * Basis(Vector3.UP, rng.randf() * TAU)
	if item == Item.GRASS:
		basis = _basis_up(nrm) * Basis(Vector3.UP, rng.randf() * TAU)   # a patch lies flat on its slope
	match item:
		Item.GRASS, Item.GRASS_TALL:
			s = rng.randf_range(0.75, 1.35)
			# Match the ground, a touch brighter and greener so tufts read.
			col = g.lightened(0.12).lerp(Color(0.44, 0.56, 0.28), 0.15)
			col = col.lerp(col * Color(1.0, 1.05, 0.8), rng.randf())
			if b == B.VALE:      # green right up to the gate, whatever earth lies under it
				col = col.lerp(Color(0.27, 0.46, 0.13), 0.65)
			if b == B.SHIMMER:
				col = Color(0.60, 0.58, 0.62).lerp(Color(0.77, 0.71, 0.75), rng.randf())   # silver sage, gone to seed
			elif b == B.BADLANDS or b == B.ASHEN:
				col = g.lerp(Color(0.62, 0.55, 0.36), 0.5)   # dry, straw-coloured
			elif b == B.EVERFALL:
				col = g.lerp(Color(0.60, 0.50, 0.28), 0.5)   # gone gold
			elif b == B.NIGHTFOLD:
				col = g.lerp(Color(0.13, 0.26, 0.3), 0.6)
			elif b == B.SHORE:
				col = g.lerp(Color(0.5, 0.52, 0.4), 0.5)   # grey, salt-bitten
			if item == Item.GRASS_TALL:
				s = rng.randf_range(0.7, 1.6)
				col = col.lightened(0.3) * rng.randf_range(0.82, 1.12)
				if b == B.BADLANDS:
					col *= Color(1.12, 0.90, 0.92)      # nothing green left in it
		Item.FLOWER_Y, Item.FLOWER_W, Item.FLOWER_V:
			s = rng.randf_range(0.8, 1.75)
			col = Color(1, 1, 1).lerp([Color(1.0, 0.82, 0.84), Color(0.84, 0.88, 1.0), Color(0.80, 0.78, 0.74)][rng.randi() % 3], rng.randf())
		Item.WEED:
			s = rng.randf_range(0.6, 1.6)
			col = Color(0.95, 1.0, 0.85).lerp(Color(0.78, 0.68, 0.5), pow(rng.randf(), 2.0))
		Item.FERN:
			s = rng.randf_range(0.7, 1.4)
			col = Color(0.3, 0.42, 0.18).lerp(Color(0.46, 0.46, 0.2), rng.randf())
			if b == B.EVERFALL:
				col = Color(0.50, 0.30, 0.15).lerp(Color(0.56, 0.45, 0.21), rng.randf())   # rusting
			elif b == B.NIGHTFOLD:
				col = Color(0.1, 0.3, 0.32).lerp(Color(0.22, 0.2, 0.4), rng.randf())
		Item.REEDS:
			s = rng.randf_range(0.8, 1.3)
			col = Color(1, 1, 1).lerp(Color(0.9, 0.95, 0.8), rng.randf())
		Item.MUSHROOM, Item.GLOWCAP:
			s = rng.randf_range(0.6, 1.4)
		Item.SPROUT:
			s = 0.35 + 1.1 * pow(rng.randf(), 2.0)
			basis = _basis_up(nrm.lerp(Vector3.UP, 0.5).normalized()) * Basis(Vector3.UP, rng.randf() * TAU)
		Item.PEBBLE:
			# Mostly small, now and then a big one; the shader colours them.
			s = 0.3 + 1.6 * pow(rng.randf(), 2.4)
			var hue := rng.randf()
			col = Color(1.0, 0.90, 0.78).lerp(Color(0.86, 0.95, 1.0), hue) if rng.randf() < 0.8 else Color(1.0, 0.84, 0.74)
			basis = _basis_up(nrm) * Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)))
			basis = basis * Basis.from_scale(Vector3(rng.randf_range(0.7, 1.4), rng.randf_range(0.55, 1.35), rng.randf_range(0.7, 1.4)))
	s *= share
	var xf := Transform3D(basis.scaled(Vector3.ONE * s), Vector3(x, y - (0.0 if item in [Item.GRASS, Item.PEBBLE] else 0.05), z))
	# Two sculpts a cell keep it to a couple of draws; neighbours use others.
	var key := item
	if item == Item.PEBBLE:
		key += VARIANT * BeyondRocks.pebble_for(b, _kind_at(item, x, z, 64), floori(x / CELL) * 7 + floori(z / CELL) * 3 + rng.randi() % 2)
	elif item == Item.SPROUT:
		key += VARIANT * posmod(floori(x / CELL) * 5 + floori(z / CELL) * 7, SPROUTS)
	elif item == Item.REEDS:
		key += VARIANT * posmod(floori(x / CELL) * 3 + floori(z / CELL) * 5 + rng.randi() % 2, REED_STANDS)
	elif item in FLOWERS:
		key += VARIANT * ((_kind_at(item, x, z, FLOWERS[item].size()) + (1 if rng.randf() < 0.1 else 0)) % FLOWERS[item].size())
	elif item == Item.GRASS_TALL:
		var here: Array = TALL_IN.get(b, range(TALL.size()))
		key += VARIANT * int(here[(_kind_at(item, x, z, here.size()) + (1 if rng.randf() < 0.1 else 0)) % here.size()])
	elif item == Item.WEED:
		key += VARIANT * _kind_at(item, x, z, WEEDS.size())
	elif item == Item.MUSHROOM:
		key += VARIANT * posmod(floori(x / CELL) * 5 + floori(z / CELL) * 3, MUSHROOMS)
	if not items.has(key):
		items[key] = []
	items[key].append([xf, col])


func _ground_color(x: float, z: float) -> Color:
	if not BeyondWorldGen.inside(x, z):
		return BeyondRim.colours(gen.rim.biome_at(x, z), gen.height_at(x, z), gen._n_detail.get_noise_2d(x, z))[0]
	var i := _index(x, z) * 3
	return Color8(gen.ground[i], gen.ground[i + 1], gen.ground[i + 2])


func _index(x: float, z: float) -> int:
	return BeyondWorldGen.index_at(x, z)


static func _basis_up(up: Vector3) -> Basis:
	var x := up.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		return Basis.IDENTITY
	x = x.normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)


# --- Meshes -------------------------------------------------------------

func _make_meshes() -> void:
	var plant: Material
	var stone: Material
	if _art:
		plant = _art.foliage(Color.WHITE, Color(1.08, 1.08, 1.0), {"use_vertex_color": true,
			"tip_height": 0.8, "sphere_normals": 0.0, "wind_strength": 0.6, "paint_strength": 0.08})
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.vertex_color_is_srgb = true
		sm.roughness = 0.95
		stone = _art.from_standard(sm)
	else:
		var pm := StandardMaterial3D.new()
		pm.vertex_color_use_as_albedo = true
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.roughness = 1.0
		plant = pm
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.95
		stone = sm
	var rng := RandomNumberGenerator.new()
	rng.seed = BeyondWorldGen.SEED + 501
	_meshes[Item.GRASS] = _grass(rng, 8, 0.28, 0.6, 0.55, plant)
	var land: ShaderMaterial = scene.terrain.material if _art and scene.get("terrain") else null
	for k in TALL.size():
		_meshes[Item.GRASS_TALL + VARIANT * k] = _tall_grass(rng, TALL[k], plant)
	var tuft := _grass(rng, 9, 0.45, 0.95, 0.7, plant, 0.55)
	# Wild flowers with real petals near by, plain stars further off.
	var star: Mesh = _flower(rng, Color.WHITE, Color(0.9, 0.75, 0.5), plant)
	var candle: Mesh = _flower(rng, Color.WHITE, Color.WHITE, plant, true)
	for item: int in FLOWERS:
		for k in FLOWERS[item].size():
			_meshes[item + VARIANT * k] = Herbs.dyed(FLOWERS[item][k][0], k + item, FLOWERS[item][k][1], plant)
		await Pace.rest("ground cover meshes")
	for k in WEEDS.size():
		_meshes[Item.WEED + VARIANT * k] = Herbs.dyed(WEEDS[k], k, Color.WHITE, plant)
	for k in SPROUTS:
		await Pace.rest("ground cover meshes")
		var druse := CrystalCluster.build(8100 + k * 13, 0.55, [0.4, 1.0, 0.8][k % 3])
		druse.surface_set_material(0, CrystalCluster.material(["violet", "teal", "violet", "blue", "rose", "violet"][k]))
		_meshes[Item.SPROUT + VARIANT * k] = druse
	await Pace.rest("ground cover meshes")
	_meshes[Item.FERN] = _fern(rng, plant)
	for k in REED_STANDS:
		_meshes[Item.REEDS + VARIANT * k] = _reeds(k, plant)
		_far[Item.REEDS + VARIANT * k] = _reeds(k, plant, true)
	for k in MUSHROOMS:
		_meshes[Item.MUSHROOM + VARIANT * k] = _mushrooms(rng, plant, k % 3 == 1)
	var lit := ShaderMaterial.new()
	lit.shader = load("res://art/shaders/glowcap.gdshader")
	lit.set_shader_parameter("glow", Color(0.42, 0.60, 0.52))
	lit.set_shader_parameter("skin", Color(0.34, 0.28, 0.23))
	_meshes[Item.GLOWCAP] = _glowcaps(rng, lit)
	if NatureMats.available():
		stone = BeyondRocks.material("pebble")
	for cut in BeyondRocks.Cut.size():
		for k in BeyondRocks.PEBBLES:
			var key: int = Item.PEBBLE + VARIANT * (cut * BeyondRocks.PEBBLES + k)
			_meshes[key] = BeyondRocks.pebble(500 + cut * 10 + k, cut, stone)
			_far[key] = BeyondRocks.pebble(500 + cut * 10, cut, stone, true) if k == 0 else _far[key - VARIANT * k]
		await Pace.rest("ground cover meshes")
	await Pace.rest("ground cover meshes")
	if _art:
		tuft = PlantMesh.ground_from(tuft, false)
		star = PlantMesh.ground_from(star, true, true)
		candle = PlantMesh.ground_from(candle, true, true)
		for k in TALL.size():
			_meshes[Item.GRASS_TALL + VARIANT * k] = PlantMesh.ground_from(_meshes[Item.GRASS_TALL + VARIANT * k], true)
		for k in WEEDS.size():
			_meshes[Item.WEED + VARIANT * k] = PlantMesh.ground_from(_meshes[Item.WEED + VARIANT * k], true)
		if land:
			await Pace.rest("ground cover meshes")
			await _make_turf(land)
			await Pace.rest("ground cover turf")
		else:
			_meshes[Item.GRASS] = PlantMesh.ground_from(_meshes[Item.GRASS], false)
		for k in REED_STANDS:
			_meshes[Item.REEDS + VARIANT * k] = PlantMesh.ground_from(_meshes[Item.REEDS + VARIANT * k], true)
			_far[Item.REEDS + VARIANT * k] = PlantMesh.ground_from(_far[Item.REEDS + VARIANT * k], true)
		for item: int in FLOWERS:
			for k in FLOWERS[item].size():
				var key: int = item + VARIANT * k
				_meshes[key] = PlantMesh.ground_from(_meshes[key], true)
				await Pace.rest("ground cover meshes")
		_meshes[Item.FERN] = PlantMesh.ground_fern()
	for k in TALL.size():
		_far[Item.GRASS_TALL + VARIANT * k] = tuft
		_dye[Item.GRASS_TALL + VARIANT * k] = TALL_FAR[k]
	for k in WEEDS.size():
		_far[Item.WEED + VARIANT * k] = tuft
		_dye[Item.WEED + VARIANT * k] = Color(0.38, 0.5, 0.26)
	for item: int in FLOWERS:
		for k in FLOWERS[item].size():
			_far[item + VARIANT * k] = candle if FLOWERS[item][k][0] == "spire" else star
			_dye[item + VARIANT * k] = FLOWERS[item][k][1]


## Null for a cell of the squares: the turf's own material does.
func _rim_turf_for(origin: Vector2) -> ShaderMaterial:
	if BeyondWorldGen.inside(origin.x, origin.y) and BeyondWorldGen.inside(origin.x + CELL, origin.y + CELL):
		return null
	if _turf_rim == null:
		var land: ShaderMaterial = scene.rim_land.material
		_turf_rim = _turf_mat.duplicate()
		for k in ["biome_a", "biome_b", "biome_c", "world_min", "world_size"]:
			_turf_rim.set_shader_parameter(k, land.get_shader_parameter(k))
		_turf_rim.set_shader_parameter("trail_strength", 0.0)
		_turf_rim.set_shader_parameter("land_height", gen.rim.height_map)
		_turf_rim.set_shader_parameter("land_step", BeyondRim.SPACING)
	return _turf_rim


func _make_turf(land: ShaderMaterial) -> void:
	PlantMesh.ground_mat()   # declares the wind globals
	_turf_mat = ShaderMaterial.new()
	_turf_mat.shader = load("res://art/shaders/turf.gdshader")
	for k in ["albedo_height", "noise_tex", "biome_a", "biome_b", "biome_c", "has_biome_map", "world_min", "world_size", "trail_mask", "trail_strength", "ground_tile"]:
		var v: Variant = land.get_shader_parameter(k)
		if v != null:
			_turf_mat.set_shader_parameter(k, v)
	_turf_mat.set_shader_parameter("flex", 0.2)
	_turf_mat.set_shader_parameter("land_height", ImageTexture.create_from_image(Image.create_from_data(
		BeyondWorldGen.SIZE, BeyondWorldGen.ROWS, false, Image.FORMAT_RF, gen.heights.to_byte_array())))
	await Pace.rest("ground cover land height")
	_turf_mat.set_shader_parameter("land_step", BeyondWorldGen.SPACING)
	_turf_mat.set_shader_parameter("flex_height", 0.3)
	_turf_mat.set_shader_parameter("push_ground", 1.0)
	_turf_mat.set_shader_parameter("far_share", float(TURF_FAR_BLADES) / TURF_BLADES)
	var near := TurfMesh.patch(TURF_BLADES, TURF_BLADES, 1.95, 0.2, 0.46, 2, BeyondWorldGen.SEED)
	near.surface_set_material(0, _turf_mat)
	_meshes[Item.GRASS] = near
	_turf_far = TurfMesh.patch(TURF_FAR_BLADES, TURF_BLADES, 1.95, 0.2, 0.46, 0, BeyondWorldGen.SEED)
	_turf_far.surface_set_material(0, _turf_mat)


## One tapered, slightly curved blade from `base` leaning toward `lean`.
static func _blade(st: SurfaceTool, base: Vector3, lean: Vector3, h: float, w: float, c0: Color, c1: Color) -> void:
	var side := Vector3(-lean.z, 0, lean.x).normalized() * w * 0.5
	if side.length() < 0.001:
		side = Vector3(w * 0.5, 0, 0)
	var mid := base + Vector3(0, h * 0.55, 0) + lean * h * 0.18
	var tip := base + Vector3(0, h, 0) + lean * h * 0.5
	var cm := c0.lerp(c1, 0.55)
	var n := Vector3.UP
	var tris := [
		[base - side, c0], [base + side, c0], [mid + side * 0.6, cm],
		[base - side, c0], [mid + side * 0.6, cm], [mid - side * 0.6, cm],
		[mid - side * 0.6, cm], [mid + side * 0.6, cm], [tip, c1],
	]
	for t in tris:
		st.set_color(t[1])
		st.set_normal(n)
		st.add_vertex(t[0])


static func _grass(rng: RandomNumberGenerator, blades: int, hmin: float, hmax: float, spread: float, mat: Material, thin := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread * 0.5
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.25, 0.7)
		var h := rng.randf_range(hmin, hmax)
		_blade(st, base, lean, h, rng.randf_range(0.06, 0.11) * thin, Color(0.45, 0.5, 0.42), Color(1.0, 1.0, 0.92))
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


## Five grasses that share no outline. Colours are times the ground's own (_place).
static func _tall_grass(rng: RandomNumberGenerator, kind: String, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# blades, height, spread, how far they fall outward, width, foot and tip colour
	var plan: Array = {
		"fescue": [34, Vector2(0.30, 0.62), 0.30, Vector2(0.5, 1.5), 0.020, Color(0.50, 0.56, 0.34), Color(0.98, 0.98, 0.70)],
		"oat": [16, Vector2(0.28, 0.55), 0.34, Vector2(0.4, 1.0), 0.030, Color(0.46, 0.54, 0.30), Color(0.92, 0.94, 0.60)],
		"broad": [20, Vector2(0.24, 0.55), 0.42, Vector2(0.5, 1.4), 0.056, Color(0.28, 0.42, 0.20), Color(0.58, 0.80, 0.42)],
		"foxtail": [18, Vector2(0.25, 0.6), 0.40, Vector2(0.3, 0.9), 0.034, Color(0.44, 0.52, 0.28), Color(0.88, 0.94, 0.58)],
		"rush": [26, Vector2(0.45, 0.95), 0.22, Vector2(0.05, 0.45), 0.017, Color(0.36, 0.46, 0.29), Color(0.64, 0.78, 0.48)],
	}[kind]
	for k: int in plan[0]:
		var a := rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * float(plan[2]) * 0.5
		a += rng.randfn(0.0, 0.5)
		var tip: Color = (plan[6] as Color).lerp(Color(1.12, 0.96, 0.62), pow(rng.randf(), 3.0)) * rng.randf_range(0.85, 1.1)
		_arc(st, base, Vector3(cos(a), 0, sin(a)) * rng.randf_range(plan[3].x, plan[3].y), rng.randf_range(plan[1].x, plan[1].y), float(plan[4]) * rng.randf_range(0.7, 1.2), plan[5], tip)
	var straw := Color(1.18, 1.02, 0.66)
	if kind == "oat":      # long stalks bowed by loose, hanging ears
		for k in 7:
			var a := k * 2.4 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.75, 1.15)
			var lean := d * rng.randf_range(0.25, 0.6)
			_arc(st, d * 0.05, lean, h, 0.011, plan[5], straw)
			for j in 9:
				var t := 0.62 + 0.38 * j / 8.0
				var at := d * 0.05 + _arc_at(lean, h, t, true)
				var b := a + (1.0 if j % 2 else -1.0) * rng.randf_range(0.5, 1.5)
				_blade(st, at + Vector3(cos(b), -2.2, sin(b)) * 0.02, Vector3(cos(b), 0, sin(b)) * -0.7, 0.062, 0.02, straw * 0.8, straw * 1.08)
	elif kind == "foxtail":      # upright stalks with a soft round tail
		for k in 8:
			var a := k * 2.4 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.55, 0.95)
			var lean := d * rng.randf_range(0.05, 0.3)
			var tail := Color(1.02, 0.84, 0.62).lerp(Color(0.86, 0.80, 0.58), rng.randf())
			_arc(st, d * 0.08, lean, h, 0.011, plan[5], straw)
			for j in 3:
				var b := a + j * PI / 3.0
				var s := Vector3(cos(b), 0, sin(b)) * 0.013
				var p0 := d * 0.08 + _arc_at(lean, h, 0.86, true)
				var p1 := d * 0.08 + _arc_at(lean, h, 1.0) + Vector3(0, 0.03, 0)
				var m := p0.lerp(p1, 0.4)
				for v: Array in [[p0, 0.7], [m + s, 1.0], [p1, 1.12], [p0, 0.7], [p1, 1.12], [m - s, 1.0]]:
					st.set_color(tail * float(v[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
	elif kind == "rush":      # a brown tuft on the side of some of them
		for k in 7:
			var a := k * 2.4 + rng.randf()
			var at := Vector3(cos(a) * 0.09, rng.randf_range(0.5, 0.75), sin(a) * 0.09)
			for j in 4:
				_blade(st, at, Vector3(cos(a + j), 0, sin(a + j)) * 0.9, 0.05, 0.016, Color(0.62, 0.42, 0.26), Color(0.9, 0.66, 0.40))
	var out := st.commit()
	out.surface_set_material(0, mat)
	return out


static func _arc_at(lean: Vector3, h: float, t: float, on_blade := false) -> Vector3:
	if on_blade:      # on the three straight pieces the blade is made of
		var k := minf(floorf(t * 3.0), 2.0)
		return _arc_at(lean, h, k / 3.0).lerp(_arc_at(lean, h, (k + 1.0) / 3.0), t * 3.0 - k)
	return Vector3(0, h * (t - 0.22 * lean.length() * t * t * t), 0) + lean * h * t * t * 0.6


## A blade in three pieces that bows over: `lean` is how far and which way.
static func _arc(st: SurfaceTool, base: Vector3, lean: Vector3, h: float, w: float, c0: Color, c1: Color) -> void:
	var side := Vector3(-lean.z, 0, lean.x).normalized() * w * 0.5
	var last := [base - side, base + side, c0]
	for k in range(1, 4):
		var t := k / 3.0
		var p := base + _arc_at(lean, h, t)
		var s: Vector3 = side * float([1.0, 1.0, 0.75, 0.0][k])
		var c := c0.lerp(c1, t)
		var tri := [[last[0], last[2]], [last[1], last[2]], [p + s, c]]
		if k < 3:
			tri.append_array([[last[0], last[2]], [p + s, c], [p - s, c]])
		for v: Array in tri:
			st.set_color(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
		last = [p - s, p + s, c]


## From a distance: four flowers as stars, or (`tall`) two candles.
static func _flower(rng: RandomNumberGenerator, petal: Color, heart: Color, mat: Material, tall := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := Color(0.28, 0.45, 0.2, 0.0)      # alpha: how much it takes the flower's colour
	heart.a = 0.0
	for k in 4:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.25)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.3, 0.5)
		var lean := Vector3(cos(a), 0, sin(a)) * 0.15
		if tall:
			if k < 2:
				h = rng.randf_range(0.6, 0.9)
				_blade(st, base * 0.4, lean, h * 0.5, 0.035, stem.darkened(0.2), stem)
				for turn: float in [0.0, PI * 0.5]:
					_blade(st, base * 0.4 + Vector3(0, h * 0.4, 0), Vector3(cos(a + turn), 0, sin(a + turn)) * 0.04, h * 0.6, 0.1, petal.darkened(0.15), petal)
			continue
		_blade(st, base, lean, h, 0.035, stem.darkened(0.2), stem)
		# Head: a small flat star of petals facing up.
		var top := base + Vector3(0, h, 0) + lean * h * 0.5
		var pr := rng.randf_range(0.07, 0.1)
		for p in 5:
			var a0 := p * TAU / 5.0
			var a1 := a0 + TAU / 10.0
			var a2 := a0 - TAU / 10.0
			for v in [[top + Vector3(0, 0.01, 0), heart], [top + Vector3(cos(a2), 0.02, sin(a2)) * pr * 0.6, petal],
					[top + Vector3(cos(a0), 0.0, sin(a0)) * pr * 1.6 + Vector3(0, 0.02, 0), petal]]:
				st.set_color(v[1]); st.set_normal(Vector3.UP); st.add_vertex(v[0])
			for v in [[top + Vector3(0, 0.01, 0), heart], [top + Vector3(cos(a0), 0.0, sin(a0)) * pr * 1.6 + Vector3(0, 0.02, 0), petal],
					[top + Vector3(cos(a1), 0.02, sin(a1)) * pr * 0.6, petal]]:
				st.set_color(v[1]); st.set_normal(Vector3.UP); st.add_vertex(v[0])
	# A few grass blades around the stems.
	for b in 5:
		var a := rng.randf() * TAU
		_blade(st, Vector3(cos(a), 0, sin(a)) * 0.12, Vector3(cos(a), 0, sin(a)) * 0.4, rng.randf_range(0.2, 0.35), 0.07, stem.darkened(0.25), stem.lightened(0.2))
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


static func _fern(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0 := Color(0.16, 0.3, 0.12)
	var c1 := Color(0.36, 0.58, 0.22)
	for f in 7:
		var a := f * TAU / 7.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var length := rng.randf_range(0.7, 1.0)
		# An arching frond: four segments, widest in the middle.
		var pts := []
		for s in 5:
			var t := s / 4.0
			pts.append(dir * length * t + Vector3(0, sin(t * PI * 0.85) * 0.45 + 0.02, 0))
		for s in 4:
			var t0 := s / 4.0
			var t1 := (s + 1) / 4.0
			var w0 := sin(t0 * PI) * 0.16 + 0.015
			var w1 := sin(t1 * PI) * 0.16 + 0.015
			var a0: Vector3 = pts[s]
			var a1: Vector3 = pts[s + 1]
			var k0 := c0.lerp(c1, t0)
			var k1 := c0.lerp(c1, t1)
			for v in [[a0 - side * w0, k0], [a0 + side * w0, k0], [a1 + side * w1, k1],
					[a0 - side * w0, k0], [a1 + side * w1, k1], [a1 - side * w1, k1]]:
				st.set_color(v[1]); st.set_normal(Vector3.UP); st.add_vertex(v[0])
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


## A stand of reeds: long arching leaves, some snapped over, straight stalks
## with a brown cattail under a dry tip, or a feathery plume. `far` = plain.
static func _reeds(seed_value: int, mat: Material, far := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0 := Color(0.30, 0.36, 0.17)
	for r in (9 if far else 24):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var base := d * 0.48 * sqrt(rng.randf()) - Vector3(0, 0.25, 0)
		var h := rng.randf_range(1.0, 2.1)
		var out := Vector3(cos(a + rng.randfn(0, 0.6)), 0, sin(a + rng.randfn(0, 0.6))) * rng.randf_range(0.1, 0.55)
		var c1 := Color(0.62, 0.66, 0.34).lerp(Color(0.78, 0.68, 0.42), rng.randf())
		if far:
			_blade(st, base, out * 0.6, h, 0.08, c0, c1)
			continue
		var side := Vector3(-out.z, 0, out.x).normalized() * rng.randf_range(0.018, 0.034)
		var bent := rng.randf() < 0.14      # broken by the wind: the end hangs
		var last := []
		for k in 7:
			var t := k / 6.0
			var p := base + Vector3(0, h * (t - 0.22 * t * t * t), 0) + out * h * t * t * 0.7
			if bent and t > 0.6:
				p = base + Vector3(0, h * (0.58 - (t - 0.6) * 0.9), 0) + out * h * (0.25 + (t - 0.6) * 1.1)
			var w := side * (0.55 + 0.9 * sin(minf(t * 1.6, 1.0) * PI * 0.5)) * pow(1.0 - t * 0.98, 0.6)
			var c := c0.lerp(c1, t)
			var n := (Vector3.UP * 0.7 - out.normalized() * 0.5).normalized()
			if not last.is_empty():
				for v: Array in [[last[0], last[2]], [last[1], last[2]], [p + w, c], [last[0], last[2]], [p + w, c], [p - w, c]]:
					st.set_color(v[1])
					st.set_normal(n)
					st.add_vertex(v[0])
			last = [p - w, p + w, c]
	for k in (2 if far else 4):
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.34)
		var h := rng.randf_range(1.45, 2.15)
		var lean := Vector3(rng.randfn(0, 0.09), 0, rng.randfn(0, 0.09))
		var stalk := Color(0.52, 0.54, 0.28)
		var brown := Color(0.36, 0.21, 0.11).lerp(Color(0.46, 0.30, 0.17), rng.randf())
		if far:
			_blade(st, p, lean, h, 0.03, c0, stalk)
			_blade(st, p + lean * h * 0.4 + Vector3(0, h - 0.4, 0), Vector3.ZERO, 0.3, 0.05, brown, brown)
			continue
		var head := h - rng.randf_range(0.34, 0.42)
		_stalk(st, p, lean, [[-0.25, 0.011, c0], [head * 0.6, 0.009, stalk], [head, 0.007, stalk]])
		if (seed_value + k) % 5 == 4:      # gone to plume
			for q in 9:
				var b := q * 2.4
				_blade(st, p + lean * (head + q * 0.02) + Vector3(0, head - 0.05 + q * 0.035, 0), Vector3(cos(b), 0, sin(b)) * 1.3, 0.17, 0.03, Color(0.62, 0.52, 0.38), Color(0.82, 0.74, 0.58))
		else:
			_stalk(st, p, lean, [[head, 0.007, brown], [head + 0.012, 0.021, brown], [head + 0.05, 0.026, brown], [head + 0.17, 0.027, brown.lightened(0.05)], [head + 0.215, 0.02, brown], [head + 0.23, 0.006, brown], [head + 0.34, 0.002, Color(0.7, 0.6, 0.4)]])
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


## Round stem through rings of [height, radius, colour].
static func _stalk(st: SurfaceTool, p: Vector3, lean: Vector3, rings: Array) -> void:
	for k in rings.size() - 1:
		for i in 6:
			var q := []
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var ring: Array = rings[k + e.y]
				var d := Vector3(cos((i + e.x) * TAU / 6.0), 0, sin((i + e.x) * TAU / 6.0))
				q.append([p + lean * float(ring[0]) + Vector3(0, ring[0], 0) + d * float(ring[1]), d, ring[2]])
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[v][2])
				st.set_normal(q[v][1])
				st.add_vertex(q[v][0])


## The Nightfold's little lights: a clump of round-shouldered caps on bent stems.
static func _glowcaps(rng: RandomNumberGenerator, mat: Material) -> ArrayMesh:
	var parts := []
	for k in 5:
		var h := rng.randf_range(0.10, 0.34) * (1.25 if k == 0 else 1.0)
		var r := h * rng.randf_range(0.34, 0.5)
		var lean := Vector2.from_angle(rng.randf() * TAU) * h * 0.22
		var foot := Vector3(rng.randf_range(-0.32, 0.32), 0, rng.randf_range(-0.32, 0.32))
		var c := Color.WHITE
		parts.append([BeyondShapes.lathe([[-0.05, h * 0.07, c, Vector2.ZERO], [h * 0.5, h * 0.045, c, lean * 0.3], [h, h * 0.05, c, lean]],
			5, 40 + k, 0.05, 0, 0.0, false, 0.1, false), foot, mat])
		parts.append([BeyondShapes.lathe([[h * 0.99, r * 0.2, c, lean], [h * 0.9, r * 0.75, c, lean], [h * 0.93, r, c, lean], [h * 1.08, r * 0.86, c, lean], [h * 1.24, r * 0.42, c, lean]],
			8, 50 + k, 0.06, 0, 0.0, false, 0.1), foot, mat])
	return BeyondShapes.compose(parts)


## A troop of mushrooms on one root: bent stalks that swell at the foot, a
## ring under the cap, domed or upturned caps with a rolled rim, gills and a
## few pale warts. `red` = fly agaric colours, else brown wood mushrooms.
static func _mushrooms(rng: RandomNumberGenerator, mat: Material, red := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rng.randi_range(3, 5) if red else rng.randi_range(4, 8)
	for k in n:
		var a := k * 2.4 + rng.randf_range(-0.5, 0.5)
		var root := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.075 * sqrt(float(k)) * rng.randf_range(0.8, 1.3))
		var h := rng.randf_range(0.10, 0.26) * (1.0 - 0.07 * k)
		var cap_r := h * rng.randf_range(0.42, 0.68)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.22) * h
		var flat := rng.randf_range(0.45, 1.0)   # dome height: old caps lie flat
		var hue := (Color(0.56, 0.10, 0.05) if red else Color(0.36, 0.22, 0.12).lerp(Color(0.52, 0.37, 0.2), rng.randf())).darkened(rng.randf() * 0.2)
		var stalk := Color(0.66, 0.60, 0.48).darkened(rng.randf() * 0.2)
		var gills := Color(0.62, 0.55, 0.42) if red else Color(0.42, 0.31, 0.2)
		# [radius, height above the root, colour], up the stalk and over the cap
		var rows := [[h * 0.13, -0.03, stalk.darkened(0.55)], [h * 0.12, h * 0.1, stalk.darkened(0.25)], [h * 0.07, h * 0.5, stalk],
			[h * 0.07, h * 0.72, stalk], [h * 0.13, h * 0.7, stalk.lightened(0.15)], [h * 0.065, h * 0.76, stalk], [h * 0.07, h * 0.92, gills.darkened(0.45)],
			[cap_r * 0.9, h * 0.9, gills], [cap_r, h * 0.92, hue.lightened(0.18)], [cap_r * 0.97, h * 0.92 + cap_r * 0.16 * flat, hue],
			[cap_r * 0.74, h * 0.92 + cap_r * 0.48 * flat, hue], [cap_r * 0.38, h * 0.92 + cap_r * 0.68 * flat, hue.darkened(0.12)], [0.0, h * 0.92 + cap_r * 0.74 * flat, hue.darkened(0.25)]]
		var sides := 11
		var wob := rng.randf() * TAU
		var pts := []
		for r: Array in rows:
			var y: float = r[1]
			var line := []
			for e in sides:
				var b := TAU * e / sides
				var rr: float = float(r[0]) * (1.0 + 0.08 * sin(b * 2.0 + wob) + 0.05 * sin(b * 3.0 - wob))
				var sag := 0.05 * cap_r * sin(b * 2.0 + wob * 1.7) if float(r[0]) > cap_r * 0.7 else 0.0
				line.append(root + lean * pow(clampf(y / h, 0.0, 1.0), 1.6) + Vector3(cos(b) * rr, y + sag, sin(b) * rr))
			pts.append(line)
		for i in rows.size() - 1:
			for e in sides:
				var f := (e + 1) % sides
				for q: Array in [[i, e], [i + 1, e], [i + 1, f], [i, e], [i + 1, f], [i, f]]:
					var p: Vector3 = pts[q[0]][q[1]]
					var below: Vector3 = pts[maxi(int(q[0]) - 1, 0)][q[1]]
					var above: Vector3 = pts[mini(int(q[0]) + 1, rows.size() - 1)][q[1]]
					var b := TAU * float(q[1]) / sides
					var side := Vector3(-sin(b), 0, cos(b))
					var nrm := (above - below).cross(side) * -1.0
					if q[0] == rows.size() - 1:
						nrm = Vector3.UP
					# mottled round the cap, lighter where the skin has worn
					var worn := 0.16 * sin(float(q[1]) * 2.4 + k * 1.7 + float(q[0]) * 0.9) if q[0] >= 9 else 0.0
					st.set_color((rows[q[0]][2] as Color).darkened(maxf(worn, 0.0)).lightened(maxf(-worn, 0.0) * 0.6))
					st.set_normal(nrm.normalized() if nrm.length_squared() > 1e-10 else Vector3.UP)
					st.add_vertex(p)
		if red:
			for w in rng.randi_range(5, 9):
				var b := rng.randf() * TAU
				var t := sqrt(rng.randf()) * 0.85
				var c := root + lean + Vector3(cos(b) * t * cap_r, h * 0.92 + cap_r * 0.74 * flat * sqrt(1.0 - t * t) + 0.002, sin(b) * t * cap_r)
				var s := cap_r * rng.randf_range(0.05, 0.1)
				for e in 5:
					var b0 := TAU * e / 5.0
					var b1 := TAU * (e + 1) / 5.0
					for q: Vector3 in [Vector3(0, 0.7, 0), Vector3(cos(b0), -0.6, sin(b0)), Vector3(cos(b1), -0.6, sin(b1))]:
						st.set_color(Color(0.72, 0.66, 0.54))
						st.set_normal((q + Vector3(0, 0.6, 0)).normalized())
						st.add_vertex(c + q * s)
	st.index()
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m
