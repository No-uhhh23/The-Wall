extends SceneTree
## People go down into the Sunken Court and come out of it again by its stairs, on their own
## feet: nobody drops over the wall, nobody is put somewhere else, nobody stays behind.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/sunken_court_test.gd

const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const EACH := 8
const TIME := 100.0        # seconds of the game for all of them
const DROP := 7.0          # metres a second down: that is falling, not walking down stairs


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	seed(11)
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(5.0).timeout
	var town := current_scene.find_child("Town", true, false) as TownBuilder
	var pit: Dictionary = Levels.PITS[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var streets: Array[Vector3] = []
	while streets.size() < EACH:
		var p := town.street_point(rng)
		var d := Vector2(p.x, p.z).distance_to(pit.c)
		if d < 55.0 and d > 20.0:
			streets.append(p)
	var who: Array = []
	for k in EACH * 2:
		var leaving := k < EACH
		var a: Vector2 = pit.c + Vector2.from_angle(TAU * k / EACH) * 8.5
		var inside := Vector3(a.x, town.ground.height(a.x, a.y), a.y)
		var street := streets[k % EACH]
		var npc: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
		npc.position = (inside if leaving else street) + Vector3.UP * 0.3
		var brain: NpcBrain = npc.get_node("NpcBrain")
		brain.town = town
		current_scene.add_child(npc)
		await physics_frame
		var goal := street
		if not leaving:
			goal = Vector3(pit.c.x + 4.5, inside.y, pit.c.y - 1.8) + Vector3(rng.randf_range(-2, 2), 0, 0)
		brain._path = town.route(npc.global_position, goal)
		brain._target = brain._path[0]
		brain._give_up = 60.0
		who.append({"npc": npc, "leaving": leaving, "goal": goal, "last": npc.global_position, "fell": false, "moved": false, "done": -1.0})
	for t in int(TIME * 60):
		await physics_frame
		for w: Dictionary in who:
			if w.done >= 0.0:
				continue
			var npc: Adventurer = w.npc
			var at := npc.global_position
			w.fell = w.fell or npc.velocity.y < -DROP and t > 60
			w.moved = w.moved or at.distance_to(w.last) > 1.5
			w.last = at
			var there := Vector2(at.x, at.z).distance_to(pit.c) > float(pit.r) + 3.0 and at.y > -1.5 if w.leaving \
				else Vector2(at.x - w.goal.x, at.z - w.goal.z).length() < 2.5 and at.y < -2.0
			if there:
				w.done = t / 60.0
		if who.all(func(w: Dictionary) -> bool: return w.done >= 0.0):
			break
	var bad := 0
	for w: Dictionary in who:
		var ok: bool = w.done >= 0.0 and not w.fell and not w.moved
		bad += 0 if ok else 1
		print("COURT %s  %s in %.0f s%s%s, now at %s" % ["ok  " if ok else "FAIL", "out" if w.leaving else "in ", w.done,
			", fell" if w.fell else "", ", was moved" if w.moved else "", w.npc.global_position])
	print("sunken_court_test: ", "PASS" if bad == 0 else "FAILED (%d)" % bad)
	OS.kill(OS.get_process_id())
