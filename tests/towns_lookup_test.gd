extends SceneTree
## The towns' lookups, without building anything (a few seconds):
## godot --headless --path . --script res://tests/towns_lookup_test.gd

func _initialize() -> void:
	await process_frame
	var bad := 0
	for id: String in BeyondTowns.TOWNS:
		var t: Dictionary = BeyondTowns.TOWNS[id]
		for place: String in ["gate", "hall", "inn", "cellar", "shrine", "lookout"] + t.people.keys():
			if not TownSpots.SPOTS[id].has(place):
				bad += 1; print("FAIL no spot ", id, " ", place)
		if BeyondTowns.town_at(BeyondTowns.spot(id, "gate").origin) != id:
			bad += 1; print("FAIL gate outside ", id)
		for key: String in t.people:
			if TownLines.of(id, key, "day").size() < 3 or TownLines.of(id, key, "night").size() < 2 or (t.people[key][3] != "" and TownLines.of(id, key, "shop").is_empty()):
				bad += 1; print("FAIL lines ", id, " ", key)
		# The ground: level in the middle, the same twice, gentle at the gate.
		var top: float = BeyondWorldGen.TOWNS[t.site][1]
		var last := BeyondTownGround.level(id, Vector2(0, -48), top + 9.0, top)
		for z in range(-49, -129, -1):
			var h := BeyondTownGround.level(id, Vector2(0, z), top, top)
			if absf(h - last) > 0.75 and z < -50:
				bad += 1; print("FAIL step at the gate ", id, " ", z, " ", h - last)
			last = h
	SaveGame.extra = {}
	var heard := []
	BeyondTowns.events.found.connect(func(i: String) -> void: heard.append(i))
	BeyondTowns.mark_found("candlewake"); BeyondTowns.mark_found("candlewake")
	if heard != ["candlewake"] or not BeyondTowns.is_found("candlewake") or BeyondTowns.is_found("stillreed"):
		bad += 1; print("FAIL found")
	BeyondTowns.set_state("nevertide", "sea")
	if BeyondTowns.state("nevertide") != "sea" or BeyondTowns.state("stillreed") != "empty":
		bad += 1; print("FAIL state")
	print("towns lookup: ", "ok" if bad == 0 else "%d failed" % bad)
	OS.kill(OS.get_process_id())
