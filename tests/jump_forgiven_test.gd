extends SceneTree
## Jump presses a moment too late (off an edge) or too early (before landing) still count, and nothing
## else jumps because of it. Real keys, the real player, about 10 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/jump_forgiven_test.gd [-- --log]
## --log prints height and speed for every tick.

var fails := 0
var p: Adventurer
var world: Node3D
var log_all := false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at - Vector3(0, size.y * 0.5, 0)
	world.add_child(b)


func _tick(n := 1) -> void:
	for i in n:
		await physics_frame
		if log_all:
			print("      y %.2f  vy %.2f  floor %s" % [p.global_position.y, p.velocity.y, p.is_on_floor()])


## What a tick did can be read when the next one begins, so this takes two.
func _press() -> void:
	Input.action_press("jump")
	await _tick()
	Input.action_release("jump")
	await _tick()


## Stands still on the high floor (y = 6), or lower down.
func _stand(at := Vector3(0, 6.05, 0)) -> void:
	for a in ["move_forward", "jump", "sprint", "attack"]:
		Input.action_release(a)
	p.velocity = Vector3.ZERO
	p.global_position = at
	await _tick(25)


## Runs off the edge at z = -10 and presses `late` ticks after the ground is gone. How high it goes after that.
func _off_edge(late: int, sprint := true) -> Dictionary:
	await _stand(Vector3(0, 6.05, -5))
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	while p.is_on_floor():
		await _tick()
	await _tick(late - 1)
	var y := p.global_position.y
	await _press()
	var speed := p.velocity.y
	var top := y
	while not p.is_on_floor():
		await _tick()
		top = maxf(top, p.global_position.y)
	return {"rise": top - y, "speed": speed}


func _hold(keys: Array) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		if a in keys:
			Input.action_press(a)
		else:
			Input.action_release(a)


func _level() -> Vector2:
	return Vector2(p.velocity.x, p.velocity.z)


## Once off the feet the keys bend a jump or brake it by at most AIR_CONTROL of its speed; letting go changes nothing (Noah, Jan 2).
func _little_steering() -> void:
	for turn in [["move_left", "sprint"], ["move_back", "sprint"], ["move_forward", "sprint"], []]:
		await _stand(Vector3(0, 6.05, 8))
		_hold(["move_forward", "sprint"])
		await _tick(40)
		await _press()
		var before := _level()
		var off := 0.0
		var fastest := 0.0
		_hold(turn)
		while not p.is_on_floor():
			off = maxf(off, _level().distance_to(before))
			fastest = maxf(fastest, _level().length())
			await _tick()
		var most := before.length() * Adventurer.AIR_CONTROL
		var bends: bool = turn.size() > 0 and turn[0] != "move_forward"
		_check(before.length() > 6.0 and fastest < before.length() + 0.05 and (absf(off - most) < most * 0.25 if bends else off < 0.05),
				"running jump, then %s: %.1f m/s, changed by %.2f of at most %.2f" % [turn, before.length(), off, most])
		await _tick(30)
		_check(_level().length() < 0.1 if turn.is_empty() else _level().length() > 3.0, "  and steers again on the ground")
	await _stand()
	_hold([])
	await _press()
	await _tick(12)
	_hold(["move_forward"])
	await _tick(8)
	var first := _level()
	_hold(["move_back"])
	await _tick(8)
	_check(absf(first.length() - p.walk_speed * 0.5) < 0.1 and _level().dot(first) > 0.0 and _level().length() > first.length() * 0.6, "from a stand: half a walk the way first asked for, no turning back %s" % first)
	# a dodge over the edge goes on, no faster than a walk
	await _stand(Vector3(0, 6.05, -9.7))
	var cb: Combatant = p.get_node("Combatant")
	_hold(["move_forward"])
	await _tick(2)
	cb._try_dodge()
	_hold([])
	while p.is_on_floor():
		await _tick()
	while cb.state == Combatant.State.DODGE:
		await _tick()
	await _tick(12)
	_check(not p.is_on_floor() and _level().length() <= p.walk_speed + 0.05, "a dodge over an edge: %.1f m/s afterwards" % _level().length())
	# set down somewhere in mid flight: straight down from there
	await _stand(Vector3(0, 6.05, 8))
	_hold(["move_forward", "sprint"])
	await _tick(40)
	await _press()
	_hold([])
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, 9, 0)
	await _tick(10)
	_check(_level().length() < 0.1, "set down elsewhere in the air: the leap is over")
	# a ledge: jumping against it, the speed comes back above the edge
	_box(Vector3(0, 6.9, -6), Vector3(4, 0.9, 4))
	await _stand(Vector3(0, 6.05, -3.3))
	_hold(["move_forward"])
	await _tick(20)
	await _press()
	await _tick(60)
	_check(p.global_position.y > 6.8, "up a ledge pressed against it (y %.2f)" % p.global_position.y)
	_hold([])


