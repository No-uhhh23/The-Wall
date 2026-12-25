extends SceneTree
## What the camera does when things come between it and you: posts, people, walls, corners. The real player scene;
## measures metres moved along the arm per frame, and that the camera never sits in or behind a wall. About 15 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/camera_arm_test.gd [-- --log]
## Also runs on versions without CameraArm, to compare.

const T := 1.0 / 60.0
var fails := 0
var world: Node3D
var p: Adventurer
var pc: Node
var cam: Camera3D
var arm: Node3D
var things: Array[Node] = []
var log_all := false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _solid(at: Vector3, size: Vector3, person := false) -> Node3D:
	var b: CollisionObject3D = CharacterBody3D.new() if person else AnimatableBody3D.new()
	var c := CollisionShape3D.new()
	if person:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.8
		c.shape = cap
	else:
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		(b as AnimatableBody3D).sync_to_physics = false
	b.add_child(c)
	b.position = at
	world.add_child(b)
	things.append(b)
	return b


func _fresh() -> void:
	for t in things:
		t.queue_free()
	things.clear()
	for a in ["move_left", "move_right", "move_back", "sprint"]:
		Input.action_release(a)
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, 0.05, 0)
	pc._yaw = 0.0
	pc._pitch = -0.1
	await _frames(60)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _dist() -> float:
	return cam.global_position.distance_to(pc.pivot.global_position)


## In something solid, or with a wall between it and you.
func _bad() -> bool:
	var space := p.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.07      # the picture's edge at the near plane
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = cam.global_position
	q.exclude = [p.get_rid()]
	for hit in space.intersect_shape(q):
		if not hit.collider is CharacterBody3D:
			return true
	return false


func _behind() -> bool:
	var q := PhysicsRayQueryParameters3D.create(pc.pivot.global_position, cam.global_position)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and not hit.collider is CharacterBody3D


## Runs `step` every frame and says how the camera went. in/out: the most in one frame; bad, behind: frames.
func _watch(n: int, step: Callable) -> Dictionary:
	var r := {"in": 0.0, "out": 0.0, "bad": 0, "behind": 0, "near": INF}
	var last := _dist()
	for i in n:
		step.call(i)
		await process_frame
		var d := _dist()
		r["in"] = maxf(r["in"], last - d)
		r["out"] = maxf(r["out"], d - last)
		r["near"] = minf(r["near"], d)
		r["bad"] += int(_bad())
		r["behind"] += int(_behind())
		if log_all:
			print("      %3d  %.2f m %s%s" % [i, d, "  IN" if _bad() else "", "  behind" if _behind() else ""])
		last = d
	r["last"] = last
	return r


func _say(r: Dictionary) -> String:
	return "in %.2f, out %.2f m a frame, nearest %.2f, ends %.2f, in something %d, behind something %d frames" % [r["in"], r["out"], r.near, r.last, r.bad, r.behind]


