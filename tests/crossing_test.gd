extends SceneTree
## Crosses the Wall there and back several times: the loading threads of one
## side must never trip over the other side being taken down.
##   ROUNDS=6 godot --headless --path . --script res://tests/crossing_test.gd

func _initialize() -> void:
	_run.call_deferred()


func _ready_in(part: String) -> bool:
	for i in 2400:
		await create_timer(0.1).timeout
		var s := current_scene
		if s and s.scene_file_path.contains(part) and s.find_child("PlayerController", true, false) and s.get("ready_to_play") != false:
			return true
	var now := current_scene
	print("  stuck waiting for ", part, ": ", now.scene_file_path if now else "no scene", ", player ", now != null and now.find_child("PlayerController", true, false) != null, ", ready ", now.get("ready_to_play") if now else null)
	return false


func _run() -> void:
	await process_frame
	SaveGame.new_game("shadow", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	change_scene_to_file("res://scenes/main.tscn")
	var good := await _ready_in("main.tscn")
	var rounds := int(OS.get_environment("ROUNDS")) if OS.has_environment("ROUNDS") else 3
	var spawns := BeyondTravel.spawn_names()
	for i in rounds:
		# A different stay each time, so the crossing lands in different work.
		await create_timer([0.0, 0.4, 2.0, 5.0][i % 4]).timeout
		print("round ", i, " out")
		BeyondTravel.enter(self, spawns[i % spawns.size()])
		good = await _ready_in("beyond") and good
		await create_timer([0.4, 0.0, 5.0, 1.0][i % 4]).timeout
		print("round ", i, " home")
		BeyondTravel.return_to_outpost(self)
		good = await _ready_in("main.tscn") and good
	print("crossing_test: ", "PASS" if good else "FAILED")
	quit(0 if good else 1)
