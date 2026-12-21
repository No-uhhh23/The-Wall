extends SceneTree
## Draw calls, triangles and pictures from fixed spots in the finished town.
##   xvfb-run godot --audio-driver Dummy --rendering-driver opengl3 --path . --resolution 1280x720 --script res://tests/town_cost.gd -- OUTDIR
## About a minute a view in the cloud. Lavapipe (Vulkan) can crash on it.
const V := {
	"lantern": [Vector3(-3, 2.2, 30), Vector3(6, 2.0, -10)], "market_mid": [Vector3(8, 2.0, -12), Vector3(0, 2.5, -55)],
	"plaza": [Vector3(0, 2.6, -80), Vector3(30, 4, -124)], "forge": [Vector3(82, 3.5, -35), Vector3(64, 3, -60)],
	"west": [Vector3(-60, 10, -10), Vector3(-90, 3, -40)], "north": [Vector3(0, 6, -110), Vector3(-40, 5, -150)],
	"aerial": [Vector3(0, 110, 85), Vector3(0, 0, -80)], "aerial_east": [Vector3(60, 50, 40), Vector3(120, 0, -60)], "aerial_west": [Vector3(-60, 50, 40), Vector3(-130, 0, -60)]}
func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var cam := Camera3D.new(); cam.fov = 70.0; cam.far = 4000.0
	world.add_child(cam)
	for i in 10: await process_frame
	var town := world.find_child("Town", true, false) as TownBuilder
	while town.buildings.size() < 40 or town.cache_status == "": await process_frame
	for i in 10: await process_frame
	print("STAT ready ", Time.get_ticks_msec() - t0, " ", town.cache_status, " anim ", town.anim._items.size())
	var pl := world.get_node_or_null("Player")
	if pl: pl.process_mode = Node.PROCESS_MODE_DISABLED; pl.visible = false
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for n in V:
		var e: Vector3 = V[n][0]; var a: Vector3 = V[n][1]
		if not n.begins_with("aerial"):
			e.y += town.ground.height(e.x, e.z); a.y += town.ground.height(a.x, a.z)
		cam.make_current(); cam.global_position = e; cam.look_at(a)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		print("STAT ", n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		root.get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.9)
	print("STAT done")
	OS.kill(OS.get_process_id())
