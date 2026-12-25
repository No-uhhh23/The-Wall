extends SceneTree
## The attack button from press to blow: real button, real player, real Combatant. Needs a window, since a headless
## run cannot catch the mouse, but draws nothing (about 20 s):
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/press_blow_test.gd
## --only=<word> for the checks with that word in them.

const TICK := 1.0 / 60.0
var fails := 0
var world: Node3D
var p: Adventurer
var c: Combatant
var only := ""
var blows: Array = []        # {"at": ticks since the press, "heavy"}
var clock := 0


func _check(ok: bool, what: String) -> void:
	if only != "" and not what.contains(only):
		return
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _tick(n := 1) -> void:
	for i in n:
		await physics_frame
		clock += 1


func _down() -> void:
	Input.action_press("attack")


func _up() -> void:
	Input.action_release("attack")


## Standing ready, nothing under way, everything full.
func _fresh(kind := "") -> void:
	for a in ["attack", "block", "move_forward", "dodge"]:
		Input.action_release(a)
	await _tick(2)
	if kind != "":
		c.equip(WeaponData.make(kind))
	c._set_state(Combatant.State.IDLE)
	c._buffer = ""
	c._combo = 0
	await _tick(30)
	c.stamina = c.max_stamina
	c.mana = c.max_mana
	c.health.health = c.health.max_health
	blows.clear()
	clock = 0


## Ticks from the press to the strike, holding for `held` ticks. -1: no blow within a second and a half.
func _blow_after(held: int) -> int:
	_down()
	await _tick(held)
	_up()
	for i in 90:
		if not blows.is_empty():
			break
		await _tick()
	return blows[0].at if not blows.is_empty() else -1


func _hand() -> Vector3:
	var h: Node3D = p.look.get_slot("hand_r")
	return p.global_transform.affine_inverse() * h.global_position


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	Controls.apply()
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	ground.position.y = -0.5
	world.add_child(ground)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	await _tick(5)
	c = p.get_node("Combatant")
	c.struck.connect(func(m: Dictionary) -> void: blows.append({"at": clock, "heavy": m.heavy, "stamina": c.stamina}))
	await _tick(60)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _tick(5)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		print("FAIL  no mouse to catch: run it in a window (see the top)")
		quit(1)
		return

	await _all()
	print("%s: %d failure(s)" % [get_script().resource_path.get_file().get_basename(), fails])
	quit(1 if fails else 0)


func _all() -> void:
	for kind: String in ["sword", "greatsword", "hammer", "dagger", "spear", "mace", "fists", "staff"]:
		await _timing(kind)
	await _combo()
	await _cancels()
	await _reading()
	await _rolling()


func _timing(kind: String) -> void:
	await _fresh(kind)
	var magic := c.weapon.is_magic()
	var light: Dictionary = CombatMoves.cast(c.weapon, false) if magic else CombatMoves.light_combo(kind)[0]
	var heavy: Dictionary = CombatMoves.cast(c.weapon, true) if magic else CombatMoves.heavy(kind)
	var speed := c._speed()

	# the hand moves at once
	await _tick(30)
	var before := _hand()
	_down()
	await _tick(2)      # what a tick did is seen when the next begins; _process has posed it once by then
	var one := _hand().distance_to(before)
	await _tick(3)
	var four := _hand().distance_to(before)
	_check(c.state == Combatant.State.READY or c.state == Combatant.State.CAST, "%s: drawn back on the press (hand moved %.0f mm after 1 tick, %.0f after 4)" % [kind, one * 1000.0, four * 1000.0])
	_check(four > 0.02, "%s: and it shows" % kind)
	_up()
	await _tick(90)

	for held: int in [1, 3, 6, 12, 17]:
		await _fresh()
		var full := c.stamina
		var at := await _blow_after(held)
		var want := maxf(held, light.windup / speed / TICK)
		_check(at >= 0 and not blows[0].heavy and absf(at - want) <= 2.0, "%s: let go after %d ticks, light strike at tick %d (windup alone %.0f)" % [kind, held, at, light.windup / speed / TICK])
		if held == 6 and not magic and at >= 0:
			_check(absf(full - blows[0].stamina - c.weapon.stamina_cost) < 0.01, "%s: paid for once (%.1f)" % [kind, full - blows[0].stamina])
	await _fresh()
	var full := c.stamina
	var at := await _blow_after(40)
	var due: float = PlayerCombatInput.HEAVY_HOLD / TICK + heavy.windup / speed / TICK
	_check(at >= 0 and blows[0].heavy == bool(heavy.heavy) and absf(at - due) <= 2.0, "%s: held, heavy strike at tick %d (due %.0f)" % [kind, at, due])
	if not magic and at >= 0:
		# a slow windup outlasts the pause before stamina comes back
		_check(absf(full - blows[0].stamina - c.weapon.stamina_cost * 1.8) < 4.5, "%s: heavy paid for once" % kind)
	await _tick(90)
	_check(blows.size() == 1, "%s: one press, one blow" % kind)


