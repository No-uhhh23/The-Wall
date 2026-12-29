extends SceneTree
## Saves the loot models that stand about in the world (Lily's monster parts, the
## sculpted parts of treasure chests) as
## ready-made meshes with lower-detail versions, so the shop never waits while
## one is shaped. Run it after changing scripts/loot/loot_*.gd (a few seconds):
##   godot --headless --path . --script res://tests/loot_bake.gd
## tests/loot_test.gd says when a bake is older than its design.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LootModels.DIR))
	var ids := {}
	for r: String in Items.RECIPES:
		for id: String in Items.RECIPES[r].need:
			if not Items.HERBS.has(id):
				ids[id] = true
	for id: String in LootModels.PARTS:
		ids[id] = true
	for id: StringName in Sip.eatables():      # held in the hand while they are taken
		ids[String(id)] = true
		if LootModels.shape_name(id) in LootModels.CORKED:
			ids[String(id) + LootModels.OPEN] = true
	for id: String in ids:
		var made := LootModels.shape_part(id) if id in LootModels.PARTS else LootModels.shape_mesh(StringName(id))
		var im := ImporterMesh.new()
		for i in made.get_surface_count():
			var st := SurfaceTool.new()
			st.create_from(made, i)
			st.index()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, made.surface_get_name(i))
		im.generate_lods(25.0, 60.0, [])
		var err := ResourceSaver.save(im.get_mesh(), LootModels.DIR + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			print("FAIL  %s: %s" % [id, error_string(err)])
	print("loot_bake: %d models" % ids.size())
	# quit() can hang for minutes on background threads in a --script run.
	await create_timer(0.3).timeout
	OS.kill(OS.get_process_id())
