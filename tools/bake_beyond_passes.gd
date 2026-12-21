extends SceneTree
## Hands the land beyond to tools/bake_beyond_passes.py: heights and where every
## arrival point and landmark stands, in the folder given.
##   godot --headless --path . --script res://tools/bake_beyond_passes.gd -- <folder> [--raw]
## --raw leaves the carved passes out (that is what they are worked out from).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	var gen := BeyondWorldGen.new()
	var t0 := Time.get_ticks_msec()
	gen.generate(not "--raw" in args)
	print("generated in %d ms" % (Time.get_ticks_msec() - t0))
	var f := FileAccess.open(dir.path_join("heights.bin"), FileAccess.WRITE)
	f.store_buffer(gen.heights.to_byte_array())
	f.close()
	var arrivals := {}
	for s: StringName in BeyondTravel.SPAWNS:
		var p := gen.find_flat(BeyondTravel.SPAWNS[s].xz, 120.0, 2.0)
		# Which way its arch faces, as Beyond._make_spawns works it out.
		var yaw := BeyondArch.best_yaw(gen, Vector3(p.x, gen.height_at(p.x, p.y), p.y), atan2(p.x, p.y))
		arrivals[s] = [p.x, p.y, yaw]
	var marks := BeyondLandmarks.new()
	marks.gen = gen
	var sites := {}
	var placed: Array = []
	for n: String in BeyondLandmarks.SITES:
		var e: Array = BeyondLandmarks.SITES[n]
		var p: Vector2 = marks._find_site(e[1], e[2], placed) if e.size() > 2 else gen.find_flat(e[1], 160.0, 3.0)
		placed.append(p)
		sites[n] = [p.x, p.y]
	marks.free()
	f = FileAccess.open(dir.path_join("places.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"arrivals": arrivals, "sites": sites}))
	f.close()
	OS.kill(OS.get_process_id())
