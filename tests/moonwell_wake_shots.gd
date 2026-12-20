extends SceneTree
## Spawn at the Lookout, then die in the outpost and wake in the Moonwell.
## Saves user://shots/wake_*.png (a side camera on the well) and spawn.png.
##   godot --audio-driver Dummy --path . --resolution 960x540 --script res://tests/moonwell_wake_shots.gd
## BEYOND=1: die beyond the Wall instead and check you wake in the well.

func _initialize() -> void:
	_run.call_deferred()


func _scene_ready(part: String) -> bool:
	for i in 1800:
		await create_timer(0.1).timeout
		var s := current_scene
		if s and s.scene_file_path.contains(part) and s.get("is_built") != false and s.get("ready_to_play") != false \
				and not root.get_node("Loading").busy:
			return true
	return false


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await create_timer(0.05).timeout
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://shots")
	img.save_png("user://shots/%s.png" % name)


func _run() -> void:
	await process_frame
	SaveGame.new_game("life", "female")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var good := true
	if OS.get_environment("BEYOND") == "1":
		BeyondTravel.enter(self, BeyondTravel.spawn_names()[0])
		good = await _scene_ready("beyond")
		await create_timer(2.0).timeout
		Combat.health_of(current_scene.player).take_damage(1.0e9, null, {})
	else:
		LoadingScreen.go(self, "res://scenes/main.tscn", {"destination": "The Outpost"})
	good = await _scene_ready("main.tscn") and good
	var main := current_scene
	var p: CharacterBody3D = main.player
	var well := MoonwellWake.well_point(main.outpost.town)
	if OS.get_environment("BEYOND") == "1":
		await create_timer(0.5).timeout
		print("beyond death: player at ", p.global_position, " well ", well, " waking ", p.get_node_or_null("MoonwellWake") != null)
		good = good and p.global_position.distance_to(well) < 2.0 and p.get_node_or_null("MoonwellWake") != null
	else:
		await create_timer(1.0).timeout
		print("spawn: ", p.global_position, " lookout ", main.outpost.town.to_global(main.LOOKOUT_SPAWN))
		good = good and p.global_position.distance_to(main.outpost.town.to_global(main.LOOKOUT_SPAWN)) < 2.0
		await _shot("spawn")
		Combat.health_of(p).take_damage(1.0e9, null, {})
		await create_timer(5.2).timeout   # 4 s fallen, then the fade
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = well + Vector3(2.6, 1.2, 0.4)
	cam.look_at(well + Vector3(0, 0.3, 0.6))
	cam.make_current()
	for i in 24:
		await create_timer(0.4).timeout
		await _shot("wake_%02d" % i)
	print("after wake: at ", p.global_position, " controls back ", p.get_node("PlayerController").is_physics_processing(),
		" still waking ", p.get_node_or_null("MoonwellWake") != null)
	good = good and p.get_node("PlayerController").is_physics_processing()
	print("moonwell_wake_shots: ", "PASS" if good else "FAILED")
	quit(0 if good else 1)
