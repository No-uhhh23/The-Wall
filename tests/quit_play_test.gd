extends SceneTree
## Closes the window while somebody plays, in town or beyond, and says how long the window stays
## and how long the game takes to end. Needs a drawn run:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 320x180 --audio-driver Dummy --path . \
##     --script res://tests/quit_play_test.gd [-- --beyond --after=5 --clogged]
## --clogged: the engine's workers have half a minute of work left, which once kept the window up.
## Use an empty XDG_DATA_HOME. FAIL when the picture is still up a frame later, or the save isn't written.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var after := 5.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--after="):
			after = a.trim_prefix("--after=").to_float()
	OS.low_processor_usage_mode = false
	await process_frame
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(3.0).timeout
	SaveGame.new_game("shadow", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	var Pace := load("res://scripts/ui/loading/load_pace.gd")
	if "--beyond" in OS.get_cmdline_user_args():
		load("res://scripts/beyond/beyond_travel.gd").pending_spawn = &"glasswind_steppe"
		LoadingScreen.go(self, "res://scenes/beyond/beyond.tscn", {})
	else:
		load("res://scripts/ui/game_flow.gd").continue_game(self)
	await create_timer(2.0).timeout
	while Pace.screen or not Pace.played:
		await process_frame
	await create_timer(after).timeout
	if "--clogged" in OS.get_cmdline_user_args():
		for i in OS.get_processor_count() * 2:
			WorkerThreadPool.add_task(func() -> void: OS.delay_msec(15000), true, "clog")
	PlayerData.gold += 77
	var want: int = PlayerData.gold
	var t0 := Time.get_ticks_msec()
	# a clock of its own: from the click to the end of the process
	OS.create_process("sh", ["-c", "s=$(date +%%s%%N); while kill -0 %d 2>/dev/null && ! grep -q '^State:.Z' /proc/%d/status; do sleep 0.05; done; echo \"closed after $(( ($(date +%%s%%N) - s) / 1000000 )) ms, gold wanted %d, saved: $(grep -m1 '^gold=' '%s')\"" % [
			OS.get_process_id(), OS.get_process_id(), want, ProjectSettings.globalize_path(SaveGame.path(SaveGame.slot))]])
	print("QQ closing, busy %s, mouse mode %d" % [Pace.busy(), Input.mouse_mode])
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	print("%s  after %d ms: world stopped %s, mouse free %s, sound off %s" % [
			"ok  " if paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and AudioServer.is_bus_mute(0) else "FAIL",
			Time.get_ticks_msec() - t0, paused, Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, AudioServer.is_bus_mute(0)])
