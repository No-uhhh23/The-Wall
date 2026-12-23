extends SceneTree
## Plays the game by itself and names every long stop: town, gate, a long ride
## through several regions (with monsters), menus, saving, home, out again, death.
## Must run with a renderer; headless hides what the graphics card causes.
##   godot --path . --audio-driver Dummy --script res://tests/stop_hunt.gd -- [--ms=100] [--only=town,beyond,again,death] [--speed=20] [--leg=25]
## Compare drivers on Windows with --rendering-driver d3d12 / vulkan before "--".
## Lines: STOP <ms> <act> <where> | what it built | pipelines made | memory.  SUM <act> once per act.
## Pipelines: "draw" ones are made while the frame waits, the others ahead of time or aside.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const KINDS := ["canvas", "mesh", "surface", "DRAW", "special"]

var act := "title"
var _limit := 100.0
var _speed := 20.0
var _leg := 25.0
var _last := 0
var _made: Array = [0, 0, 0, 0, 0]
var _times: PackedFloat32Array = []
var _gpu := 0.0
var _act_made: Array = [0, 0, 0, 0, 0]
var _came: Array = []
var _loading: Node


func _opt(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _initialize() -> void:
	_run.call_deferred()


func _pipes() -> Array:
	return range(5).map(func(k: int) -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k))


func _tick() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var made := _pipes()
	if _last > 0:
		_times.append(ms)
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if ms >= _limit:
			var pipes := ""
			for k in 5:
				if made[k] > _made[k]:
					pipes += "%s %d " % [KINDS[k], made[k] - _made[k]]
			var parts: Array = []
			var t := _last
			for e: Array in Pace.log:
				parts.append([(e[0] - t) / 1000.0, e[1]])
				t = e[0]
			parts.append([(now - t) / 1000.0, "(rest)"])
			parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			var what := ""
			for p: Array in parts.slice(0, 4):
				if p[0] > ms * 0.05:
					what += "%s %.0f; " % [p[1] if p[1] else "(between)", p[0]]
			var cam := root.get_camera_3d()
			print("STOP %6.0f ms  %s%s  %s | %s | pipelines %s | scripts %.0f physics %.0f render-cpu %.0f gpu %.0f | video %d MB, memory %d MB | new %s" % [
				ms, act, " (curtain)" if _loading and _loading.get("busy") else "", str(cam.global_position.round()) if cam else "-", what, pipes if pipes else "none",
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				", ".join(_came.slice(0, 6)) + (" +%d" % (_came.size() - 6) if _came.size() > 6 else "")])
	_made = made
	_came.clear()
	Pace.log.clear()
	_last = Time.get_ticks_usec()


func _begin(name: String) -> void:
	_sum()
	act = name
	_times.clear()
	_gpu = 0.0
	_act_made = _pipes()


func _sum() -> void:
	if _times.is_empty():
		return
	var s := _times.duplicate()
	s.sort()
	var n := s.size()
	var total := 0.0
	for v in s:
		total += v
	var made := _pipes()
	var pipes := ""
	for k in 5:
		pipes += "%s %d " % [KINDS[k], made[k] - _act_made[k]]
	print("SUM  %-14s %5.0f s, %d frames, median %.1f ms, 99%% %.1f, worst %.0f; over 100 ms: %d, over 500 ms: %d; gpu %.1f ms; pipelines %s; video %d MB" % [
		act, total / 1000.0, n, s[n / 2], s[int(n * 0.99)], s[n - 1], Array(s).filter(func(v: float) -> bool: return v > 100.0).size(),
		Array(s).filter(func(v: float) -> bool: return v > 500.0).size(), _gpu / n, pipes,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])


func _arrive(want: String) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(_opt("max", "240")) * 1000:
		await process_frame
		if _loading.get("_waiting_key"):
			_key(KEY_SPACE)
		var s := current_scene
		if s and s.scene_file_path.contains(want) and not _loading.busy and s.get("ready_to_play") != false:
			return true
	print("STUCK on the way to ", want)
	return false


