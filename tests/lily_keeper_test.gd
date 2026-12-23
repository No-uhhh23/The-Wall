extends SceneTree
## With any other class, Lily keeps the town apothecary herself.
##   godot --headless --audio-driver Dummy --path . --script res://tests/lily_keeper_test.gd
## "-- --shot=<file.jpg>" with a window saves a picture of her at the counter.

var fails := 0


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	load("res://scripts/characters/player_choice.gd").class_id = "life"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	if not main.is_built:
		await main.built
	var home: Node3D = main.get_node("ApothecaryHome")
	ok(home.get_node_or_null("ApothecaryWork") == null and home.herb_spots.size() > 600, "the garden is there, and not the player's to work")
	var lily: Node3D = null
	load("res://scripts/time/world_time.gd").set_time(1, 11.0)
	var end := Time.get_ticks_msec() + 15000
	while lily == null and Time.get_ticks_msec() < end:
		main.player.global_position = home.arrival   # the arrival scene would move them
		await process_frame
		lily = main.get_node_or_null("Merchant_apothecary")
		if lily and not lily.visible:      # still being built, out of sight
			lily = null
	ok(lily != null and lily.display_name == "Lily" and lily.class_id == "apothecary" and lily.sex == "female", "Lily keeps the shop")
	if lily:
		ok(absf(home.to_local(lily.global_position).x) < 4.5 and absf(home.to_local(lily.global_position).z) < 4.0, "behind her own counter")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot=") and lily:
			await create_timer(2.0).timeout
			var cam := Camera3D.new()
			main.add_child(cam)
			cam.global_position = home.from_door(Vector3(0.6, 1.7, -0.7))
			cam.look_at(lily.global_position + Vector3(0, 1.1, 0))
			cam.make_current()
			for i in 25:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(a.trim_prefix("--shot="), 0.88)
	print("RESULT lily: %d failed" % fails)
	quit(1 if fails else 0)
