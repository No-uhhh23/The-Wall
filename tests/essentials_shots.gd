extends SceneTree
## Renders the genre essentials for a look: the compass over the outpost,
## a tip card, the stash screen and the Keys & accessibility screen.
## Needs a renderer:  godot --audio-driver Dummy --path . --script res://tests/essentials_shots.gd
## Saves user://shots/essentials_*.png

func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(3)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var img := root.get_texture().get_image()
	img.save_png("user://shots/essentials_%s.png" % name)
	print("saved essentials_", name)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.add_item(&"cinder_ore", 4)
	PlayerData.add_item(&"hearthbread", 3)
	PlayerData.gold = 37
	Stash.deposit_gold(12)
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 600:
		await process_frame
		if current_scene and current_scene.get_node_or_null("StashMenu"):
			break
	await _frames(60)
	var main := current_scene
	var player: Node3D = main.find_child("PlayerController", true, false).get_parent()
	var ctl := player.get_node("PlayerController")
	# Stand near the Stash House, looking along the street.
	var door := main.find_child("StashHouse_Door", true, false) as Node3D
	if door:
		player.global_position = door.global_position + Vector3(9, 0.5, 14)
		ctl._yaw = PI * 0.85
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var hud: EssentialsHud = main.get_node("EssentialsHud")
	hud.pin = player.global_position + Vector3(-60, 0, -120)
	await _frames(40)
	hud.tip("stash", Tips.title("stash"), Tips.text("stash"), true)
	await _frames(40)
	hud.show_saving()
	await _frames(15)
	await _shot("compass")
	var sm: StashMenu = main.get_node("StashMenu")
	sm.open()
	await _frames(30)
	await _shot("stash")
	sm.close()
	await _frames(20)
	var ess: Node = root.get_node("Essentials")
	ess.panel.open("Keys")
	await _frames(10)
	await _shot("keys")
	ess.panel._show("Accessibility")
	await _frames(10)
	await _shot("accessibility")
	ess.panel.close()
	EssentialsSettings.set_value("colorblind", 2)
	await _frames(10)
	await _shot("deuteranopia")
	EssentialsSettings.set_value("colorblind", 0)
	SaveGame.erase()
	quit()
