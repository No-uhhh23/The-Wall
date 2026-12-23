extends SceneTree
## The zone's name shows on entering or leaving the safe zone, then fades.
##   xvfb-run -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1280x720 --script res://tests/zone_name_test.gd -- [OUTDIR]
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
	var map: Minimap = main.get_node("EssentialsHud").minimap
	ok(await _until(func() -> bool: return label.modulate.a > 0.95, 20.0) and "SAFE" in label.text, "the safe zone's name shows on arrival: " + label.text)
	ok(await _until(func() -> bool: return label.modulate.a <= 0.0, 60.0), "then it fades")
	ok(label.visible, "the clock keeps its cue")
	await _until(func() -> bool: return map.visible, 10.0)
	ok(not map._danger, "gold rim inside")
	var home: Vector3 = main.player.global_position
	var zone: Node3D = main.get_node("Outpost/SafeZone")
	main.player.global_position = zone.global_position + Vector3(0, 90, 0)     # up out of the box
	main.player.set_physics_process(false)
	ok(await _until(func() -> bool: return label.modulate.a > 0.95, 20.0) and label.text == "OUTSIDE THE SAFE ZONE", "leaving says so: " + label.text)
	ok(label.modulate.r > label.modulate.g, "in red")
	await _until(func() -> bool: return map._danger, 5.0)
	await _shot("zone_left")
	ok(await _until(func() -> bool: return label.modulate.a <= 0.0, 90.0), "then it fades too")
	ok(map._danger, "and the minimap's rim stays red")
	await _shot("zone_faded")
	main.player.global_position = home
	main.player.set_physics_process(true)
	ok(await _until(func() -> bool: return label.modulate.a > 0.95, 20.0) and label.text.begins_with("OUTPOST"), "coming back shows the safe zone again")
	await _until(func() -> bool: return not map._danger, 5.0)
	ok(not map._danger, "gold rim again")
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
