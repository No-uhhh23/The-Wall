extends SceneTree
## Which scripts cost the most per frame? Loads a scene through the real
## loading screen, then times each script's _process / _physics_process by
## calling them directly a few times (grouped by script file), and counts the
## node kinds that cost render / physics time.
##   Godot --headless --path . --script res://tests/perf_breakdown.gd [-- --scene=beyond]

var scene := "outpost"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
	_run.call_deferred()


func _wait_loading() -> void:
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame


func _run() -> void:
	if scene == "outpost":
		change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
		await _wait_loading()
	else:
		BeyondTravel.enter(self, &"verdant_gate")
		await _wait_loading()
		while current_scene == null or not current_scene.get("ready_to_play"):
			await process_frame
	for i in 120:
		await process_frame
	var all: Array[Node] = []
	_collect(root, all)
	var kinds := {}
	var proc := {}   # script path -> [count, usec]
	var phys := {}
	for n in all:
		kinds[n.get_class()] = kinds.get(n.get_class(), 0) + 1
	# Time each script's callbacks (3 calls each, averaged).
	for n in all:
		var s: Script = n.get_script()
		if s == null:
			continue
		var key := s.resource_path if s.resource_path != "" else "<inner %s>" % n.get_class()
		if n.is_processing() and n.has_method("_process"):
			var t := Time.get_ticks_usec()
			for i in 3:
				n._process(1.0 / 60.0)
			var e := (Time.get_ticks_usec() - t) / 3.0
			var v: Array = proc.get(key, [0, 0.0])
			proc[key] = [v[0] + 1, v[1] + e]
		if n.is_physics_processing() and n.has_method("_physics_process"):
			var t := Time.get_ticks_usec()
			for i in 3:
				n._physics_process(1.0 / 60.0)
			var e := (Time.get_ticks_usec() - t) / 3.0
			var v: Array = phys.get(key, [0, 0.0])
			phys[key] = [v[0] + 1, v[1] + e]
	_report("_process", proc)
	_report("_physics_process", phys)
	var interesting := ["CharacterBody3D", "RigidBody3D", "Area3D", "StaticBody3D", "CollisionShape3D",
		"MeshInstance3D", "MultiMeshInstance3D", "GPUParticles3D", "CPUParticles3D", "OmniLight3D",
		"SpotLight3D", "DirectionalLight3D", "AudioStreamPlayer3D", "AudioStreamPlayer", "Label3D",
		"RayCast3D", "ShapeCast3D", "NavigationAgent3D", "Skeleton3D", "AnimationPlayer", "Decal",
		"ReflectionProbe", "VoxelGI", "SubViewport", "Timer", "Control", "Label"]
	var line := []
	for k in interesting:
		if kinds.has(k):
			line.append("%s=%d" % [k, kinds[k]])
	print("[kinds] total nodes %d  %s" % [all.size(), "  ".join(line)])
	var lights_shadow := 0
	for n in all:
		if n is Light3D and (n as Light3D).shadow_enabled and (n as Node3D).is_visible_in_tree():
			lights_shadow += 1
	print("[kinds] shadowed visible lights: ", lights_shadow)
	quit(0)


func _report(label: String, d: Dictionary) -> void:
	var rows := []
	var total := 0.0
	for k in d:
		rows.append([k, d[k][0], d[k][1]])
		total += d[k][1]
	rows.sort_custom(func(a, b): return a[2] > b[2])
	print("[%s] total %.2f ms per frame" % [label, total / 1000.0])
	for r in rows.slice(0, 18):
		print("   %7.3f ms  x%-4d %s" % [r[2] / 1000.0, r[1], r[0]])


func _collect(n: Node, out: Array[Node]) -> void:
	out.append(n)
	for c in n.get_children():
		_collect(c, out)
