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
	var keep := {}
	for k in ["songs_favorite", "songs_off", "song_repeat"]:
		keep[k] = EssentialsSettings.get_value(k)
		EssentialsSettings.set_value(k, EssentialsSettings.DEFAULTS[k])
	var m: MusicDirector = root.get_node("Essentials").music
	for s in Songbook.SONGS:
		ok(m._file_for(s.id) != "", "%s has its recording" % s.title)
	Songbook.play("ledge_jig")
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
	# The playlist.
	var heard := {}
	var twice := false
	var last: String = Songbook.song()
	for i in 200:
		Songbook.next()
		twice = twice or Songbook.song() == last
		last = Songbook.song()
		heard[last] = int(heard.get(last, 0)) + 1
	ok(heard.size() == 10, "all ten songs come round")
	ok(not twice, "never one twice running")
	Songbook.set_favorite("old_stone", true)
	ok(Songbook.set_on("masons_reel", false) and Songbook.set_on("ledge_jig", false), "songs can be switched off")
	heard.clear()
	for i in 270:
		Songbook.next()
		heard[Songbook.song()] = int(heard.get(Songbook.song(), 0)) + 1
	ok(not heard.has("masons_reel") and not heard.has("ledge_jig"), "a song that is off never comes round")
	ok(heard["old_stone"] > heard["haven"] * 1.6, "a favorite comes round more often (%d to %d)" % [heard["old_stone"], heard["haven"]])
	EssentialsSettings._loaded = false      # as if the game had been closed
	ok(Songbook.is_favorite("old_stone") and not Songbook.is_on("ledge_jig"), "favorites and switches are remembered")
	Songbook.play("moonwell")
	Songbook.set_repeat(true)
	ok(Songbook.repeating() == "moonwell" and Songbook.song() == "moonwell", "repeat keeps the song")
	Songbook.set_on("moonwell", false)
	ok(Songbook.repeating() == "" and Songbook.song() != "moonwell", "switching off the song that plays moves on")
	for id in Songbook.all_ids():
		Songbook.set_on(id, false)
	ok(Songbook.playlist().size() == 1, "the last song can't be switched off")
	Songbook.next()
	ok(Songbook.song() == Songbook.playlist()[0], "one song alone just plays on")
	for id in Songbook.all_ids():
		Songbook.set_on(id, true)
	# Moving on by itself: only when the song has run its course.
	m.mood = "calm"
	var p: AudioStreamPlayer = m._players[m._active]
	Songbook.play("haven")
	p.stream = m._stream("haven")
	m._song_from = Time.get_ticks_msec() - 100000
	m._next_song()
	ok(Songbook.song() == "haven", "haven (70 s) is still on after 100 s")
	m._song_from = Time.get_ticks_msec() - 139000
	m._next_song()
	ok(Songbook.song() != "haven", "and gives way at the end of its second time through")

	var menu: SongbookMenu = current_scene.get_node("SongbookMenu")
	m.mood = "calm"
	menu.hosts.set("intro_active", true)
	ok(not menu.can_open(), "not during the intro")
	menu.hosts.set("intro_active", false)
	var player: Node3D = m._local_player()
	player.global_position = stand.to_global(Vector3(0, 0.3, PlayersStand.R + 1.1))
	await physics_frame
	menu.hosts.set("_look", 0)
	menu.hosts._update_prompt()
	var cur: Dictionary = menu.hosts.get("_current")
	ok(not cur.is_empty() and String(cur.text.call()) == "Choose the town's music", "the stand offers its prompt")
	if not cur.is_empty():
		menu.hosts.set("_busy", true)     # as OutpostHosts does while it runs one
		cur.run.call()
		menu.hosts.set("_busy", false)
	ok(menu.is_open, "using the stand opens the songbook")
	(menu._rows["moonwell"].play as Button).pressed.emit()
	ok(Songbook.song() == "moonwell" and m.pick_track("calm") == "moonwell", "clicking a song plays it")
	(menu._rows["haven"].heart as Button).pressed.emit()
	(menu._rows["last_light"].switch as Button).pressed.emit()
	ok(Songbook.is_favorite("haven") and not Songbook.is_on("last_light"), "the heart and the switch work")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu._input(esc)
	ok(not menu.is_open, "Esc closes it")
	ok(InputMap.has_action("songbook"), "the key is bound")
	m.mood = "fight"
	ok(not menu.can_open(), "not in the middle of a duel")
	for k in keep:
		EssentialsSettings.set_value(k, keep[k])
	EssentialsSettings.save()
	SaveGame.erase()
	print("songbook_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
