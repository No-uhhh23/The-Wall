class_name FrameLog
extends Node
## Writes how smoothly the game really runs into the game's own log
## (app_userdata/The Wall/logs/godot.log), so we can read it from Noah's
## play without running any test on his PC:
##   [frames] once at start: screen, refresh rate, V-Sync, window and graphics card
##   [frames] every minute: where you are, frames per second, the slowest 1 %,
##            the worst frame, graphics-card time, draws, memory
##   [stall]  at once for any frame over 200 ms: how long, where, and what the
##            main thread was doing (scripts, physics), whether a loading screen was up
## Costs one timer read a frame. Essentials adds it; not in headless runs.

const EVERY := 60.0
const STALL_MS := 200.0

var _last := 0
var _ms: PackedFloat32Array = []
var _gpu := 0.0
var _gpu_n := 0
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000   # last, so the time between two calls is one whole frame
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_start_line.call_deferred()


func _start_line() -> void:
	var s := DisplayServer.window_get_current_screen()
	print("[frames] screen %s at %.0f Hz, vsync %s, fps cap %d, window %s, %s, %s" % [
		str(DisplayServer.screen_get_size(s)), DisplayServer.screen_get_refresh_rate(s),
		["off", "on", "adaptive", "mailbox"][DisplayServer.window_get_vsync_mode()], Engine.max_fps,
		str(Vector2i(get_viewport().get_visible_rect().size)), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_driver_name()])


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last == 0:
		_last = now
		return
	var ms := (now - _last) / 1000.0
	_last = now
	_ms.append(ms)
	var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if g > 0.0:
		_gpu += g
		_gpu_n += 1
	if ms > STALL_MS:
		print("[stall] %.0f ms in %s%s | scripts %.1f physics %.1f ms, objects %d, memory %d MB" % [
			ms, _where(), " (loading screen up)" if _loading() else "",
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	_t += delta
	if _t >= EVERY and _ms.size() > 30:
		_summary()


func _summary() -> void:
	var sorted := _ms.duplicate()
	sorted.sort()
	var total := 0.0
	var over := 0
	for v in _ms:
		total += v
		if v > 50.0:
			over += 1
	var n := sorted.size()
	print("[frames] %s: %.0f fps, 1%% low %.0f fps, worst %.0f ms, %d frames over 50 ms, gpu %.1f ms, %d draws, %d MB%s" % [
		_where(), n * 1000.0 / total, 1000.0 / sorted[int(n * 0.99)], sorted[n - 1], over,
		_gpu / maxf(_gpu_n, 1), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, " (loading screen up)" if _loading() else ""])
	_ms.clear()
	_gpu = 0.0
	_gpu_n = 0
	_t = 0.0


func _where() -> String:
	var sc := get_tree().current_scene
	var nm := String(sc.name) if sc else "?"
	var cam := get_viewport().get_camera_3d()
	return "%s at %s" % [nm, str(cam.global_position.round()) if cam else "-"]


func _loading() -> bool:
	var l := get_node_or_null("/root/Loading")
	return l != null and bool(l.get("busy"))
