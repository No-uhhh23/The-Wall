extends SceneTree
## The Wall's plain face over the outpost, every metre, for tools/wall/carve_foot.py:
##   godot --headless --path . --script res://tools/wall/dump_face.gd -- <folder>

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var s := WallShape.new(7)
	s.fissure_x = 0.0
	s.fissure_hw0 = WallCavern.HW0
	s.fissure_top = WallCavern.TOP
	s.plan()
	var z := PackedFloat32Array()
	var edge := PackedFloat32Array()      # metres from the edge of the great fissure
	var cols := PackedFloat32Array()
	for y in range(-10, 151):
		for x in range(-400, 401):
			var p := s.sample(x, y)
			z.append(s.bend(x) + s.lean(x, y) + p.x)
			edge.append(absf(x - s.fissure_centre(y)) - s.fissure_half(y) if y < s.fissure_top else Vector2(x - s.fissure_centre(s.fissure_top), y - s.fissure_top).length())
			var c := s.color(x, y, p)
			cols.append_array([c.r, c.g, c.b])
	for a: Array in [["z", z], ["edge", edge], ["col", cols]]:
		FileAccess.open(dir.path_join(a[0] + ".bin"), FileAccess.WRITE).store_buffer((a[1] as PackedFloat32Array).to_byte_array())
	print("dumped ", z.size())
	OS.kill(OS.get_process_id())      # quit() waits for ever
