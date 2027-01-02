class_name BeyondTerrain
extends Node3D
## Draws and collides the land beyond.
##
## Collision is a row of HeightMapShape3D (cheap in Jolt). The visible ground is
## a grid of 128 m chunks; each chunk is rebuilt at a finer or coarser level of
## detail depending on how far it is from the viewer. Chunks have "skirts"
## hanging below their edges so neighbouring LODs never show gaps.
##
## Chunks come in blocks of BLOCK x BLOCK. A block wholly in the coarsest LOD is
## drawn as one mesh, so the far land costs few draws and its chunks are only
## made when somebody comes near.
##
## setup() makes the old land (the south half). The north half, past the
## Hushback Mountains, follows with build_north() once the player is walking.

const CHUNK_CELLS := 32                       # samples per chunk side
const CHUNKS := (BeyondWorldGen.SIZE - 1) / CHUNK_CELLS   # 32 from west to east
const CHUNK_ROWS := (BeyondWorldGen.ROWS - 1) / CHUNK_CELLS   # 64 from north to south
const CHUNK_SIZE := CHUNK_CELLS * BeyondWorldGen.SPACING  # 128 m
const BLOCK := 4                              # chunks per block side
const BLOCKS := CHUNKS / BLOCK
const BLOCK_ROWS := CHUNK_ROWS / BLOCK
const NORTH_BLOCK_ROWS := BLOCK_ROWS / 2      # block rows of the new land
## Sample step for each LOD and the distance (m) it is used up to.
## Nothing coarser than step 4: at 4K the 32 m triangles of step 8 showed as
## flat facets on far ridges, and the whole land at step 4 is only 260k triangles.
const LOD_STEPS := [1, 2, 4]
const LOD_RANGES := [450.0, 1200.0, INF]
const BUILD_BUDGET_MSEC := 6
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

@export var material: Material

var gen: BeyondWorldGen
var viewer: Node3D

var _chunks: Array[MeshInstance3D] = []   # null until somebody is near
var _lods := PackedInt32Array()           # -1: not made
var _blocks: Array[MeshInstance3D] = []
var _split := PackedByteArray()           # 1: a block shown as its chunks
var _queue: Array = []        # [chunk index, lod], nearest first
var _recheck := 0.0
var _body: StaticBody3D
var north_ready := false
var solid := false            # ground to stand on everywhere, north included


func setup(world: BeyondWorldGen) -> void:
	gen = world
	# biome map for the textured terrain shader: pure data, so on a worker
	await Pace.on_worker(BeyondTerrainTex.bake.bind(gen), "terrain: biome map")
	BeyondTerrainTex.apply_to(material)
	await Pace.rest("terrain: biome map")
	await BeyondTerrainTex.apply_land_normal(material, gen)
	await Pace.rest("terrain: land normal")
	_body = StaticBody3D.new()
	_body.name = "Ground"
	add_child(_body)
	_chunks.resize(CHUNKS * CHUNK_ROWS)
	_lods.resize(CHUNKS * CHUNK_ROWS)
	_lods.fill(-1)
	_blocks.resize(BLOCKS * BLOCK_ROWS)
	_split.resize(BLOCKS * BLOCK_ROWS)
	await _build_collision(false)
	_make_north_solid()
	await _build_half(false)


## Its picture may follow while you play, but not its ground: whoever got there
## first fell through for ever. Goes up beside the rest of the loading, and the
## curtain waits for `solid`.
func _make_north_solid() -> void:
	await _build_collision(true)
	solid = true


## The land north of the mountains, in slices beside the game.
func build_north() -> void:
	if not north_ready:
		await _build_half(true)
		north_ready = true


func _build_half(north: bool) -> void:
	var first := 0 if north else NORTH_BLOCK_ROWS * BLOCKS
	var count := (NORTH_BLOCK_ROWS if north else BLOCK_ROWS - NORTH_BLOCK_ROWS) * BLOCKS
	# The meshes' arrays are worked out on all cores, a mesh a slice is made here.
	var made: Array = []
	made.resize(count)
	await Pace.on_worker(func() -> void:
		var lock := Mutex.new()   # one array filled from many threads
		var job := func(k: int) -> void:
			var i := first + k
			var arrays := chunk_arrays(i % BLOCKS * BLOCK, i / BLOCKS * BLOCK, LOD_STEPS[-1], CHUNK_CELLS * BLOCK)
			lock.lock()
			made[k] = arrays
			lock.unlock()
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(Pace.primed(job, count, "terrain blocks"), count, Pace.crew(), true, "terrain blocks")),
		"terrain: far land")
	for k in count:
		if not is_inside_tree():
			return
		var i := first + k
		var mi := _instance("Block_%d_%d" % [i % BLOCKS, i / BLOCKS])
		mi.mesh = _mesh(made[k])
		_blocks[i] = mi
		await Pace.rest("terrain: far block")


