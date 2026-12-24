extends SceneTree
## The old land beyond as it looks from afar, in the renderer players use, on a machine without a graphics
## card: land, Wall, sky, trees, rocks, castles and sites, no grass, people or small finds. About 2 min to
## stand, then 10 to 25 s a picture; stays open for more (like look.gd --serve), so nothing loads twice.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json LOAD_PACE=0 xvfb-run -a godot --rendering-driver vulkan \
##     --audio-driver Dummy --path . --script res://tests/far_shots.gd -- --out=/tmp/far --serve=/tmp/farcmd
##   DIR/views.txt, one a line:  name:x,z,up,yaw,pitch,hour[,fov]     DIR/done after each batch, DIR/quit ends
##   --bare   without castles and sites          --size=1280x720
## opengl3 draws leaves black, snow and haze wrong: judge far trees and distances only here.

class Land extends Node3D:
	var gen
	var player
	var ready_to_play := true

var out := "/tmp/far"
var dir := "/tmp/farcmd"
var land: Land
var cam: Camera3D
var at: Node
var wall: Node
var terrain: Node3D
var plants: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var bare := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).split("x")[0]), int(a.substr(7).split("x")[1]))
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--serve="): dir = a.substr(8)
		if a == "--bare": bare = true
	root.disable_3d = true
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.make_dir_recursive_absolute(dir)
	land = Land.new()
	land.name = "Beyond"
	land.gen = BeyondWorldGen.new()
	land.gen.load_or_generate()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	we.environment.ssao_enabled = false
	land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var p := Node3D.new()
	land.player = p
	land.add_child(p)
	root.add_child(land)
	current_scene = land
	terrain = BeyondTerrain.new()
	terrain.material = load("res://art/materials/terrain_beyond.tres")
	land.add_child(terrain)
	await terrain.setup(land.gen)
	var rim := BeyondRimLand.new()
	land.add_child(rim)
	await rim.setup(terrain)
	rim.viewer = p
	var lakes := MeshInstance3D.new()
	lakes.mesh = BeyondRimLand.water_mesh(land.gen.rim)
	lakes.material_override = load("res://art/materials/water_lake.tres")
	land.add_child(lakes)
	wall = TheWall.attach_back(land, land.gen)
	var clear := []
	if not bare:
		var marks := BeyondLandmarks.new()
		land.add_child(marks)
		await marks.build(land.gen)
		var art: Script = load("res://art/art_style.gd")
		art.toonify_tree(marks)
		for l in marks.get_children():
			BeyondReach.fit(l)
			clear.append([Vector2(l.position.x, l.position.z), 94.0 if l.get_meta("landmark_kind", "") == "castle" else 70.0])
	var scatter: Node3D = load("res://scripts/beyond/beyond_scatter.gd").new()
	land.add_child(scatter)
	await scatter.build(land.gen, clear)
	Unfallen.attach(land)
	wall.finish_now()
	DayNight.attach(land)
	at = BeyondAtmosphere.attach(land)
	cam = Camera3D.new()
	cam.far = 6000
	land.add_child(cam)
	cam.make_current()
	print("FAR ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))
	while not FileAccess.file_exists(dir + "/quit"):
		await create_timer(0.3).timeout
		var f := dir + "/views.txt"
		if not FileAccess.file_exists(f):
			continue
		var lines := FileAccess.get_file_as_string(f).split("\n", false)
		DirAccess.remove_absolute(f)
		for line in lines:
			await _shoot(line.get_slice(":", 0), line.get_slice(":", 1).split_floats(","))
		FileAccess.open(dir + "/done", FileAccess.WRITE).store_string("ok")
	OS.kill(OS.get_process_id())


func _shoot(nm: String, v: PackedFloat64Array) -> void:
	WorldTime.set_time(5, v[5])
	var p: Node3D = land.player
	p.position = Vector3(v[0], maxf(land.gen.height_at(v[0], v[1]), 0.0), v[1])
	cam.position = p.position + Vector3(0, v[2], 0)
	cam.rotation_degrees = Vector3(v[4], v[3], 0)
	cam.fov = v[6] if v.size() > 6 else 70.0
	terrain.viewer = cam
	terrain.refresh_now(cam.position)
	at._target = at._mood_at(p.position)
	at._cur = at._target.duplicate(true)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for k in at._fx:
		at._fx[k].visible = false
	for i in 4:
		await process_frame
	wall.sync_with_scene()
	var t := Time.get_ticks_msec()
	root.disable_3d = false
	for i in 7:       # the sky's light settles
		await process_frame
	var info := RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.92)
	root.disable_3d = true
	print("FAR %s  %d draws  %.2fM tris  %d ms" % [nm, info, tris / 1.0e6, Time.get_ticks_msec() - t])
