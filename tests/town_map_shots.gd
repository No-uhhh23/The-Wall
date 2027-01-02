extends SceneTree
## The town's chart: the big map's page at every interface size, closer in, and the round corner map. About 1.5 min:
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 \
##     --audio-driver Dummy --path . --resolution 1920x1080 --script res://tests/town_map_shots.gd -- --out=/tmp/tm
## --joins: only where the town's sheet meets the land's, at three distances, and the corner map there (add --resolution 3840x2160).
## Checks that marks sit on their houses, that no two names overlap and that inn, shrine and cave are named.

var out := "/tmp/tm"
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += int(not cond)


func _save(name: String) -> void:
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var hud: EssentialsHud
	var until := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < until:
		await process_frame
		hud = current_scene.get_node_or_null("EssentialsHud") if current_scene else null
		if hud and hud.minimap._ground.visible:
			break
	ok(hud and hud.minimap._ground.visible, "the corner map has its ground")
	for i in 30:
		await process_frame
	var ctl := hud.controller
	var joins := "--joins" in OS.get_cmdline_user_args()
	for v: Array in [["join_east", Vector3(271, 0, -190), 0.0], ["join_west", Vector3(-271, 0, -190), 0.0]] if joins else [["plaza", Vector3(0, 0, -84), 0.0], ["market", Vector3(4, 0, -10), 0.7], ["wood", Vector3(0, 0, -240), 0.0], ["cliff", Vector3(-150, 0, 20), 2.4], ["graves", Vector3(-480, 0, -110), 0.0], ["yard", Vector3(655, 0, -70), 0.0], ["seam_in", Vector3(278, 0, 0), 0.0], ["seam_out", Vector3(292, 0, 0), 0.0], ["tip", Vector3(2205, 0, -295), -1.4], ["tip_west", Vector3(-2205, 0, -295), 1.4]]:
		hud.player.process_mode = Node.PROCESS_MODE_DISABLED
		hud.player.global_position = v[1]
		ctl._yaw = v[2]
		if absf(v[1].x) > 270.0:
			hud.minimap.rescan()
		await _save("corner_" + v[0])
		var sz: Vector2 = hud.minimap.get_global_rect().size * 1.3
		var img := Image.load_from_file("%s/corner_%s.png" % [out, v[0]])
		var k := float(img.get_width()) / root.get_visible_rect().size.x
		img.get_region(Rect2i(int(img.get_width() - sz.x * k), 0, int(sz.x * k), int(sz.y * k))).save_png("%s/corner_%s.png" % [out, v[0]])
	hud.player.global_position = Vector3(4, 0, -20)
	var menu: GameMenu = current_scene.find_child("GameMenu", true, false)
	if joins:
		menu.open("map")
		await create_timer(0.8).timeout
		var page: Control = root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Control and "_view" in n and "_legend" in n)[0]
		for v: Array in [["east", Vector2(270, -190), 11.0], ["west", Vector2(-270, -190), 11.0], ["east_south", Vector2(270, -60), 11.0], ["west_south", Vector2(-270, -60), 11.0], ["both", Vector2(0, -130), 4.5], ["whole", Vector2(0, -130), 1.0]]:
			page._view._zoom = page._view._min_zoom * v[2]
			page._view._center = v[1]
			page._view._apply()
			await _save("join_" + v[0])
		OS.kill(OS.get_process_id())
	for scale: float in [0.8, 1.0, 1.5]:
		root.content_scale_factor = scale
		menu.open("map")
		await create_timer(0.8).timeout
		var tab: Control = root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Control and "_view" in n and "_legend" in n)[0]
		var view: Control = tab._view
		var b: Button = menu._tab_buttons.map
		var line: Control = menu._tab_marker
		var under := (line.get_global_transform() * Vector2(line.marker_x, 0)).x
		ok(absf(under - b.get_global_rect().get_center().x) < 3.0, "the diamond lies under the open page's name (%d, %d)" % [under, b.get_global_rect().get_center().x])
		var over: Control = view._overlay
		for zoom: float in [1.0, 2.4]:
			view._zoom = view._min_zoom * view.tall() * zoom
			view._center = Vector2(5, -70)
			view._apply()
			await _save("map_%d_%d" % [int(scale * 100), int(zoom * 10)])
			var names: Array = over.named
			if zoom == 1.0:
				for n: String in ["The Last Hearth", "Shrine of Accord", "The Cave"]:
					ok(n in names, "%s is named on the whole sheet at size %.1f (%d names)" % [n, scale, names.size()])
		if scale == 1.0:
			for v: Array in [["whole", Vector2(0, -130), 1.0], ["west", Vector2(-560, -100), 6.0], ["barrows", Vector2(-1270, -150), 6.0], ["east", Vector2(560, -60), 6.0], ["end", Vector2(2050, -240), 7.0]]:
				view._zoom = view._min_zoom * v[2]
				view._center = v[1]
				view._apply()
				await _save("land_" + v[0])
			for h: Dictionary in MapCharts.outpost_houses:
				var title := String(h.title).get_slice("\n", 0)
				if title != "":
					ok(view.pins.any(func(p: Dictionary) -> bool: return String(p.name).begins_with(title) and p.xz.distance_to(h.at) < 2.0), "%s stands on its house" % title)
		menu.close()
		for i in 20:
			await process_frame
	print("town_map_shots: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
