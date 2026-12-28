extends SceneTree
## The bells of the best moments (Moments): each once and with its words, the bigger one of two
## at once, in the key of the music, softer than a blow, and none for a save being read.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/moments_test.gd      (real time)

var bad := 0
var longest := 0.0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	bad += int(not good)


func _names() -> Array:
	return Moments.played.map(func(p: Array) -> String: return p[0])


func _wait(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame


## Loudest the effects channel gets in `sec` seconds, dB.
func _peak(sec: float) -> float:
	var bus := AudioServer.get_bus_index("SFX")
	var top := -99.0
	var until := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame
		top = maxf(top, maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0)))
	return top


func _quiet() -> void:
	await _wait(3.2)
	Moments.played.clear()


func _run() -> void:
	SaveGame.intro_done = true
	GameSettings.load_and_apply()
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.2)
	while root.get_node("Loading").get("busy"):
		await process_frame
	await _wait(6.0)
	ok(Moments.played.is_empty(), "nothing for arriving with a save %s" % [_names()])
	for n: String in Moments.ALL:
		ok(ResourceLoader.exists(Moments.DIR % n), "there is a recording of '%s'" % n)
	var me := current_scene.get_node("Player")
	var bar: SkillBar = root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is SkillBar)[0]
	var c := Combat.combatant_of(me)

	# ---- each with its words
	root.get_node("Quests" if root.has_node("Quests") else "SideQuests").said.emit("Moth Season: done.\n40 gold", &"quest")
	for i in 900:
		if not _names().is_empty():
			break
		await process_frame
	ok(_names() == ["quest"] and Notices.told.any(func(t: String) -> bool: return t.contains("Moth Season")), "an errand done, once, with its notice %s" % [_names()])
	await _quiet()
	root.get_node("Quests" if root.has_node("Quests") else "SideQuests").said.emit("New: Something else")
	await _wait(5.0)
	ok(_names().is_empty(), "a new errand is only told %s" % [_names()])

	c._last_action_msec = Combat.now_msec() + 2000
	bar.banner("Level 9", "1 skill point to spend", "level")
	bar._held = true               # as when a story title was in the way
	await _wait(1.0)
	ok(_names().is_empty() and SkillBar.telling(), "a level that waits for a fight to end makes no sound yet")
	c._last_action_msec = -100000
	await _wait(1.0)
	ok(_names() == ["level"], "and rings when it is told %s" % [_names()])
	await _quiet()

	Combat.events.duel_ended.emit(me, null, {"a": me, "b": null})
	await _wait(1.0)
	ok(_names() == ["won"], "a duel won %s" % [_names()])
	await _quiet()
	Combat.events.duel_ended.emit(null, me, {"a": me, "b": null})
	await _wait(1.0)
	ok(_names() == ["lost"], "a duel lost %s" % [_names()])
	await _quiet()

	# ---- two at once
	Moments.ring("quest")
	Moments.ring("level")
	await _wait(2.0)
	ok(_names() == ["level"], "a level with an errand: only the level %s" % [_names()])
	await _quiet()
	Moments.ring("quest")
	await _wait(0.4)
	Moments.ring("chapter")
	Moments.ring("home")
	await _wait(0.4)
	ok(_names() == ["quest"], "a chapter lets the errand's bells end")
	await _wait(1.0)
	ok(_names() == ["quest", "chapter"] and Moments.played[1][1] - Moments.played[0][1] >= 1000, "and then rings %s" % [_names()])
	var music := AudioServer.get_bus_index("Music")
	var d: AudioEffectAmplify = Moments.Mix._find(music, "MomentHush")
	ok(is_equal_approx(d.volume_db, Moments.Mix.HUSH_DB), "the music steps back 3 dB (%.1f)" % d.volume_db)
	await _wait(5.0)
	ok(is_zero_approx(d.volume_db), "and comes back (%.1f)" % d.volume_db)

	# ---- the key
	var m: Node = get_first_node_in_group("music_director")
	var keys: Dictionary = Moments._keys
	var songs: Array = (BeyondSongs.ROAD + BeyondSongs.FIGHTS + [BeyondSongs.BOSS]).map(func(x: Dictionary) -> String: return x.id)
	ok(songs.all(func(id: String) -> bool: return Moments._line(id) != ""), "a key for every song beyond (%d)" % songs.size())
	var p: AudioStreamPlayer = m._players[m._active]
	p.stream = load("res://audio/music/last_light.ogg")
	p.set_meta("track", "last_light")
	p.volume_db = -10.0
	p.play(41.0)
	await _wait(0.1)
	var want: int = String(keys.last_light).unicode_at(5) - 65
	ok((Moments._semitones() - want) % 12 == 0 and absi(Moments._semitones()) <= 6, "in the key of the song at 41 s (%s: %d half tones)" % [String(keys.last_light)[5], Moments._semitones()])
	p.stop()
	ok(Moments._semitones() == 0, "in C when there is no music")

	# ---- how loud, and what it costs
	for l in root.find_children("*", "AudioStreamPlayer3D", true, false):
		(l as AudioStreamPlayer3D).stop()
	var blow := -99.0
	for i in 6:
		CombatSounds.play_2d("hit_slash")
		blow = maxf(blow, await _peak(0.7))
	print("     a sword blow: %.1f dB" % blow)
	for n: String in Moments.ALL:
		await _quiet()
		var t0 := Time.get_ticks_usec()
		Moments._next = n
		Moments._play()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		longest = maxf(longest, ms)
		var top := await _peak(1.6)
		ok(top < blow - 3.5 and top > blow - 14.0, "'%s' %.1f dB, %.1f under a blow (%.2f ms)" % [n, top, blow - top, ms])
	ok(longest < 2.0, "starting one takes %.2f ms at most" % longest)
	print("RESULT %s, %d failed" % ["OK" if bad == 0 else "BAD", bad])
	OS.kill(OS.get_process_id())
