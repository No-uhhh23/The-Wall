extends "res://tests/skills_test.gd"
## Cards that have nothing to do with the fight wait until it is over (EssentialsHud.tip); those about it come at once.
##   godot --headless --fixed-fps 60 --path . --script res://tests/fight_cards_test.gd
var p: Node3D
var hud: EssentialsHud
var a: Node


func _sec(s: float) -> void:
	for i in roundi(s * 60.0): await process_frame


func _hero() -> void:
	await _clear()
	Tips.reset()
	EssentialsSettings.set_value("tips", true)
	p = _spawn_player("metal")
	a = load("res://scripts/essentials/player_assist.gd").new()
	p.add_child(a)
	a.body = p
	hud = EssentialsHud.new()
	world.add_child(hud)
	a.hud = hud
	await _sec(1.0)
	Combat.health_of(p).max_health = 5000.0
	Combat.health_of(p).health = 5000.0


func _bite() -> void:
	Combat.deal_damage(null, p, 5.0, {"type": "slash"})


func _fight(sec: float) -> void:
	for i in ceili(sec):
		_bite()
		await _sec(minf(1.0, sec - i))


func _shows(id: String) -> bool:
	return hud.card_up() and hud._tip.modulate.a > 0.9 and hud._tip_body.text == Tips.text(id)


func _run() -> void:
	_make_world()
	await _hero()
	_bite()
	await _sec(0.1)
	ok(Notices.in_fight(), "a blow is a fight")
	hud.tip("beyond", Tips.title("beyond"), Tips.text("beyond"))
	await _fight(5.0)
	ok(not hud.card_up() and hud._tip.modulate.a < 0.05 and not Tips.seen("beyond"), "arrived into a fight: the card waits and is not lost")
	while Notices.in_fight(): await process_frame
	await _sec(2.0)
	ok(not hud.card_up(), "a breath first")
	await _sec(2.6)
	ok(_shows("beyond") and Tips.seen("beyond"), "then it comes")

	# A deed earned in a fight.
	await _sec(12.0)
	if Notices._it == null:
		var own := Notices.new()
		root.add_child(own)
	current_scene = world
	await _sec(1.0)
	Notices.told.clear()
	_bite()
	await _sec(0.1)
	Notices.after_fight("A deed.", 4.2, "Deed earned")
	await _fight(3.0)
	ok(Notices.told.is_empty() and not Notices.busy(), "a deed waits too, and holds nothing else up")
	while Notices.in_fight(): await process_frame
	await _sec(2.0)
	ok(Notices.told.is_empty(), "a breath")
	await _sec(1.5)
	ok("A deed." in Notices.told, "then it is told")
	await _sec(6.0)

	# A fight begins under it.
	Tips.reset()
	hud.tip("beyond", Tips.title("beyond"), Tips.text("beyond"))
	await _sec(2.0)
	ok(_shows("beyond"), "no fight: a card comes at once")
	await _fight(1.0)
	ok(hud._tip.modulate.a < 0.05 and not hud.card_up() and not Tips.seen("beyond"), "a fight begins: it goes")
	await _fight(3.0)
	ok(not hud.card_up(), "and stays away")
	while Notices.in_fight(): await process_frame
	await _sec(4.6)
	ok(_shows("beyond"), "and comes back")
	var up := 0.0
	while hud._tip.modulate.a > 0.9 and up < 20.0:
		await process_frame
		up += 1.0 / 60.0
	ok(up > 5.0, "whole (%.1f s)" % up)
	await _sec(3.0)
	ok(not hud.tip_visible() and not hud.tip("beyond", "", ""), "once")

	# What helps in the fight comes in it, even with another card waiting.
	for id: String in EssentialsHud.FIGHT_TIPS:
		await _hero()
		_bite()
		await _sec(0.1)
		hud.tip("mark", Tips.title("mark"), Tips.text("mark"))
		await _fight(1.0)
		match id:
			"heal":
				PlayerData.bag = [{"id": "minor_tonic", "count": 2}]
				Combat.health_of(p).health = 1000.0
			"no_heal":
				PlayerData.bag = []
				Combat.health_of(p).health = 1000.0
			"from_water", "from_air":
				Mob.turned_tip = id
				Mob.turned_from = p
			"hasty_guard":
				var c := Combat.combatant_of(p)
				p.get_node("PlayerCombatInput").process_mode = Node.PROCESS_MODE_DISABLED
				for k in 2:
					c.want_block = true
					for i in 5: await physics_frame
					if k == 1: _bite()
					c.want_block = false
					for i in 5: await physics_frame
		var t := 0.0
		while not _shows(id) and t < 6.0:
			if roundi(t * 60.0) % 60 == 0: _bite()
			if roundi(t * 60.0) % 30 == 0: a._situation_tips()      # it asks only while the mouse is caught, which needs a window
			await process_frame
			t += 1.0 / 60.0
		ok(_shows(id) and Notices.in_fight(), "%s comes in the fight (%.1f s)" % [id, t])
	print("fight_cards_test: %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())
