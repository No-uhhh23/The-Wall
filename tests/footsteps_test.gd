extends SceneTree
## What every kind of ground is called underfoot (ground_underfoot.gd), and that
## each has its recorded steps. The outpost first, then all of the land beyond.
## Run: LOAD_PACE=0 godot --headless --path . --script res://tests/footsteps_test.gd

const Underfoot := preload("res://scripts/polish/ground_underfoot.gd")
const Foley := preload("res://scripts/polish/foley.gd")

var fails := 0
var heard := {}
var probe: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


## The surface at a spot: from `up` metres over it, down onto what is there.
func under(at: Vector3, up := 0.6, down := 3.0) -> String:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, up, 0), at - Vector3(0, down, 0))
	var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
	probe.global_position = hit.get("position", at)
	var s := Underfoot.surface(probe)
	heard[s] = int(heard.get(s, 0)) + 1
	return s


func _run() -> void:
	for s: String in Foley.GROUND:
		var n := Foley._steps(s).size()
		var last: AudioStream = null
		var again := false
		for i in 40:
			var t := Foley.step(s)
			again = again or t == last or t == null
			last = t
		check(n >= 5 and not again, "%s: %d takes, never the same twice running" % [s, n])
	probe = CharacterBody3D.new()
	root.add_child(probe)
	await _outpost()
	await _beyond()
	print("heard: ", heard)
	for s: String in heard:
		check(Foley.GROUND.has(s), "%s is a sound there is" % s)
	print("RESULT footsteps: %d failures" % fails)
	OS.kill(OS.get_process_id())


func _outpost() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 5:
		await physics_frame
	var town := main.find_child("Town", true, false) as TownBuilder
	# Painted ground: at every kind of paint, on open land.
	var g: TownGround = town.ground
	var want := {"grass": 0, "dirt": 0, "cobble": 0, "stone": 0, "mud": 0}
	var right := want.duplicate()
	var tally := {}
	for x in range(-150, 150, 3):
		for z in range(-180, 30, 3):
			var y: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -10, z)))
			if y.is_empty():
				continue
			var s := under(y.position, 0.3, 0.5)
			tally[s] = int(tally.get(s, 0)) + 1
			if String((y.collider as Node).name) == "TerrainBody" and s != "water":
				want[g.surface_at(x, z)] += 1
				right[g.surface_at(x, z)] += int(s == g.surface_at(x, z) or s == "gravel"   # (the pebble path in Lily's garden)
					or s == "stone" and Vector2(x, z).distance_to(TownBuilder.COURT_AT) < 6.0)   # (the flagstones round Lily's fountain)
	print("town: ", tally)
	for s: String in want:
		check(want[s] == right[s], "town %s %d/%d" % [s, right[s], want[s]])
	# Indoors: the floor two steps inside every door.
	var floors := {}
	for b in town.buildings:
		var n: Node3D = b.node
		var s := under(n.global_transform * Vector3(0, 0.4, n.to_local(b.door).z - 1.6), 0.6)
		floors[s] = floors.get(s, []) + [String(n.name)]
	print("floors inside doors: ", floors)
	check(floors.has("wood") and not floors.has("grass") and not floors.has("dirt"), "houses have floors")
	var rugs := {}
	for n: Node3D in get_nodes_in_group(Underfoot.PATCHES):
		var s := under(n.global_position + Vector3(0, 0.05, 0), 0.25, 0.4)
		rugs[s] = int(rugs.get(s, 0)) + 1
	print("on the middles of rugs and laid paths: ", rugs)
	check(int(rugs.get("carpet", 0)) > 20, "rugs sound like rugs")
	var inn := town.building_named("LastHearthInn")
	print("inn: ", inn.markers.keys())
	check(under(inn.markers["FirstNightBed"] + Vector3(0, 0.3, 0)) in ["wood", "carpet"], "upstairs at the inn")
	# The forest under the Wall and the cave.
	var woods := {}
	for x in range(-150, 151, 5):
		for z in range(-262, -200, 4):
			var s := under(Vector3(x, 14, z), 6.0, 24.0)
			woods[s] = int(woods.get(s, 0)) + 1
	print("Wallwood: ", woods)
	check(int(woods.get("forest", 0)) > 300 and int(woods.get("dirt", 0)) > 8, "forest floor and trails")
	var cave := {}
	for n in get_nodes_in_group("shafts"):
		var s := under((n as Node3D).global_position + Vector3(0, 0.5, 0), 0.5, 5.0)
		cave[s] = int(cave.get(s, 0)) + 1
	print("cave gates: ", cave)
	current_scene = null
	main.queue_free()
	for i in 3:
		await process_frame


func _beyond() -> void:
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	BeyondTravel.enter(self, BeyondTravel.spawn_names()[0])
	for i in 900:
		await create_timer(0.1).timeout
		if current_scene and current_scene.scene_file_path.contains("beyond") and current_scene.get("ready_to_play") == true:
			break
	var gen: BeyondWorldGen = current_scene.gen
	var names := ["grass", "leaves", "snow", "sand", "mud", "ash", "glass", "straw"]
	for biome in 8:
		var got := {}
		for r in range(2, 60):
			for k in 24:
				var x := cos(TAU * k / 24.0) * r * 50.0
				var z := sin(TAU * k / 24.0) * r * 50.0
				if absf(x) > BeyondWorldGen.HALF - 60 or absf(z) > BeyondWorldGen.HALF - 60 or gen.biome_at(x, z) != biome:
					continue
				var h := gen.height_at(x, z)
				if h < BeyondWorldGen.SEA_LEVEL + 0.5:
					continue
				var s := Underfoot._land(gen, Vector3(x, h, z))
				got[s] = int(got.get(s, 0)) + 1
				heard[s] = int(heard.get(s, 0)) + 1
		print("beyond ", names[biome], ": ", got)
		check(got.has(names[biome]), "%s has its own ground" % names[biome])
	# What is built there: the collision shapes that say what they are.
	var tags := {}
	for cs: Node in current_scene.find_children("*", "CollisionShape3D", true, false):
		if cs.has_meta(Underfoot.META):
			var s := Underfoot.of_material(cs.get_meta(Underfoot.META))
			tags[s] = int(tags.get(s, 0)) + 1
	print("built beyond: ", tags)
	check(tags.size() > 3, "castles and sites say what they are made of")
