extends SceneTree
## Climbs the intro's cliff the way a player does: walks and runs the real body
## along ClimbCourse.route, jumping where a player must. Only the trail is built,
## not the town, so it takes about a minute. Headless:
##   godot --headless --fixed-fps 60 --path . --script res://tests/climb_course_test.gd
##     -- --only=walk|run|stand|falls|lazy    one part of it
##        --layout                       just print the crossings and their holes
## walk/run: every jump can be made at a walk with a short pause before each,
## and at a run. lazy: running on without ever jumping must not get you up.
## falls: dropping off anywhere brings you back to the ledge before it.

var trail: ClimbTrail
var player: Adventurer
var _fail := 0
var only := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _put(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.move_intent = Vector3.ZERO
	trail.course.hazards.mend()
	for k in 20:
		await physics_frame


func _run() -> void:
	var layout := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
		layout = layout or a == "--layout"
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	trail = ClimbTrail.new()
	trail.arrival = Vector3(-70, 0, 38)
	var vista: Node = load("res://scenes/vista/cliff_vista.tscn").instantiate()
	vista.position = Vector3(0, 0, 40)
	scene.add_child(vista)
	trail.vista = vista
	var t0 := Time.get_ticks_msec()
	scene.add_child(trail)
	while not trail.is_built:
		await process_frame
	print("built in %d ms" % (Time.get_ticks_msec() - t0))
	for i in trail.legs:
		var line := "leg %d:" % i
		for c: Dictionary in trail.crossings[i]:
			var a := trail.road(i, c["s0"])
			var b := trail.road(i, c["s1"])
			line += "  %s %.1f m" % [c["kind"], Vector2(b.x - a.x, b.z - a.z).length()]
		print(line)
	if layout:
		OS.kill(OS.get_process_id())
	player = load("res://scenes/characters/adventurer.tscn").instantiate()
	player.use_player_choice = true      # the player, not a townsperson who unsticks himself
	scene.add_child(player)
	player.fall.off = true
	player.acceleration = 60.0           # as PlayerController sets them
	trail.course.hazards.start(player)
	if only in ["", "stand"]:
		for spot: Dictionary in trail.safe_spots:
			await _put(spot["pos"])
			_check(player.is_on_floor() and absf(player.global_position.y - spot["pos"].y) < 0.6, "stands on the ledge at %s" % spot["pos"])
	if only in ["", "run"]:
		await _climb(true, 0.0)
	if only in ["", "walk"]:
		await _climb(false, 0.6)
	if only in ["", "lazy"]:
		await _lazy()
	if only in ["", "falls"]:
		_falls()
	print("%s, %d failed" % ["OK" if _fail == 0 else "NOT OK", _fail])
	OS.kill(OS.get_process_id())


## Follows the route; after a fall it starts again from the ledge before.
func _climb(sprint: bool, pause: float) -> void:
	var how := "run" if sprint else "walk"
	var route: Array = trail.course.route
	await _put(trail.start_point)
	var clock := 0.0
	var falls := 0
	var jumps := 0
	var k := 1
	var tries := {}
	var skipped := 0
	while k < route.size():
		var from: Dictionary = route[k - 1]
		var to: Dictionary = route[k]
		var jumped := false
		if from["jump"]:
			jumps += 1
			var wait := pause
			player.move_intent = Vector3.ZERO
			while wait > 0.0:
				await physics_frame
				wait -= 1.0 / 60.0
				clock += 1.0 / 60.0
		var t := 0.0
		var fell := false
		while true:
			var off: Vector3 = (to["p"] - player.global_position) * Vector3(1, 0, 1)
			if off.length() < (0.3 if to["jump"] and pause > 0.0 else 0.5) and (player.is_on_floor() or not from["jump"]):
				break
			# a jump carried past the next point: nobody walks back to it over boards that are giving way
			if k + 1 < route.size() and player.is_on_floor() and not to["jump"] and off.length() < 3.0 \
					and off.dot((route[k + 1]["p"] as Vector3) - (to["p"] as Vector3)) < 0.0:
				break
			# a run is eased off above the landing, as anybody does
			player.move_intent = off.normalized() * clampf(off.length() / (1.2 if sprint else 0.5), 0.25, 1.0)
			player.wants_sprint = sprint
			if from["jump"] and not jumped:
				# keys know only walking and running, and nobody steers or brakes in the air
				player.move_intent = off.normalized()
				player.wants_sprint = sprint and off.length() > 5.5
				player.wants_jump = true
				jumped = true
			await physics_frame
			t += 1.0 / 60.0
			clock += 1.0 / 60.0
			if player.global_position.y < minf(from["p"].y, to["p"].y) - 2.5 or t > 9.0:
				fell = true
				break
		if fell:
			falls += 1
			tries[k] = int(tries.get(k, 0)) + 1
			print("    %s: fell at %s, point %d, %s -> %s, at %s" % [how, to["what"], k, from["p"], to["p"], player.global_position])
			for c in player.get_slide_collision_count():
				var hit := player.get_slide_collision(c)
				if hit.get_normal().y < 0.6:
					print("      against %s at %s, normal %s" % [hit.get_collider().get_path(), hit.get_position(), hit.get_normal()])
			if tries[k] >= 2:
				_check(false, "%s: %s can be crossed" % [how, to["what"]])
				await _put(to["p"] + Vector3(0, 0.4, 0))
				k += 1
				skipped = k
				continue
			var spot := trail.safe_spot(trail.locate(from["p"]))
			await _put(spot["pos"])
			clock += 1.5
			while k > maxi(1, skipped) and (route[k - 1]["p"] as Vector3).distance_to(spot["pos"]) > 6.0:
				k -= 1
			while k > maxi(1, skipped) and route[k - 1]["jump"]:
				k -= 1
			continue
		k += 1
	player.move_intent = Vector3.ZERO
	_check(falls == 0, "%s: whole climb without a fall, %d jumps, %.0f s, boards that gave way %d" % [how, jumps, clock, trail.course.hazards.cracked])
	_check(player.global_position.distance_to(trail.top_point) < 2.0, "%s: ends at the top" % how)


## Runs each crossing straight, never jumping: how many are passed?
func _lazy() -> void:
	var passed: Array = []
	var total := 0
	for i in trail.legs:
		for c: Dictionary in trail.crossings[i]:
			if c["kind"] == "log":
				continue
			total += 1
			await _put(trail.road(i, c["s0"] - 3.0) + Vector3(0, 0.3, 0))
			var s: float = c["s0"] - 3.0
			var goal: float = c["s1"] + 1.0
			var t := 0.0
			while t < 9.0:
				s = trail.locate(player.global_position).y
				var off: Vector3 = (trail.road(i, minf(s + 1.5, goal + 1.0)) - player.global_position) * Vector3(1, 0, 1)
				player.move_intent = off.normalized()
				player.wants_sprint = true
				await physics_frame
				t += 1.0 / 60.0
				if player.global_position.y < trail.road(i, clampf(s, 0, trail.leg_length)).y - 2.0:
					break
				if s > goal:
					passed.append("leg %d %s" % [i, c["kind"]])
					break
	_check(passed.size() <= 2, "running on without jumping passes %d of %d crossings %s" % [passed.size(), total, passed])


func _falls() -> void:
	var bad := 0
	for i in trail.legs:
		for k in 85:
			var p := trail.road(i, float(k))
			var spot := trail.safe_spot(trail.locate(p))
			var back := i * trail.leg_length + k - float(spot["u"])
			if back < -0.6 or back > (62.0 if i == 5 else 36.0) or spot["pos"].y > p.y + 2.8:
				bad += 1
				if bad < 5:
					print("    leg %d s %d sends you back %.1f m to %s" % [i, k, back, spot["pos"]])
	_check(bad == 0, "a slip anywhere puts you on the ledge before it")