## Drops from `up` metres and presses `early` ticks before the feet touch. Ticks from landing to leaving again, or -1.
func _before_landing(early: int, up := 2.0, meanwhile := Callable()) -> int:
	# once without a press, to know when it lands
	await _stand()
	p.global_position.y += up
	var n := 0
	await _tick(2)
	while not p.is_on_floor():
		await _tick()
		n += 1
	await _stand()
	p.global_position.y += up
	await _tick(2)
	await _tick(n - early)
	await _press()
	if meanwhile.is_valid():
		meanwhile.call()
	while not p.is_on_floor() and p.velocity.y < 1.0:
		await _tick()
	for i in 30:
		if p.velocity.y > 1.0:
			return i
		await _tick()
	return -1


func _initialize() -> void:
	log_all = "--log" in OS.get_cmdline_user_args()
	Controls.apply()
	world = Node3D.new()
	root.add_child(world)
	_box(Vector3(0, 6, 0), Vector3(20, 1, 20))
	_box(Vector3(0, 0, 0), Vector3(200, 1, 200))
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	await _tick(60)

	await _stand()
	await _press()
	var top := p.global_position.y
	while not p.is_on_floor():
		await _tick()
		top = maxf(top, p.global_position.y)
	var full := top - 6.0
	print("a jump from standing rises %.2f m" % full)

	for late in [1, 3, 6]:
		var r: Dictionary = await _off_edge(late)
		_check(absf(r.speed - p.jump_velocity) < 0.01 and r.rise > full - 0.12, "%d ticks after the edge: a full jump (speed %.2f, %.2f m)" % [late, r.speed, r.rise])
	for late in [9, 14]:
		var r: Dictionary = await _off_edge(late)
		_check(r.speed < 0.0 and r.rise <= 0.0, "%d ticks after the edge: no jump (speed %.2f)" % [late, r.speed])

	await _little_steering()

	# no second one
	for gap in [0, 1, 3, 5, 10, 20]:
		await _stand()
		await _press()
		await _tick(gap)
		var before := p.velocity.y
		await _press()
		_check(p.velocity.y < before, "a second press %d ticks after a jump does nothing" % (gap + 1))
	var late_twice: Array = []
	await _stand(Vector3(0, 6.05, -5))
	Input.action_press("move_forward")
	while p.is_on_floor():
		await _tick()
	await _tick(2)
	for i in 3:
		await _press()
		late_twice.append(p.velocity.y)
	_check(late_twice[0] > late_twice[1] and late_twice[1] > late_twice[2], "pressing three times off the edge jumps once %s" % [late_twice])

	for early in [1, 4, 8]:
		var n := await _before_landing(early)
		_check(n >= 0 and n <= 2, "%d ticks before landing: up again after %d" % [early, n])
	_check(await _before_landing(14) == -1, "14 ticks before landing: forgotten")

	# what must not jump later
	var pc := p.get_node("PlayerController")
	var cb: Combatant = p.get_node("Combatant")
	_check(await _before_landing(6, 2.0, func() -> void: pc.process_mode = Node.PROCESS_MODE_DISABLED) == -1, "a menu or a talk opened in the air: no jump")
	pc.process_mode = Node.PROCESS_MODE_INHERIT
	_check(await _before_landing(6, 2.0, func() -> void: cb.stagger(0.12, Vector3.ZERO)) == -1, "stunned in the air: no jump")
	await _tick(60)
	await _stand()
	cb.stagger(0.3, Vector3.ZERO)
	await _tick(12)
	await _press()
	await _tick(20)
	_check(p.is_on_floor(), "pressed while stunned: no jump afterwards")
	# thrown up by something else
	await _stand()
	p.velocity.y = 4.0
	await _tick(3)
	await _press()
	_check(p.velocity.y < 4.0, "thrown into the air: a press adds nothing (%.2f)" % p.velocity.y)

	# water: a press above it changes nothing about how it carries you up
	var tops: Array = []
	for press in [false, true]:
		await _stand()
		Adventurer.water_level = 8.0
		p.global_position.y = 9.0
		await _tick(3)
		if press:
			await _press()
		while not p.swimming:
			await _tick()
		var up := -INF
		for i in 60:
			await _tick()
			up = maxf(up, p.velocity.y)
		tops.append(up)
		Adventurer.water_level = -INF
	_check(absf(tops[0] - tops[1]) < 0.05, "a press just above water: no leap out of it %s" % [tops])

	# a long drop hurts, press or not
	var hurt: Array = []
	for press in [false, true]:
		var h := Combat.health_of(p)
		h.regen_per_second = 0.0
		await _stand()
		h.health = h.max_health
		p.global_position.y += 12.0
		await _tick(3)
		while not p.is_on_floor():
			if press and p.global_position.y < 7.5 and not Input.is_action_pressed("jump"):
				Input.action_press("jump")
			await _tick()
		hurt.append(h.max_health - h.health)
		await _tick(60)
	_check(hurt[0] > 5.0 and absf(hurt[0] - hurt[1]) < 0.5, "a 12 m drop costs the same with a press before landing %s" % [hurt])

	print("jump: %d failure(s)" % fails)
	quit(1 if fails else 0)
