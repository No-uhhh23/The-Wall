extends SceneTree
## Dies beyond the Wall, wakes at home, and pokes at what the land beyond
## left behind. Hunts a rare engine crash seen right after this trip.
##   ROUNDS=n. POKE=1 uses a freed object on purpose: that can crash the engine.

func _initialize() -> void:
	_run.call_deferred()


func until(part: String) -> bool:
	for i in 2400:
		await create_timer(0.1).timeout
		var s := current_scene
		if s and s.scene_file_path.contains(part) and s.get("ready_to_play") != false and s.get_node_or_null("PhotoMode"):
			return true
	return false


func _run() -> void:
	await process_frame
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var good := true
	for i in maxi(int(OS.get_environment("ROUNDS")), 1):
		BeyondTravel.enter(self, BeyondTravel.spawn_names()[0])
		good = await until("beyond") and good
		await create_timer(3.0).timeout
		var weather := current_scene.get_node("Atmosphere/Weather")
		weather.bring("rain", 60.0)
		weather.amount = 0.9
		await create_timer(2.0).timeout
		var p: Node = current_scene.player
		Combat.health_of(p).take_damage(1.0e9, null, {})
		good = await until("main.tscn") and good
		await create_timer(5.0).timeout
		print("home, round ", i, ", weather alive: ", is_instance_valid(weather))
		if OS.get_environment("POKE") == "1":
			weather.bring("ashfall", 60.0)
			print("poked")
		await create_timer(4.0).timeout
	print("death_home_test: ", "PASS" if good else "FAILED")
	quit(0 if good else 1)
