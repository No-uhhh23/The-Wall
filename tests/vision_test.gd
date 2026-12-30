extends SceneTree
## The visions (StoryVision, StoryBeyond.play_vision): keys and pad go on one line each, what is held or pressed too
## early counts for nothing, Tab and View end it, nothing hurts you meanwhile and everything does afterwards, also
## when it is cut short. Without a window it times the frames; with one, --film=DIR writes a film sheet's pictures:
##   godot --headless --fixed-fps 60 --path . --script res://tests/vision_test.gd
##   xvfb-run -a godot --fixed-fps 60 --path . --script res://tests/vision_test.gd -- --film=/tmp/film --only=dawn --scale=1.5

var failed := 0
var story: Node
var hero: Node3D
var health: Node
var film := ""
var lying := 0
var only := ""


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	failed += 0 if ok else 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	var scale := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			film = a.trim_prefix("--film=")
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		if a.begins_with("--scale="):
			scale = float(a.trim_prefix("--scale="))
	for i in 40:
		await process_frame
	root.content_scale_factor = scale
	var land := Node3D.new()
	root.add_child(land)
	hero = CharacterBody3D.new()
	hero.set_script(_stub())
	health = load("res://scripts/combat/health.gd").new()
	health.name = "Health"
	hero.add_child(health)
	var combatant := Node.new()
	land.add_child(hero)
	combatant.queue_free()
	story = load("res://scripts/story/story_beyond.gd").new()
	land.add_child(story)          # waits for a land that never gets ready; the visions need only the hero
	story.player = hero
	story.dialogue.player = hero
	_check(hero.get_node_or_null("Health") == health, "the hero has a health of their own")
	for i in 10:
		await process_frame
	if film != "":
		await _film()
	else:
		await _keys()
		await _pad()
		await _early()
		await _ends(false)
		await _ends(true)
		await _harm()
		await _whole()
		await _cut_short()
	print("vision test: %d failures" % failed)
	OS.kill(OS.get_process_id())


func _stub() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends CharacterBody3D\nvar move_intent := Vector3.ZERO\nvar wants_sprint := false\nfunc is_dead() -> bool:\n\treturn $Health.dead\n"
	s.reload()
	return s


func _vision() -> Node:
	return story.get_node_or_null("StoryVision")


var _done := true

func _start(which: String) -> void:
	_done = false
	var L = load("res://scripts/story/story_lines.gd")
	var V = load("res://scripts/story/story_vision.gd")
	story._run(func() -> void:
		if which == "beacon":
			await story.play_vision(L.VISION, V.BEACON)
		elif which == "ribs":
			await story.play_vision(L.RIBS_ECHO, V.RIBS)
		else:
			var lines: Array = L.ENDING_VISION[which].duplicate()
			if lying > 0:
				lines.append_array(L.VISION_SLEEPERS["dawn_one" if which == "dawn" and lying == 1 else "warden_more" if which == "warden" and lying > 1 else which].map(func(s: String) -> String: return s.format({"who": "Edda and Tam", "first": "Edda"})))
			await story.play_ending(lines, which, lying)
		_done = true)


