class_name FrameLog
extends Node
## Writes how smoothly the game really runs into the game's own log
## (app_userdata/The Wall/logs/godot.log), so we can read it from Noah's
## play without running any test on his PC:
##   [frames] once at start: screen, refresh rate, V-Sync, window and graphics card
##   [frames] every minute: where you are, frames per second, the slowest 1 %,
##            the worst frame, graphics-card time, draws, memory
##   [stall]  at once for any frame over 200 ms: how long, where, how much of it
##            was scripts, physics, and the rest (drawing, the graphics card, loading
##            on the main thread), whether a loading screen was up and the window had focus
## Costs one timer read a frame. Essentials adds it; not in headless runs.

const EVERY := 60.0
const STALL_MS := 200.0

var _last := 0
var _ms: PackedFloat32Array = []
var _gpu := 0.0
var _gpu_n := 0
var _t := 0.0
var _phys_from := 0      # usec, when this frame's physics tick began
var _phys_us := 0        # usec of physics ticks in this frame
var _proc_from := 0      # usec, when this frame's _process calls began


## Runs before every other node and notes the time; FrameLog runs after all of them.
class Start extends Node:
	var log: Node
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -100000
		process_physics_priority = -100000
	func _process(_d: float) -> void:
		log._proc_from = Time.get_ticks_usec()
	func _physics_process(_d: float) -> void:
		log._phys_from = Time.get_ticks_usec()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000   # last, so the time between two calls is one whole frame
	process_physics_priority = 100000
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var start := Start.new()
	start.log = self
	add_child(start)
	_start_line.call_deferred()


func _start_line() -> void:
	var s := DisplayServer.window_get_current_screen()
	print("[frames] screen %s at %.0f Hz, vsync %s, fps cap %d, window %s, %s, %s" % [
		str(DisplayServer.screen_get_size(s)), DisplayServer.screen_get_refresh_rate(s),
		["off", "on", "adaptive", "mailbox"][DisplayServer.window_get_vsync_mode()], Engine.max_fps,
		str(Vector2i(get_viewport().get_visible_rect().size)), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_driver_name()])


func _physics_process(_d: float) -> void:
	if _phys_from > 0:
		_phys_us += Time.get_ticks_usec() - _phys_from


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var proc_ms := (now - _proc_from) / 1000.0 if _proc_from > 0 else 0.0
	var phys_ms := _phys_us / 1000.0
	_phys_us = 0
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
		print("[stall] %.0f ms in %s%s%s | scripts %.1f, physics %.1f, rest (drawing, graphics card, loading) %.1f ms, objects %d, memory %d MB" % [
			ms, _where(), " (loading screen up)" if _loading() else "",
			"" if get_window().has_focus() else " (window not focused)",
			proc_ms, phys_ms, maxf(ms - proc_ms - phys_ms, 0.0),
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
