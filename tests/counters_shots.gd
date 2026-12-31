extends SceneTree
## Pictures of the counters and cards outside the game menu, over a plain backdrop (no town: under a minute in the
## cloud), and of the pages of the game menu that need something in them: user://shots/counter_*.png
##   godot --resolution 1920x1080 --audio-driver Dummy --path . --script res://tests/counters_shots.gd

const Log := preload("res://scripts/polish/beast_log.gd")


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/counter_%s.png" % name)
	print("shot ", name)


func _run() -> void:
	SaveGame.new_game("shadow", "female")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.add_gold(420)
	PlayerData.add_item(&"cinder_ore", 4)
	PlayerData.add_item(&"hearthbread", 3)
	PlayerData.add_item(&"frostpeak_pelt", 2)
	Stash.deposit_gold(120)
	var back := ColorRect.new()
	back.color = Color(0.3, 0.34, 0.3)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene := Node.new()
	root.add_child(scene)
	scene.add_child(back)
	current_scene = scene

	var stash := StashMenu.new()
	scene.add_child(stash)
	await _frames(2)
	stash.open()
	await _frames(25)
	await _shot("stash")
	stash.close()
	stash.queue_free()

	var stables := MountShop.new()
	scene.add_child(stables)
	stables.open()
	await _frames(25)
	await _shot("stables")
	stables.close()
	stables.queue_free()

	var bones: CanvasLayer = load("res://scripts/chronicle/wallbones.gd").new()
	scene.add_child(bones)
	bones.open()
	await _frames(25)
	await _shot("wallbones")
	bones.close()
	bones.queue_free()

	var keys: CanvasLayer = load("res://scripts/essentials/essentials_panel.gd").new()
	scene.add_child(keys)
	for page in ["Keys", "Accessibility"]:
		keys.open(page)
		await _frames(20)
		await _shot(page.to_lower())
	keys.close()
	keys.queue_free()
	await _frames(10)

	var met := MobCatalog.ids().slice(0, 40)
	for i in met.size():
		if i % 3 != 2:
			Log.note(String(met[i]), "met")
	var menu := GameMenu.new()
	scene.add_child(menu)
	await _frames(12)
	menu.open("creatures")
	await _frames(25)
	await _shot("creatures")
	quit()