func _combo() -> void:
	await _fresh("sword")
	for k in 2:
		_down()
		await _tick(4)
		_up()
		await _tick(4)
	await _tick(80)
	_check(blows.size() == 2 and c._combo == 0, "two fast taps, two blows (%d)" % blows.size())
	await _fresh()
	var names: Array = []
	var note := func(m: Dictionary) -> void: names.append(m.get("swing", ""))
	c.struck.connect(note)
	for k in 4:
		_down()
		await _tick(6)
		_up()
		await _tick(22)
	await _tick(60)
	c.struck.disconnect(note)
	_check(names == ["down_left", "up_right", "flat_left", "chop"], "four taps, the whole string %s" % [names])
	await _fresh()
	_down()
	await _tick(4)
	_up()
	await _tick(6)
	_down()             # pressed in mid-blow and kept down: a heavy follows
	await _tick(60)
	_up()
	await _tick(40)
	_check(blows.size() == 2 and blows[1].heavy, "a tap, then a hold: light, then heavy")


func _cancels() -> void:
	for t: int in [2, 5, 12]:
		await _fresh("sword")
		_down()
		await _tick(t)
		c.want_dodge = true
		await _tick(3)
		var rolled := c.state == Combatant.State.DODGE
		_up()
		await _tick(90)
		_check(rolled and blows.is_empty(), "cancel after %d ticks: a roll, no blow after it" % t)
		await _fresh()
		_down()
		await _tick(t)
		Input.action_press("block")
		await _tick(3)
		var guard := c.state == Combatant.State.BLOCK
		_up()
		await _tick(30)
		_check(guard and blows.is_empty() and c.state == Combatant.State.BLOCK, "cancel after %d ticks: guard up, no blow" % t)
		await _fresh()
		_down()
		await _tick(t)
		c.stagger(0.3, Vector3.ZERO)
		await _tick(3)
		_up()
		await _tick(60)
		_check(blows.is_empty() and c.state == Combatant.State.IDLE, "cancel after %d ticks: knocked off balance, no blow" % t)
		await _fresh()
		_down()
		await _tick(t)
		c.equip(WeaponData.make("mace"))
		c.on_weapon_swap()
		await _tick(3)
		_up()
		await _tick(60)
		_check(blows.is_empty() and c.state == Combatant.State.IDLE, "cancel after %d ticks: another weapon, no blow" % t)
	await _fresh("sword")
	_down()
	await _tick(5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE      # a menu
	await _tick(30)
	_check(blows.is_empty() and c.state == Combatant.State.IDLE and not c.hold_ready, "cancel: a menu opens, nothing left over")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _tick(2)
	_up()
	await _fresh()
	_down()
	await _tick(5)
	p.in_safe_zone = true
	await _tick(30)
	_check(c.state == Combatant.State.IDLE and blows.is_empty() and not c._driver().is_swinging(), "cancel: weapons put away, nothing left over")
	p.in_safe_zone = false
	_up()
	await _fresh()
	c.stamina = -5.0
	c._stamina_wait = 10.0
	_down()
	await _tick(8)
	_check(c.state == Combatant.State.IDLE, "cancel: too tired, stays as it was")
	# from behind a guard
	await _fresh()
	Input.action_press("block")
	await _tick(30)
	_down()
	await _tick(5)
	var info := {}
	var through := c.defend(20.0, null, info)
	_check(c.state == Combatant.State.READY and info.get("blocked", false) and not info.get("parried", false) and through < 20.0, "drawn back behind a guard: still guarded, no free parry")
	_up()
	await _tick(40)
	_check(blows.size() == 1, "and the blow comes")
	# a shield held up for a while: the press must not make a fresh parry of it
	for after: int in [2, 6, 10]:
		for shot in [false, true]:
			await _fresh("sword")
			c.equip(WeaponData.make("shield"))
			Input.action_press("block")
			await _tick(60)
			_down()
			await _tick(after)
			var hit := {"projectile": shot}
			var past := c.defend(20.0, null, hit)
			_check(hit.get("blocked", false) and not hit.get("parried", false) and past > 0.0, "shield up, %s %d ticks after the press: blocked, not parried (%.1f through)" % ["a shot" if shot else "a blow", after, past])
			_up()
	c.unequip_offhand()
	await _fresh("sword")
	# bows and crossbows
	await _fresh("bow")
	_down()
	await _tick(3)
	_check(c.state != Combatant.State.READY, "bow: as before (state %d)" % c.state)
	await _fresh("crossbow")
	_down()
	await _tick(3)
	_check(c.state != Combatant.State.READY, "crossbow: as before (state %d)" % c.state)


## What someone who watches for a windup sees.
func _reading() -> void:
	await _fresh("sword")
	var early := false
	_down()
	for i in 18:
		await _tick()
		early = early or c.is_winding_up()
	_check(not early, "reading: undecided for 18 ticks, no windup to see")
	await _tick(4)
	_check(c.is_winding_up() and c._move.heavy and c.time_to_strike() > 0.2, "reading: then a heavy, %.2f s ahead" % c.time_to_strike())
	_up()
	await _tick(60)
	await _fresh()
	_down()
	await _tick(3)
	_up()
	await _tick(2)
	_check(c.is_winding_up(), "reading: a light can be seen once let go")


## A roll under way, `t` ticks old.
func _roll(kind: String, t: int) -> void:
	await _fresh(kind)
	c.want_dodge = true
	await _tick(2)
	_check(c.state == Combatant.State.DODGE, "roll: %s, rolling" % kind)
	await _tick(t)
	blows.clear()


func _tap(ticks := 3) -> void:
	_down()
	await _tick(ticks)
	_up()


func _rolling() -> void:
	var lasts := int(Combatant.DODGE_TIME / TICK)
	for kind: String in ["dagger", "sword", "hammer", "staff"]:
		var missed := []
		var late := 0
		var due := 0
		for t in range(0, lasts - 4, 3):
			await _roll(kind, t)
			var up_at := clock + lasts - t - 1
			await _tap()
			await _tick(100)
			if blows.size() != 1 or blows[0].heavy:
				missed.append([t, blows.size()])
			else:
				late = maxi(late, blows[0].at - up_at)
				due = int(((CombatMoves.cast(c.weapon, false) if c.weapon.is_magic() else CombatMoves.light_combo(kind)[0]) as Dictionary).windup / c._speed() / TICK)
		_check(missed.is_empty() and late <= due + 2, "roll: %s, a tap at any moment gives one light blow as it ends (%d ticks after at most, its windup is %d) %s" % [kind, late, due, missed])
		await _roll(kind, 2)
		_down()
		await _tick(60)
		_up()
		await _tick(90)
		_check(blows.size() == 1 and (blows[0].heavy or c.weapon.is_magic()), "roll: %s, held through it gives one heavy blow (%d)" % [kind, blows.size()])
	# mashing
	await _roll("sword", 1)
	var rolled := 0
	for k in 4:
		await _tap(2)
		await _tick(3)
	for i in 90:
		await _tick()
		if c.state == Combatant.State.DODGE and c._state_time < TICK * 1.5:
			rolled += 1
	_check(blows.size() == 1 and rolled == 0, "roll: four taps in it, one blow and no roll more (%d, %d)" % [blows.size(), rolled])
	await _roll("sword", 2)
	await _tap()
	_down()                # tapped, then pressed again and held: the last press counts
	await _tick(60)
	_up()
	await _tick(60)
	_check(blows.size() == 1 and blows[0].heavy, "roll: a tap, then a press held: only the heavy one (%d)" % blows.size())
	# thought better of
	for held in [false, true]:
		await _roll("sword", 2)
		_down()
		await _tick(4)
		if not held:
			_up()
		Input.action_press("block")
		await _tick(40)
		var guard := c.state == Combatant.State.BLOCK
		_up()
		await _tick(60)
		_check(guard and blows.is_empty(), "roll: a press%s, then the guard: no blow (%d)" % [" still held" if held else "", blows.size()])
		await _roll("sword", 2)
		_down()
		await _tick(4)
		if not held:
			_up()
		c.stagger(0.2, Vector3.ZERO)
		await _tick(30)
		_up()
		await _tick(60)
		_check(blows.is_empty(), "roll: a press%s, then knocked off balance: no blow (%d)" % [" still held" if held else "", blows.size()])
	await _roll("sword", 2)
	Input.action_press("block")
	await _tick(5)
	await _tap()
	await _tick(60)
	_check(blows.size() == 1, "roll: guard held down already, then a tap: the blow comes (%d)" % blows.size())
	await _roll("sword", 2)
	await _tap()
	c.want_dodge = true
	await _tick(100)
	_check(blows.is_empty(), "roll: a tap, then a second roll: no blow (%d)" % blows.size())
	await _roll("sword", 2)
	await _tap()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE      # a menu opens
	await _tick(4)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _tick(90)
	_check(blows.is_empty(), "roll: a tap, then a menu: no blow (%d)" % blows.size())
	await _roll("sword", 2)
	await _tap()
	c.equip(WeaponData.make("mace"))
	c.on_weapon_swap()
	await _tick(90)
	_check(blows.is_empty(), "roll: a tap, then another weapon: no blow (%d)" % blows.size())
	PlayerData.add_item(PlayerData.ARROW, 20)
	await _roll("bow", 2)
	_down()
	await _tick(60)
	_check(c.state == Combatant.State.DRAW and c.draw_amount > 0.3, "roll: a bow held through it is being drawn (%.2f)" % c.draw_amount)
	_up()
	await _tick(60)
