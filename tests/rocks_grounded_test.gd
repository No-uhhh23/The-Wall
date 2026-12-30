extends SceneTree
## No planted rock beyond the Wall floats: every piece of every boulder, outcrop, stone stack, hoodoo, basalt stand and
## salt chimney reaches the ground it stands over, and no foot shows its underside. Headless, about a minute:
##   godot --headless --path . --script res://tests/rocks_grounded_test.gd
## Left out: sea stacks (they stand in water), crystals and vents (they have their own feet, BeyondScatter.FEET).

const KINDS := ["BOULDER", "OUTCROP", "SPIRE", "HOODOO", "BASALT", "SALT"]
const SLACK := 0.1       # m, less than the grass hides


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	var scatter: Node3D = load("res://scripts/beyond/beyond_scatter.gd").new()
	root.add_child(scatter)
	var kinds: Dictionary = scatter.Kind
	scatter.gen = gen
	scatter._cluster.seed = BeyondWorldGen.SEED + 78
	scatter._cluster.frequency = 1.0 / 180.0
	await scatter._make_meshes()
	await scatter._make_north_meshes()
	for kind in kinds.size():
		scatter._mesh_counts.append((scatter._meshes[kind] as Array).size() if scatter._meshes.has(kind) else 1)
	scatter._find_feet()
	var cells: Array[Vector2i] = []
	cells.assign(scatter._rows(-scatter.ACROSS, scatter.ACROSS) + scatter._rim_cells())
	var plan: Array = scatter._plan_all(cells)
	var feet := {}       # mesh key -> its pieces' lowest points
	var bad := 0
	var seen := 0
	for name: String in KINDS:
		var kind: int = kinds[name]
		var n := 0
		var afloat: Array = []
		for cell: Dictionary in plan:
			for key: int in cell.items:
				if key / 16 != kind:
					continue
				if not feet.has(key):
					feet[key] = _feet(scatter._meshes[kind][key % 16])
				for it: Array in cell.items[key]:
					n += 1
					var xf: Transform3D = it[0]
					var worst := -INF
					for p: Vector3 in feet[key]:
						var w := xf * p
						worst = maxf(worst, w.y - gen.drawn_height_at(w.x, w.z))
					if worst > SLACK:
						afloat.append([worst, xf.origin, gen.normal_at(xf.origin.x, xf.origin.z).y])
		afloat.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("%s: %d standing, %d with a piece in the air" % [name, n, afloat.size()])
		for a: Array in afloat.slice(0, 4):
			print("   %.2f m at %s, ground's up %.2f" % a)
		bad += afloat.size()
		seen += n
	print("PASS" if bad == 0 and seen > 0 else "FAIL")
	OS.kill(OS.get_process_id())


## For each separate piece of the mesh that is meant to go into the ground, the points round its lowest edge.
static func _feet(mesh: ArrayMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var root_of := PackedInt32Array(range(pts.size()))
		var find := func(i: int) -> int:
			while root_of[i] != i:
				root_of[i] = root_of[root_of[i]]
				i = root_of[i]
			return i
		var same := {}      # flat faces share places, not vertices
		for i in pts.size():
			root_of[i] = same.get_or_add(pts[i].snappedf(0.001), i)
		for t in range(0, idx.size(), 3):
			for k in [1, 2]:
				var a: int = find.call(idx[t])
				var b: int = find.call(idx[t + k])
				if a != b:
					root_of[a] = b
		var low := {}
		var high := {}
		for i in pts.size():
			var r: int = find.call(i)
			low[r] = minf(low.get(r, INF), pts[i].y)
			high[r] = maxf(high.get(r, -INF), pts[i].y)
		for i in pts.size():
			var r: int = find.call(i)
			if low[r] < 0.0 and pts[i].y < low[r] + 0.02 * (high[r] - low[r]):
				out.append(pts[i])
	return out
