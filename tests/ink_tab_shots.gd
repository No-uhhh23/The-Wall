extends SceneTree
## The Map tab as you see it in play, both sheets, near and far, with some gates and places found. About 2 minutes:
##   LOAD_PACE=0 xvfb-run -s "-screen 0 1920x1080x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1920x1080 --script res://tests/ink_tab_shots.gd -- OUTDIR
## Uses (and erases) the save slot. The 3D view is never drawn.
const Tab := preload("res://scripts/ui/menus/tabs/map_tab.gd")
const FOUND := ["Duskhold", "Hollowmere Keep", "The Elder Tree", "The Old Circle", "Millbrook", "The Frozen Falls", "Titan's Ribs", "Ruins of Caer Vel"]


func _init() -> void:
	_run.call_deferred()


func _until(what: Callable, secs := 240.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
		if what.call():
			return true
	return false


func _ready_in(path: String) -> bool:
	return await _until(func() -> bool:
		var s := current_scene
		return s != null and s.scene_file_path == path and s.get_node_or_null("EssentialsHud") != null and s.get("ready_to_play") != false and not root.get_node("Loading").get("busy"))


func _map() -> Array:
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	menu.open("map")
	var tab: Node = menu.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == Tab)[0]
	RenderingServer.render_loop_enabled = tab._view.texture == null      # the town's chart is drawn once
	await _until(func() -> bool: return tab._view.texture != null, 60.0)
	for i in 10:
		await process_frame
	RenderingServer.render_loop_enabled = false
	return [menu, tab]


func _shot(name: String) -> void:
	for i in 2:
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OS.get_cmdline_user_args()[0])
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	for g: StringName in [&"stonehorn_rise", &"verdant_gate", &"amber_meadow"]:
		GateLocks.mark(g, "open")
	SaveGame.extra["map_seen"] = FOUND
	root.disable_3d = true
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://scenes/main.tscn")
	await _ready_in("res://scenes/main.tscn")
	var t := Time.get_ticks_msec()
	var tab: Node = (await _map())[1]
	print("town's map after %d ms" % (Time.get_ticks_msec() - t))
	var view: Control = tab._view
	await _until(func() -> bool: return not MapCharts.outpost_sheet.is_empty(), 20.0)
	await _shot("town")
	view.focus_on(Vector2(0, -95), "")
	await create_timer(0.6).timeout
	await _shot("town_middle")
	view._zoom = view._min_zoom * view.tall() * 7.0
	view._apply()
	await _shot("town_near")
	tab._mode_buttons.beyond.pressed.emit()
	await _until(func() -> bool: return view.texture != null, 60.0)
	for i in 30:
		await process_frame
	await _shot("beyond")
	for v: Array in [["valley", 330, 480, 3.0], ["castle", 492, 520, 9.0], ["forest", -560, -1040, 7.0], ["all", 0, -2500, 0.0]]:
		view._center = Vector2(v[1], v[2])
		view._zoom = view._min_zoom * view.tall() * v[3]
		view._apply()
		await _shot(v[0])
	SaveGame.erase()
	OS.kill(OS.get_process_id())
