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
	f = FileAccess.open(dir.path_join("rim.bin"), FileAccess.WRITE)   # the land round the squares, 8 m a sample
	f.store_buffer(gen.rim.heights.to_byte_array())
	f.close()
	var arrivals := {}
	for s: StringName in BeyondTravel.SPAWNS:
		var at: Array = gen.arrivals[s]
		arrivals[s] = [at[0].x, at[0].z, at[1]]
	var marks := BeyondLandmarks.new()
	marks.gen = gen
	var sites := {}
	var spots := marks.site_spots()
	for n: String in BeyondLandmarks.SITES:
		var p: Vector2 = spots[sites.size()]
		sites[n] = [p.x, p.y]
	marks.free()
	for t: String in BeyondWorldGen.TOWNS:
		sites[t] = [BeyondWorldGen.TOWNS[t][0].x, BeyondWorldGen.TOWNS[t][0].y]
	for k: StringName in BeyondPlaces.PLACES:
		var at: Vector2 = BeyondPlaces.PLACES[k].xz
		sites[k] = [at.x, at.y]
	f = FileAccess.open(dir.path_join("places.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"arrivals": arrivals, "sites": sites}))
	f.close()
	OS.kill(OS.get_process_id())
