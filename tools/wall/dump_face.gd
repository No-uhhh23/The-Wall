extends SceneTree
## The Wall's plain face over the outpost, every metre, for tools/wall/carve_foot.py:
##   godot --headless --path . --script res://tools/wall/dump_face.gd -- <folder>

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var s := WallShape.new(7)
	s.fissure_x = 0.0
	s.fissure_hw0 = WallCavern.HW0
	s.fissure_top = WallCavern.TOP
	TheWall.outpost_shape(s)
	s.plan()
	s.eye_at = _eye(s)
	# (one part a run, so that they can run side by side: near, high, w0..w3, H0..H3)
	var part := OS.get_cmdline_user_args()[1]
	var k := int(part.substr(1))
	match part[0]:
		"n": _dump(s, dir, "", -400, 400, -10, 150, 1)
		"h": _dump(s, dir, "h_", -680, 680, 60, 780, 2)
		"w": _dump(s, dir, "w%d_" % k, -2320 + 1160 * k, -2320 + 1160 * (k + 1), -10, 150, 2)
		"H": _dump(s, dir, "H%d_" % k, -2400 + 1200 * k, -2400 + 1200 * (k + 1), 60, 780, 4)
	OS.kill(OS.get_process_id())      # quit() waits for ever


## TheWall.great_eye_place()
func _eye(s: WallShape) -> Vector2:
	var w := TheWall.new()
	w.shape = s
	var at := w.great_eye_place()
	w.free()
	return at


func _dump(s: WallShape, dir: String, name: String, x0: int, x1: int, y0: int, y1: int, step: int) -> void:
	var out := {"z": PackedFloat32Array(), "edge": PackedFloat32Array(), "col": PackedFloat32Array(), "sunk": PackedFloat32Array(), "claw": PackedFloat32Array()}
	for y in range(y0, y1 + 1, step):
		for x in range(x0, x1 + 1, step):
			var p := s.sample(x, y)
			out.z.append(s.bend(x) + s.lean(x, y) + p.x)
			# metres from the edge of the great fissure
			out.edge.append(absf(x - s.fissure_centre(y)) - s.fissure_half(y) if y < s.fissure_top else Vector2(x - s.fissure_centre(s.fissure_top), y - s.fissure_top).length())
			out.sunk.append(s.sunk(x, y))
			out.claw.append(maxf(s.gouge(x, y), s.rift(x, y)))
			var c := s.color(x, y, p)
			out.col.append_array([c.r, c.g, c.b])
	for a: String in out:
		FileAccess.open(dir.path_join(name + a + ".bin"), FileAccess.WRITE).store_buffer((out[a] as PackedFloat32Array).to_byte_array())
