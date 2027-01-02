extends SceneTree
## Nobody's first word holds up a frame: lists and clips are read on workers, the main thread only asks. Run it alone: it times. And an old line
## never comes out late.   godot --headless --path . --script res://tests/voice_read_test.gd [-- --quit: ends in mid-read]

var bad := 0
var v: PeopleVoice


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	await process_frame
	v = root.get_node("People").voice
	v.mode = "spoken"
	var began := Time.get_ticks_msec()
	while not v._lists.done:
		await process_frame
	print("all %d lists read after %d ms" % [v._lists.packs.size(), Time.get_ticks_msec() - began])
	var clips := 0
	for voice: String in v._lists.packs:
		clips += v._lists.packs[voice].size()
	var held := OS.get_static_memory_usage()
	var again := {"done": false, "packs": {}, "mouths": {}, "loose": {}}
	PeopleVoice._read_lists(again)
	print("%d clips, the lists take %.1f MB" % [clips, (OS.get_static_memory_usage() - held) / 1048576.0])
	ok(v._lists.packs.size() >= 60 and clips > 10000, "every voice has its list")

	await create_timer(3.0).timeout      # the game itself is still starting
	# the first word of every voice, in passing and to you
	var worst := 0.0
	var frame := 0.0
	var late: Array[float] = []
	var silent := []
	var here := Node3D.new()
	root.add_child(here)
	for voice: String in v._lists.packs:
		var some: Array = v._lists.packs[voice].keys()
		if some.is_empty():
			continue
		var mouth := AudioStreamPlayer3D.new()
		here.add_child(mouth)
		for who: Node in [mouth, v._player]:
			var path := "%s/%s/%s.ogg" % [PeopleVoice.BANK_DIR, voice, some[0 if who == mouth else some.size() / 2]]
			var t := Time.get_ticks_usec()
			if v._has_clip(path):
				v._play_clips(who, [path])
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
			while who.stream == null or not who.playing:
				var a := Time.get_ticks_usec()
				v._process(0.0)
				frame = maxf(frame, (Time.get_ticks_usec() - a) / 1000.0)
				await process_frame
				if Time.get_ticks_usec() - t > 2000000:
					silent.append(voice)
					break
			late.append((Time.get_ticks_usec() - t) / 1000.0)
			v.stop()
			who.stream = null
		mouth.free()
	print("asking %.2f ms, starting %.2f ms at most" % [worst, frame])
	var first := late[0]
	late.sort()
	print("a voice came %.1f ms after its words in the middle, %.0f at most (the very first %.0f)" % [late[late.size() / 2], late[-1], first])
	ok(worst < 2.0 and frame < 2.0, "under 2 ms of a frame for the first word of every voice")
	ok(silent.is_empty(), "every voice is heard (silent: %s)" % [silent])
	var t0 := Time.get_ticks_usec()
	v.speak("Odric", IntroLines.GREETING[0][1])
	print("a whole line by its words: %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	v.stop()

	# ten quick skips: only the last line may sound
	var all: Array = v._lists.packs["odric"].keys()
	var last := ""
	for i in 10:
		v.stop()
		last = "%s/odric/%s.ogg" % [PeopleVoice.BANK_DIR, all[20 + i * 7]]
		v._play_clips(v._player, [last])
		if i % 3 == 0:
			await process_frame
	var wrong := 0
	var heard := false
	var until := Time.get_ticks_msec() + 3000
	while not heard and Time.get_ticks_msec() < until:
		await process_frame
		if v._player.playing:
			heard = v._player.stream == v._shelf.get(last)
			wrong += int(not heard)
	ok(wrong == 0 and heard, "ten quick skips: only the last line is heard")
	v._play_clips(v._player, ["%s/odric/%s.ogg" % [PeopleVoice.BANK_DIR, all[200]]])
	v.stop()
	for i in 30: await process_frame
	ok(not v._player.playing, "the box closed meanwhile: silence")

	# the speaker goes while the clip is read
	for i in 6:
		var mouth := AudioStreamPlayer3D.new()
		here.add_child(mouth)
		v._play_clips(mouth, ["%s/odric/%s.ogg" % [PeopleVoice.BANK_DIR, all[300 + i]]])
		if i % 2 == 0:
			await process_frame
		mouth.free()
	until = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and not (v._now.is_empty() and v._asked.is_empty()):
		await process_frame
	ok(v._now.is_empty() and v._asked.is_empty(), "speakers gone in mid-read: nothing is left waiting")

	# the shelf keeps to its size
	for i in 150:
		v._play_clips(v._player, ["%s/odric/%s.ogg" % [PeopleVoice.BANK_DIR, all[i * 3 % all.size()]]])
		while not v._now.is_empty():
			await process_frame
	var size := 0
	for b: int in v._shelf_bytes.values():
		size += b
	ok(size <= PeopleVoice.SHELF, "%d clips kept, %.1f MB" % [v._shelf.size(), size / 1048576.0])
	v.stop()
	print("VOICE READ ", "PASSED" if bad == 0 else "FAILED: %d" % bad)
	if "--quit" in OS.get_cmdline_user_args():
		for i in 5:
			v._play_clips(v._player, ["%s/maren/%s.ogg" % [PeopleVoice.BANK_DIR, v._lists.packs["maren"].keys()[i]]])
		LoadingScreen.quit_safely(self)      # as the game does
		return
	OS.kill(OS.get_process_id())
