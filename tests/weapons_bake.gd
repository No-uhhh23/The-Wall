extends SceneTree
## Saves every weapon design as ready-made meshes with lower-detail versions
## for far away, so the game doesn't shape them while it runs. Run it after
## changing anything in scripts/items/weapons/ (about a minute, headless is fine):
##   godot --headless --path . --script res://tests/weapons_bake.gd [-- only=ghostfang,anvilfall]
##   godot --headless --path . --script res://tests/weapons_bake.gd -- check
## `check` changes nothing: it reports weapons without a design of their own,
## bakes that are missing or older than the code, and weapons that are too heavy.
## In the editor a stale bake is ignored and the design is shaped live.

const MAX_TRIANGLES := 16000


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var check := args.has("check")
	var only := PackedStringArray()
	for a in args:
		if a.begins_with("only="):
			only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WeaponBuilder.BAKED))
	var bad := 0
	var done := 0
	var heaviest := 0
	for id: String in ItemCatalog.ids_by_kind("weapon"):
		if not only.is_empty() and not id in only:
			continue
		var type := str(ItemCatalog.get_item(id).get("weapon_type", ""))
		if not WeaponBuilder.has_design(id, type):
			bad += 1
			print("FAIL  %s has no design of its own (it borrows %s)" % [id, WeaponBuilder.design_id(id, type)])
			continue
		var path := WeaponBuilder.BAKED + id + ".res"
		if check:
			var old: Resource = load(path) if ResourceLoader.exists(path) else null
			if old == null or old.source != WeaponBuilder.source_stamp():
				bad += 1
				print("FAIL  %s: %s" % [id, "not baked" if old == null else "baked from older code"])
				continue
			var n := 0
			for key: String in old.meshes:
				n += (old.meshes[key] as ArrayMesh).surface_get_array_index_len(0) / 3
			heaviest = maxi(heaviest, n)
			if n > MAX_TRIANGLES:
				bad += 1
				print("FAIL  %s: %d triangles" % [id, n])
		else:
			var w: Resource = WeaponBuilder.shape(id, type)
			for key: String in w.meshes:
				w.meshes[key] = _with_lods(w.meshes[key])
			var err := ResourceSaver.save(w, path, ResourceSaver.FLAG_COMPRESS)
			if err != OK:
				bad += 1
				print("FAIL  %s: %s" % [id, error_string(err)])
			if type in Equipment.HIP_BLADES:
				var sc: Resource = WeaponBuilder.shape_scabbard(id, type)
				for key: String in sc.meshes:
					sc.meshes[key] = _with_lods(sc.meshes[key])
				ResourceSaver.save(sc, WeaponBuilder.BAKED + id + "_scabbard.res", ResourceSaver.FLAG_COMPRESS)
		if check and type in Equipment.HIP_BLADES and WeaponBuilder.scabbard_design(id, type).source != WeaponBuilder.scabbard_stamp():
			bad += 1
			print("FAIL  %s: scabbard baked from older code" % id)
		done += 1
	print("weapons_bake: %d %s, %d problems%s" % [done, "checked" if check else "baked", bad, ", heaviest %d triangles" % heaviest if check else ""])
	# quit() can hang for minutes on background threads in a --script run.
	await create_timer(0.3).timeout
	OS.kill(OS.get_process_id())


static func _with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
