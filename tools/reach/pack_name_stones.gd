extends SceneTree
## Turns what name_stones.py left in /tmp/stones into models/stones/<name>.res, one mesh with levels of detail:
##   godot --headless --path . --script res://tools/reach/pack_name_stones.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/stones"))
	for file in DirAccess.get_files_at("/tmp/stones"):
		if not file.ends_with(".bin"):
			continue
		var f := FileAccess.open("/tmp/stones/" + file, FileAccess.READ)
		var n := f.get_32()
		var m := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var open := f.get_buffer(n * 4).to_float32_array()
		var cols := PackedColorArray()
		for v in open:
			cols.append(Color(v, v, v))
		a[Mesh.ARRAY_COLOR] = cols
		var idx := f.get_buffer(m * 4).to_int32_array()
		for i in range(0, m, 3):      # (Godot's front faces go round the other way)
			var t := idx[i]
			idx[i] = idx[i + 1]
			idx[i + 1] = t
		a[Mesh.ARRAY_INDEX] = idx
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "stone")
		im.generate_lods(60.0, 25.0, [])
		var name := file.get_basename()
		print(name, " ", im.get_surface_lod_count(0), " levels, saved ", ResourceSaver.save(im.get_mesh(), "res://models/stones/%s.res" % name, ResourceSaver.FLAG_COMPRESS))
	OS.kill(OS.get_process_id())
