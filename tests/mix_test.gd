extends SceneTree
## The sound channels: the hard ceiling, the squeeze on effects, and the dip under speech.
## In real time (no --fixed-fps): godot --headless --path . --script res://tests/mix_test.gd

const Mix := preload("res://scripts/audio/mix.gd")
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	bad += int(not good)


func _db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _dip(bus: StringName) -> float:
	var e := Mix._find(AudioServer.get_bus_index(bus), "VoiceDuck") as AudioEffectAmplify
	return e.volume_db if e else 0.0


func _sound(bus: StringName, amp: float, secs := 1.0) -> AudioStreamPlayer:
	var data := PackedByteArray()
	data.resize(int(22050 * secs) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(sin(i * 0.12) * 32000.0 * amp))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = data
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.bus = bus
	root.add_child(p)
	return p


## Loudest on the Master while `players` sound.
func _loudest(players: Array, secs := 0.7) -> float:
	for p: AudioStreamPlayer in players:
		p.play()
	var top := -200.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
		if Time.get_ticks_msec() - t0 > 150:
			top = maxf(top, AudioServer.get_bus_peak_volume_left_db(0, 0))
	for p: AudioStreamPlayer in players:
		p.stop()
	await create_timer(0.4).timeout
	return top


func _run() -> void:
	var voice := root.get_node("People").get("voice") as Node
	for key in ["master_volume", "music_volume", "sfx_volume", "ambience_volume"]:
		GameSettings.set_value(key, 1.0)
	for i in 5:
		GameSettings.set_value("sfx_volume", 1.0)
		GameSettings.set_value("master_volume", 1.0)
	voice.set_process(false)
	Mix.dip(1.0)
	Mix.dip(0.0)
	var names := {}
	var twice := false
	for b in AudioServer.bus_count:
		for k in AudioServer.get_bus_effect_count(b):
			var id := "%d %s" % [b, AudioServer.get_bus_effect(b, k).resource_name]
			twice = twice or (names.has(id) and not id.ends_with(" "))
			names[id] = true
	ok(not twice, "every effect is on its channel once")

	var many := []
	for i in 12:
		many.append(_sound(&"SFX" if i % 2 else &"Ambience", 0.9))
	var top := await _loudest(many)
	ok(top <= 0.0 and top > -6.0, "twelve loud sounds with every slider at 100 %% stay under 0 dB (%.1f)" % top)
	GameSettings.set_value("music_volume", 0.0)
	GameSettings.set_value("ambience_volume", 0.0)
	var step := _sound(&"SFX", 0.1)
	var bare := _sound(&"Master", 0.1)
	var a := await _loudest([step])
	var b := await _loudest([bare])
	ok(absf(a - b) < 1.0, "a step is as loud as without the squeeze (%.1f and %.1f dB)" % [a, b])

	Mix.dip(1.0)
	ok(_dip(&"SFX") == -5.0 and _dip(&"Ambience") == -3.0 and _dip(&"Music") == -5.0, "speech pushes the rest down")
	var c := await _loudest([step])
	var warning := _sound(Mix.WARNING, 0.1)
	var d := await _loudest([warning])
	ok(absf(a - c - 5.0) < 1.0 and absf(d - b) < 1.0, "a step dips, the warning of an unblockable blow doesn't (%.1f, %.1f dB)" % [c, d])
	GameSettings.set_value("sfx_volume", 0.5)
	Mix.dip(0.5)
	Mix.dip(0.0)
	ok(is_equal_approx(_db(&"SFX"), linear_to_db(0.5)) and _dip(&"SFX") == 0.0, "a slider moved during a line stays where you put it")
	ok(is_equal_approx(_db(Mix.WARNING), _db(&"SFX")), "the warning follows the effects' slider")
	GameSettings.set_value("sfx_volume", 0.0)
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(Mix.WARNING)), "and is silent with it")
	GameSettings.set_value("sfx_volume", 0.9)

	# Barks: only those near your ears push anything down, and it always comes back.
	voice.set_process(true)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var folk: Array[AudioStreamPlayer3D] = []
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		p.stream = _sound(&"Voice", 0.3, 2.0).stream
		p.bus = &"Voice"
		root.add_child(p)
		folk.append(p)
	folk[0].position.z = -20.0
	folk[0].play()
	voice._barks.append(folk[0])
	await create_timer(0.6).timeout
	ok(voice._dip == 0.0, "words far off push nothing down")
	folk[1].position.z = -4.0
	folk[1].play()
	voice._barks.append(folk[1])
	await create_timer(0.6).timeout
	ok(voice._dip == 1.0 and _dip(&"SFX") == -5.0, "words beside you do (%.1f)" % voice._dip)
	folk[1].queue_free()      # they are gone in the middle of a word
	folk[0].stop()
	await create_timer(1.8).timeout
	ok(voice._dip == 0.0 and _dip(&"SFX") == 0.0 and voice._barks.is_empty(), "and all comes back, also when the speaker is gone (%.2f, %.1f dB, %d)" % [voice._dip, _dip(&"SFX"), voice._barks.size()])
	print("RESULT mix: %d failed" % bad)
	OS.kill(OS.get_process_id())
