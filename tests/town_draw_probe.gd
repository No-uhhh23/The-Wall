extends SceneTree
## Which part of the outpost costs how many draws and triangles from a spot: each part is
## hidden in turn. Draw counts are what to trust in the cloud, not times. Needs a renderer:
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/town_draw_probe.gd -- [--at=x,z,yaw;x,z,yaw] [--deep=Town;Outpost/Wallwood] [--gpu=60]
## On a real card add --gpu=60 for the graphics card's time per part (1920x1080). Vulkan on lavapipe crashes: use opengl3.
## yaw 0 looks north (towards the Wall), 180 south (towards the cliff).

var spots := [Vector3(67, -182, 0), Vector3(67, -182, 90), Vector3(67, -182, 180), Vector3(67, -182, 270), Vector3(0, -20, 0)]
var deep: PackedStringArray = []
var gpu_frames := 0   # --gpu=N: average the graphics card's time over N frames (on a real card)
var size := Vector2i(480, 270)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			spots = Array(a.substr(5).split(";")).map(func(s: String) -> Vector3: return Vector3(float(s.get_slice(",", 0)), float(s.get_slice(",", 1)), float(s.get_slice(",", 2))))
		elif a.begins_with("--deep="):
			deep = a.substr(7).split(";")
		elif a.begins_with("--gpu="):
			gpu_frames = int(a.substr(6))
			size = Vector2i(1920, 1080)
	_run.call_deferred()


## [draws seen, k triangles seen, draws in shadows, k triangles in shadows, objects, GPU ms]
func _look() -> Array:
	var v := root.get_viewport_rid()
	var gpu := 0.0
	for i in 3 + gpu_frames:
		await process_frame
		if i >= 3:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
	var out := []
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e3)
	out.append(RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME))
	out.append(gpu / maxf(gpu_frames, 1))
	return out


func _breakdown(parent: Node, all: Array, label: String) -> void:
	var rows: Array = []
	for n: Node in parent.get_children():
		if not n is Node3D or not n.visible or n is DirectionalLight3D or n is Camera3D:
			continue
		n.visible = false
		var a := await _look()
		n.visible = true
		rows.append([String(n.name), all[0] - a[0], all[1] - a[1], all[2] - a[2], all[3] - a[3], all[4] - a[4], all[5] - a[5]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] + a[3] > b[1] + b[3])
	for r: Array in rows.slice(0, 18):
		if r[1] + r[3] > 4 or r[2] + r[4] > 20:
			print("DRAW %s %-24s seen %5d draws %6.0fk tris   shadow %5d draws %6.0fk tris   objects %d   GPU %.2f ms" % ([label] + r))


func _run() -> void:
	root.size = size      # small: a software renderer is slow
	if gpu_frames > 0:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		OS.low_processor_usage_mode_sleep_usec = 0
	root.mesh_lod_threshold = 1.0
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	for i in 10:
		await process_frame
	var town := world.find_child("Town", true, false) as TownBuilder
	var t0 := Time.get_ticks_msec()
	while town and (town.buildings.size() < 39 or town.cache_status == "") and Time.get_ticks_msec() - t0 < 600000:
		await process_frame
	await create_timer(20.0).timeout   # what goes up after the town
	var pl := world.get_node_or_null("Player") as Node3D
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 4000.0
	root.add_child(cam)
	for s: Vector3 in spots:
		var y: float = town.ground.height(s.x, s.y) if town else 0.0
		if pl:
			pl.global_position = Vector3(s.x, y + 0.5, s.y)
		await create_timer(4.0).timeout
		if pl:
			pl.process_mode = Node.PROCESS_MODE_DISABLED
			pl.visible = false
		cam.global_position = Vector3(s.x, y + 1.7, s.y)
		cam.rotation = Vector3(deg_to_rad(-6), deg_to_rad(-s.z), 0)   # yaw 0 = north (-z)
		cam.make_current()
		var all := await _look()
		print("DRAW at %s: seen %d draws, %.0fk triangles; shadows %d draws, %.0fk; %d objects; GPU %.2f ms" % ([s] + all))
		await _breakdown(world, all, "top")
		for d in deep:
			var n := world.get_node_or_null(d)
			if n == null:
				n = world.find_child(d, true, false)
			if n:
				await _breakdown(n, all, d.get_file())
		if pl:
			pl.process_mode = Node.PROCESS_MODE_INHERIT
			pl.visible = true
	OS.kill(OS.get_process_id())
