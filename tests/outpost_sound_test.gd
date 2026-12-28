extends SceneTree
## What the outpost sounds like (OutpostSound) and who makes it (OutpostWork): the hammer rings
## when the arm is down, the talk opens over the inn's doorway, the market is silent at night, the
## bell strikes once an hour and never because the clock leapt, and never more than eight at once.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/outpost_sound_test.gd

var bad := 0
var most := 0
var me: Node3D
var cam: Camera3D
var work: Node3D
var heard: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	bad += int(not good)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		if heard:
			most = maxi(most, heard.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(p: AudioStreamPlayer3D) -> bool: return p.playing).size())


## Stands at p, looking at `to`.
func _stand(p: Vector3, to: Vector3) -> void:
	me.global_position = p
	cam.global_position = p + Vector3(0, 1.6, 0)
	if cam.global_position.distance_to(to) > 0.1:
		cam.look_at(to)


func _made(what: String, house: String, n: int) -> bool:
	for i in 1500:
		await _frames(1)
		if work.at_work(house, what) >= n:
			return true
	return false


func _run() -> void:
	SaveGame.intro_done = true
	GameSettings.load_and_apply()      # the title screen does it in the game; the sound channels come with it
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(5)
	while root.get_node("Loading").get("busy"):
		await process_frame
	await _frames(120)
	me = current_scene.get_node("Player")
	me.set_physics_process(false)
	work = current_scene.get_node("OutpostWork")
	heard = current_scene.get_node("OutpostSound")
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for l in root.find_children("*", "AudioListener3D", true, false):
		(l as Node).set_process(false)
		(l as AudioListener3D).clear_current()
	ok(heard._bell != null and not heard.muted, "the town's sounds are there")
	ok(heard._markets.size() == 3 and heard._rooms.size() == 2, "three places for the market, two rooms (%d, %d)" % [heard._markets.size(), heard._rooms.size()])
	var elsewhere: Array = heard.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(p: AudioStreamPlayer3D) -> bool: return p.bus != &"Ambience")
	var wall := root.find_children("Ambience", "", true, false).filter(func(n: Node) -> bool: return n is WallAmbience)
	ok(elsewhere.is_empty() and not wall.is_empty() and wall[0]._player.bus == &"Ambience", "all of it and the Wall's wind on Ambience")
	var credits := FileAccess.get_file_as_string("res://audio/sfx/outpost/CREDITS.md")
	ok(heard.FILES.all(func(f: String) -> bool: return ResourceLoader.exists(heard.DIR % f)) and credits.contains("CC0"), "every recording is there, with its source")

	# ---- the hammer
	WorldTime.set_time(3, 11.0)
	var at: Vector3 = (work._spots[0] as Transform3D).origin
	_stand(at + Vector3(5, 0, 3), at + Vector3.UP)
	ok(await _made("smith", "Emberforge", 1), "somebody works at the open forge at eleven")
	ok(not work.folk[0].is_in_group("npcs"), "and does not stroll off")
	var rings := []                      # frame of each ring
	var low := []                        # frame of each lowest hand
	var clock := [0]
	work.struck.connect(func(_p: Vector3, _h: float) -> void: rings.append(clock[0]))
	work._rest = 0.0
	var y := [9.0, 9.0, 9.0]
	var lift := 0.0
	for i in 2600:
		await _frames(1)
		clock[0] = i
		var hand: float = (work.folk[0].look.get_slot("hand_r") as Node3D).global_position.y - at.y
		lift = maxf(lift, hand)
		y = [y[1], y[2], hand]
		if y[1] < y[0] - 0.0005 and y[2] >= y[1] - 0.0005 and y[1] < lift - 0.3 and (low.is_empty() or i - low[-1] > 20):
			low.append(i - 1)
	var off := []
	for r: int in rings:
		var near := 999
		for l: int in low:
			near = l - r if absi(l - r) < absi(near) else near
		off.append(near / 60.0)
	print("rings ", rings.size(), " hand down before(-)/after the ring, s: ", off.map(func(v: float) -> String: return "%.2f" % v))
	ok(rings.size() >= 4 and off.all(func(v: float) -> bool: return absf(v) <= 0.1), "every blow rings within 0.1 s of the arm")
	var gaps := []
	for i in range(1, rings.size()):
		if rings[i] - rings[i - 1] > 90:
			gaps.append((rings[i] - rings[i - 1]) / 60.0)
	ok(gaps.all(func(g: float) -> bool: return g > 7.5 and g < 27.0), "runs of blows with 8 to 25 s between (%s)" % str(gaps))
	WorldTime.set_time(3, 19.0)
	cam.look_at(cam.global_position + (cam.global_position - at))
	await _frames(60)
	ok(work.folk[0] == null, "gone home at seven, once nobody looks")

	# ---- the saw
	WorldTime.set_time(4, 11.0)
	at = (work._spots[1] as Transform3D).origin
	_stand(at + Vector3(-4, 0, 3), at + Vector3.UP)
	ok(await _made("saw", "Fletcher", 1), "somebody saws beside the bow shop")
	var runs := [0]
	work.sawing.connect(func(_p: Vector3) -> void: runs[0] += 1)
	work._saw_rest = 0.0
	await _frames(30)
	ok(runs[0] == 1 and heard._saw.playing, "and is heard")

	# ---- the market
	await _frames(300)
	var m: AudioStreamPlayer3D = heard._markets[1][0]
	for a in heard._markets:
		_stand(a[1], a[1] + Vector3(5, 0, 0))
		await _frames(420)
		print("market at ", (a[1] as Vector3).round(), ": %.1f dB, about %.2f" % [a[0].volume_db, heard._about(a[1])])
	ok(heard._markets.any(func(a: Array) -> bool: return a[0].volume_db > -26.0), "talk over the market by day")
	WorldTime.set_time(4, 22.0)
	await _frames(400)
	ok(heard._markets.all(func(a: Array) -> bool: return not a[0].playing), "none at ten at night")

	# ---- the inn
	WorldTime.set_time(5, 20.0)
	var inn: Dictionary = heard._town.building_named("LastHearthInn")
	var x := (inn.node as Node3D).global_transform
	var door: Vector3 = x.affine_inverse() * (inn.door as Vector3)
	_stand(x * (door + Vector3(0, 0, 8)), x * door)
	ok(await _made("table", "LastHearthInn", 4), "four guests at the inn at eight in the evening")
	await _frames(240)
	var r: Array = heard._rooms[0]
	print("eight metres off: room %.1f, wall %.1f" % [r[3].volume_db, r[4].volume_db])
	ok(r[4].playing and r[4].volume_db > r[3].volume_db + 10.0, "outside the talk comes through the wall")
	var jump := 0.0
	var last: float = r[3].volume_db
	var p := door + Vector3(0, 0, 8)
	for i in 300:
		p.z -= 0.05
		p.x = move_toward(p.x, 0.0, 0.01)
		_stand(x * p, x * Vector3(0, 1.6, -3))
		await _frames(1)
		jump = maxf(jump, absf(maxf(r[3].volume_db, -40.0) - maxf(last, -40.0)))
		last = r[3].volume_db
	print("inside: room %.1f, wall %.1f, biggest step %.1f dB" % [r[3].volume_db, r[4].volume_db, jump])
	ok(r[3].volume_db > r[4].volume_db + 10.0 and jump <= 4.1, "inside it is clear, and it opened over the doorway")
	WorldTime.set_time(6, 3.0)
	cam.look_at(cam.global_position + Vector3(0, 5, 0.1))
	await _frames(300)
	ok(work.at_work("LastHearthInn", "table") == 0 and not r[3].playing and not r[4].playing, "nobody and nothing at three in the night")

	# ---- the bell
	_stand(Vector3(-60, 8, -140), Vector3(-96, 10, -166))
	heard.rung = 0
	WorldTime.set_time(7, 11.97)
	await _frames(300)
	ok(heard.rung == 1 and heard._bell.playing, "one stroke at noon (%d)" % heard.rung)
	WorldTime.set_time(7, 15.5)
	await _frames(30)
	WorldTime.sleep_until_morning()
	await _frames(30)
	ok(heard.rung == 1, "none when the clock leaps or a night is slept")
	var day: float = heard._bell.volume_db
	WorldTime.set_time(8, 0.97)
	await _frames(300)
	ok(heard.rung == 2 and heard._bell.volume_db < day - 5.0, "softer at night (%.1f, by day %.1f)" % [heard._bell.volume_db, day])
	var show := Control.new()
	show.add_to_group("shadow_play")
	root.add_child(show)
	WorldTime.set_time(9, 12.97)
	await _frames(300)
	ok(heard.rung == 2 and heard.muted, "nothing during the pictures")
	show.free()
	ok(most <= 8, "never more than eight sounds at once (%d)" % most)
	print("RESULT %s, %d failed" % ["OK" if bad == 0 else "BAD", bad])
	OS.kill(OS.get_process_id())
