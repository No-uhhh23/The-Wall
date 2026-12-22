extends SceneTree
## /tmp/unfallen/<name>.glb (wave.py, hand.py) into models/beyond/unfallen/<name>.res
## with levels of detail, and the collision meshes "<name>_hull" into _shape.res.
##   godot --headless --path . --script res://tools/unfallen/pack.gd

const FROM := "/tmp/unfallen"
const TO := "res://models/beyond/unfallen"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	for f in DirAccess.get_files_at(FROM):
		if f.get_extension() != "glb":
			continue
		var d := GLTFDocument.new()
		var s := GLTFState.new()
		d.append_from_file(FROM + "/" + f, s)
		for gm: GLTFMesh in s.get_meshes():
			var im := gm.mesh
			var name := f.get_basename()
			var a := im.get_surface_arrays(0)
			if name.ends_with("_hull"):
				var faces := PackedVector3Array()
				for i in a[Mesh.ARRAY_INDEX]:
					faces.append(a[Mesh.ARRAY_VERTEX][i])
				var shape := ConcavePolygonShape3D.new()
				shape.set_faces(faces)
				shape.backface_collision = true
				ResourceSaver.save(shape, "%s/%s.res" % [TO, name.replace("_hull", "_shape")], ResourceSaver.FLAG_COMPRESS)
				print(name, " hull ", faces.size() / 3)
				continue
			a[Mesh.ARRAY_TANGENT] = null
			var out := ImporterMesh.new()
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, name, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			out.generate_lods(60.0, 25.0, [])
			var lods: Array = []
			for l in out.get_surface_lod_count(0):
				lods.append(out.get_surface_lod_indices(0, l).size() / 3)
			print(name, " ", a[Mesh.ARRAY_INDEX].size() / 3, " triangles, lods ", lods, " saved ",
				ResourceSaver.save(out.get_mesh(), "%s/%s.res" % [TO, name], ResourceSaver.FLAG_COMPRESS))
	OS.kill(OS.get_process_id())
