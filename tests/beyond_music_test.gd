extends SceneTree
## The music beyond the Wall: two playlists of its own, a fight that comes in on the
## beat, heats up, cools down and ends on a barline, and never the same one twice.
##   godot --headless --path . --script res://tests/beyond_music_test.gd

var fails := 0
var m: MusicDirector
var worst := [0, ""]


func ok(v: bool, what: String) -> void:
	print(("  ok    " if v else "  FAIL  ") + what)
	if not v:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return test.call()


func _length(id: String) -> float:
	return m._stream(id).get_length()


func _run() -> void:
	await process_frame
	var keep := {}
	for k in ["songs_favorite", "songs_off", "song_repeat"]:
		keep[k] = EssentialsSettings.get_value(k)
		EssentialsSettings.set_value(k, EssentialsSettings.DEFAULTS[k])
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	m = root.get_node("Essentials").music
	# --- Files and numbers
	for s: Dictionary in BeyondSongs.ROAD:
		ok(m._file_for(s.id) != "" and _length(s.id) > 100.0, "%s: %.0f s" % [s.title, _length(s.id)])
	for s: Dictionary in BeyondSongs.FIGHTS + [BeyondSongs.BOSS]:
		var layers := 3 if s == BeyondSongs.BOSS else 2
		var len := _length(s.id + "_1")
		var bars := float(s.bars)
		var bar := m._bar_of(s.id)
		ok(bar > 0.8 and bar < 4.5, "%s: %.0f s, bars of %.3f s" % [s.title, len, bar])
		for i in layers:
			ok(absf(_length("%s_%d" % [s.id, i + 1]) - len) < 0.001, "layer %d is just as long" % (i + 1))
		for u: Array in s.up:
			ok(u[1] <= roundf(bars), "key change within the piece")
		for e in s.get("enter", []):
			ok(e < roundf(bars), "entrance within the piece")
		ok(m._file_for(s.id + "_end") != "", "it has an ending")
		if s.has("enter"):
			var beats: float = _length(s.id + "_hunt") / (bar / float(s.beats))
			ok(absf(beats - roundf(beats)) < 0.1, "its hunt is %.2f beats" % beats)
	# --- Separate lists
	var town := Songbook.all_ids()
	ok(not (BeyondSongs.ids(BeyondSongs.ROAD) + BeyondSongs.ids(BeyondSongs.FIGHTS)).any(func(i: String) -> bool: return i in town), "nothing is shared with the outpost")
	var heard := {}
	var twice := false
	var last := ""
	for i in 300:
		var r := BeyondSongs.next_road(false)
		twice = twice or r == last
		last = r
		heard[r] = true
	ok(not twice and heard.size() == 4 and not heard.has("night_without_walls"), "by day four road pieces take turns: %s" % [heard.keys()])
	var dire := 0
	for i in 300:
		var f := BeyondSongs.next_fight(i % 2 == 0)
		twice = twice or f == last
		last = f
		BeyondSongs.heard(f)
		dire += int(BeyondSongs.info(f).dire == (i % 2 == 0))
	ok(not twice and dire == 300, "a fight never has the last one's music, and dire is dire (%d of 300)" % dire)
	for id in BeyondSongs.ids(BeyondSongs.ROAD):
		BeyondSongs.set_on(id, false)
	ok(BeyondSongs.playlist(BeyondSongs.ROAD).size() == 1 and Songbook.playlist().size() == 10, "one road piece always stays on, and the outpost's ten are untouched")
	for id in BeyondSongs.ids(BeyondSongs.ROAD):
		BeyondSongs.set_on(id, true)
	# --- Out there
	BeyondTravel.pending_spawn = &"verdant_gate"
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	var p: Node3D = null
	for i in 1200:
		await create_timer(0.25).timeout
		p = m._local_player()
		if p and m.region() >= 0 and current_scene.get("ready_to_play") == true:
			break
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var h := Combat.health_of(p)
	h.invulnerable = true
	PlayerData.gold = 0
	PlayerData.bag = []
	m._worth_msec = -100000
	process_frame.connect(func() -> void:      # nobody else gets to start a fight here
		for b in get_nodes_in_group("mobs") + get_nodes_in_group("bosses"):
			if not b.is_queued_for_deletion():
				b.queue_free())
	await process_frame
	m.set_process(false)       # run by hand, with a stopwatch: changing music must never hold up a frame
	process_frame.connect(func() -> void:
		var from := Time.get_ticks_usec()
		m._process(root.get_process_delta_time())
		var took := Time.get_ticks_usec() - from
		if took > worst[0]:
			worst = [took, m.mood + " " + m.track])
	m._last_fight_msec = -100000
	ok(await _until(func() -> bool: return m.mood == "wild" and m.track == m.pick_track("wild"), 40.0), "walking: %s (%s wanted, last blow %d ms ago by %s)" % [m.track, m.pick_mood(), Time.get_ticks_msec() - m._last_fight_msec, m._foe])
	ok(await _until(func() -> bool: return m._streams.has(m._fight[false] + "_2") and m._streams.has(m._fight[true] + "_2"), 20.0), "the next fights are read before anybody strikes: %s" % [m._fight])
	# The land's theme runs out, a rest, and a road piece follows it.
	m._played = 10000.0
	await _until(func() -> bool: return m._rest_t > 0.0, 3.0)
	m._rest_t = 0.6
	ok(await _until(func() -> bool: return m.mood == "wild" and m.track in BeyondSongs.ids(BeyondSongs.ROAD), 8.0), "then a piece for the road: %s" % m.track)
	m._played = 10000.0
	await _until(func() -> bool: return m._rest_t > 0.0, 3.0)
	m._rest_t = 0.6
	ok(await _until(func() -> bool: return m.track.begins_with("vale") or m.track.ends_with("_day") or m.track.ends_with("_night"), 8.0), "and the land again: %s" % m.track)
	# --- A fight
	var foe := Node3D.new()
	current_scene.add_child(foe)
	m._on_hit(foe, p, 5.0, {})
	var t0 := Time.get_ticks_usec()
	ok(await _until(func() -> bool: return m.mood == "fight", 1.0), "a blow starts it after %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	var first: String = m.track
	var info := BeyondSongs.info(first)
	var bar := m._bar_of(first)
	ok(not info.is_empty() and not info.dire, "an ordinary fight: %s" % first)
	var mix: AudioStreamSynchronized = m._mixes[first]
	ok(mix.get_sync_stream_volume(1) < -50.0, "one layer to begin with")
	h.health = h.max_health * 0.15
	ok(m.heat() > MusicDirector.HEAT_ON, "nearly dead is hot (%.2f)" % m.heat())
	var hot_at := Time.get_ticks_msec()
	var keep_on := func() -> void: m._last_fight_msec = Time.get_ticks_msec()
	ok(await _until(func() -> bool:
		keep_on.call()
		return mix.get_sync_stream_volume(1) > -1.0, bar + 1.5), "the second layer is in after %d ms (a bar is %d)" % [Time.get_ticks_msec() - hot_at, bar * 1000])
	h.health = h.max_health
	m._hot_msec = -100000
	ok(await _until(func() -> bool:
		keep_on.call()
		return mix.get_sync_stream_volume(1) < -40.0, bar + 5.0), "and leaves when you are well again")
	# It ends on a barline, with its chord.
	m._fight_from = Time.get_ticks_msec() - 60000
	m._last_fight_msec = -100000
	ok(await _until(func() -> bool: return m.mood == "hush", bar + 2.0), "it ends")
	var off := fposmod(float(m._at[first]), bar)
	ok(minf(off, bar - off) < 0.12, "on a barline (%.3f s from one)" % minf(off, bar - off))
	ok(m._sting.playing and m._sting.stream == m._streams[first + "_end"], "with its own last chord")
	# Flares up again at once: the same piece goes on. Much later: another one.
	m._on_hit(foe, p, 5.0, {})
	await _until(func() -> bool: return m.mood == "fight", 2.0)
	ok(m.track == first, "again within the minute: it goes on")
	m._last_fight_msec = -100000
	await _until(func() -> bool: return m.mood == "hush", bar + 2.0)
	m._fight_ended = -1000000
	m._hush_t = 0.0
	await _until(func() -> bool: return m.mood == "wild", 4.0)
	await create_timer(1.5).timeout
	m._on_hit(foe, p, 5.0, {})
	await _until(func() -> bool: return m.mood == "fight", 2.0)
	ok(m.track != first, "another day, another fight: %s" % m.track)
	# --- Bosses
	m.set_boss(true, 1)
	ok(await _until(func() -> bool: return m.mood == "boss", 6.0) and m.track == BeyondSongs.BOSS.id and m._boss_db[1] < -50.0, "a boss: one layer")
	m.set_boss(true, 3)
	ok(await _until(func() -> bool: return m._boss_db[1] > -1.0 and m._boss_db[2] > -1.0, 5.0), "stage 3: all three (%s)" % [m._boss_db])
	m._last_fight_msec = Time.get_ticks_msec() - 3000
	m.set_boss(false)
	ok(await _until(func() -> bool: return m.mood == "hush", 4.0), "the boss falls and it is quiet, not another fight")
	# --- The book
	m._hush_t = 0.0
	m._last_fight_msec = -100000
	await _until(func() -> bool: return m.mood == "wild", 4.0)
	var menu: SongbookMenu = current_scene.get_node("SongbookMenu")
	ok(menu.wild and menu._rows.size() == 12, "the other book lists twelve pieces")
	menu.open()
	ok(menu.is_open, "it opens while you walk")
	(menu._rows["here_be_teeth"].play as Button).pressed.emit()
	ok(await _until(func() -> bool: return m.track == "here_be_teeth", 4.0), "a road piece plays when clicked")
	(menu._rows["not_today"].play as Button).pressed.emit()
	ok(await _until(func() -> bool: return m.track == "not_today" and m.mood == "fight", 4.0), "a fight can be tried out")
	ok(m._hot, "at full heat")
	menu.close()
	ok(await _until(func() -> bool: return m.mood != "fight", 4.0) and not m._at.has("not_today"), "and stops when the book closes")
	ok(worst[0] < 5000, "the music never took longer than %.1f ms of a frame (%s)" % [worst[0] / 1000.0, worst[1]])
	for k in keep:
		EssentialsSettings.set_value(k, keep[k])
	EssentialsSettings.save()
	print("beyond_music_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
