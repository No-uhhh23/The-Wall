extends SceneTree
## The outpost's songbook: every song is there, a pick is what plays, the
## players move on by themselves, and the stand and the key both open the list.
##   godot --headless --path . --script res://tests/songbook_test.gd

var fails := 0


func ok(v: bool, what: String) -> void:
	print(("  ok    " if v else "  FAIL  ") + what)
	if not v:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var before: String = Songbook.choice()
	var m: MusicDirector = root.get_node("Essentials").music
	for s in Songbook.SONGS:
		ok(m._file_for(s.id) != "", "%s has its recording" % s.title)
	for row in Songbook.HOURS:
		for id in row[1]:
			ok(not Songbook.info(id).is_empty(), "hour %s knows %s" % [row[0], id])
	Songbook.choose("ledge_jig")
	ok(m.pick_track("calm") == "haven", "outside the outpost it is always haven")
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	var stand: Node3D = null
	for i in 3000:
		await process_frame
		stand = current_scene.get_node_or_null("PlayersStand") if current_scene else null
		if stand:
			break
	for i in 20:
		await physics_frame
	ok(stand != null and stand.get_child_count() > 1, "the stand is built")
	ok(m.in_outpost() and m.pick_track("calm") == "ledge_jig", "the picked song plays in the outpost")
	Songbook.choose(Songbook.DAY)
	WorldTime.set_time(1, 23.0)
	var night: String = Songbook.song()
	ok(night in Songbook.for_hour(23.0), "at night the players choose a night song (%s)" % night)
	Songbook.next()
	ok(Songbook.song() != night, "and then another")
	Songbook.choose(Songbook.SHUFFLE)
	var last: String = Songbook.song()
	var twice := false
	for i in 40:
		Songbook.next()
		twice = twice or Songbook.song() == last
		last = Songbook.song()
	ok(not twice, "shuffle never plays one twice running")
	Songbook.choose("not_a_song")
	ok(Songbook.choice() == Songbook.DAY, "an unknown choice falls back to the hour")

	var menu: SongbookMenu = current_scene.get_node("SongbookMenu")
	m.mood = "calm"
	menu.hosts.set("intro_active", true)
	ok(not menu.can_open(), "not during the intro")
	menu.hosts.set("intro_active", false)
	var player: Node3D = m._local_player()
	player.global_position = stand.to_global(Vector3(0, 0.3, PlayersStand.R + 1.1))
	await physics_frame
	menu.hosts._update_prompt()
	var cur: Dictionary = menu.hosts.get("_current")
	ok(not cur.is_empty() and String(cur.text.call()) == "Choose the town's music", "the stand offers its prompt")
	if not cur.is_empty():
		menu.hosts.set("_busy", true)     # as OutpostHosts does while it runs one
		cur.run.call()
		menu.hosts.set("_busy", false)
	ok(menu.is_open, "using the stand opens the songbook")
	(menu._rows["moonwell"] as Button).pressed.emit()
	ok(Songbook.choice() == "moonwell" and m.pick_track("calm") == "moonwell", "clicking a song picks it")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu._input(esc)
	ok(not menu.is_open, "Esc closes it")
	ok(InputMap.has_action("songbook"), "the key is bound")
	m.mood = "fight"
	ok(not menu.can_open(), "not in the middle of a duel")
	Songbook.choose(before)
	SaveGame.erase()
	print("songbook_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
