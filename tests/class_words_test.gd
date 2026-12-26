extends SceneTree
## What the class select says about a class has to be true in the game: the powers it names, the numbers in the
## few words about them, and what "Born with" promises against a body that really has the class.
##   XDG_DATA_HOME=/tmp/x godot --headless --path . --script res://tests/class_words_test.gd

var _fails := 0


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	_fails += 0 if good else 1


func _numbers(s: String) -> Array:
	var re := RegEx.create_from_string("[0-9.]*[0-9]")
	return re.search_all(s).map(func(m: RegExMatch) -> String: return m.get_string())


func _initialize() -> void:
	await process_frame
	var c0 := Combatant.new()
	var h0 := Health.new()
	var plain := {"max_health": h0.max_health, "max_stamina": c0.max_stamina, "max_mana": c0.max_mana, "poise": c0.max_poise, "armor": 0.0, "regen": h0.regen_per_second}
	c0.free()
	h0.free()
	for id: String in ClassCatalog.IDS:
		var info := ClassCatalog.get_info(id)
		ok(info.fights != "" and info.description.length() < 55, "%s: a sentence on fighting, one line on who they are" % id)
		var powers := ClassCatalog.powers(id)
		ok(powers.size() == 3 and powers.all(func(n: Dictionary) -> bool: return n.row <= 1), "%s: three powers, all early" % id)
		for n: Dictionary in powers:
			var short: String = ClassCatalog.IN_SHORT.get(n.id, "")
			ok(short != "" and SkillGlyph.has(n.id), "%s has a sign and a few words" % n.id)
			ok(_numbers(short).all(func(x: String) -> bool: return x in _numbers(n.text)), "%s: \"%s\" is what the skill says" % [n.id, short])
		# the words against a real body
		var b: Dictionary = await _body(id)
		var born := ClassCatalog.born_with(id)
		print(id, " ", b)
		var said := 0
		for pair: Array in [["max_health", "more health"], ["max_stamina", "more stamina"], ["max_mana", "more mana"]]:
			var more := roundi(b[pair[0]] - plain[pair[0]])
			if more != 0:
				ok("%d %s" % [more, pair[1]] in born, "%s: %d %s" % [id, more, pair[1]])
				said += 1
		if b.armor != plain.armor:
			ok("%d%% off every blow" % roundi(b.armor * 100.0) in born, "%s: armour" % id)
			said += 1
		if b.regen != plain.regen:
			ok(b.regen > plain.regen and "wounds close faster" in born, "%s: heals faster" % id)
			said += 1
		if b.poise != plain.poise:
			ok(b.poise > plain.poise and "hard to stagger" in born, "%s: poise" % id)
			said += 1
		for kind: String in b.resist:
			ok("%d%% %sfrom %s" % [roundi(b.resist[kind] * 100.0), "less harm " if kind == b.resist.keys()[0] else "", kind] in born, "%s: %s" % [id, kind])
			said += 1
		ok(born.split(", ").size() == said, "%s: nothing more is promised (%s)" % [id, born])
	print("CLASS WORDS ", "PASS" if _fails == 0 else "FAILED %d" % _fails)
	OS.kill(OS.get_process_id())


func _body(id: String) -> Dictionary:
	var p: Node = load("res://scenes/characters/adventurer.tscn").instantiate()
	p.class_id = id
	root.add_child(p)
	await process_frame
	var c := Combat.combatant_of(p)
	var h := Combat.health_of(p)
	var out := {"max_health": h.max_health, "max_stamina": c.max_stamina, "max_mana": c.max_mana, "poise": c.max_poise,
		"armor": h.trait_armor, "regen": h.regen_per_second, "resist": h.trait_resistances.duplicate()}
	p.queue_free()
	return out
