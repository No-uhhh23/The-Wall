extends SceneTree
## Gives the grown hair and beards (models/people/*.res) levels of detail. Run after men_hair.gd:
##   godot --headless --path . --script res://tools/sculpt/people_lods.gd

const DIR := "res://models/people/"


func _initialize() -> void:
	for f in DirAccess.get_files_at(DIR):
		if not (f.begins_with("hair_men_") or f.begins_with("beard_")) or not f.ends_with(".res"):
			continue
		var mesh := load(DIR + f) as ArrayMesh
		if mesh == null:
			continue
		var im := ImporterMesh.from_mesh(mesh)
		im.generate_lods(60.0, 25.0, [])
		var out := im.get_mesh()
		out.resource_name = mesh.resource_name
		print(f, " ", im.get_surface_lod_count(0), " levels, error ", ResourceSaver.save(out, DIR + f, ResourceSaver.FLAG_COMPRESS))
	quit()
