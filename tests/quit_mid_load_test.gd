extends SceneTree
## Quits in the middle of a cold town load and says whether the game closed.
## --at=S seconds after Continue (default 12), --raw: plain quit() as before.
## --beyond: on the way into the land beyond instead. Run it on Vulkan too (quit_early_test.gd says how).
## Run with `timeout`: a hang shows as no "closed" line and exit 124.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var at := 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			at = a.trim_prefix("--at=").to_float()
	OS.low_processor_usage_mode = false
	await process_frame
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(3.0).timeout
	SaveGame.new_game("shadow", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	if "--beyond" in OS.get_cmdline_user_args():
		load("res://scripts/beyond/beyond_travel.gd").pending_spawn = &"glasswind_steppe"
		LoadingScreen.go(self, "res://scenes/beyond/beyond.tscn", {})
	else:
		load("res://scripts/ui/game_flow.gd").continue_game(self)
	await create_timer(at).timeout
	var Pace := load("res://scripts/ui/loading/load_pace.gd")
	print("QQ quitting %.0f s into the load, busy %s, at %d" % [at, Pace.busy(), Time.get_ticks_msec()])
	if "--raw" in OS.get_cmdline_user_args():
		quit()
	else:
		LoadingScreen.quit_safely(self)


func _finalize() -> void:
	print("QQ closed at %d" % Time.get_ticks_msec())
