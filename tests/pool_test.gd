extends SceneTree
## Every bog pool and frozen pond beyond the Wall lies inside its hollow: nowhere does the edge of its sheet of
## water hang over lower ground, where it would end in a straight cut line. Headless, about a minute:
##   godot --headless --path . --script res://tests/pool_test.gd


func _initialize() -> void:
	await process_frame
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	var scatter: Node3D = load("res://scripts/beyond/beyond_scatter.gd").new()
	var kinds: Dictionary = scatter.Kind
	scatter.gen = gen
	scatter._cluster.seed = BeyondWorldGen.SEED + 78
	scatter._cluster.frequency = 1.0 / 180.0
	for kind in kinds.size():
		scatter._mesh_counts.append(1)
	var cells: Array[Vector2i] = []
	cells.assign(scatter._rows(-scatter.ACROSS, scatter.ACROSS) + scatter._rim_cells())
	var pools := 0
	var sizes := [0, 0, 0]
	var bad: Array = []
	var by_region := {}
	var t := Time.get_ticks_msec()
	var plan: Array = scatter._plan_all(cells)
	print("planned in %d ms" % (Time.get_ticks_msec() - t))
	for cell: Dictionary in plan:
		for key: int in cell.items:
			if key / 16 != kinds.POOL:
				continue
			for it: Array in cell.items[key]:
				var o: Vector3 = (it[0] as Transform3D).origin
				var r: float = scatter.pool_radius(key, it[0]) * 1.35
				pools += 1
				var region: String = BeyondWorldGen.BIOME_NAMES[gen.biome_at(o.x, o.z)]
				by_region[region] = int(by_region.get(region, 0)) + 1
				sizes[key % 8] += 1
				var over := 0.0
				for k in 360:
					var p := Vector2(o.x, o.z) + Vector2.from_angle(k * TAU / 360.0) * r
					over = maxf(over, o.y - gen.drawn_height_at(p.x, p.y))
				if over > 0.0:
					bad.append([snappedf(over, 0.01), o, key % 16])
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("pools: %d (small, middling, large: %s), spilling: %d" % [pools, sizes, bad.size()])
	for b: Array in bad.slice(0, 8):
		print("  water stands %.2f m over the ground at its edge: %s, variant %d" % b)
	print(by_region)
	print("PASS" if bad.is_empty() and pools > 0 else "FAIL")
	OS.kill(OS.get_process_id())
