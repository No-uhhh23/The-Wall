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


## Locked gates are nowhere; the way home has the name of the nearest unlocked one.
func _gate_names(hud: EssentialsHud) -> void:
	GateLocks.mark(&"stonehorn_rise", "open")
	GateLocks.mark(&"verdant_gate", "found")      # seen, still sealed
	GateLocks.mark(&"frostpeak_ledge", "broken")  # its wardens beaten, not walked through
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	for want: Array in [[&"stonehorn_rise", &"verdant_gate"], [&"glasswind_steppe", &"frostpeak_ledge"]]:
		var near := current_scene.get_node("Spawns/" + String(want[1])) as Node3D      # stand at the locked gate
		hud.player.global_position = near.global_position + Vector3(0, 2, 0)
		hud._scan()
		hud.minimap.rescan()
		var home: Array = hud._markers.filter(func(m: Dictionary) -> bool: return m.kind == "home")
		ok(home.size() == 1 and home[0].label == GateLocks.title(want[0]), "at %s the compass names %s: %s" % [want[1], want[0], home.map(func(m: Dictionary) -> String: return m.label)])
		ok(hud.minimap.gates().size() == 2 and hud.minimap.gates().filter(func(g: Dictionary) -> bool: return g.kind == "home").size() == 1, "the minimap has the two open gates, one of them the way home")
		menu.open("map")
		var tab: Node = menu.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/ui/menus/tabs/map_tab.gd"))[0]
		for i in 600:
			await process_frame
			if tab._view.texture:
				break
		var pins: Array = tab._view.pins.filter(func(q: Dictionary) -> bool: return q.kind == "spawn")
		ok(pins.size() == 2 and pins.filter(func(q: Dictionary) -> bool: return q.home).map(func(q: Dictionary) -> String: return q.name) == [GateLocks.title(want[0])], "the map shows only open gates, nearest %s: %s" % [want[0], pins])
		await _shot("map_" + String(want[1]))
		menu.close()
		await process_frame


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
		known += int(GateLocks.is_open(k))
	ok(known < BeyondTravel.SPAWNS.size() and map.gates().size() == known, "only unlocked gates are on it (%d of %d)" % [map.gates().size(), BeyondTravel.SPAWNS.size()])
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
	if beyond:
		await _gate_names(hud)
	EssentialsSettings.set_value("minimap", false)
	await process_frame
	await process_frame
	ok(not map.visible, "it can be switched off")
	for p: Control in get_nodes_in_group(Minimap.GROUP):
		ok(is_equal_approx(p.offset_top, p.get_meta("top")), "panel slides back up")
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
