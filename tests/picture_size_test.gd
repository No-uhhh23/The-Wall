extends SceneTree
## The automatic picture size (PictureSize) with made-up graphics times: it steps down, settles, never swings,
## and leaves a chosen size alone. Seconds:
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script res://tests/picture_size_test.gd

var fails := 0


func ok(good: bool, what: String) -> void:
	if not good:
		fails += 1
	print("%s  %s" % ["ok  " if good else "FAIL", what])


## Plays `minutes` with a card that needs full_ms(time) at 1080 lines, a share `still` of it whatever the size.
## Returns [changes, seconds of the first one, shortest time between two].
func play(p: PictureSize, minutes: float, full_ms: Callable, still := 0.3, curtain_every := 0.0, fighting := false) -> Array:
	var changes := 0
	var first := -1.0
	var last := -INF
	var apart := INF
	var t := 0.0
	var dt := 1.0 / 50.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	while t < minutes * 60.0:
		t += dt
		var share := p.share(p.step)
		p.look(float(full_ms.call(t)) * (still + (1.0 - still) * share * share) * rng.randf_range(0.85, 1.15), dt)
		var curtain := curtain_every > 0.0 and fmod(t, curtain_every) < dt
		if p.wanted != p.step and p.may_change(curtain, fighting):
			p.take()
			changes += 1
			if first < 0.0:
				first = t
			if not curtain:
				apart = minf(apart, t - last)
			last = t
	return [changes, first, apart]


func _initialize() -> void:
	await process_frame
	var p := PictureSize.new()
	var r := play(p, 30, func(_t: float) -> float: return 11.0)
	ok(r[0] == 0 and p.step == 0, "a card with time to spare: nothing changes")

	p = PictureSize.new()
	r = play(p, 30, func(_t: float) -> float: return 17.5)
	ok(p.step == 1 and r[0] == 1 and r[1] < 15.0, "17.5 ms: 900 lines within 15 s, one change in 30 min %s" % [r])

	p = PictureSize.new()
	r = play(p, 30, func(_t: float) -> float: return 27.0)
	ok(p.step == 2 and r[0] <= 2, "27 ms, as in Noah's log: 720 lines, then rest %s" % [r])

	p = PictureSize.new()
	r = play(p, 40, func(t: float) -> float: return 27.0 if t < 600.0 else 9.0)
	ok(p.step == 0 and r[0] <= 4, "slow for ten minutes, then fast again: back to 1080 %s" % [r])

	p = PictureSize.new()
	r = play(p, 120, func(t: float) -> float: return 17.0 if fmod(t, 240.0) < 120.0 else 9.0)
	ok(r[0] <= 14 and r[2] >= PictureSize.APART, "slow and fast by turns for two hours: seldom changes, never two in a minute %s" % [r])

	var worst := 0
	for ms: float in [14.0, 14.6, 15.0, 15.4, 16.0, 18.0, 20.0, 22.0, 25.0, 40.0]:
		for still: float in [0.0, 0.3, 0.6]:
			p = PictureSize.new()
			r = play(p, 20, func(_t: float) -> float: return ms, still)
			worst = maxi(worst, r[0])
	ok(worst <= 2, "steady cards of every speed: at most two changes, then still (%d)" % worst)

	p = PictureSize.new()
	r = play(p, 10, func(_t: float) -> float: return 27.0, 0.3, 0.0, true)
	ok(r[0] == 0 and p.wanted > 0, "in a fight it waits")
	r = play(p, 1, func(_t: float) -> float: return 27.0, 0.3, 20.0, true)
	ok(p.step > 0, "and takes the next curtain")

	ok(is_equal_approx(PictureSize.budget_for(0, 144.0), 15.0) and is_equal_approx(PictureSize.budget_for(30, 60.0), 30.0), "a frame limit of 30 gives twice the time")

	# the settings around it
	var cf := ConfigFile.new()
	cf.set_value("settings", "render_cap", 2)
	cf.save(GameSettings.PATH)
	GameSettings._load()
	ok(GameSettings.automatic_size(), "old settings with the old default become Automatic")
	GameSettings.set_value("render_cap", 2)
	GameSettings.save()
	GameSettings._load()
	ok(not GameSettings.automatic_size(), "1080p chosen from now on stays 1080p")
	cf = ConfigFile.new()
	cf.set_value("settings", "render_cap", 1)
	cf.save(GameSettings.PATH)
	GameSettings._load()
	ok(int(GameSettings.get_value("render_cap")) == 1, "1440p chosen long ago stays")
	for h: int in [480, 648, 720, 760, 900, 1080, 1440, 2160, 2813]:
		var least: int = {2160: 800, 2813: 800}.get(h, h if h < 792 else 720)      # never stretched more than 2.7 times
		root.size = Vector2i(h * 16 / 9, h)
		GameSettings.set_value("render_cap", GameSettings.AUTOMATIC)
		p = PictureSize.new()
		p._fresh()
		var seen: Array[int] = []
		for i in p.lines.size():
			GameSettings.set_auto_share(p.share(i))
			seen.append(roundi(BigScreen.drawn(root).scaling_3d_scale * BigScreen.lines(root)))
		var good := seen == p.lines and seen[-1] == least and seen[0] == mini(h, 1080)
		ok(good, "a window of %d lines: draws %s, as the log says" % [h, seen])
		r = play(p, 10, func(_t: float) -> float: return 40.0)
		ok(p.lines[p.step] == least and r[0] == signi(p.lines.size() - 1), "   and with a slow card %d, after %d change(s)" % [p.lines[p.step], r[0]])
	ok(root.disable_3d and BigScreen.drawn(root) != root and BigScreen.lines(root) <= 2162, "bigger than 4K: the land is drawn at 4K's size (%d lines)" % BigScreen.lines(root))
	BigScreen.show_land(root, false)
	BigScreen.show_land(root, true)
	ok(root.disable_3d, "and only once after a curtain")
	root.size = Vector2i(3840, 2160)
	ok(not root.disable_3d and BigScreen.drawn(root) == root, "back at 4K the window draws it itself")
	GameSettings.set_value("render_cap", 1)
	GameSettings.save_soon()
	await create_timer(0.7).timeout
	GameSettings._load()
	ok(int(GameSettings.get_value("render_cap")) == 1, "a size chosen in the game's menu is kept")
	GameSettings.set_value("render_cap", GameSettings.AUTOMATIC)
	GameSettings.set_auto_share(720.0 / 1080.0)
	GameSettings.set_value("render_cap", 2)
	ok(is_equal_approx(root.scaling_3d_scale, 0.5), "a chosen size is left alone (%.3f)" % root.scaling_3d_scale)
	GameSettings.set_value("render_cap", GameSettings.AUTOMATIC)
	ok(absf(root.scaling_3d_scale * 2160.0 - 720.0) < 1.0, "Automatic draws 720 of 2160 lines (%.3f)" % root.scaling_3d_scale)

	p = PictureSize.new()
	var from := Time.get_ticks_usec()
	for i in 100000:
		p.look(12.0, 0.016)
	print("one frame costs %.2f microseconds" % ((Time.get_ticks_usec() - from) / 100000.0))
	print("PICTURE SIZE %s" % ("PASSED" if fails == 0 else "FAILED: %d" % fails))
	OS.kill(OS.get_process_id())
