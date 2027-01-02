extends Node
## Start test of a whole install (the desktop icon's engine): an autoload for a THROWAWAY copy of the game with COPIES of the
## saves, never for the real one. Presses Continue on the title, waits for the town, stands there 25 s, writes
## user://start_probe.txt and quits. PROBE_WHERE=title closes from the title instead, =beyond goes through a gate first. StartProbe="*res://tools/perf_pc/start_probe.gd", after the other autoloads.
var _file: FileAccess
var _last := 0
var _where := "before the title"

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with(TownAhead.FLAG):       # the helper that builds the town ahead: not the game
			set_process(false)
			return
	_file = FileAccess.open("user://start_probe.txt", FileAccess.WRITE)
	_say("engine %s, editor %s, user folder %s" % [OS.get_executable_path().get_file(), OS.has_feature("editor"), OS.get_user_data_dir()])
	_run.call_deferred()

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last > 0 and now - _last > 500:
		_say("stop of %d ms, %s" % [now - _last, _where])
	_last = now

func _say(line: String) -> void:
	_file.store_line("%7.1f s  %s" % [Time.get_ticks_msec() / 1000.0, line])
	_file.flush()

func _run() -> void:
	var t := get_tree()
	while not (t.current_scene and t.current_scene.has_method("_on_continue")):
		await t.process_frame
	_say("title is up")
	_where = "on the title"
	await t.create_timer(8.0).timeout
	if OS.get_environment("PROBE_WHERE") == "title":
		_say("START PROBE done, closing from the title")
		LoadingScreen.quit_safely(t)
		return
	_where = "while loading"
	_say("Continue pressed")
	t.current_scene.call("_on_continue")
	if not await _arrive():
		return
	if OS.get_environment("PROBE_WHERE") == "beyond":
		await t.create_timer(10.0).timeout
		_where = "on the way beyond"
		BeyondTravel.enter(t, &"verdant_gate")
		await t.process_frame
		await t.process_frame
		if not await _arrive():
			return
	_where = "in the game"
	await t.create_timer(25.0).timeout
	_say("START PROBE done, %d fps, saves seen %s" % [Engine.get_frames_per_second(), DirAccess.get_files_at("user://")])
	LoadingScreen.quit_safely(t)      # as closing the window does

func _arrive() -> bool:
	var t := get_tree()
	var loading := t.root.get_node(^"Loading")
	while loading.busy or not (t.current_scene and t.current_scene.get("player")):
		if Time.get_ticks_msec() > 300000:
			_say("FAIL: not in the game after 300 s")
			t.quit()
			return false
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			t.root.push_input(k)
		await t.process_frame
	_say("in the game: %s at %s" % [t.current_scene.scene_file_path.get_file(), t.current_scene.player.global_position])
	return true
