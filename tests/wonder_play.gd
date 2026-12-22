extends SceneTree
## Plays the wonders you do something with, in the real land, with the real player's body
## walked by script: is the throw high enough, does the hill carry you, can you get out.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/wonder_play.gd -- --no-mobs --no-mount [--only=leap,barrow]

var passed := 0
var failed := 0
var scene: Node
var ws: Wonders
var me: Node                 # the player
var w: Wonder
var hp := 0.0


func ok(what: String, yes: bool, extra := "") -> void:
	passed += int(yes)
	failed += int(not yes)
	print("ok    " if yes else "FAIL  ", what, "  ", extra)


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.disable_3d = true
	_run.call_deferred()


func _run() -> void:
	var only: Array = ["leap", "old_moss", "barrow", "ninepins", "grass_hunter"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	if not scene.north_ready:
		await scene.north_built
	WorldTime.set_time(2, 12.0)
	WorldTime.frozen = true
	ws = scene.wonders
	me = scene.player
	for c in me.get_children():
		if c is PlayerController:                     # the script holds the keys
			c.process_mode = Node.PROCESS_MODE_DISABLED
	for id: String in only:
		var s: Dictionary = ws.spots[id]
		me.global_position = Vector3(s.xz.x, scene.gen.height_at(s.xz.x, s.xz.y) + 60.0, s.xz.y)
		me.velocity = Vector3.ZERO
		await scene.terrain.refresh_now(me.global_position)
		w = ws.made.get(id)
		while w == null or not w.built:
			if w == null and not ws._busy:
				w = await ws._make(id)
			else:
				await process_frame
				w = ws.made.get(id)
		await call("_" + id)
	print("%d passed, %d failed" % [passed, failed])
	OS.kill(OS.get_process_id())


## Puts the player down at a spot of the wonder's own.
func put(p: Vector3) -> void:
	me.global_position = w.to_global(p)
	me.velocity = Vector3.ZERO
	me.move_intent = Vector3.ZERO
	me.wants_sprint = false
	await wait(0.5)
	hp = health()


func health() -> float:
	return Combat.health_of(me).health


func at() -> Vector3:
	return w.to_local(me.global_position)


func wait(seconds: float, each := Callable()) -> void:
	for i in int(seconds * 60.0):
		await physics_frame
		if each.is_valid():
			each.call()


## Heads for a spot (w's own x, z).
func steer(x: float, z: float, sprint := false, slack := 0.3) -> bool:
	var to := Vector3(x, 0, z) - at()
	to.y = 0
	me.wants_sprint = sprint
	me.move_intent = (w.global_basis * to).normalized() if to.length() > slack else Vector3.ZERO
	return to.length() <= slack


func go(x: float, z: float, sprint := false, longest := 12.0) -> bool:
	for i in int(longest * 60.0):
		if steer(x, z, sprint):
			return true
		await physics_frame
	return false


func _leap() -> void:
	await put(Vector3(0, w.g(0, 0) + 0.9, 0))
	var isle: Vector3 = w._isle.position
	var most := [-1e9, 0.0]
	var landed := [-1.0]
	await wait(12.0, func() -> void:
		var p := at()
		most[0] = maxf(most[0], p.y)
		most[1] += 1.0 / 60.0
		if p.y > w.g(0, 0) + 12.0 and landed[0] < 0.0:
			steer(isle.x - 0.8, isle.z + 0.4)
		if landed[0] < 0.0 and p.y > isle.y - 1.0 and me.is_on_floor():
			landed[0] = most[1]
			me.move_intent = Vector3.ZERO)
	ok("leap: thrown higher than the stone", most[0] > isle.y + 2.0, "top %.1f m, stone at %.1f m" % [most[0] - w.g(0, 0), isle.y - w.g(0, 0)])
	ok("leap: lands on the stone", landed[0] > 0.0 and absf(at().y - isle.y) < 1.2, "after %.1f s" % landed[0])
	var a := [0.0, 0.0]
	me.move_intent = w.global_basis * Vector3(1, 0, 0.3).normalized()
	await wait(9.0, func() -> void:
		a[0] = minf(a[0], me.velocity.y)
		if at().y < isle.y - 4.0:
			me.move_intent = Vector3.ZERO)
	var p := at()
	ok("leap: and a way down that does not hurt", me.is_on_floor() and p.y < w.g(p.x, p.z) + 1.5 and health() >= hp - 0.5, "fastest fall %.1f m/s, health %.0f of %.0f" % [-a[0], health(), hp])


func _old_moss() -> void:
	var b: Node3D = w._body
	await put(b.transform * Vector3(0.2, 4.2, -0.8))
	await wait(1.0)
	var from := b.to_local(me.global_position)
	var began: float = w._along
	var most := [0.0, 1e9]
	await wait(60.0, func() -> void:
		var p := b.to_local(me.global_position)
		most[0] = maxf(most[0], Vector2(p.x - from.x, p.z - from.z).length())
		most[1] = minf(most[1], p.y))
	ok("old_moss: carries you for a minute", most[0] < 0.6 and most[1] > 2.4, "slid at most %.2f m, lowest %.2f m up, it walked %.0f m" % [most[0], most[1], w._along - began])
	var low := [1e9]
	for spot: Vector2 in [Vector2(-0.8, -1.2), Vector2(-0.6, 0.8), Vector2(0.7, -1.0)]:
		await wait(2.5, func() -> void:
			var to: Vector3 = b.global_basis * (Vector3(spot.x, 0, spot.y) - b.to_local(me.global_position))
			to.y = 0
			me.move_intent = to.normalized() if to.length() > 0.25 else Vector3.ZERO
			low[0] = minf(low[0], b.to_local(me.global_position).y))
	ok("old_moss: you can walk about up there", low[0] > 2.2, "lowest %.2f m" % low[0])
	me.move_intent = b.global_basis * Vector3(1, 0, 0)
	await wait(4.0)
	me.move_intent = Vector3.ZERO
	await wait(1.0)
	var p := at()
	ok("old_moss: and get off again", me.is_on_floor() and p.y < w.g(p.x, p.z) + 0.6 and health() >= hp - 0.5, "health %.0f of %.0f" % [health(), hp])


func _barrow() -> void:
	for run: Array in [["at a run, after a second to stare", true, 1.0], ["at a walk, at once", false, 0.3], ["after standing still for five seconds", true, 5.0]]:
		w.rest()
		w._dread = 0.0
		await put(Vector3(0, w.g(0, -13.0) + 0.5, -13.0))
		var inside := true
		for i in range(1, 12):
			var p: Vector3 = w._on(w._long * i / 12.0)
			inside = await go(p.x, p.z) and inside
		ok("barrow: you can walk in", inside and w._depth(at()) > w._long * 0.7, "%.1f m of %.1f" % [w._depth(at()), w._long])
		me.move_intent = Vector3.ZERO
		w.wake_it()
		await wait(run[2])
		var gap := [1e9]
		var out := false
		for i in 60 * 14:
			var deep: float = w._depth(at())
			if deep < 0.6:
				out = true
				break
			if w._chase >= 0.0:
				gap[0] = minf(gap[0], w._long + 0.8 - w._chase - deep)
			var p: Vector3 = w._on(maxf(deep - 1.2, 0.0))
			steer(p.x, p.z - (1.5 if deep < 1.4 else 0.0), run[1])
			await physics_frame
			if health() < hp - 1.0:
				break
		var hurt := health() < hp - 1.0
		ok("barrow: " + run[0], hurt == (run[2] > 4.0) and (out or hurt), "caught" if hurt else "got out, closest it came %.1f m behind" % gap[0])
		me.move_intent = Vector3.ZERO
		await wait(1.0)
		Combat.health_of(me).health = Combat.health_of(me).max_health


func _ninepins() -> void:
	for aim: float in [0.0, 0.25, -0.6]:
		await put(Vector3(aim, w.g(0, -10.6) + 0.4, -10.7))
		w._bowl()
		await wait(7.6)
		var score: int = w._score
		await wait(7.5)
		var b: RigidBody3D = w._ball
		ok("ninepins: thrown %.2f m off the middle" % aim, score > 0 or absf(aim) > 0.5, "%d down" % score)
		ok("ninepins: the ball comes back", b.position.distance_to(w._home.origin) < 0.05 and w._back < 0.0 and w._count() == 0, "%.2f m from home, %d still down" % [b.position.distance_to(w._home.origin), w._count()])


func _grass_hunter() -> void:
	for run: Array in [["walking straight in", false], ["sprinting straight in", true]]:
		w.rest()
		await put(Vector3(-9, w.g(-9, -18) + 0.4, -18))
		var near := [1e9]
		var got := -1.0
		for i in 60 * 9:
			steer(8, 12, run[1])
			await physics_frame
			var p := at()
			near[0] = minf(near[0], Vector2(p.x, p.z).distance_to(w._at))
			if health() < hp - 1.0:
				got = i / 60.0
				break
		ok("grass_hunter: leaves a furrow", Array(w._path).filter(func(v: Vector3) -> bool: return v.z > 0.2).size() >= 4)
		print("      grass_hunter: ", run[0], ": ", "bitten after %.1f s" % got if got >= 0.0 else "not bitten, %.1f m at the nearest" % near[0])
		me.move_intent = Vector3.ZERO
		await wait(1.5)
		Combat.health_of(me).health = Combat.health_of(me).max_health
	# From stone to stone, as it wants to be done.
	w._sulk = 0.0
	await put(Vector3(0, w._stood[0] + 0.6, -14.6))
	ok("grass_hunter: the first stone holds you", at().y > w._stood[0] - 0.5, "%.2f m" % (at().y - w.g(0, -14.6)))
	var bites := 0
	for i in range(1, 5):
		var s: Array = w.STONES[i]
		for k in 60 * 3:
			var done := steer(s[0], s[1], true, 0.5)
			var p := at()
			var edge := Vector2(p.x - w.STONES[i - 1][0], p.z - w.STONES[i - 1][1]).length()
			if not done and me.is_on_floor() and edge > float(w.STONES[i - 1][2]) * 0.25 and edge < 2.2:
				me.wants_jump = true
			await physics_frame
			if "--trace" in OS.get_cmdline_user_args() and k % 6 == 0:
				print("      ", i, " ", at() - Vector3(0, w.g(at().x, at().z), 0), " floor ", me.is_on_floor(), " v ", me.velocity.length())
			if done and me.is_on_floor():
				break
		var p := at()
		ok("grass_hunter: jumps to stone %d" % i, p.y > w.g(p.x, p.z) + 0.6, "%.2f m up" % (p.y - w.g(p.x, p.z)))
		await wait(0.3)
	ok("grass_hunter: without a bite", health() >= hp - 0.5, "health %.0f of %.0f" % [health(), hp])
