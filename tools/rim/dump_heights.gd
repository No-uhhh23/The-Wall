extends SceneTree
## The finished ground of the rim's window for tools/rim/carve_cliffs.py, about 15 s:
##   godot --headless --path . --script res://tools/rim/dump_heights.gd -- <folder>
## heights.bin (float32, 8 m), inside.bin (float32, metres to the rim) and region.bin (u8), all on the same grid.

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	var r := gen.rim
	var inside := PackedFloat32Array()
	var region := PackedByteArray()
	inside.resize(r.width * r.rows)
	region.resize(r.width * r.rows)
	for j in r.rows:
		for i in r.width:
			var x := r.origin.x + i * BeyondRim.SPACING
			var z := r.origin.y + j * BeyondRim.SPACING
			inside[j * r.width + i] = r.inside_by(x, z)
			region[j * r.width + i] = r.biome_at(x, z)
	for part: Array in [["heights", r.heights.to_byte_array()], ["inside", inside.to_byte_array()], ["region", region]]:
		var f := FileAccess.open(dir.path_join(part[0] + ".bin"), FileAccess.WRITE)
		f.store_buffer(part[1])
		f.close()
	print("rim ", r.width, " x ", r.rows, " from ", r.origin, " lips ", r.lips)
	OS.kill(OS.get_process_id())
