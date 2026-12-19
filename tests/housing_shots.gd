extends SceneTree
## Renders Cliffside Row and the storage screens (needs a renderer, not
## --headless). Saves user://shots/housing_<name>.png.
##   godot --audio-driver Dummy --path . --script res://tests/housing_shots.gd [-- row,storehouse,...]

var cam: Camera3D
var world: Node


func _initialize() -> void:
	SaveGame.new_game("water", "female")
	SaveGame.extra.clear()
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.gold = 3000
	WorldTime.set_time(2, 16.5)
	SaveGame.extra["clock"] = WorldTime.to_dict()
	WorldTime.frozen = true
	root.get_node("Journey").set("intro_pending", false)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 4000.0
	world.add_child(cam)
	var housing: Housing = null
	for i in 900:
		await process_frame
		housing = world.get_node_or_null("Housing")
		if housing and housing.site:
			break
	for i in 20:
		await process_frame
	var player := world.get_node_or_null("Player")
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.visible = false
	var pc := world.find_child("Camera3D", true, false) as Camera3D
	if pc and pc.has_node("PainterlyPost"):
		pc.get_node("PainterlyPost").reparent(cam, false)
	for n in ["OutpostHosts", "EssentialsHud"]:
		var h := world.get_node_or_null(n)
		if h:
			for c in h.find_children("*", "CanvasLayer", true, false):
				c.visible = false
			if h is CanvasLayer:
				h.visible = false
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute("user://shots")
	var site := housing.site
	var P := func(i: int) -> Vector2: return Homestead.PLOTS[i].at

	if only.is_empty() or "row" in only:
		await _shot("row", Vector3(-128, 22, 52), Vector3(-178, 2, 8))
	# Oakshade: the finished storehouse, a relic on the counter.
	var h: Dictionary = SaveGame.extra.get("homestead", {})
	SaveGame.extra["homestead"] = {"plot": 3, "stage": 2, "building": -1, "ready_at": 0.0}
	for id in [&"glacial_heart", &"molten_heart", &"beacon_shard"]:
		Stash._add(id, 1, Stash.HOME)
	site.rebuild_all()
	var c: Vector2 = P.call(3)
	var gy := func(x: float, z: float) -> float: return site.gy(x, z)
	if only.is_empty() or "storehouse" in only:
		await _shot("storehouse", Vector3(c.x + 9, gy.call(c.x, c.y + 14) + 3.2, c.y + 19), Vector3(c.x, gy.call(c.x, c.y) + 3.0, c.y))
	if only.is_empty() or "inside" in only:
		var st: Vector3 = site.plots[3].storage
		await _shot("inside", st + Vector3(1.2, 1.5, 1.8), st + Vector3(-0.3, 0.9, -2.0))
	# Lanternview: fenced, strongbox, builders raising the shed.
	SaveGame.extra["homestead"] = {"plot": 2, "stage": 0, "building": 1, "ready_at": 1e9}
	site.rebuild_all()
	c = P.call(2)
	if only.is_empty() or "building" in only:
		await _shot("building", Vector3(c.x - 8, gy.call(c.x, c.y + 14) + 4.0, c.y + 17), Vector3(c.x, gy.call(c.x, c.y) + 1.5, c.y))
	# Millside: the shed.
	SaveGame.extra["homestead"] = {"plot": 1, "stage": 1, "building": -1, "ready_at": 0.0}
	site.rebuild_all()
	c = P.call(1)
	if only.is_empty() or "shed" in only:
		await _shot("shed", Vector3(c.x + 7, gy.call(c.x, c.y + 13) + 2.6, c.y + 16), Vector3(c.x, gy.call(c.x, c.y) + 1.6, c.y))
	# Hillcrest: for sale board, close.
	SaveGame.extra["homestead"] = {"plot": -1, "stage": -1, "building": -1, "ready_at": 0.0}
	site.rebuild_all()
	c = P.call(0)
	if only.is_empty() or "forsale" in only:
		await _shot("forsale", Vector3(c.x + 3, gy.call(c.x, c.y + 13) + 1.9, c.y + 13.5), Vector3(c.x - 1, gy.call(c.x, c.y + 6) + 1.0, c.y + 6))
	# The storage screen at the Stash House.
	if only.is_empty() or "menu" in only:
		StorehouseLease.start_free_week()
		StorehouseLease.rent(1, 1)
		for id in [&"cinder_ore", &"glacial_heart"]:
			PlayerData.add_item(id, 2)
		Stash.deposit(0, 1)
		Stash.deposit_gold(120)
		housing.stash_menu.open(Stash.STASH)
		for i in 20:
			await process_frame
		await _grab("menu")
		housing.stash_menu.close()
	quit()


func _shot(name: String, eye: Vector3, at: Vector3) -> void:
	cam.make_current()
	cam.global_position = eye
	cam.look_at(at)
	await _grab(name)


func _grab(name: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var p := "user://shots/housing_%s.png" % name
	img.save_png(p)
	print("saved ", ProjectSettings.globalize_path(p))
