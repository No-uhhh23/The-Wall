extends SceneTree
## Coming home through a gate: what the screen says fits together. The zone's name
## agrees with the minimap's rim, the homecoming card covers no other text, and two
## quests through one gate make one mark on the compass.
##   xvfb-run -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1280x720 --script res://tests/hud_agree_test.gd -- [OUTDIR]
## Uses (and erases) the save slot.

var fails := 0
var out := ""


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += int(not cond)


## Runs until `f` is true; false after `most` seconds.
func _until(f: Callable, most: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < most * 1000.0:
		await process_frame
		if f.call():
			return true
	return false


func _shot(name: String) -> void:
	if out == "":
		return
	root.disable_3d = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	root.disable_3d = true


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	root.get_node("Journey").set("intro_pending", false)
	var spawn: StringName = BeyondTravel.SPAWNS.keys().filter(func(k: StringName) -> bool: return GateLocks.is_open(k))[0]
	BeyondTravel.last_spawn = spawn
	root.disable_3d = true
	change_scene_to_file("res://scenes/main.tscn")
	await _until(func() -> bool: return current_scene != null and current_scene.get_node_or_null("EssentialsHud") != null, 240.0)
	var main := current_scene
	var loading := root.get_node("Loading")
	await _until(func() -> bool:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var k := InputEventKey.new()
		k.physical_keycode = KEY_ENTER
		k.pressed = true
		root.push_input(k)
		return loading._curtain == null, 60.0)
	var label: Label = main.zone_label
	var hud: EssentialsHud = main.get_node("EssentialsHud")
	var map := hud.minimap
	await _until(func() -> bool: return map.visible, 15.0)
	ok(main.player.global_position.z < -320.0, "home in the cave, at z %.0f" % main.player.global_position.z)
	ok(await _until(func() -> bool: return label.modulate.a > 0.95, 20.0), "a zone name shows: " + label.text)
	ok(label.text == "OUTSIDE THE SAFE ZONE" and map._danger, "it says outside, and the rim is red")
	ok(label.position.x + label.get_minimum_size().x < hud._strip.position.x, "the name keeps clear of the compass")
	for i in 2:                 # a story mark and a side quest's, both to the same gate
		var m := Marker3D.new()
		m.set_meta("compass_label", "Old Lantern")
		m.set_meta("compass_at", main.player.global_position + Vector3(0, 0, 60))
		m.add_to_group("compass_markers")
		main.add_child(m)
	hud._scan()
	ok(hud._markers.filter(func(m: Dictionary) -> bool: return m.label == "Old Lantern").size() == 1, "one Old Lantern on the compass")
	var hint: Label
	for l: Label in main.player.find_children("*", "Label", true, false) + main.find_children("*", "Label", true, false):
		if l.text.begins_with("LMB attack"):
			hint = l
	hint.self_modulate.a = 1.0
	await _shot("cave")          # the first picture is slow: not while the card counts its seconds
	Chronicle.start_trip(String(spawn))
	for id in PlayerData.SAMPLE_ITEMS.keys().slice(0, 6):
		PlayerData.add_item(id, 2)
	Chronicle.end_trip_home()
	var card: CanvasLayer = load("res://scripts/chronicle/homecoming_card.gd").new()
	card.trip = Chronicle.pending_card
	main.add_child(card)
	ok(await _until(func() -> bool: return card._panel.modulate.a > 0.95, 20.0), "the homecoming card is up")
	ok(not card._panel.get_global_rect().intersects(map.get_global_rect()), "it keeps clear of the minimap")
	await _until(func() -> bool: return hint.modulate.a <= 0.0, 5.0)
	ok(hint.modulate.a <= 0.0, "the controls list made way for it")
	await _shot("homecoming")
	card.close()
	ok(await _until(func() -> bool: return hint.modulate.a >= 1.0, 10.0), "and may come back after it")
	main.player.global_position = main.outpost.town.to_global(main.LOOKOUT_SPAWN)
	ok(await _until(func() -> bool: return label.text.begins_with("OUTPOST"), 20.0), "walking out into the outpost: " + label.text)
	await _until(func() -> bool: return not map._danger, 5.0)
	ok(not map._danger, "and the rim is gold")
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
