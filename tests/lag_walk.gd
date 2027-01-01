extends SceneTree
## Walks the places where Noah felt lag (Dec 30 log) and times every frame there:
## mean, 99th percentile, worst, frames over 25 ms, and pipelines made while drawing.
## Each spot: the player is put there, then the camera turns through four directions.
## FrameLog's [stall] lines (with "pipelines made: draw N") say what each long frame was.
##   On the PC: godot --rendering-driver vulkan --windowed --resolution 1920x1080 --audio-driver Dummy \
##     --path . --script res://tests/lag_walk.gd [-- --only=town|beyond --hold=2.5]
## --guard: leave a physics step out while every worker thread is busy (Jolt waits for them).
## --no-brow: hide the turf over the cliff's brink (reach.gd), to see if its first draw is the 1.8 s stop.
## --load-only: end once the town stands and the curtain is gone (for hangs while loading).
## --clean-quit: end as when the game is closed (the engine then saves its pipeline store).
## Run it twice in a row: the second run shows what is left once the pipeline store is warm.

const TOWN := [Vector2(26, -133), Vector2(2, 35), Vector2(-16, -67), Vector2(-58, -104), Vector2(3, -100),
	Vector2(36, -130), Vector2(24, -161), Vector2(-4, -207), Vector2(3, -353)]
const BEYOND := [Vector2(-339, -159), Vector2(-346, -276), Vector2(-364, -282),
	Vector2(-466, -386), Vector2(-570, -639), Vector2(-431, -1065), Vector2(-395, -1651),
	Vector2(-462, -116), Vector2(-558, 99)]  # the last two: where rides froze (loading thread, Dec 31)

var only := ""
var hold := 2.5
var _all: Array[float] = []
var _probe := -1
var _left := 0


func _guard() -> void:
	var t := Time.get_ticks_usec()
	if _probe < 0:
		_probe = WorkerThreadPool.add_task(func() -> void: pass, true, "free worker?")
	while not WorkerThreadPool.is_task_completed(_probe) and Time.get_ticks_usec() - t < 1000:
		OS.delay_usec(20)
	var free := WorkerThreadPool.is_task_completed(_probe)
	if free:
		WorkerThreadPool.wait_for_task_completion(_probe)
		_probe = -1
	else:
		_left += 1
	PhysicsServer3D.set_active(free)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--hold="):
			hold = float(a.substr(7))
	_run.call_deferred()


func _pipes() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)


func _wait_loaded(from: Node) -> void:
	var loading: Node = root.get_node("Loading")
	await process_frame
	while current_scene == from and Time.get_ticks_msec() < 900000:
		await process_frame
	var t := Time.get_ticks_msec()
	while (loading.get("busy") or loading.get("_curtain") != null or not (current_scene and current_scene.get("player"))) and Time.get_ticks_msec() - t < 900000:
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	print("LAG loaded %s in %.1f s" % [current_scene.name if current_scene else "?", (Time.get_ticks_msec() - t) / 1000.0])


func _spot(label: String, at: Vector2) -> void:
	var w := current_scene
	if not (w and w.get("player")):
		print("LAG %s: no player" % label)
		return
	var pl: Node3D = w.player
	pl.global_position = Vector3(at.x, pl.global_position.y + 40.0, at.y)
	var ctl := pl.get_node_or_null("PlayerController")
	var ms: Array[float] = []
	var p0 := _pipes()
	var last := Time.get_ticks_usec()
	for dir in 4:
		if ctl:
			ctl._yaw = deg_to_rad(90.0 * dir)
		var t_end := Time.get_ticks_msec() + int(hold * 1000.0)
		while Time.get_ticks_msec() < t_end:
			await process_frame
			var now := Time.get_ticks_usec()
			ms.append((now - last) / 1000.0)
			last = now
	ms.remove_at(0)
	_all.append_array(ms)
	print("LAG %s (%d, %d): %s, pipelines made while drawing %d" % [label, at.x, at.y, _stats(ms), _pipes() - p0])


func _stats(ms: Array[float]) -> String:
	if ms.is_empty():
		return "no frames"
	var s := ms.duplicate()
	s.sort()
	var total := 0.0
	var o25 := 0
	var o50 := 0
	for v in ms:
		total += v
		o25 += int(v > 25.0)
		o50 += int(v > 50.0)
	return "%d frames, mean %.1f ms (%.0f fps), 99%% %.1f, worst %.0f, over 25 ms %d, over 50 ms %d" % [
		s.size(), total / s.size(), 1000.0 * s.size() / total, s[int(s.size() * 0.99)], s[-1], o25, o50]


func _run() -> void:
	SaveGame.intro_done = true
	if "--no-brow" in OS.get_cmdline_user_args():
		node_added.connect(func(n: Node) -> void:
			if n is MeshInstance3D and String(n.name).ends_with("_brow"):
				(func() -> void: if is_instance_valid(n): n.visible = false).call_deferred())
	if "--guard" in OS.get_cmdline_user_args():
		physics_frame.connect(_guard)
	print("LAG start, pipelines made while drawing so far %d" % _pipes())
	if only != "beyond":
		var was := current_scene
		# Through the real loading screen, as in play (FirstLook treats it differently).
		load("res://scripts/ui/loading/loading_screen.gd").go(self, BeyondTravel.OUTPOST_SCENE, {})
		await _wait_loaded(was)
		if "--load-only" in OS.get_cmdline_user_args():
			await create_timer(2.0).timeout
			print("LAG load only: through after %.1f s" % (Time.get_ticks_msec() / 1000.0))
			quit()
			return
		await create_timer(8.0).timeout
		for i in TOWN.size():
			await _spot("town %d" % i, TOWN[i])
	if only != "town":
		var was := current_scene
		BeyondTravel.enter(self, &"verdant_gate")
		await _wait_loaded(was)
		await create_timer(3.0).timeout
		for i in BEYOND.size():
			await _spot("beyond %d" % i, BEYOND[i])
	print("LAG all spots: %s, pipelines made while drawing in all %d, cull threads from %s, physics steps left out %d" % [
		_stats(_all), _pipes(), ProjectSettings.get_setting("rendering/limits/spatial_indexer/threaded_cull_minimum_instances"), _left])
	if "--clean-quit" in OS.get_cmdline_user_args():
		quit()   # lets the engine save the pipeline store, as when Noah closes the game
	else:
		OS.kill(OS.get_process_id())
