extends SceneTree
## Measures how thick every weapon is where the hands go and writes
## scripts/items/weapons/grip_table.gd. Run it after changing a handle or adding a weapon:
##   godot --headless --path . --script res://tests/grip_table.gd

const OUT := "res://scripts/items/weapons/grip_table.gd"

func _initialize() -> void:
	await process_frame
	var lines := PackedStringArray()
	for id: String in ItemCatalog.ids_by_kind("weapon"):
		var it := ItemCatalog.get_item(id)
		var type := str(it.weapon_type)
		if type == "shield":
			continue
		var d := WeaponBuilder.design(WeaponBuilder.design_id(str(it.get("base_id", id)), type), type)
		var pts := PackedVector3Array()
		for key: String in d.meshes:
			var m: ArrayMesh = d.meshes[key]
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
				for t in range(0, idx.size(), 3):      # long tubes have no points in the middle: look along the edges
					for e in 3:
						var a := v[idx[t + e]]
						var b := v[idx[t + (e + 1) % 3]]
						for k in 9:
							pts.append(a.lerp(b, k / 8.0))
		var main := _thick(pts, Vector3.ZERO)
		var off := -1.0
		if d.marks.has("OffGrip"):
			off = _thick(pts, (d.marks.OffGrip as Transform3D).origin)
		lines.append('\t"%s": Vector2(%.4f, %.4f),' % [id, main, off])
	lines.sort()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("extends RefCounted\n## Half the thickness of every weapon's handle at the main and the second hand, in\n## metres (-1: no second hand). Written by tests/grip_table.gd; don't edit.\n\nconst R := {\n%s\n}\n" % "\n".join(lines))
	f.close()
	print("wrote %d" % lines.size())
	OS.kill(OS.get_process_id())


func _thick(pts: PackedVector3Array, at: Vector3) -> float:
	var ds := PackedFloat32Array()
	for p in pts:
		if absf(p.y - at.y) < 0.03:
			var r := Vector2(p.x - at.x, p.z - at.z).length()
			if r < 0.05:
				ds.append(r)
	if ds.size() < 8:
		return 0.014
	ds.sort()
	return clampf(ds[int(ds.size() * 0.75)], 0.008, 0.032)
