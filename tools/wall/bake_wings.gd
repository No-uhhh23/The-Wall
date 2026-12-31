extends SceneTree
## The plain face of the outpost's Wall from TheWall.WING to its ends, both sides, with coarser versions for afar:
##   godot --headless --path . --script res://tools/wall/bake_wings.gd
## Writes scripts/wall/wings/face.res (a Mesh list: meta "lower", "upper"). Part of tools/wall/bake_all.sh.

func _initialize() -> void:
	var parts := {"lower": [], "upper": []}
	for side: float in [-1.0, 1.0]:
		var s := WallShape.new(7)
		s.fissure_x = 0.0
		s.fissure_hw0 = WallCavern.HW0
		s.fissure_top = WallCavern.TOP
		TheWall.outpost_shape(s)
		s.near_step = 7.0
		s.plan()
		s.carved = true
		s.eye_at = Vector2(0, 560)      # (far from here)
		s.build_from = -s.half_extent if side < 0.0 else TheWall.WING
		s.build_to = -TheWall.WING if side < 0.0 else s.half_extent
		var r := s.build_arrays(130.0, 0.0)
		for p: String in parts:
			for a: Array in r[p]:
				parts[p].append(TheWall._pack(a))
	var box := Resource.new()
	box.set_meta("lower", parts.lower)
	box.set_meta("upper", parts.upper)
	DirAccess.make_dir_recursive_absolute(TheWall.WINGS)
	print("wings ", parts.lower.size(), "+", parts.upper.size(), " ", ResourceSaver.save(box, TheWall.WINGS + "face.res", ResourceSaver.FLAG_COMPRESS))
	OS.kill(OS.get_process_id())