func _key(code: Key, down := true, echo := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.echo = echo
	Input.parse_input_event(e)


func _button(b: JoyButton, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _wait_line(n: int, most := 12.0) -> bool:
	var t := 0.0
	while t < most:
		var v := _vision()
		if v and v.line == n and v.words.modulate.a > 0.9:
			return true
		await process_frame
		t += 1.0 / 60.0
	return false


func _wait_done(most := 90.0) -> float:
	var t := 0.0
	while t < most and not _done:
		await process_frame
		t += 1.0 / 60.0
	await process_frame
	await process_frame
	return t


func _keys() -> void:
	_start("beacon")
	for i in 7:
		_check(await _wait_line(i), "line %d comes" % i)
		_key(KEY_W if i % 2 else KEY_SPACE)
		_key(KEY_W if i % 2 else KEY_SPACE, false)
	var t := await _wait_done()
	_check(_done and _vision() == null, "seven keys are the whole vision (%.1f s more)" % t)


func _pad() -> void:
	_start("ribs")
	for i in 6:
		_check(await _wait_line(i), "line %d comes, on a pad" % i)
		_button(JOY_BUTTON_A)
		_button(JOY_BUTTON_A, false)
	_check(await _wait_done() < 8.0, "six buttons are the whole second vision")


func _early() -> void:
	_key(KEY_W)
	_start("beacon")
	for i in 30:
		_key(KEY_W, true, true)
		if i == 10:
			_button(JOY_BUTTON_X)
		await process_frame
	_check(await _wait_line(0), "the first line stands")
	var t := 0.0
	while t < 1.5:
		_key(KEY_W, true, true)
		await process_frame
		t += 1.0 / 60.0
	_check(_vision().line == 0, "a key held from before skips nothing")
	for i in 3:
		_key(KEY_E)
		_key(KEY_E, false)
	t = 0.0
	while _vision().line == 0 and t < 3.0:
		await process_frame
		t += 1.0 / 60.0
	await _wait_line(1)
	for i in 40:
		await process_frame
	_check(_vision().line == 1, "three quick presses go on one line, not three")
	_key(KEY_TAB)
	await _wait_done()


func _ends(pad: bool) -> void:
	_start("beacon")
	await _wait_line(0)
	if pad:
		_button(JOY_BUTTON_BACK)
	else:
		_key(KEY_TAB)
	var t := await _wait_done()
	_check(t < 2.5 and _vision() == null, "%s ends it (%.1f s)" % ["View" if pad else "Tab", t])
	_start("dawn")
	await _wait_line(0)
	_key(KEY_TAB)
	_check(await _wait_done() < 2.5, "and an ending's words")


func _harm() -> void:
	for i in 200:
		await process_frame          # the last vision's three seconds are over
	var full: float = health.health
	health.take_damage(5.0)
	_check(health.health < full, "a blow hurts before")
	var before: float = health.health
	_start("beacon")
	await process_frame
	health.take_damage(5.0)
	_check(health.health == before, "not from the first frame on")
	await _wait_line(0)
	health.take_damage(5.0)
	_check(health.health == before, "nor while the words stand")
	_check(DialogueBox.speaking == 1, "bars and hints stand aside")
	_check(paused, "the world stands still behind it")
	var steps := [0]
	var beast := Timer.new()          # anything that lives in the world
	beast.wait_time = 0.05
	beast.timeout.connect(func() -> void: steps[0] += 1)
	hero.get_parent().add_child(beast)
	beast.start()
	for i in 60:
		await process_frame
	_check(steps[0] == 0, "nothing in it takes a step")
	_key(KEY_TAB)
	await _wait_done()
	_check(not paused, "it goes on when the vision is through")
	health.take_damage(5.0)
	_check(health.health == before, "no blow in the first moment after it")
	for i in 200:
		await process_frame
	_check(steps[0] > 0, "what lives in it moves again")
	beast.queue_free()
	health.take_damage(5.0)
	_check(health.health < before, "and blows hurt again after three seconds")
	# the words after a vision go on although the world is held
	var said := [false]
	story._run(func() -> void:
		await story.play_vision(["One line."], [])
		await story.dialogue.say([["", "What am I?"]])
		said[0] = true)
	await _wait_line(0)
	_key(KEY_TAB)
	for i in 240:
		if story.dialogue.is_open:
			break
		await process_frame
	_check(story.dialogue.is_open and paused, "still held while you think about it")
	for i in 60:
		if said[0]:
			break
		_key(KEY_E)
		_key(KEY_E, false)
		await process_frame
	await process_frame
	_check(said[0] and not paused, "the words can be answered, then the world goes on")
	for i in 200:
		await process_frame
	story.dialogue.hush_hud(false)


func _whole() -> void:
	for told: Array in [["beacon", 0], ["ribs", 0], ["dawn", 0], ["dawn", 1], ["dawn", 3], ["warden", 1], ["warden", 2], ["home", 3]]:
		var which: String = told[0]
		lying = told[1]
		_start(which)
		var worst := 0.0
		var over := 0
		var all := []
		var t := 0.0
		var last := Time.get_ticks_usec()
		while not _done and t < 120.0:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			all.append(ms)
			worst = maxf(worst, ms)
			over += 1 if ms > 16.0 else 0
			t += 1.0 / 60.0
		all.sort()
		lying = 0
		_check(_done, "%s runs through by itself in %.0f s" % [which, t])
		_check(over == 0, "%s: worst frame %.1f ms, middle %.1f, 99 of 100 under %.1f" % [which, worst, all[all.size() / 2], all[int(all.size() * 0.99)]])


func _cut_short() -> void:
	_start("beacon")
	await _wait_line(1, 20.0)
	_check(health.invulnerable, "kept from harm in the middle")
	story.queue_free()
	await process_frame
	await process_frame
	_check(not paused, "the world is let go when the place is left in the middle")
	_check(not health.invulnerable, "and not for good when the place is left in the middle")
	_check(DialogueBox.speaking == 0, "bars are back")


func _film() -> void:
	DirAccess.make_dir_recursive_absolute(film)
	for which: String in ["beacon", "ribs", "dawn", "warden", "home"]:
		if only != "" and which != only:
			continue
		lying = 2
		_start(which)
		var t := 0.0
		var k := 0
		var stop := 100.0
		RenderingServer.render_loop_enabled = false
		while not _done and t < stop:
			await process_frame
			t += 1.0 / 60.0
			if t >= k * 1.5:
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [film, which, k], 0.85)
				k += 1
		if not _done:
			_key(KEY_TAB)
			await _wait_done()
