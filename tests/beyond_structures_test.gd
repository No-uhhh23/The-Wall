extends SceneTree
## Headless check of BeyondStructures: builds the small places of the land
## beyond against the real landmarks and prints where each one went.
## Run: godot --headless --path . --script res://tests/beyond_structures_test.gd

func _initialize() -> void:
	await process_frame
	var gen := BeyondWorldGen.new()
	gen.load_or_generate()
	var holder := Node3D.new()
	root.add_child(holder)
	var lm := BeyondLandmarks.new()
	holder.add_child(lm)
	lm.build(gen)
	var avoid := []
	for sp in BeyondTravel.SPAWNS:
		avoid.append([BeyondTravel.SPAWNS[sp].xz, 30.0])
	for l in lm.get_children():
		if not String(l.name).begins_with("FloatingIsland"):
			avoid.append([Vector2(l.position.x, l.position.z), 70.0])
	var s := BeyondStructures.new()
	holder.add_child(s)
	var t0 := Time.get_ticks_msec()
	await s.build(gen, avoid)
	for w: Array in s._waiting:      # the north is only marked out until you come near
		await s.raise_waiting(w)
	print("built %d places in %d ms" % [s.get_child_count(), Time.get_ticks_msec() - t0])
	var kinds := {}
	var bad := 0
	for p in s.get_children():
		var k: String = p.get_meta("poi_kind")
		kinds[k] = kinds.get(k, 0) + 1
		var mesh := p.get_node_or_null("Mesh") as MeshInstance3D
		var body := p.get_node_or_null("MeshBody")
		var ok := mesh != null and mesh.mesh.get_surface_count() > 0 and body != null
		if not ok:
			bad += 1
		print("  %-26s %-12s at (%6.0f, %6.0f) y=%5.1f  %s" % [p.get_meta("poi_name"), BeyondWorldGen.BIOME_NAMES[gen.biome_at(p.position.x, p.position.z)].trim_prefix("The "),
			p.position.x, p.position.z, p.position.y, "" if ok else "<-- NO MESH/BODY"])
	print("kinds: ", kinds, "  problems: ", bad)
	quit(1 if bad else 0)
