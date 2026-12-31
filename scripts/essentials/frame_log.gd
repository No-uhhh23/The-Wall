class_name FrameLog
extends Node
## Writes how smoothly the game really runs into the game's own log
## (app_userdata/The Wall/logs/godot.log), so we can read it from Noah's
## play without running any test on his PC:
##   [frames] once at start: screen, refresh rate, V-Sync, window and graphics card
##   [frames] every minute: where you are, frames per second, the slowest 1 %,
##            the worst frame, graphics-card time, draws, memory, window and 3D size
##   [stall]  at once for any frame over 200 ms: how long, where, and its parts:
##            builders (code resumed after `await process_frame`, deferred calls),
##            scripts (_process), physics, late (timers, tweens, late deferred calls),
##            and the rest (drawing, the graphics card, the OS); the last loading piece
##            named (LoadPace), whether a loading screen was up and the window had focus.
## The frame is cut at RenderingServer.frame_pre_draw, just before drawing.
## Costs one timer read a frame. Essentials adds it; in headless runs only with
## the environment variable FRAME_LOG=1, where nothing is drawn:
## the frame is then cut at the start of the next one, and "late" holds the rest too.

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
var _pf := 0             # usec, when SceneTree.process_frame was emitted
var _proc_end := 0       # usec, when the last _process (ours) ran
var _last_piece := ""
var parts: PackedFloat32Array = []   # ms of the last whole frame: builders, scripts, physics, late, rest
const Pace := preload("res://scripts/ui/loading/load_pace.gd")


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
	var headless := DisplayServer.get_name() == "headless"
	if headless and OS.get_environment("FRAME_LOG") == "":
		set_process(false)
		return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var start := Start.new()
	start.log = self
	add_child(start)
	# Connected now, at start, so it runs before any builder that awaits this signal later.
	get_tree().process_frame.connect(func() -> void:
		if headless:   # frame_pre_draw never comes there
			_cut(_phys_us / 1000.0)
		_pf = Time.get_ticks_usec())
	if not headless:
		RenderingServer.frame_pre_draw.connect(_cut)
	_start_line.call_deferred()


func _start_line() -> void:
	var s := DisplayServer.window_get_current_screen()
	print("[frames] screen %s at %.0f Hz, vsync %s, fps cap %d, window %s, %s, %s" % [
		str(DisplayServer.screen_get_size(s)), DisplayServer.screen_get_refresh_rate(s),
		["off", "on", "adaptive", "mailbox"][DisplayServer.window_get_vsync_mode()], Engine.max_fps,
		_sizes(), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_driver_name()])


func _physics_process(_d: float) -> void:
	if _phys_from > 0:
		_phys_us += Time.get_ticks_usec() - _phys_from


func _process(_delta: float) -> void:
	_proc_end = Time.get_ticks_usec()


## Just before drawing: the frame from the last cut to this one, in its parts.
## `physics_since` = ms of physics that ran after the last _process (headless only).
func _cut(physics_since := 0.0) -> void:
	var now := Time.get_ticks_usec()
	var phys_ms := _phys_us / 1000.0
	_phys_us = 0
	if _last == 0 or _proc_end < _last:
		_last = now
		return
	var ms := (now - _last) / 1000.0
	_last = now
	_ms.append(ms)
	var g := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if g > 0.0:
		_gpu += g
		_gpu_n += 1
	var piece := Pace.last
	var pipes := _pipelines()
	var build := (_proc_from - _pf) / 1000.0 if _pf > 0 and _proc_from >= _pf else 0.0
	var scripts := (_proc_end - _proc_from) / 1000.0 if _proc_from > 0 else 0.0
	var late := (now - _proc_end) / 1000.0 - physics_since
	parts = [build, scripts, phys_ms, late, maxf(ms - build - scripts - phys_ms - late, 0.0)]
	if ms > STALL_MS:
		print("[stall] %.0f ms in %s%s%s | builders %.1f, scripts %.1f, physics %.1f, late %.1f, rest (drawing, graphics card, OS) %.1f ms%s%s, objects %d, memory %d MB" % [
			ms, _where(), " (loading screen up)" if _loading() else "",
			"" if get_window().has_focus() else " (window not focused)",
			build, scripts, phys_ms, late, parts[4],
			", last piece \"%s\"" % piece if piece != _last_piece and piece != "" else "",
			pipes,
			Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	_last_piece = piece
	_t += ms / 1000.0
	if _t >= EVERY and _ms.size() > 30:
		_summary()


## Pipelines the renderer made since the last frame: "draw" ones stop the frame
## (made on the spot when something is first drawn); the rest are made on workers.
const _PIPE_KINDS := [
	["draw", RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW],
	["specialization", RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION],
	["surface", RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE],
	["mesh", RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH],
	["canvas", RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS]]
var _pipe_seen := [0, 0, 0, 0, 0]
var _pipe_draw_sum := 0


func _pipelines() -> String:
	var out := PackedStringArray()
	for i in _PIPE_KINDS.size():
		var n := RenderingServer.get_rendering_info(_PIPE_KINDS[i][1])
		var d: int = n - _pipe_seen[i]
		_pipe_seen[i] = n
		if d > 0:
			out.append("%s %d" % [_PIPE_KINDS[i][0], d])
			if i == 0:
				_pipe_draw_sum += d
	return ", pipelines made: " + ", ".join(out) if out.size() > 0 else ""


func _summary() -> void:
	var sorted := _ms.duplicate()
	sorted.sort()
	var total := 0.0
	var over := 0
	var over25 := 0
	for v in _ms:
		total += v
		if v > 50.0:
			over += 1
		if v > 25.0:
			over25 += 1
	var n := sorted.size()
	print("[frames] %s: %.0f fps, 1%% low %.0f fps, worst %.0f ms, %d frames over 25 ms, %d over 50 ms, %d pipelines made while drawing, gpu %.1f ms, %d draws, %d MB, video memory %d MB, window %s%s" % [
		_where(), n * 1000.0 / total, 1000.0 / sorted[int(n * 0.99)], sorted[n - 1], over25, over, _pipe_draw_sum,
		_gpu / maxf(_gpu_n, 1), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, _sizes(), " (loading screen up)" if _loading() else ""])
	_ms.clear()
	_pipe_draw_sum = 0
	_gpu = 0.0
	_gpu_n = 0
	_t = 0.0


## The window as it is now, and the size the land is drawn at before it is stretched to fill it.
func _sizes() -> String:
	var full := DisplayServer.window_get_mode()
	var size := DisplayServer.window_get_size()
	return "%dx%d %s, 3D at %.0f %% (%dx%d)" % [size.x, size.y,
		"full screen" if full in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN] else ("maximized" if full == DisplayServer.WINDOW_MODE_MAXIMIZED else "in a window"),
		get_viewport().scaling_3d_scale * 100.0, roundi(size.x * get_viewport().scaling_3d_scale), roundi(size.y * get_viewport().scaling_3d_scale)]


func _where() -> String:
	var sc := get_tree().current_scene
	var nm := String(sc.name) if sc else "?"
	var cam := get_viewport().get_camera_3d()
	return "%s at %s" % [nm, str(cam.global_position.round()) if cam else "-"]


func _loading() -> bool:
	var l := get_node_or_null("/root/Loading")
	return l != null and bool(l.get("busy"))
