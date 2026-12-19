extends SceneTree
## Nothing in the game may hand out an item the bag calls "Unknown item".
## Walks monster drops, loot tables, quest rewards and shop stock.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var bad := {}
	var n := 0
	for id: StringName in MobCatalog.MOBS:
		for l: Array in MobCatalog.get_def(id).get("loot", []):
			n += 1
			if _unknown(l[0]):
				bad[String(l[0])] = "mob " + String(id)
	# Quest and story rewards: every "items"/"item" list in the data scripts.
	var lists := RegEx.create_from_string("\"items?\":\\s*(\\[[^\\]]*\\]|&\"[a-z0-9_]+\")")
	var ids := RegEx.create_from_string("&\"([a-z0-9_]+)\"")
	for dir in ["res://scripts/quests", "res://scripts/story", "res://scripts/loot", "res://scripts/secrets"]:
		for f: String in _scripts(dir):
			for l in lists.search_all(FileAccess.get_file_as_string(f)):
				for m in ids.search_all(l.get_string(1)):
					n += 1
					if _unknown(m.get_string(1)):
						bad[m.get_string(1)] = f
	# Ids written in scripts next to words that give items.
	var re := RegEx.create_from_string("(?:add_item|give_item|grant_item|drop_item|spawn_item)\\(\\s*&?\"([a-z0-9_]+)\"")
	for f: String in _scripts("res://scripts"):
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			n += 1
			if _unknown(m.get_string(1)):
				bad[m.get_string(1)] = f
	for k: String in bad:
		print("  FAIL  %s is unknown (%s)" % [k, bad[k]])
	print("unknown_items_test: %d ids, %d unknown" % [n, bad.size()])
	quit(1 if bad.size() else 0)


func _unknown(id: Variant) -> bool:
	return String(PlayerData.item(StringName(str(id))).get("description", "")) == "Unknown item."


func _scripts(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out
