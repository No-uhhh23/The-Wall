extends SceneTree
## Pictures and checks of the round minimap. Needs a renderer:
##   xvfb-run -s "-screen 0 1152x648x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1152x648 --script res://tests/minimap_shots.gd -- town|beyond OUTDIR
## Uses (and erases) the save slot. The 3D view is only drawn for the pictures.

var out := ""
var fails := 0


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _shot(name: String) -> void:
	root.disable_3d = false
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("saved ", name)
	root.disable_3d = true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var beyond := args[0] == "beyond"
	out = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	root.disable_3d = true
	change_scene_to_file(BeyondTravel.BEYOND_SCENE if beyond else "res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	var hud: EssentialsHud
	while Time.get_ticks_msec() - t0 < 240000:
		await process_frame
		hud = current_scene.get_node_or_null("EssentialsHud") if current_scene else null
		if hud and hud.minimap._ground.visible:
			break
	ok(hud != null and hud.minimap._ground.visible, "the minimap has its ground (%d ms)" % (Time.get_ticks_msec() - t0))
	var map := hud.minimap
	var player := hud.player
	var ctl := hud.controller
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.pin = player.global_position + Vector3(30, 0, -300)
	for i in 5:
		await process_frame
	ok(map.visible, "it shows in play")
	var known := 0
	for k: StringName in BeyondTravel.SPAWNS:
		known += int(GateLocks.is_known(k))
	ok(known < 16 and map.gates().size() == known, "only found gates are on it (%d of %d)" % [map.gates().size(), BeyondTravel.SPAWNS.size()])
	for p: Control in get_nodes_in_group(Minimap.GROUP):
		ok(not p.get_global_rect().intersects(map.get_global_rect()), "%s keeps clear of the minimap" % p)
	# A marker straight ahead of the camera sits straight up on the map.
	ctl._yaw = 0.9
	var ahead := Vector3(0, 0, -1).rotated(Vector3.UP, 0.9)
	var at := map.to_map(Vector2(ahead.x, ahead.z), deg_to_rad(-hud.heading()))
	ok(absf(at.x) < 0.01 and at.y < 0.0, "ahead is up")
	var spots := {"start": [player.global_position, ctl._yaw]}
	if not beyond:
		spots = {"plaza": [Vector3(0, 2, -60), 0.0], "plaza_turned": [Vector3(0, 2, -60), 0.9], "cave": [Vector3(0, 11, -392), 0.4]}
	else:      # round the squares: the rim, and the seam between the two grounds
		for at2: Array in [["rim", Vector2(-4250, -2300), 1.4], ["seam", Vector2(-2060, -200), 0.0], ["horn", Vector2(3100, 420), 0.4]]:
			spots[at2[0]] = [Vector3(at2[1].x, current_scene.gen.height_at(at2[1].x, at2[1].y), at2[1].y), at2[2]]
	for s in spots:
		player.global_position = spots[s][0]
		ctl._yaw = spots[s][1]
		map.refresh(10.0)
		await _shot(("beyond_" if beyond else "town_") + s)
	EssentialsSettings.set_value("minimap", false)
	await process_frame
	await process_frame
	ok(not map.visible, "it can be switched off")
	for p: Control in get_nodes_in_group(Minimap.GROUP):
		ok(is_equal_approx(p.offset_top, p.get_meta("top")), "panel slides back up")
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
