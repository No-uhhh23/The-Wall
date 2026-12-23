extends SceneTree
## The night the Accord fails (Act II, chapter 8), picked up at the raid as from a
## save: the zone's name and the minimap's rim say so, and say safe again after it.
##   xvfb-run -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1280x720 --script res://tests/raid_zone_test.gd -- [OUTDIR]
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
	var journey := root.get_node("Journey")
	var mq: Script = load("res://scripts/story/main_quest.gd")
	var before: Array = [mq.AFTER] + mq.ORDER.slice(0, mq.ORDER.find(&"mq8_eyes_open"))
	for id: StringName in before:
		journey.start_quest(id)
		for st: Dictionary in journey.quests[String(id)].steps:
			st.done = true
		journey.quests[String(id)].state = "done"
	journey.start_quest(&"mq8_eyes_open")
	journey.quests["mq8_eyes_open"].steps[0].done = true
	PlayerData.add_item(&"spark_frost", 1)
	journey.save()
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
	var story: Node = main.get_node("StoryOutpost")
	var hosts: Node = story.hosts
	var at := func() -> String: return String(mq.current().get("key", ""))
	Combat.health_of(main.player).invulnerable = true
	ok(at.call() == "mq8_eyes_open/hold_shrine", "at the raid: " + at.call())
	ok(await _until(func() -> bool: return Combat.accord_failing, 60.0), "the Accord fails")
	ok(await _until(func() -> bool: return label.text == "THE ACCORD HAS FAILED" and label.modulate.a > 0.95, 20.0), "the name says so: " + label.text)
	ok(label.modulate.r > label.modulate.g, "in red")
	await _until(func() -> bool: return map._danger, 10.0)
	ok(map._danger, "the rim is red")
	var essentials: Node = main.get_node("EssentialsHud")
	ok(not (essentials._tip.modulate.a > 0.0 and essentials._tip_title.text == Tips.title("outpost").to_upper()), "no card calls the outpost safe tonight")
	await _shot("raid")
	var fell := 0
	var t0 := Time.get_ticks_msec()
	while at.call() == "mq8_eyes_open/hold_shrine" and Time.get_ticks_msec() - t0 < 90000:
		await process_frame
		for r: Variant in story._raiders.duplicate():
			if is_instance_valid(r) and not Combat.is_dead(r):
				Combat.health_of(r).take_damage(99999.0, main.player, {})
				fell += 1
	ok(at.call() == "mq8_eyes_open/face_vesper", "the Shrine is held (%d felled)" % fell)
	ok(label.text == "THE ACCORD HAS FAILED" and map._danger, "still no safe ground until Vesper has gone")
	await _until(func() -> bool: return is_instance_valid(story._vesper) and not story._busy, 30.0)
	main.player.global_position = story._vesper.global_position + Vector3(1.6, 0.4, 0)
	story._vesper_at_shrine()
	ok(await _until(func() -> bool:
		var d: Node = hosts.dialogue
		if d.is_open:
			if d._waiting_choice:
				d._picked.emit(0)
			else:
				d._finish_typing()
				d._advanced.emit()
		return at.call() == "mq8_eyes_open/tell_odric", 120.0), "Vesper goes, the Accord holds: " + at.call())
	ok(await _until(func() -> bool: return label.text == "OUTPOST - SAFE ZONE" and label.modulate.a > 0.95, 20.0), "the name says safe again: " + label.text)
	ok(label.modulate.g > label.modulate.r, "in green")
	await _until(func() -> bool: return not map._danger, 10.0)
	ok(not map._danger, "the rim is gold")
	await _shot("after")
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
