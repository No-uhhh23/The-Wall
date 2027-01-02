extends SceneTree
## Headless check of the game clock and the day/night rig.
##   godot --headless --path . --script res://tests/day_night_test.gd
## Uses (and erases) the save slot, like shops_test.

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	# --- The clock on its own -------------------------------------------------
	WorldTime.set_time(1, 12.0)
	ok(WorldTime.day() == 1 and absf(WorldTime.hour() - 12.0) < 0.01, "set_time works")
	ok(WorldTime.sun_direction(12.5).y > 0.6, "sun high at midday (%.2f)" % WorldTime.sun_direction(12.5).y)
	ok(WorldTime.sun_direction(0.5).y < -0.3, "sun down at midnight")
	ok(absf(WorldTime.sun_direction(WorldTime.SUNRISE).y) < 0.01, "sun on the horizon at sunrise")
	ok(absf(WorldTime.sun_direction(WorldTime.SUNSET).y) < 0.01, "sun on the horizon at sunset")
	ok(WorldTime.moon_direction(0.5).y > 0.3, "moon up at midnight")
	var was := WorldTime.open_side
	for side in [1.0, -1.0]:
		WorldTime.open_side = side
		var least := 1.0
		for q in 96:
			for d: Vector3 in [WorldTime.sun_direction(q * 0.25), WorldTime.moon_direction(q * 0.25)]:
				if d.y > -0.02:
					least = minf(least, d.z * side)
		ok(least > 0.2, "sun and moon never stand behind the Wall, %s (%.2f)" % ["in town" if side > 0.0 else "beyond", least])
	WorldTime.open_side = was
	ok(WorldTime.night_amount(12.0) < 0.01 and WorldTime.night_amount(1.0) > 0.99, "night amount 0 at noon, 1 at night")
	ok(WorldTime.is_night(22.0) and not WorldTime.is_night(9.0), "is_night")
	ok(WorldTime.part_of_day(7.0) == "Morning" and WorldTime.part_of_day(23.0) == "Night", "part of day names")
	ok(WorldTime.clock_text(18.75) == "18:45", "clock text (%s)" % WorldTime.clock_text(18.75))
	# A whole day of play in real minutes.
	var real := 0.0
	WorldTime.set_time(1, 0.0)
	while WorldTime.day() == 1:
		WorldTime.advance(1.0)
		real += 1.0
	ok(real / 60.0 > 34.0 and real / 60.0 < 46.0, "a day lasts about 40 real minutes (%.1f)" % (real / 60.0))
	# Sleeping
	WorldTime.set_time(3, 22.5)
	WorldTime.sleep_until_morning()
	ok(WorldTime.day() == 4 and absf(WorldTime.hour() - WorldTime.WAKE_HOUR) < 0.01, "sleep at 22:30 wakes next morning at 07:00")
	WorldTime.set_time(5, 2.0)
	WorldTime.sleep_until_morning()
	ok(WorldTime.day() == 5 and absf(WorldTime.hour() - 7.0) < 0.01, "sleep at 02:00 wakes the same morning")
	# Market days
	SaveGame.nights_slept = 0
	WorldTime.set_time(2, 4.9)
	var m0 := WorldTime.market_day()
	WorldTime.set_time(2, 5.1)
	ok(WorldTime.market_day() == m0 + 1, "shops restock at dawn")
	var m1 := WorldTime.market_day()
	WorldTime.set_time(2, 23.0)
	ok(WorldTime.market_day() == m1, "same stock all day")
	SaveGame.nights_slept += 1
	ok(WorldTime.market_day() != m1, "a night slept restocks too")
	# Save round trip
	WorldTime.set_time(7, 13.25)
	var d := WorldTime.to_dict()
	WorldTime.set_time(1, 1.0)
	WorldTime.from_dict(d)
	ok(WorldTime.day() == 7 and absf(WorldTime.hour() - 13.25) < 0.01, "clock survives a save")

	# --- A new journey starts in the afternoon --------------------------------
	SaveGame.new_game("metal", "male")
	var gc: Node = root.get_node("GameClock")
	gc.sync_with_save()
	ok(WorldTime.day() == 1 and absf(WorldTime.hour() - WorldTime.NEW_GAME_HOUR) < 0.01, "new journey: day 1, %s" % WorldTime.clock_text())
	ok(SaveGame.extra.has("clock"), "clock stored in the save")
	# An old save (intro done, no clock yet) wakes on the morning after its last night.
	SaveGame.intro_done = true
	SaveGame.nights_slept = 4
	SaveGame.extra.erase("clock")
	gc.sync_with_save()
	ok(WorldTime.day() == 5 and absf(WorldTime.hour() - 9.0) < 0.01, "old save starts day 5 09:00")

	# --- The outpost at different hours --------------------------------------
	SaveGame.intro_done = true
	WorldTime.set_time(5, 12.0)
	gc.store()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 30:
		await process_frame
	var dn := main.get_node_or_null("DayNight") as DayNight
	ok(dn != null, "DayNight attached to the outpost")
	if dn == null:
		_end(t0)
		return
	var we := main.get_node("WorldEnvironment") as WorldEnvironment
	var sun := main.get_node("Sun") as DirectionalLight3D
	ok(we.environment.sky.sky_material == dn.sky_mat, "outpost sky is the day/night sky")
	ok(dn.light == sun, "the scene's sun is the light that moves")
	var day_fog := we.environment.fog_light_color
	var day_energy := sun.light_energy
	ok(day_energy > 1.0, "bright sun at noon (%.2f)" % day_energy)
	ok(day_fog.is_equal_approx(ArtStyle.environment("outpost_day").fog_light_color), "noon keeps the art pass's fog colour")
	ok(sun.global_transform.basis.z.dot(WorldTime.sun_direction()) > 0.99, "light comes from the sun's direction")
	await create_timer(3.0).timeout
	var counts := dn.lamp_counts()
	print("lamps %d, glowing materials %d" % [counts.x, counts.y])
	ok(counts.x > 10, "street lamps follow the clock (%d)" % counts.x)
	ok(counts.y > 0, "lit windows/lanterns follow the clock (%d)" % counts.y)
	var lamp: Light3D = dn._lamps[0][0]
	for e in dn._lamps:
		if e[1] > 0.1 and not String(e[0].get_path()).contains("/Shafts/"):   # the gates pulse on their own; some are lit by hand only
			lamp = e[0]
			break
	var lamp_day := lamp.light_energy
	WorldTime.set_time(5, 23.5)
	for i in 20:
		await process_frame
	await create_timer(0.4).timeout
	var night_fog := we.environment.fog_light_color
	ok(night_fog.get_luminance() < day_fog.get_luminance() * 0.3, "night fog is dark")
	ok(sun.light_energy < 0.8 and sun.light_color.b > sun.light_color.r, "moonlight is dim and cold (%.2f)" % sun.light_energy)
	ok(sun.global_transform.basis.z.dot(WorldTime.moon_direction()) > 0.99, "at night the light comes from the moon")
	ok(float(dn.sky_mat.get_shader_parameter("star_amount")) > 0.9, "stars out at night")
	ok(lamp.light_energy > lamp_day * 2.0, "lamps brighter at night (%.2f vs %.2f)" % [lamp.light_energy, lamp_day])
	# People go to bed: their lamps go down, the inn's do not.
	ok(dn._rooms.size() > 30, "lamps in the houses keep the owners' hours (%d)" % dn._rooms.size())
	var dark := dn._rooms.filter(func(e): return e[0].light_energy < e[1] * 0.5).size()
	ok(dark > 10 and dark < dn._rooms.size(), "at 23:30 some houses sleep and some don't (%d of %d)" % [dark, dn._rooms.size()])
	var Hours := preload("res://scripts/outpost/town/town_hours.gd")
	var dice := RandomNumberGenerator.new()
	var lit := {}
	for look in ["inn", "baker", "clocks", "fisher"]:
		lit[look] = [0, 0, 0]
		for i in 200:
			var c: Color = Hours.window(look, true, dice)
			for k in 3:
				var at: float = Hours.scale_of([21.9, 23.5, 4.9][k])
				if at < c.r or at >= c.g:
					lit[look][k] += 1
	ok(lit["inn"] == [200, 200, 200], "the inn's common room never closes")
	ok(lit["clocks"][0] == 200 and lit["clocks"][1] == 0, "the clockmaker goes up at ten")
	ok(lit["baker"][1] == 0 and lit["baker"][2] > 40, "the baker is up before dawn")
	ok(lit["fisher"][1] == 0, "the fisher is asleep before midnight")

	var hud := dn.hud
	ok(hud != null and hud._day.text == "Day 5" and hud._time.text.begins_with("23:30"), "HUD shows the time (%s / %s)" % [hud._day.text, hud._time.text])

	# Duel lighting is still dark at night.
	CombatFX.set_combat_lighting(self, true)
	for i in 5:
		await process_frame
	ok(we.environment.fog_light_color.get_luminance() < 0.2, "duel lighting follows the night")
	CombatFX.set_combat_lighting(self, false)
	for i in 3:
		await process_frame
	ok(we.environment.sky.sky_material == dn.sky_mat, "back to the outpost sky after a duel")

	# Time passes while playing.
	WorldTime.set_time(5, 10.0)
	var before := WorldTime.minutes
	await create_timer(2.0).timeout
	ok(WorldTime.minutes - before > 0.6 and WorldTime.minutes - before < 2.0, "time runs at ~30x by day (%.2f game min in 2 s)" % (WorldTime.minutes - before))

	# Sleeping in a bed (Journey.sleep_night) wakes you next morning.
	WorldTime.set_time(5, 21.0)
	SaveGame.nights_paid = 1
	var slept := [false]
	gc.slept.connect(func() -> void: slept[0] = true)
	root.get_node("Journey").sleep_night()
	var hosts := main.get_node_or_null("OutpostHosts")
	if hosts and hosts.has_method("fade_to"):
		hosts.fade_to(1.0, 0.3)
	var waited := 0.0
	while not slept[0] and waited < 5.0:
		await process_frame
		waited += 1.0 / 60.0
	await create_timer(0.2).timeout
	ok(slept[0], "slept signal")
	ok(WorldTime.day() == 6 and WorldTime.hour() >= 7.0 and WorldTime.hour() < 7.2, "woke on day 6 at 07:00 (day %d %s)" % [WorldTime.day(), WorldTime.clock_text()])
	if hosts and hosts.has_method("fade_to"):
		hosts.fade_to(0.0, 0.1)

	# --- The intro: slow afternoon, sunset when the tour reaches the inn -----
	SaveGame.intro_done = false
	WorldTime.set_time(1, 17.99)
	await create_timer(1.0).timeout
	ok(WorldTime.hour() <= 18.0 + 0.001, "intro afternoon waits for the tour (%s)" % WorldTime.clock_text())
	we.environment = ArtStyle.environment("golden_hour")
	for i in 3:
		await process_frame
	ok(we.environment.sky.sky_material == dn.sky_mat, "intro's golden-hour swap is taken over")
	await create_timer(2.5).timeout
	ok(WorldTime.hour() > 18.2, "sun goes down when the tour reaches the inn (%s)" % WorldTime.clock_text())
	SaveGame.intro_done = true
	_end(t0)


func _end(t0: int) -> void:
	SaveGame.erase()
	print("day_night_test: %d checks, %d failed (%.1f s)" % [checks, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails > 0 else 0)
