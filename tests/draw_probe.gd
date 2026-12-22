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


## [draws seen, triangles seen, draws in shadows, triangles in shadows]
func _look() -> Array:
	for i in 2:
		await process_frame
	var v := root.get_viewport_rid()
	var out := []
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e3)
	return out


func _run() -> void:
	root.size = Vector2i(320, 180)      # a software renderer is slow
	root.mesh_lod_threshold = 180.0 / 1080.0      # the detail 1080 lines would get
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
		var all := await _look()
		print("DRAW at %s: seen %d draws, %.0fk triangles; shadows %d draws, %.0fk" % ([s] + all))
		var rows: Array = []
		var parts: Array = (land.find_child(deep, true, false) if deep != "" else land).get_children()
		for n: Node in parts:
			if not n is Node3D or not n.visible or n is DirectionalLight3D:
				continue
			n.visible = false
			var a := await _look()
			n.visible = true
			rows.append([String(n.name), all[0] - a[0], all[1] - a[1], all[2] - a[2], all[3] - a[3]])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] + a[4] > b[2] + b[4])
		for r: Array in rows.slice(0, 16):
			if r[1] + r[3] > 2 or r[2] + r[4] > 5:
				print("DRAW   %-22s seen %5d draws %6.0fk tris   shadow %5d draws %6.0fk tris" % r)
	OS.kill(OS.get_process_id())
