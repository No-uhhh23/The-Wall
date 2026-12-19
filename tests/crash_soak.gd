extends SceneTree
## Crash soak: hops between the outpost and the land beyond through the real
## Loading screen, staying a random time in each, so background work (the
## Wall's face build, vista terrain, voices, music) gets cut off mid-way.
## Run windowed (not --headless) so rendering and audio run too:
##   Godot --audio-driver Dummy --path . --script res://tests/crash_soak.gd -- --hops=30 --seed=1

var hops := 20
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hops="):
			hops = int(a.substr(7))
		elif a.begins_with("--seed="):
			rng.seed = int(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
	await create_timer(rng.randf_range(0.2, 3.0)).timeout
	var spawns := BeyondTravel.SPAWNS.keys()
	var loading: Node = root.get_node("Loading")
	for i in hops:
		var in_outpost := current_scene != null and current_scene.scene_file_path == BeyondTravel.OUTPOST_SCENE
		if in_outpost:
			var sp: StringName = spawns[rng.randi() % spawns.size()]
			print("[soak] hop %d -> beyond %s" % [i, sp])
			BeyondTravel.enter(self, sp)
		else:
			print("[soak] hop %d -> outpost" % i)
			BeyondTravel.return_to_outpost(self)
		# Skip the "press a key" wait if the vignette was poked.
		while loading.get("busy"):
			if loading.get("_waiting_key"):
				var k := InputEventKey.new()
				k.keycode = KEY_SPACE
				k.pressed = true
				root.push_input(k)
			await process_frame
		# Leave again soon (cuts off background builds) or stay a while.
		var stay := rng.randf_range(0.0, 1.0) if rng.randf() < 0.5 else rng.randf_range(2.0, 12.0)
		await create_timer(stay).timeout
	print("[soak] done %d hops in %.1f s" % [hops, (Time.get_ticks_msec() - t0) / 1000.0])
	print("CRASH SOAK PASSED")
	quit(0)