func _instance(title: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.material_override = material
	add_child(mi)
	return mi


## Rebuilds every chunk near `pos` right away (use after teleporting).
func refresh_now(pos: Vector3) -> void:
	_plan(pos)
	var jobs := _queue.duplicate()
	_queue.clear()
	for job in jobs:
		_build(job[0], job[1])
		await Pace.rest("terrain: near chunk")
	_plan(pos)   # shows the chunks of every block that is now whole


func _process(delta: float) -> void:
	if gen == null or viewer == null:
		return
	_recheck -= delta
	if _recheck <= 0.0:
		_recheck = 0.25
		_plan(viewer.global_position)
	var start := Time.get_ticks_msec()
	while not _queue.is_empty() and Time.get_ticks_msec() - start < BUILD_BUDGET_MSEC:
		var job: Array = _queue.pop_front()
		_build(job[0], job[1])


## Queues the chunks that need another level of detail, nearest first, and
## swaps blocks for their chunks (once those are all there) and back.
func _plan(pos: Vector3) -> void:
	_queue.clear()
	var here := Vector2(pos.x, pos.z)
	for b in _blocks.size():
		if _blocks[b] == null:
			continue
		var bc := Vector2i(b % BLOCKS, b / BLOCKS) * BLOCK
		var middle := _origin(bc.x, bc.y) + Vector2.ONE * CHUNK_SIZE * BLOCK * 0.5
		var near := here.distance_to(middle) - CHUNK_SIZE * (BLOCK * 0.7072)
		if near > LOD_RANGES[1]:
			if _split[b]:
				_show_split(b, false)
			continue
		var whole := true
		for cz in BLOCK:
			for cx in BLOCK:
				var i := (bc.y + cz) * CHUNKS + bc.x + cx
				var centre := _origin(bc.x + cx, bc.y + cz) + Vector2(CHUNK_SIZE, CHUNK_SIZE) * 0.5
				var d := maxf(0.0, here.distance_to(centre) - CHUNK_SIZE * 0.5)
				var lod := 0
				while d > LOD_RANGES[lod]:
					lod += 1
				if lod != _lods[i]:
					_queue.append([i, lod, d])
				whole = whole and _lods[i] >= 0
		if whole and not _split[b]:
			_show_split(b, true)
	_queue.sort_custom(func(a, b): return a[2] < b[2])


func _show_split(b: int, on: bool) -> void:
	_split[b] = 1 if on else 0
	_blocks[b].visible = not on
	for cz in BLOCK:
		for cx in BLOCK:
			var i := (b / BLOCKS * BLOCK + cz) * CHUNKS + b % BLOCKS * BLOCK + cx
			_chunks[i].visible = on


## North-west corner of a chunk.
func _origin(cx: int, cz: int) -> Vector2:
	return Vector2(cx, cz) * CHUNK_SIZE - Vector2(BeyondWorldGen.HALF, BeyondWorldGen.NORTH)


func _build_collision(north: bool) -> void:
	# Four squares of 2^n + 1 (what Jolt keeps as a height field), one a slice.
	const HALF_N := (BeyondWorldGen.SIZE - 1) / 2
	var inv := 1.0 / BeyondWorldGen.SPACING
	var world := gen
	var top := 0 if north else 2
	var out: Array = []   # packed arrays are copied into lambdas, so hand it back in here
	await Pace.on_worker(func() -> void:
		for q in 4:
			var data := PackedFloat32Array()
			for z in HALF_N + 1:
				var from := (z + (top + q / 2) * HALF_N) * BeyondWorldGen.SIZE + (q % 2) * HALF_N
				data.append_array(world.heights.slice(from, from + HALF_N + 1))
			for i in data.size():
				data[i] *= inv
			out.append(data), "terrain: collision heights")
	for q in 4:
		if not is_inside_tree():
			return
		var shape := HeightMapShape3D.new()
		shape.map_width = HALF_N + 1
		shape.map_depth = HALF_N + 1
		shape.map_data = out[q]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.scale = Vector3.ONE * BeyondWorldGen.SPACING
		cs.position = Vector3((q % 2 - 0.5) * HALF_N, 0, (top + q / 2 + 0.5) * HALF_N) * BeyondWorldGen.SPACING \
				- Vector3(0, 0, BeyondWorldGen.NORTH)
		_body.add_child(cs)
		await Pace.rest("terrain: collision")


func _build(i: int, lod: int) -> void:
	_lods[i] = lod
	if _chunks[i] == null:
		_chunks[i] = _instance("Chunk_%d_%d" % [i % CHUNKS, i / CHUNKS])
		_chunks[i].visible = false   # until its whole block is there (_plan)
	_chunks[i].mesh = build_chunk_mesh(i % CHUNKS, i / CHUNKS, LOD_STEPS[lod])


## Mesh for chunk (cx, cz) sampling every `step` grid points.
func build_chunk_mesh(cx: int, cz: int, step: int) -> ArrayMesh:
	return _mesh(chunk_arrays(cx, cz, step))


static func _mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Its surface arrays: pure data, safe on a worker. `cells`: samples per side
## (a whole block's worth for the far land).
func chunk_arrays(cx: int, cz: int, step: int, cells := CHUNK_CELLS) -> Array:
	var n := cells / step + 1
	var size := BeyondWorldGen.SIZE
	var last := BeyondWorldGen.ROWS - 1
	var sp := BeyondWorldGen.SPACING
	var x0 := cx * CHUNK_CELLS
	var z0 := cz * CHUNK_CELLS
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var count := n * n + 4 * n
	verts.resize(count)
	norms.resize(count)
	cols.resize(count)
	var h := gen.heights
	var k := 0
	for j in n:
		var zi := z0 + j * step
		for i in n:
			var xi := x0 + i * step
			var s := zi * size + xi
			var y := h[s]
			# Normal from neighbours one LOD step apart, clamped at the map edge.
			var l := h[zi * size + maxi(xi - step, 0)]
			var r := h[zi * size + mini(xi + step, size - 1)]
			var d := h[maxi(zi - step, 0) * size + xi]
			var u := h[mini(zi + step, last) * size + xi]
			var nrm := Vector3(l - r, 2.0 * sp * step, d - u).normalized()
			var g := Color8(gen.ground[s * 3], gen.ground[s * 3 + 1], gen.ground[s * 3 + 2])
			var rk := Color8(gen.rock[s * 3], gen.rock[s * 3 + 1], gen.rock[s * 3 + 2])
			var c := rk.lerp(g, smoothstep(0.66, 0.82, nrm.y))
			verts[k] = Vector3(xi * sp - BeyondWorldGen.HALF, y, zi * sp - BeyondWorldGen.NORTH)
			norms[k] = nrm
			c = c.srgb_to_linear()   # shaders expect linear vertex colour
			# Alpha below 0.75 tells terrain_pbr "this is land"; it carries the
			# snow cover, free of the LOD-dependent slope mix above.
			c.a = minf(g.r, minf(g.g, g.b)) * 0.5
			cols[k] = c
			k += 1
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	# Skirts: a copy of each edge, dropped down, stitched to the edge.
	var drop := sp * step * 3.0 + 4.0
	var edges := [
		range(0, n),                                   # north edge, west->east
		range(n - 1, n * n, n),                        # east edge, north->south
		range(n * n - 1, n * n - n - 1, -1),           # south edge, east->west
		range(n * (n - 1), -1, -n),                    # west edge, south->north
	]
	for edge in edges:
		var first := k
		for e in edge:
			verts[k] = verts[e] - Vector3(0, drop, 0)
			norms[k] = norms[e]
			cols[k] = cols[e]
			k += 1
		var m: int = edge.size()
		for t in m - 1:
			var a: int = edge[t]
			var b: int = edge[t + 1]
			var a2 := first + t
			var b2 := first + t + 1
			# Facing outward; double-sided so winding does not matter much.
			idx.append_array([a, a2, b, b, a2, b2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays
