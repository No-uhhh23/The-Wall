extends SceneTree
## Headless: sounds start without main-thread stalls.
##  * CombatSounds: takes are loaded at boot, players are pooled (no new nodes
##    per hit), a full pool cuts the oldest sound instead of dropping the new one.
##  * SecretSfx: synthesised on a worker at boot, so play() costs no synthesis.
##  * WallAmbience: wind is made on its own thread; _process stays cheap, and
##    the thread stops cleanly when the node is freed.
## Run: godot --headless --path . --script res://tests/audio_latency_test.gd

var _frames := 0
var _fails: Array = []
var _amb: Node
var _t_start := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails.append(what)


func _initialize() -> void:
	pass   # Essentials (an autoload) already called CombatSounds.warm() and SecretSfx.warm().


func _first_streams() -> void:
	var t0 := Time.get_ticks_usec()
	for e in ["hit_slash", "swing_light", "kill_confirm", "parry", "bow_release"]:
		CombatSounds.streams(e)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("first streams() for 5 events after warm: %.2f ms" % ms)
	_check(ms < 10.0, "combat takes are ready after warm (%.1f ms)" % ms)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_t_start = Time.get_ticks_msec()
	if _frames == 3:
		# Wait (up to 5 s) for the loader threads, as boot-to-first-fight would.
		while Time.get_ticks_msec() - _t_start < 5000 and CombatSounds._pending.keys().any(
				func(p): return ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
			OS.delay_msec(20)
		print("combat takes loaded in the background within %d ms of boot" % (Time.get_ticks_msec() - _t_start))
		_first_streams()
		# 60 positional hits in one frame: pool caps at MAX_VOICES and reuses.
		var t0 := Time.get_ticks_usec()
		for i in 60:
			CombatSounds.play("hit_slash", Vector3(i, 0, 0))
		for i in 20:
			CombatSounds.play_2d("hit_pierce")
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		print("80 plays: %.2f ms (%.3f ms each)" % [ms, ms / 80.0])
		var holder := root.get_node_or_null("CombatSfx")
		_check(holder != null, "pool holder lives under the root")
		if holder:
			_check(holder.get_child_count() == CombatSounds.MAX_VOICES + CombatSounds.MAX_VOICES_2D,
				"pool is capped (%d players)" % holder.get_child_count())
			# The newest sound must be playing (oldest stolen, not newest dropped).
			var newest: AudioStreamPlayer3D = null
			for p in holder.get_children():
				if p is AudioStreamPlayer3D and is_equal_approx((p as AudioStreamPlayer3D).global_position.x, 59.0):
					newest = p
			_check(newest != null and newest.playing, "the newest hit plays when the pool is full")
		# Secret sounds: the warm task should have them all.
		var t1 := Time.get_ticks_usec()
		SecretSfx.finish_warm()
		print("SecretSfx warm wait: %.2f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
		var t2 := Time.get_ticks_usec()
		for n in SecretSfx.NAMES:
			SecretSfx._stream(n)
		var ms2 := (Time.get_ticks_usec() - t2) / 1000.0
		_check(ms2 < 5.0, "secret sounds cached, every pitch from one take (%.2f ms)" % ms2)
		# Wall wind on its own thread.
		_amb = WallAmbience.new()
		root.add_child(_amb)
	if _frames == 20:
		var t3 := Time.get_ticks_usec()
		_amb._process(0.016)
		var ms3 := (Time.get_ticks_usec() - t3) / 1000.0
		_check(ms3 < 1.0, "wall ambience _process is cheap on the main thread (%.3f ms)" % ms3)
		_check(_amb._thread != null and _amb._thread.is_started(), "wall ambience thread runs")
		_amb.thunder(Vector3(0, 0, -200), 1.0)
		_amb.rock_impact(Vector3(0, 0, -50), 2.0)
	if _frames == 40:
		_amb.queue_free()
	if _frames == 45:
		print("PASS audio latency" if _fails.is_empty() else "FAIL %d checks" % _fails.size())
		quit(0 if _fails.is_empty() else 1)
	return false
