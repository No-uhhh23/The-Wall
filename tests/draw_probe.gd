extends SceneTree
## Which part of the land beyond costs how many draws and triangles: each part
## is hidden in turn at a few spots. Needs a renderer:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/draw_probe.gd -- [--at=x,z,yaw;x,z,yaw] [--deep=NodeName]

var spots := [Vector3(0, 1400, 0), Vector3(-700, 300, 90), Vector3(-300, -3000, 0)]
var deep := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			spots = Array(a.substr(5).split(";")).map(func(s: String) -> Vector3: return Vector3(float(s.get_slice(",", 0)), float(s.get_slice(",", 1)), float(s.get_slice(",", 2))))
		elif a.begins_with("--deep="):
			deep = a.substr(7)
	_run.call_deferred()


func _look() -> Vector2:
	for i in 3:
		await process_frame
	return Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func _run() -> void:
	root.size = Vector2i(480, 270)      # counts do not depend on it, and a software renderer is slow
	root.disable_3d = true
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
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	var land := current_scene
	while not land.north_ready:
		await process_frame
	var player: Node3D = land.player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	root.add_child(cam)
	for s: Vector3 in spots:
		root.disable_3d = true
		var p := Vector3(s.x, land.gen.height_at(s.x, s.y), s.y)
		player.global_position = p
		await land.terrain.refresh_now(p)
		await create_timer(9.0).timeout
		cam.global_position = p + Vector3(0, 2.6, 0)
		cam.rotation.y = deg_to_rad(s.z)
		cam.make_current()
		root.disable_3d = false
		var sun: DirectionalLight3D
		for l in land.find_children("*", "DirectionalLight3D", true, false):
			if l.visible:
				sun = l
		var all := await _look()
		sun.shadow_enabled = false
		var plain := await _look()
		print("DRAW at %s: %d draws, %.2fM triangles; without sun shadow %d, %.2fM" % [s, all.x, all.y / 1e6, plain.x, plain.y / 1e6])
		var rows: Array = []
		var parts: Array = (land.find_child(deep, true, false) if deep != "" else land).get_children()
		for n: Node in parts:
			if not n is Node3D or not n.visible or n is DirectionalLight3D:
				continue
			n.visible = false
			var a := await _look()
			sun.shadow_enabled = true
			var b := await _look()
			sun.shadow_enabled = false
			n.visible = true
			rows.append([String(n.name), plain.x - a.x, (plain.y - a.y) / 1e3, (all.x - b.x) - (plain.x - a.x), ((all.y - b.y) - (plain.y - a.y)) / 1e3])
		sun.shadow_enabled = true
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] + a[4] > b[2] + b[4])
		for r: Array in rows.slice(0, 16):
			if r[1] + r[3] > 2 or r[2] + r[4] > 5:
				print("DRAW   %-22s seen %5d draws %6.0fk tris   shadow %5d draws %6.0fk tris" % r)
	OS.kill(OS.get_process_id())