func _key(code: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		root.push_input(k)


func _secs(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func _player() -> Node3D:
	return current_scene.find_child("Player", true, false) as Node3D


## Keep the points away from the gates (BeyondTravel.SPAWNS): passing one takes you home.
## Carries the player along the points, looking ahead and slowly from side to side.
func _ride(points: Array, y_at: Callable, speed: float, most := 1e9) -> void:
	var p := _player()
	var ctl := p.get_node_or_null("PlayerController")
	var at := Vector2(p.global_position.x, p.global_position.z)
	var t := 0.0
	var last := Time.get_ticks_usec()
	for to: Vector2 in points:
		while at.distance_to(to) > 1.0 and t < most:
			await process_frame
			if not is_instance_valid(p) or not p.is_inside_tree():
				return
			var now := Time.get_ticks_usec()
			var d := minf((now - last) / 1e6, 0.1)   # a long stop must not throw the player far ahead
			last = now
			t += d
			at = at.move_toward(to, speed * d)
			p.global_position = Vector3(at.x, y_at.call(at) + 0.1, at.y)
			if ctl and "_yaw" in ctl:
				var way := to - at
				ctl._yaw = atan2(-way.x, -way.y) + sin(t * 0.5) * 1.1
			var h := Combat.health_of(p)
			if h:   # nothing on the way may end the ride
				h.max_health = 1.0e9
				h.health = 1.0e9


func _run() -> void:
	_limit = float(_opt("ms", "100"))
	_speed = float(_opt("speed", "20"))
	_leg = float(_opt("leg", "25"))
	var only := _opt("only", "town,beyond,again,death").split(",")
	GameSettings.load_and_apply()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Pace.record = true
	node_added.connect(func(n: Node) -> void: _came.append(String(n.name)))
	process_frame.connect(_tick)
	print("HUNT ", RenderingServer.get_current_rendering_driver_name(), ", ", RenderingServer.get_video_adapter_name(), ", screen ", DisplayServer.screen_get_refresh_rate(), " Hz, window ", root.size)
	await process_frame
	_loading = root.get_node("Loading")
	var flow: Script = load("res://scripts/ui/game_flow.gd")
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await _secs(6.0)
	SaveGame.new_game("shadow", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	PlayerData.save()
	_begin("load town")
	flow.continue_game(self)
	if not await _arrive("main.tscn"):
		return _end()
	if "town" in only:
		_begin("town")
		await _secs(3.0)
		var stops: Array = []
		for n: Node3D in get_nodes_in_group("npcs"):   # they stand on the streets
			stops.append(n.global_position)
		stops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x * 0.3 + a.z < b.x * 0.3 + b.z)
		var way: Array = []
		for i in range(0, stops.size(), maxi(stops.size() / 14, 1)):
			way.append(Vector2(stops[i].x, stops[i].z))
		var floor_y := func(at: Vector2) -> float:
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 60, at.y), Vector3(at.x, -40, at.y), 1)
			var hit := _player().get_world_3d().direct_space_state.intersect_ray(q)
			return minf(hit.position.y, 14.0) if hit else 0.0
		await _ride(way, floor_y, _speed * 0.6, _leg * 3.0)
		_begin("save")
		for i in 3:
			PlayerData.save()
			await _secs(0.5)
		_begin("menus")
		await _menus()
	if "beyond" in only:
		_begin("load beyond")
		BeyondTravel.enter(self, &"verdant_gate")
		if not await _arrive("beyond.tscn"):
			return _end()
		await _beyond([Vector2(-700, 0), Vector2(-650, 500), Vector2(-900, 900), Vector2(-200, 1000), Vector2(300, 600), Vector2(700, 1000)])
		_begin("save beyond")
		for i in 3:
			PlayerData.save()
			await _secs(0.5)
		_begin("menus beyond")
		await _menus()
		_begin("load home")
		BeyondTravel.return_to_outpost(self)
		if not await _arrive("main.tscn"):
			return _end()
		_begin("town again")
		await _secs(20.0)
	if "again" in only:
		_begin("load beyond 2")
		BeyondTravel.enter(self, &"frostpeak_ledge")
		if not await _arrive("beyond.tscn"):
			return _end()
		await _beyond([Vector2(-1200, -1200), Vector2(1200, 600)], " 2")
	if "death" in only and current_scene.scene_file_path.contains("beyond"):
		_begin("death")
		Combat.health_of(_player()).take_damage(1.0e9, null, {})
		await _secs(1.0)
		if await _arrive("main.tscn"):
			await _secs(10.0)
	_end()


func _beyond(points: Array, tag := "") -> void:
	var gen: Object = current_scene.gen
	for i in points.size():
		_begin("ride%s %d" % [tag, i + 1])
		await _ride([points[i]], func(at: Vector2) -> float: return gen.height_at(at.x, at.y), _speed, _leg)


func _menus() -> void:
	for action: String in ["menu_inventory", "menu_map", "menu_quests", "menu_skills", "menu_creatures", "menu_friends", "menu_chronicle"]:
		if not InputMap.has_action(action):
			continue
		for i in 2:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = true
			Input.parse_input_event(ev)
			await _secs(1.2)
			ev = ev.duplicate()
			ev.pressed = false
			Input.parse_input_event(ev)
			await _secs(0.2)


func _end() -> void:
	_sum()
	print("HUNT DONE")
	OS.kill(OS.get_process_id())
