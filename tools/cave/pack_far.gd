extends SceneTree
## Turns far_gates.py's output into models/gates/<spawn>.res, keeper_<k>.res (with levels of detail),
## <spawn>_solid.res (what people bump into) and gates.json (who stands where).
## Run: godot --headless --path . --script res://tools/cave/pack_far.gd -- /tmp/far


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/gates"))
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/gates/gates.json")) if FileAccess.file_exists("res://models/gates/gates.json") else {}
	for h: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(dir + "/head.json")):
		var f := FileAccess.open("%s/%s.bin" % [dir, h.name], FileAccess.READ)
		var n := int(h.v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n * 8).to_vector2_array()
		var c := f.get_buffer(n * 4)
		var cols := PackedColorArray()
		cols.resize(n)
		for i in n:
			cols[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h.i) * 4).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, h.name, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		print(h.name, " ", ResourceSaver.save(im.get_mesh(), "res://models/gates/%s.res" % h.name, ResourceSaver.FLAG_COMPRESS))
		if int(h.solid) > 0:
			var s := ConcavePolygonShape3D.new()
			s.set_faces(f.get_buffer(int(h.solid) * 12).to_vector3_array())
			s.backface_collision = true
			ResourceSaver.save(s, "res://models/gates/%s_solid.res" % h.name, ResourceSaver.FLAG_COMPRESS)
			info[h.name] = {"keepers": h.keepers, "front": h.front}      # (front: 33 wide from x -16, 25 high from the ground, a metre apart)
	FileAccess.open("res://models/gates/gates.json", FileAccess.WRITE).store_string(JSON.stringify(info))
	OS.kill(OS.get_process_id())      # (quit() hangs in the cloud)
