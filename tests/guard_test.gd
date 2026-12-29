extends "res://tests/skills_test.gd"
## A parry is timed, not hammered: a guard raised again within 0.45 s only blocks (Combatant.GUARD_RESTS_MSEC).
##   godot --headless --fixed-fps 60 --path . --script res://tests/guard_test.gd
var p: Node3D
var c: Combatant


func _ticks(sec: float) -> void:
	for i in roundi(sec * 60.0): await physics_frame


func _hero() -> void:
	await _clear()
	p = _spawn_player("metal")
	await physics_frame
	c = Combat.combatant_of(p)
	c.equip(WeaponData.make("sword"))
	var hands := p.get_node_or_null("PlayerCombatInput")
	if hands: hands.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(0.6)


func _press(down: bool, sec: float) -> void:
	c.want_block = down
	await _ticks(sec)


func _blow() -> Dictionary:
	var info := {"type": "slash"}
	Combat.deal_damage(null, p, 5.0, info)
	return info


func _run() -> void:
	_make_world()
	await _hero()
	await _press(true, 0.08)
	ok(_blow().get("parried", false), "a rested guard parries")
	ok(_blow().get("parried", false), "and the next foe's blow in the same moment")
	await _press(false, 0.1)
	await _press(true, 0.08)
	ok(_blow().get("parried", false), "a parry clears the wait")

	await _hero()
	await _press(true, 0.08)
	await _press(false, 0.1)
	await _press(true, 0.08)
	var hit := _blow()
	ok(hit.get("blocked", false) and not hit.get("parried", false) and hit.get("hasty_guard", false), "pressed twice in nerves: it blocks")
	await _press(true, 0.2)
	ok(not _blow().get("hasty_guard", false), "a blow long after the press is an ordinary block")
	await _press(false, 0.5)
	await _press(true, 0.08)
	ok(_blow().get("parried", false), "after a rest it parries again")

	# Held between the blows, let go and raised again for the next one: that is timing too.
	await _hero()
	for k in 3:
		await _press(true, 1.2)
		await _press(false, 0.1)
		await _press(true, 0.08)
		ok(_blow().get("parried", false), "held, let go and raised for blow %d" % (k + 1))
	await _hero()
	await _press(true, 0.6)
	await _press(false, 0.1)
	await _press(true, 0.5)
	await _press(false, 0.1)
	await _press(true, 0.08)
	ok(not _blow().get("parried", false), "but not twice in a row, blindly")

	# Out from behind the guard with a blow half drawn, and back: the guard never came down.
	await _hero()
	await _press(true, 0.5)
	c.hold_ready = true
	await _ticks(0.1)
	c.hold_ready = false
	await _ticks(0.05)
	ok(not _blow().get("parried", false), "a blow begun and dropped makes no fresh parry")

	# The guard that draws the weapon out of a walk parries like any other.
	await _hero()
	await _press(true, 0.02)
	c.on_weapon_swap()
	await _ticks(0.05)
	ok(_blow().get("parried", false), "the first guard of a fight, with the weapon still coming to the hand")

	# Whoever presses twice in nerves is told why, once.
	await _hero()
	var a: Node = load("res://scripts/essentials/player_assist.gd").new()
	p.add_child(a)
	var hud := EssentialsHud.new()
	world.add_child(hud)
	a.hud = hud
	await physics_frame
	EssentialsSettings.set_value("tips", true)
	Tips._store().erase("hasty_guard")
	for k in 2:
		await _press(true, 0.08)
		_blow() if k > 0 else {}
		await _press(false, 0.1)
	ok(Tips.seen("hasty_guard") and hud.tip_visible(), "the tip says why")

	var seen := 0
	await _hero()
	for i in 1200:
		c.want_block = i % 12 < 6
		await physics_frame
		if i % 37 == 0 and c.state == Combatant.State.BLOCK:
			seen += int(_blow().get("parried", false))
	ok(seen <= 2, "tapping five times a second parries next to nothing (%d)" % seen)
	print("guard_test: %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())