func _initialize() -> void:
	log_all = "--log" in OS.get_cmdline_user_args()
	Controls.apply()
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := _solid(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	things.clear()
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	pc = p.get_node("PlayerController")
	cam = p.find_child("Camera3D", true, false)
	await _fresh()
	await _frames(60)
	var full := _dist()
	print("camera stands %.2f m back" % full)
	var side: float = pc._side

	for z: float in [0.7, 1.5, 2.5, 2.8]:      # you walk past it, sideways
		await _fresh()
		_solid(Vector3(side - 2.0, 1.5, z), Vector3(0.3, 3, 0.3))
		Input.action_press("move_left")
		var r: Dictionary = await _watch(80, func(_i: int) -> void: pass)
		_check(maxf(r["in"], r["out"]) < 0.1 and r.bad == 0, "a post passes %.1f m behind: %s" % [z, _say(r)])
	await _fresh()
	var beam := _solid(Vector3(0, 3.0, 1.6), Vector3(6, 0.2, 0.2))
	var rb: Dictionary = await _watch(120, func(i: int) -> void: beam.global_position.y = 3.0 - 2.0 * T * i)
	_check(maxf(rb["in"], rb["out"]) < 0.1, "a rail passes: %s" % _say(rb))
	for z: float in [0.9, 1.8, 2.8]:
		await _fresh()
		var who := _solid(Vector3(side - 2.5, 0.95, z), Vector3.ZERO, true)
		var r: Dictionary = await _watch(100, func(i: int) -> void: who.global_position.x = side - 2.5 + 4.0 * T * i)
		_check(maxf(r["in"], r["out"]) < 0.02, "a person passes %.1f m behind: %s" % [z, _say(r)])

	await _fresh()
	_solid(Vector3(0, 2, 6), Vector3(12, 4, 0.3))
	Input.action_press("move_back")
	var w: Dictionary = await _watch(110, func(_i: int) -> void: pass)
	_check(w.bad == 0 and w.behind == 0 and w["in"] < 0.2, "backing into a wall: %s" % _say(w))
	Input.action_release("move_back")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	w = await _watch(90, func(_i: int) -> void: pass)
	Input.action_release("move_forward")
	_check(w.bad == 0 and w.behind == 0 and w["out"] < 0.35 and w.last > full - 0.05, "and away from it again: %s" % _say(w))

	for sprint in [false, true]:
		await _fresh()
		_solid(Vector3(-5.6, 2, 1.7), Vector3(8, 4, 0.4))      # its corner stands at x = -1.6
		p.global_position.x = 2.0
		await _frames(30)
		Input.action_press("move_left")
		if sprint:
			Input.action_press("sprint")
		var c: Dictionary = await _watch(70, func(_i: int) -> void: pass)
		_check(c.bad == 0 and c.behind == 0, "%s past a corner, wall comes behind you: %s" % ["running" if sprint else "walking", _say(c)])
		Input.action_release("move_left")
		Input.action_press("move_right")
		c = await _watch(130, func(_i: int) -> void: pass)
		_check(c.bad == 0 and c.behind == 0 and c["out"] < 0.35 and c.last > full - 0.05, "and back out: %s" % _say(c))
	for speed: float in [2.0, 6.0]:
		await _fresh()
		_solid(Vector3(1.9, 2, 0), Vector3(0.4, 4, 12))
		var t: Dictionary = await _watch(int(TAU / speed / T) + 40, func(_i: int) -> void: pc._yaw += speed * T)
		_check(t.bad == 0 and t.behind == 0 and t["out"] < 0.35, "turning round beside a wall, %.0f radians a second: %s" % [speed, _say(t)])
	await _fresh()
	for i in 12:
		_solid(Vector3(i * 0.5 - 4.0, 1.5, 1.4), Vector3(0.12, 3, 0.12))
	Input.action_press("move_left")
	var f: Dictionary = await _watch(60, func(_i: int) -> void: pass)
	_check(f["in"] < 0.25 and f["out"] < 0.2, "along a fence, a post every 50 cm: %s" % _say(f))
	await _fresh()
	_solid(Vector3(0, 1.0, 3.2), Vector3(14, 0.4, 5)).rotation.x = -0.5      # a slope behind you
	await _frames(60)
	var g: Dictionary = await _watch(80, func(i: int) -> void: pc._pitch = lerpf(-0.6, 0.5, i / 80.0))
	_check(g.bad == 0 and g.behind == 0, "looking up from a slope: %s" % _say(g))

	# what it costs
	await _fresh()
	if pc.get("_arm") != null:
		for what in ["nothing", "a post", "a wall"]:
			await _fresh()
			if what == "a post":
				_solid(Vector3(side, 1.5, 1.5), Vector3(0.3, 3, 0.3))
			elif what == "a wall":
				_solid(Vector3(0, 2, 1.5), Vector3(12, 4, 0.3))
			await _frames(5)
			pc._arm._moves = Vector3(1, 0, 0)
			var t0 := Time.get_ticks_usec()
			for i in 2000:
				pc._arm._moves = Vector3(3, 0, 0)
				pc._arm.place(0.0)
			print("cost behind you: %s, %.1f us a frame while moving" % [what, (Time.get_ticks_usec() - t0) / 2000.0])
	print("camera arm: %d failure(s)" % fails)
	quit(1 if fails else 0)
