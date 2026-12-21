class_name BeyondTerrain
extends Node3D
## Draws and collides the land beyond.
##
## Collision is one big HeightMapShape3D (cheap in Jolt). The visible ground
## is a grid of 128 m chunks; each chunk is rebuilt at a finer or coarser
## level of detail depending on how far it is from the viewer. Chunks have
## "skirts" hanging below their edges so neighbouring LODs never show gaps.

const CHUNK_CELLS := 32                       # samples per chunk side
const CHUNKS := (BeyondWorldGen.SIZE - 1) / CHUNK_CELLS   # 32 per side
const CHUNK_SIZE := CHUNK_CELLS * BeyondWorldGen.SPACING  # 128 m
## Sample step for each LOD and the distance (m) it is used up to.
## Nothing coarser than step 4: at 4K the 32 m triangles of step 8 showed as
## flat facets on far ridges, and the whole land at step 4 is only 130k triangles.
const LOD_STEPS := [1, 2, 4]
const LOD_RANGES := [450.0, 1200.0, INF]
const BUILD_BUDGET_MSEC := 6
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

@export var material: Material

var gen: BeyondWorldGen
var viewer: Node3D

var _chunks: Array[MeshInstance3D] = []
var _lods := PackedInt32Array()
var _queue: Array = []        # [chunk index, lod], nearest first
var _recheck := 0.0


func setup(world: BeyondWorldGen) -> void:
	gen = world
	# biome map for the textured terrain shader: pure data, so on a worker
	await Pace.on_worker(BeyondTerrainTex.bake.bind(gen), "terrain: biome map")
	BeyondTerrainTex.apply_to(material)
	await Pace.rest("terrain: biome map")
	BeyondTerrainTex.apply_land_normal(material, gen)
	await Pace.rest("terrain: land normal")
	await _build_collision()
	await Pace.rest("terrain: collision")
	_chunks.resize(CHUNKS * CHUNKS)
	_lods.resize(CHUNKS * CHUNKS)
	for i in CHUNKS * CHUNKS:
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [i % CHUNKS, i / CHUNKS]
		mi.material_override = material
		add_child(mi)
		_chunks[i] = mi
		_lods[i] = -1
		_build(i, LOD_STEPS.size() - 1)
		await Pace.rest("terrain: far chunk")


## Rebuilds every chunk near `pos` right away (use after teleporting).
func refresh_now(pos: Vector3) -> void:
	_plan(pos)
	var jobs := _queue.duplicate()
	_queue.clear()
	for job in jobs:
		_build(job[0], job[1])
		await Pace.rest("terrain: near chunk")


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


func _plan(pos: Vector3) -> void:
	_queue.clear()
	for i in CHUNKS * CHUNKS:
		var centre := _chunk_origin(i) + Vector2(CHUNK_SIZE, CHUNK_SIZE) * 0.5
		var d := maxf(0.0, Vector2(pos.x, pos.z).distance_to(centre) - CHUNK_SIZE * 0.5)
		var lod := 0
		while d > LOD_RANGES[lod]:
			lod += 1
		if lod != _lods[i]:
			_queue.append([i, lod, d])
	_queue.sort_custom(func(a, b): return a[2] < b[2])


func _chunk_origin(i: int) -> Vector2:
	return Vector2(i % CHUNKS, i / CHUNKS) * CHUNK_SIZE - Vector2(BeyondWorldGen.HALF, BeyondWorldGen.HALF)


func _build_collision() -> void:
	# Four squares of 2^n + 1 (what Jolt keeps as a height field), one a slice.
	const HALF_N := (BeyondWorldGen.SIZE - 1) / 2
	var inv := 1.0 / BeyondWorldGen.SPACING
	var world := gen
	var out: Array = []   # packed arrays are copied into lambdas, so hand it back in here
	await Pace.on_worker(func() -> void:
		for q in 4:
			var data := PackedFloat32Array()
			for z in HALF_N + 1:
				var from := (z + (q / 2) * HALF_N) * BeyondWorldGen.SIZE + (q % 2) * HALF_N
				data.append_array(world.heights.slice(from, from + HALF_N + 1))
			for i in data.size():
				data[i] *= inv
			out.append(data), "terrain: collision heights")
	var body := StaticBody3D.new()
	body.name = "Ground"
	add_child(body)
	for q in 4:
		var shape := HeightMapShape3D.new()
		shape.map_width = HALF_N + 1
		shape.map_depth = HALF_N + 1
		shape.map_data = out[q]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.scale = Vector3.ONE * BeyondWorldGen.SPACING
		cs.position = Vector3(q % 2 - 0.5, 0, q / 2 - 0.5) * HALF_N * BeyondWorldGen.SPACING
		body.add_child(cs)
		await Pace.rest("terrain: collision")


func _build(i: int, lod: int) -> void:
	_lods[i] = lod
	_chunks[i].mesh = build_chunk_mesh(i % CHUNKS, i / CHUNKS, LOD_STEPS[lod])


## Mesh for chunk (cx, cz) sampling every `step` grid points.
func build_chunk_mesh(cx: int, cz: int, step: int) -> ArrayMesh:
	var n := CHUNK_CELLS / step + 1
	var size := BeyondWorldGen.SIZE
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
			var u := h[mini(zi + step, size - 1) * size + xi]
			var nrm := Vector3(l - r, 2.0 * sp * step, d - u).normalized()
			var g := Color8(gen.ground[s * 3], gen.ground[s * 3 + 1], gen.ground[s * 3 + 2])
			var rk := Color8(gen.rock[s * 3], gen.rock[s * 3 + 1], gen.rock[s * 3 + 2])
			var c := rk.lerp(g, smoothstep(0.66, 0.82, nrm.y))
			verts[k] = Vector3(xi * sp - BeyondWorldGen.HALF, y, zi * sp - BeyondWorldGen.HALF)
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
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
