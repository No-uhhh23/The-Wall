extends SceneTree
## Where does a frame go? process / physics / rest (engine: culling, skeletons, render).
##   godot --headless --path . --script res://tests/frame_split.gd [-- --scene=beyond --hide=<group or node path>]
var scene := "outpost"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
	_run.call_deferred()

func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0   # headless sleeps ~6.9 ms a frame otherwise
	if scene == "outpost":
		change_scene_to_file("res://scenes/main.tscn")
	else:
		load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	while current_scene == null or ("ready_to_play" in current_scene and not current_scene.get("ready_to_play")):
		await process_frame
	await create_timer(8.0).timeout
	await _measure("all")
	# toggle off physics bodies of NPCs etc. by group to see what they cost
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--off="):
			for path in arg.substr(6).split(","):
				var n := current_scene.get_node_or_null(path)
				if n:
					n.process_mode = Node.PROCESS_MODE_DISABLED
					if n is Node3D: n.visible = false
			await _measure("off " + arg.substr(6))
	quit(0)

func _measure(label: String) -> void:
	var s := [0.0, 0.0, 0.0]
	var t0 := Time.get_ticks_usec()
	var n := 240
	for i in n:
		await process_frame
		s[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		s[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var frame := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("SPLIT %-30s frame %.2f | process %.2f physics %.2f other %.2f  (fps phys ticks %d)" % [label, frame, s[0]/n, s[1]/n, frame - s[0]/n - s[1]/n, Engine.physics_ticks_per_second])
	var tops: Array = []
	for c in current_scene.get_children():
		tops.append(c.name)
	print("TOP ", tops)
