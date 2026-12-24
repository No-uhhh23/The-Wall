extends SceneTree
## What each part of the land beyond really costs to draw (after detail levels, shadows included), at many
## places: the heaviest of four directions is found, then every part is hidden in turn. OpenGL, small pictures
## with the detail levels of a 1920 wide one, about 3 min to start and 15 s a place:
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/drawn_parts.gd \
##     -- --no-first-look [--at=name:x,z;name:x,z,yaw] [--deep=NodeName,NodeName] [--rows=12] [--up=2.6] [--shots=DIR]
## A part's number is what the frame loses without it: draws, thousand triangles; the last two are without shadows.
## Shadows draw things again: compare "no shadows" with the whole.

const WIDE := 480
var spots := "gate:0,1400;lake:-700,300;south:700,-900;everfall:-300,-3000;nightfold:900,-3500;windhallow_road:4150,-1376,-90;windhallow_gate:4300,-1376,-90;windhallow_far:3600,-1376,-90;brink:4750,-1170;west_falls:-4880,-1310;shimmer:-2672,560;halfwater:-2716,468;ice:-2860,-850;headland:-2700,-3900;volcano:2300,-2600"
var deep: Array = []
var rows := 12
var up := 2.6
var shots := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--at="): spots = v
		elif a.begins_with("--deep="): deep = Array(v.split(","))
		elif a.begins_with("--rows="): rows = int(v)
		elif a.begins_with("--up="): up = float(v)
		elif a.begins_with("--shots="): shots = v
	_run.call_deferred()


func _drawn() -> Array:
	for i in 2:
		RenderingServer.force_draw(false)
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(WIDE, WIDE * 9 / 16)
	WorldTime.set_time(2, 12.0)
	BeyondTravel.pending_spawn = &"glasswind_steppe"
	var land: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(land)
	current_scene = land
	await land.world_ready
	while not land.north_ready or land.get("rim_ready") == false:
		await process_frame
	for i in 90:
		await process_frame
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p: Node3D = land.player
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 65.0
	land.add_child(cam)
	for s in spots.split(";"):
		var f := s.get_slice(":", 1).split_floats(",")
		var ground: float = land.gen.height_at(f[0], f[1])
		p.global_position = Vector3(f[0], ground + 0.2, f[1])
		await land.terrain.refresh_now(p.global_position)
		for i in 200:
			await process_frame
		cam.global_position = Vector3(f[0], ground + up, f[1])
		cam.make_current()
		paused = true
		root.scaling_3d_scale = 1.0
		root.mesh_lod_threshold = WIDE / 1920.0
		var best := [0, 0, 0.0]
		var all := []
		for yaw: float in ([f[2]] if f.size() > 2 else [0.0, 90.0, 180.0, 270.0]):
			cam.rotation_degrees = Vector3(-3, yaw, 0)
			await process_frame
			var got := _drawn()
			all.append("%d: %d/%dk" % [yaw, got[0], got[1]])
			if got[1] > best[1]:
				best = [got[0], got[1], yaw]
		cam.rotation_degrees = Vector3(-3, best[2], 0)
		await process_frame
		_drawn()
		if shots != "":
			DirAccess.make_dir_recursive_absolute(shots)
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, s.get_slice(":", 0)], 0.9)
		await _parts(land, s.get_slice(":", 0), best, all)
		paused = false
	OS.kill(OS.get_process_id())


func _parts(land: Node, name: String, whole: Array, all: Array) -> void:
	var suns: Array = land.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
	for l: Light3D in suns:
		l.shadow_enabled = false
	await process_frame
	var bare := _drawn()
	var list := []
	var todo: Array = land.get_children()
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if String(n.name) in deep:
			todo.append_array(n.get_children())
		elif n is Node3D and n.visible and not n is Camera3D and not n is Light3D and not n is WorldEnvironment:
			list.append(n)
	# a thing without its shadows, then with them: two rounds, so the lights are switched only twice
	var without := {}
	for n: Node3D in list:
		n.visible = false
		await process_frame
		without[n] = _drawn()
		n.visible = true
	for l: Light3D in suns:
		l.shadow_enabled = true
	await process_frame
	whole = _drawn() + [whole[2]]
	var out := []
	for n: Node3D in list:
		if whole[1] > 0 and bare[0] - without[n][0] == 0 and not n.name in ["Mobs"]:
			continue
		n.visible = false
		await process_frame
		var w := _drawn()
		n.visible = true
		out.append([whole[1] - w[1], whole[0] - w[0], bare[1] - without[n][1], bare[0] - without[n][0], str(n.name)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("PARTS %s yaw %d: %d draws %dk triangles, no shadows %d draws %dk   (%s)" % [name, whole[2], whole[0], whole[1], bare[0], bare[1], ", ".join(all)])
	for o: Array in out.slice(0, rows):
		print("PARTS    %-30s %5d draws %6dk    no shadows %5d draws %6dk" % [o[4].left(30), o[1], o[0], o[3], o[2]])
