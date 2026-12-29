extends SceneTree
## The weather beyond the Wall passes from one land into the next, wets the ground and lets it dry. Headless, about 20 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/weather_test.gd

class Gen extends BeyondWorldGen:
	func biome_at(x: float, _z: float) -> int:
		return 2 if x > 0.0 else (3 if x < -100.0 else 0)
	func height_at(_x: float, _z: float) -> float:
		return 0.0

class Air extends Node3D:
	var gen: Gen
	var weather := {}
	var at := Vector3(-50, 0, 0)
	func _viewer_pos() -> Vector3:
		return at

var checks := 0
var bad := 0
var air: Air
var we: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	checks += 1
	bad += int(not yes)
	print(("  ok   " if yes else "  FAIL ") + what)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	current_scene = w
	WorldTime.set_time(2, 12.0)
	WorldTime.frozen = true
	air = Air.new()
	air.gen = Gen.new()
	w.add_child(air)
	we = load("res://scripts/polish/weather.gd").attach(air)
	await process_frame
	we.bring("rain", 9999.0)
	await _wait(30.0)
	ok(we.wet.x > 0.2 and we.wet.x < 0.9 and we.wet.y < 0.3, "after 30 s the ground darkens, hardly a puddle: %s" % we.wet)
	await _wait(60.0)
	ok(we.wet == Vector2.ONE, "after 90 s all is wet, the puddles are full")
	ok(air.weather.gloom > 0.9, "the sky is closed")
	w.remove_child(air)      # home, while the land is kept
	var home: Vector2 = we._set_wet
	w.add_child(air)
	await _wait(0.1)
	ok(home == Vector2.ZERO and we._set_wet.x > 0.9, "at home nothing is wet, back there all is")

	air.at.x = 10.0
	await _wait(2.0)
	air.at.x = -10.0
	await _wait(5.0)
	ok(we.kind == "rain" and we._mix.size() == 1, "two seconds over the border change nothing")
	for leg: Array in [["blizzard", 10.0], ["rain", -10.0], ["sandstorm", -110.0]]:
		var was: Dictionary = air.weather.duplicate()
		var sight := Mob.sight_scale
		var most := 0.0
		air.at.x = leg[1]
		for i in 900:
			await process_frame
			var now := air.weather
			most = maxf(most, absf(now.fog - was.fog) / 0.026)
			most = maxf(most, absf(now.sun - was.sun))
			most = maxf(most, absf(now.gloom - was.gloom))
			most = maxf(most, absf(now.tint.r - was.tint.r))
			most = maxf(most, absf(Mob.sight_scale - sight))
			was = now.duplicate()
			sight = Mob.sight_scale
		ok(we.kind == leg[0] and we._mix.size() == 1, "in the next land it is the %s" % leg[0])
		ok(most < 0.02, "and no step over 2 %% of the range in a frame: %.2f %%" % (most * 100.0))
	ok(is_equal_approx(air.weather.fog, 0.02) and is_equal_approx(air.weather.sun, 0.6), "a sandstorm as it ever was")

	air.at.x = -50.0
	await _wait(15.0)
	we.wet = Vector2.ONE
	we.bring("")
	await _wait(60.0)
	ok(we.wet.x > 0.3 and we.wet.y < we.wet.x, "a minute after the rain it is still damp, the puddles go first: %s" % we.wet)
	ok(air.weather.is_empty(), "the sky is clear")
	await _wait(90.0)
	ok(we.wet == Vector2.ZERO, "then it is dry")
	print("RESULT %d checks, %d failed" % [checks, bad])
	OS.kill(OS.get_process_id())
