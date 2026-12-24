extends SceneTree
## The finished ground of the rim's window for tools/rim/carve_cliffs.py, about 15 s:
##   godot --headless --path . --script res://tools/rim/dump_heights.gd -- <folder>
## heights.bin (float32, 8 m), shape.bin (the same before water wore it, tools/rim/wear.py, and before trails were cut),
## inside.bin (float32, metres to the rim) and region.bin (u8), all on the same grid.

func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	var r := gen.rim
	var inside := PackedFloat32Array()
	var region := PackedByteArray()
	var shape := r.heights.duplicate()
	r.worn = PackedByteArray()
	r.unfold()
	inside.resize(r.width * r.rows)
	region.resize(r.width * r.rows)
	for j in r.rows:
		for i in r.width:
			var x := r.origin.x + i * BeyondRim.SPACING
			var z := r.origin.y + j * BeyondRim.SPACING
			inside[j * r.width + i] = r.inside_by(x, z)
			region[j * r.width + i] = r.biome_at(x, z)
			if not BeyondWorldGen.inside(x, z):
				shape[j * r.width + i] = maxf(gen.against_wall(r.shape_at(gen, x, z), x, z), BeyondRim.DEEPEST)
	for part: Array in [["heights", r.heights.to_byte_array()], ["shape", shape.to_byte_array()], ["inside", inside.to_byte_array()], ["region", region]]:
		var f := FileAccess.open(dir.path_join(part[0] + ".bin"), FileAccess.WRITE)
		f.store_buffer(part[1])
		f.close()
	print("rim ", r.width, " x ", r.rows, " from ", r.origin, " lips ", r.lips)
	OS.kill(OS.get_process_id())
