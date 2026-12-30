extends "res://tests/skills_test.gd"
## The quick slot: what is in it, using it, changing it, mana vials, saving, the keys.
##   godot --headless --fixed-fps 60 --path . --script res://tests/quick_slot_test.gd
##   ... -- --shots=DIR     (pictures; wants a renderer)

const QuickSlot := preload("res://scripts/ui/quick_slot.gd")


func _ticks(sec: float) -> void:
	for i in roundi(sec * 60.0): await physics_frame


func _press(key: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
		await process_frame


func _bag(all: Dictionary) -> void:
	PlayerData.bag = []
	for id in all:
		PlayerData.bag.append({"id": String(id), "count": all[id]})
	PlayerData.notifier.changed.emit("items")


func _run() -> void:
	_make_world()
	await _clear()
	PlayerData._start_fresh(0)
	Controls.apply()
	var p := _spawn_player("water")
	for i in 40: await physics_frame
	var c: Combatant = p.get_node("Combatant")
	c.mana_regen = 0.0
	var h := Combat.health_of(p)
	var a: PlayerAssist = load("res://scripts/essentials/player_assist.gd").new()
	a.body = p
	p.add_child(a)

	_bag({&"hearthbread": 2, &"minor_tonic": 2, &"greater_tonic": 1, &"minor_mana_vial": 2})
	ok(PlayerData.quick_item == "", "a new game has nothing picked")
	h.health = h.max_health - 40.0
	ok(QuickSlot.current(p) == &"minor_tonic", "nothing picked: the tonic that fits the wound")
	ok(QuickSlot.choices() == [&"hearthbread", &"minor_tonic", &"greater_tonic", &"minor_mana_vial"], "health first, then mana")
	a.quick_next()
	ok(QuickSlot.current(p) == &"greater_tonic", "next")
	a.quick_next()
	ok(QuickSlot.current(p) == &"minor_mana_vial", "next: mana")

	ok(a.quick_use() == -1.0 and not Sip.of(p).busy(), "full of mana: nothing is wasted")
	c.mana = 20.0
	var was := h.health
	ok(is_equal_approx(a.quick_use(), 50.0), "the key drinks it")
	await _ticks(0.5)
	ok(c.mana < 21.0, "not before the swallow")
	await _ticks(1.5)
	ok(absf(c.mana - 70.0) < 1.0, "50 mana came back (%.1f)" % c.mana)
	ok(h.health < was + 5.0 and PlayerData.count_of(&"minor_mana_vial") == 1, "no health, one vial gone")
	ok(a.quick_use() == -1.0, "not another at once")
	await _ticks(2.0)
	c.mana = c.max_mana - 20.0
	ok(a.quick_use() > 0.0, "the last vial")
	await _ticks(4.0)
	ok(absf(c.mana - c.max_mana) < 0.6, "never over the top (%.1f)" % c.mana)
	c.mana = 5.0
	ok(QuickSlot.current(p) == &"minor_mana_vial" and a.quick_use() == -1.0, "none left: a tonic is not drunk instead")
	PlayerData.add_item(&"greater_mana_vial", 1)
	ok(QuickSlot.current(p) == &"greater_mana_vial", "another mana vial stands in")
	PlayerData.add_item(&"minor_mana_vial", 1)
	ok(QuickSlot.current(p) == &"minor_mana_vial", "the picked one is back once you own it")

	QuickSlot.put(&"greater_tonic")
	var d := PlayerData.to_dict()
	PlayerData.quick_item = ""
	PlayerData.from_dict(d)
	ok(PlayerData.quick_item == "greater_tonic", "saved and loaded")
	d.erase("quick_item")
	PlayerData.from_dict(d)
	ok(PlayerData.quick_item == "", "an old save has nothing picked")

	# The real keys.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		QuickSlot.put(&"minor_tonic")
		h.health = 20.0
		await _press(KEY_F)
		ok(PlayerData.quick_item == "greater_tonic", "F puts the next one in (%s)" % PlayerData.quick_item)
		await _press(KEY_5)
		ok(Sip.of(p).id == &"greater_tonic", "5 uses it")
	else:
		print("no mouse to capture here: keys not pressed")
	for action in ["quick_heal", "quick_next", "weapon_slot_1", "weapon_slot_2", "weapon_slot_3", "weapon_slot_4"]:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				ok(Controls.conflicts(action, ev).is_empty(), "%s has %s to itself" % [action, Controls.event_text(ev)])

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			await _shots(arg.get_slice("=", 1), p, a)
	print("quick_slot_test: %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _shots(dir: String, p: Node, a: PlayerAssist) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false      # only the pictures are drawn; needs --fixed-fps
	PlayerData.ability_slots = [&"water_undertow", &"", &"", &""]
	await _ticks(3.5)
	_bag({&"minor_tonic": 3, &"greater_mana_vial": 2, &"hearthbread": 4})
	Combat.health_of(p).health = 60.0
	QuickSlot.put(&"hearthbread")
	for n in ["tonic", "mana"]:
		a.quick_next()
		await _ticks(0.6)
		_picture("%s/%s_told.png" % [dir, n])
		await _ticks(3.0)
		_picture("%s/%s.png" % [dir, n])
	_bag({&"minor_tonic": 3})
	await _ticks(0.5)
	_picture(dir + "/none.png")
	QuickSlot.put(&"minor_tonic")
	a.quick_use()
	await _ticks(1.3)
	_picture(dir + "/wait.png")


func _picture(path: String) -> void:
	for i in 3: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(path)
