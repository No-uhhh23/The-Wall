extends SceneTree
## Renders the trade screen and a stall keeper to user://shots/shop_*.png.
## Needs a renderer:  godot --audio-driver Dummy --path . --script res://tests/shops_shots.gd
## -- --plain: only the trade screens, over a plain backdrop (seconds, not minutes, in the cloud)

func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/shop_%s.png" % name)
	print("saved ", name)


func _run() -> void:
	SaveGame.new_game("water", "female")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.add_gold(140)
	PlayerData.add_item(&"frostpeak_pelt", 3)
	PlayerData.add_item(&"cinder_ore", 5)
	PlayerData.add_item(&"map_fragment_deepwood", 1)
	if "--plain" in OS.get_cmdline_user_args():
		await _plain()
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	var main := current_scene
	var m = main.get_node("OutpostMerchants")
	var player: Node3D = main.get_node("Player")
	for id in ["stall_plate", "emberforge"]:
		var st: Dictionary = {}
		for s in m.stands:
			if s.shop.id == id:
				st = s
		var fwd := Vector3(-sin(st.yaw), 0, -cos(st.yaw))
		player.global_position = st.pos + fwd * 3.2 + Vector3(0, 0.3, 0)
		await _frames(30)
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.global_position = st.pos + fwd * 5.5 + Vector3(0, 2.0, 0)
		cam.look_at(st.pos + Vector3(0, 1.3, 0))
		cam.current = true
		await _frames(20)
		await _shot("keeper_" + id)
		cam.queue_free()
		m.open_shop(st.shop, st)
		await _frames(25)
		var sm: ShopMenu = m.shop_menu
		# Pick something on each side so the detail card shows.
		for c in sm._pack.get_children():
			if c is Button and c.get_meta("index") == 0:
				c.pressed.emit()
		await _frames(2)
		for c in sm._wares.get_children():
			if c is Button:
				c.pressed.emit()
				break
		await _frames(10)
		await _shot("trade_" + id)
		sm.close()
		await _frames(15)
	quit()


func _plain() -> void:
	var back := ColorRect.new()
	back.color = Color(0.3, 0.34, 0.3)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var sm := ShopMenu.new()
	root.add_child(sm)
	for id in ["stall_plate", "emberforge"]:
		for shop: Dictionary in ShopCatalog.SHOPS:
			if shop.id != id:
				continue
			sm.open(shop)
			await _frames(30)
			for c in sm._wares.get_children():
				if c is Button:
					c.pressed.emit()
					break
			await _frames(10)
			await _shot("trade_" + id)
			if id == "emberforge":
				sm._set_forging(true)
				await _frames(20)
				await _shot("forge")
			sm.close()
			await _frames(15)
	quit()
