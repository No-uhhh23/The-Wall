extends SceneTree
## Poles and trunks (Kit.limb, Kit.trunk) must be seen from outside: they once faced inward, and every log in the
## shipyard was a half shell one could look into. Also: both ends are closed.
##   godot --headless --audio-driver Dummy --path . --script res://tests/round_timber_test.gd      (a second)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var Kit: GDScript = load("res://scripts/outpost/town/places/kit.gd")
	var fails := 0
	for lie: Vector3 in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.6, 0.5, -0.4), Vector3(0, -1, 0)]:
		for what: String in ["limb", "trunk"]:
			for mat: String in ["timber_old", "bark"]:
				var tm := TownMesh.new()
				var a := Vector3(3, 2, 1)
				var b := a + lie.normalized() * 5.0
				if what == "limb":
					Kit.limb(tm, [a, a.lerp(b, 0.5), b], 0.25, 0.2, mat, 7, 12, 0.1)
				else:
					Kit.trunk(tm, a, b, 0.25, 0.2, mat, 7)
				# closed and facing outward: the room inside, summed over its faces, is that of a pole this thick
				var room := 0.0
				for key: String in tm._surfaces:
					var v: PackedVector3Array = tm._surfaces[key].v
					for i in range(0, v.size(), 3):
						room -= (v[i] - a).dot((v[i + 1] - a).cross(v[i + 2] - a)) / 6.0
				var good := room > 0.55 and room < 1.3
				print("ok: " if good else "FAIL: ", what, " of ", mat, " lying ", lie, ": ", snappedf(room, 0.01), " m3")
				fails += int(not good)
	# the same for wood under weather(): poles that wander, beams and boards rough hewn (old_wood.gd)
	var J: GDScript = load("res://scripts/outpost/town/joinery.gd")
	for k in 60:
		var tm := TownMesh.new()
		tm.weather()
		var a := Vector3(3, 2, 1)
		var b := a + Vector3(sin(k * 1.3), cos(k * 0.7), cos(k * 2.1)).normalized() * (0.5 + (k % 7))
		var wide := 0.06 + 0.05 * (k % 9)
		var thick := 0.05 + 0.04 * (k % 5)
		var due := a.distance_to(b) * wide * thick
		if k % 4 == 0:
			Kit.limb(tm, [a, a.lerp(b, 0.5), b], wide * 0.5, wide * 0.4, "timber_old", k)
			due = a.distance_to(b) * PI * pow(wide * 0.45, 2.0)
		else:
			J.beam(tm, a, b, wide, thick, "timber", k)
		var room := 0.0
		for key: String in tm._surfaces:
			var v: PackedVector3Array = tm._surfaces[key].v
			for i in range(0, v.size(), 3):
				room -= (v[i] - a).dot((v[i + 1] - a).cross(v[i + 2] - a)) / 6.0
		var good := room > due * 0.55 and room < due * 1.5
		if not good:
			print("FAIL: old wood ", k, ": ", snappedf(room / due, 0.01), " of the room it should take")
		fails += int(not good)
	print("round_timber_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	await create_timer(0.2).timeout
	OS.kill(OS.get_process_id())      # (quit() can wait for ever on what the autoloads started)
