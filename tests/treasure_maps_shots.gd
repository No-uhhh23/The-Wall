extends SceneTree
## Pictures of a map fragment being used: the bag, the X going down on the map,
## the compass and minimap.
##   LOAD_PACE=0 xvfb-run -s "-screen 0 1600x900x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1600x900 --script res://tests/treasure_maps_shots.gd -- OUTDIR --no-mobs --no-mount

var out := ""


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	print("saved ", name)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	root.disable_3d = true
	change_scene_to_file(BeyondTravel.BEYOND_SCENE)
	await process_frame
	while current_scene == null or current_scene.get("ready_to_play") != true:
		await process_frame
	while MapCharts.beyond() == null:
		await process_frame
	seed(11)
	var menu: GameMenu = current_scene.find_child("GameMenu", true, false)
	for id: StringName in [&"map_scrap", &"map_fragment_vale", &"map_wardens_survey", &"map_kings_chart"]:
		PlayerData.add_item(id, 1)
	menu.open("inventory")
	await _wait(0.6)
	var tab := menu._get_tab("inventory")
	var at := PlayerData.bag.size() - 1
	for s: ItemSlot in tab._grid.get_children():
		if s.key is int and s.key == at:
			tab._on_slot_selected(s)
	await _shot("1_bag")
	tab._read_selected()
	await _wait(0.95)
	await _shot("2_drawing")
	await _wait(0.8)
	await _shot("3_marked")
	for i in 3:
		TreasureMaps.use(PlayerData.bag.size() - 1)
	menu.show_tab("map")
	await _wait(0.4)
	await _shot("4_map")
	menu._get_tab("map")._view.player = null
	menu._get_tab("map")._view._zoom = 0.0
	menu._get_tab("map")._view._apply()
	await _shot("5_whole_map")
	menu.close()
	await _wait(0.4)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# An X close by, so it shows inside the minimap too.
	var hud: EssentialsHud = current_scene.get_node("EssentialsHud")
	var p := hud.player.global_position
	var ahead := -hud.player.global_basis.z
	if "_yaw" in hud.controller:
		ahead = Vector3(0, 0, -1).rotated(Vector3.UP, hud.controller._yaw)
	var m: Dictionary = TreasureMaps.marks()[0]
	m.x = p.x + ahead.x * 90.0
	m.z = p.z + ahead.z * 90.0
	root.disable_3d = false
	await _wait(1.2)
	await _shot("6_hud")
	OS.kill(OS.get_process_id())
