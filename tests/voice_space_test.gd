extends SceneTree
## Where NPC voices come from and how loud they are (PeopleVoice, PlayerEars):
## a dialogue line plays from the speaker's body, barks fall off with
## distance, left on screen is left in your ears, and speech ducks the music.
##   godot --headless --path . --script res://tests/voice_space_test.gd

var _fail := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _peak(bus: StringName, sec := 1.2) -> Vector2:
	var idx := AudioServer.get_bus_index(bus)
	var l := -200.0
	var r := -200.0
	var t := 0.0
	while t < sec:
		await process_frame
		t += root.get_process_delta_time()
		l = maxf(l, AudioServer.get_bus_peak_volume_left_db(idx, 0))
		r = maxf(r, AudioServer.get_bus_peak_volume_right_db(idx, 0))
	return Vector2(l, r)


func _run() -> void:
	var voice: Node = root.get_node("People").voice
	voice.mode = "spoken"
	voice.volume = 0.9
	_check(AudioServer.get_bus_index(&"Voice") >= 0, "Voice bus exists")
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var me := Node3D.new()
	world.add_child(me)
	var ears := PlayerEars.new()
	ears.camera = cam
	ears.body = me
	me.add_child(ears)
	cam.global_position = Vector3(0, 2.2, 4.0)   # behind you, looking down -Z
	var npc := Node3D.new()
	npc.add_to_group("npcs")
	npc.set_meta("people_key", "kes")
	world.add_child(npc)
	npc.global_position = Vector3(-2.0, 0, -1.5)  # front left of you
	await process_frame
	await process_frame
	_check(ears.is_current(), "your ears are the listener")
	_check(ears.global_position.distance_to(Vector3(0, 1.6, 0)) < 0.8, "ears sit near your head (%s)" % ears.global_position)

	var box := DialogueBox.new()
	box.player = me
	root.add_child(box)
	voice.watch(box)
	box.line_shown.emit("Kes", "Oh, it's you.")
	_check(voice._talk != null and voice._talk.get_parent() == npc, "dialogue line plays from Kes herself")
	var lr: Vector2 = await _peak(&"Voice")
	print("  dialogue L %.1f dB  R %.1f dB" % [lr.x, lr.y])
	_check(lr.x > -60.0, "dialogue is audible")
	_check(lr.x > lr.y + 1.0 and lr.y > lr.x - 12.0, "left of you sounds left, but not only in one ear")
	_check(lr.x < -6.0, "dialogue is not hot (%.1f dBFS peak)" % lr.x)
	var duck := voice._music_duck() as AudioEffectAmplify
	_check(duck == null or duck.volume_db < -2.0, "music ducks under speech (%s)" % (str(duck.volume_db) if duck else "no music bus"))
	voice.stop()
	await create_timer(0.3).timeout

	# Barks at growing distance, straight ahead.
	var last := 0.0
	var levels := []
	for d in [1.5, 4.0, 10.0, 22.0]:
		npc.global_position = Vector3(0, 0, -d)
		await process_frame
		voice.say_at("Kes", "Oh, it's you.", npc, me)
		var p: Vector2 = await _peak(&"Voice")
		levels.append(p.x)
		print("  bark at %4.1f m: %.1f dB" % [d, p.x])
		(npc.get_node("BarkVoice") as AudioStreamPlayer3D).stop()
		await create_timer(0.2).timeout
	_check(levels[0] < -6.0, "a bark beside you is not louder than dialogue")
	_check(levels[0] > levels[1] + 3.0 and levels[1] > levels[2] + 4.0 and levels[2] > levels[3] + 3.0, "barks fade with distance")
	print("voice space test: %s (%d failed)" % ["OK" if _fail == 0 else "FAILED", _fail])
	quit(1 if _fail else 0)
