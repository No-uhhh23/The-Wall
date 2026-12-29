extends "res://tests/skills_test.gd"
## Eating and drinking as an act (scripts/combat/sip.gd): when health comes, what breaks it off, and that nothing is lost.
##   godot --headless --fixed-fps 60 --path . --script res://tests/sip_test.gd

const FLASK := &"wayfarers_draught"
var p: Adventurer
var c: Combatant
var h: Health
var s: Sip


func _hero(cls := "metal") -> void:
	await _clear()
	PlayerData._start_fresh(0)
	p = _spawn_player(cls)
	PlayerData.bag = [{"id": String(FLASK), "count": 5}]
	for i in 40: await physics_frame
	c = p.get_node("Combatant")
	var hands := p.get_node_or_null("PlayerCombatInput")      # it reads the real buttons every tick
	if hands: hands.process_mode = Node.PROCESS_MODE_DISABLED
	h = Combat.health_of(p)
	h.health = 20.0
	s = Sip.of(p)


func _left() -> int:
	return PlayerData.bag[0].count if not PlayerData.bag.is_empty() else 0


func _ticks(sec: float) -> void:
	for i in roundi(sec * 60.0): await physics_frame


func _run() -> void:
	_make_world()
	await _hero()
	ok(s.take(FLASK) == "", "it begins")
	await _ticks(0.3)
	ok(_left() == 5 and h.health < 21.0, "nothing is used or healed on the way to the mouth")
	ok(s.thing != null and is_instance_valid(s.thing), "a flask is in the hand")
	c.want_light = true
	await _ticks(0.1)
	ok(c.state == Combatant.State.IDLE and s.busy(), "no swing meanwhile")
	ok(p.move_scale < 0.6, "at walking pace")
	h.take_damage(5.0, null, {})
	await _ticks(0.45)
	ok(_left() == 4 and h.health > 20.0, "a blow does not break it; the swallow uses one up")
	var soon := h.health
	await _ticks(0.7)
	ok(h.health > soon + 20.0 and not s.busy(), "health flows in after it")
	ok(s.thing == null, "the flask is gone from the hand")
	ok(s.take(FLASK) != "" and _left() == 4, "not another one at once")
	await _ticks(3.0)

	h.health = 20.0
	s.take(FLASK)
	await _ticks(0.35)
	c.want_dodge = true
	await _ticks(0.1)
	ok(c.state == Combatant.State.DODGE and not s.busy() and _left() == 4, "a roll breaks it off and keeps the flask")
	await _ticks(0.8)
	ok(s.take(FLASK) == "", "and the next try may come at once")
	await _ticks(0.3)
	c.want_block = true
	await _ticks(0.1)
	ok(c.state == Combatant.State.BLOCK and not s.busy() and _left() == 4, "so does a raised guard")
	ok(s.take(FLASK) == "", "asked for behind the guard")
	await _ticks(0.9)
	c.want_block = false
	ok(_left() == 3, "that guard is lowered for it")
	await _ticks(3.0)

	c.want_heavy = true
	await _ticks(0.05)
	ok(c.is_busy(), "in the middle of a blow")
	s.take(FLASK)
	await _ticks(0.1)
	ok(s.thing == null, "it waits for the end of it")
	await _ticks(3.0)
	ok(_left() == 2, "and then it comes")

	h.health = 20.0
	await _ticks(2.0)
	var drunk := [0]
	s.swallowed.connect(func(_i: StringName, _a: float) -> void: drunk[0] += 1)
	ok(s.take(FLASK) == "", "once more")
	await _ticks(0.3)
	h.take_damage(1e6, null, {})
	await _ticks(1.0)
	ok(drunk[0] == 0 and not s.busy(), "whoever falls before the swallow has not drunk it")

	# Whoever keeps striking still gets the flask: it goes before the next blow.
	for gap in [6, 15, 25]:
		for how in ["light", "heavy", "held"]:
			await _hero()
			var began := -1
			for i in 300:
				if i % gap == 0:
					c.set("want_heavy" if how == "heavy" else "want_light", true)
				if how == "held":
					c.hold_ready = true
				if i == 60:
					s.take(FLASK)
				await physics_frame
				if began < 0 and s.busy() and not s.waiting():
					began = i - 60
			c.hold_ready = false
			ok(began >= 0 and began < 75 and _left() == 4, "blows (%s) every %d ticks: the flask comes after %d ticks" % [how, gap, began])
	for kind in ["bow", "crossbow", "staff"]:
		await _hero()
		Equipment.of(p).equip(ItemCatalog.ids_where("weapon_type", kind)[0])
		await _ticks(0.5)
		var began := -1
		for i in 240:
			c.hold_attack = true
			if i % 15 == 0:
				c.want_light = true
			if i == 60:
				s.take(FLASK)
			await physics_frame
			if began < 0 and s.busy() and not s.waiting():
				began = i - 60
		c.hold_attack = false
		ok(began >= 0 and began < 75 and _left() == 4, "%s in full use: the flask comes after %d ticks" % [kind, began])

	# The key and the bag are one act; a shop shuts at a blow.
	await _hero("life")
	var a: PlayerAssist = load("res://scripts/essentials/player_assist.gd").new()
	p.add_child(a)
	a.body = p
	ok(a.quick_heal() > 0.0 and s.busy(), "the key starts it")
	ok(a.quick_heal() < 0.0, "once")
	await _ticks(1.5)
	ok(_left() == 4 and h.health > 40.0, "and it heals")
	var shop := StashMenu.new()
	world.add_child(shop)
	await process_frame
	shop.is_open = true
	Combat.deal_damage(null, p, 4.0, {"type": "slash"})
	ok(not shop.is_open, "a blow shuts the stash")

	# Riding and swimming: no motion, but it works.
	await _hero("water")
	p.look.seated = true
	s.take(FLASK)
	await _ticks(1.6)
	ok(_left() == 4 and h.health > 40.0, "in the saddle")
	p.look.seated = false

	# Everything that heals has a thing to hold, quickly made.
	var worst := 0.0
	var which := ""
	load("res://scripts/beyond/towns/town_folk.gd").register_goods()
	var all: Array = PlayerData.SAMPLE_ITEMS.keys() + LootCatalog.ITEMS.keys() + Sip.Bottles.Items.RECIPES.keys() + PlayerData.extra_items.keys()
	for id: StringName in all.map(func(x: Variant) -> StringName: return StringName(str(x))):
		if float(PlayerData.item(id).get("stats", {}).get("heal", 0)) <= 0.0:
			continue
		var t0 := Time.get_ticks_usec()
		var m := Sip._model(id)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ms > 8.0: print("slow: %s %.1f ms" % [id, ms])
		if ms > worst:
			worst = ms
			which = String(id)
		ok(m != null and LootModels.bounds(m).size.y > 0.01, "a model for " + String(id))
		if m: m.free()
	print("slowest to make: %s %.1f ms" % [which, worst])
	print("sip_test: %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())
