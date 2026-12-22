extends SceneTree
## Every shop and house with a sign is on the outpost's map, under its own name.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/outpost_map_test.gd


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	SaveGame.intro_done = true
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var outpost: Node = world.find_child("Outpost", true, false)
	while not outpost.is_built:
		await process_frame
	var tab: Control = load("res://scripts/ui/menus/tabs/map_tab.gd").new()
	root.add_child(tab)
	var places: Array = tab._outpost_places(outpost)
	for p: Dictionary in places:
		print("  %s (%s) at %s" % [p.name, p.sub, (p.xz as Vector2).round()])
	var missing: Array = []
	for s: Dictionary in outpost.find_child("Town", true, false)._building_specs():
		if s.name in TownBuilder.GONE:
			continue
		var first := String(s.get("title", "")).get_slice("\n", 0).strip_edges()
		if first != "" and not places.any(func(p: Dictionary) -> bool: return String(p.name).begins_with(first) and (p.xz as Vector2).distance_to(Vector2(s.pos.x, s.pos.z)) < 25.0):
			missing.append(s.name)
	print("outpost_map_test: ", "PASS" if missing.is_empty() else "MISSING %s" % [missing])
	OS.kill(OS.get_process_id())
