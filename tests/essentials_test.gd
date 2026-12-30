extends SceneTree
## Headless check of the genre essentials (scripts/essentials/):
## controls and gamepad bindings, rebinding, the stash, tips, quick heal,
## compass markers, mark a spot, the Stash House interaction, autosave,
## the music mood picker and the Settings panel button.
##   godot --headless --path . --script res://tests/essentials_test.gd
## Uses (and erases) the save slot, like the other save tests.

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var ess: Node = root.get_node_or_null("Essentials")
	ok(ess != null, "Essentials autoload is loaded")

	# --- Controls -------------------------------------------------------------
	Controls.apply()
	for a in Controls.ACTIONS:
		ok(InputMap.has_action(a[0]), "action exists: %s" % a[0])
	ok(_has_pad_button("jump", JOY_BUTTON_A), "jump on gamepad A")
	ok(_has_pad_button("quick_heal", JOY_BUTTON_DPAD_UP), "quick heal on D-pad up")
	ok(_has_pad_axis("attack", JOY_AXIS_TRIGGER_RIGHT), "attack on RT")
	ok(InputMap.has_action("look_left") and _has_pad_axis("look_left", JOY_AXIS_RIGHT_X), "right stick look action")
	ok(Controls.binding_text("quick_heal") == "5 / R", "the quick slot shows 5 / R (got %s)" % Controls.binding_text("quick_heal"))
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F9
	ok(Controls.conflicts("quick_heal", ev).is_empty(), "F9 is free")
	Controls.rebind("quick_heal", ev)
	ok(Controls.binding_text("quick_heal") == "F9", "rebound the quick slot to F9 (got %s)" % Controls.binding_text("quick_heal"))
	ok(_has_pad_button("quick_heal", JOY_BUTTON_DPAD_UP), "rebinding keeps the gamepad button")
	var g := InputEventKey.new()
	g.physical_keycode = KEY_G
	ok(Controls.conflicts("quick_heal", g).has("Challenge to a duel"), "G clash is reported")
	Controls.reset_all()
	ok(Controls.binding_text("quick_heal") == "5 / R", "reset brings 5 and R back")
	ok(Controls.binding_text("dodge") == "Ctrl / C", "dodge defaults intact (got %s)" % Controls.binding_text("dodge"))

	# --- Stash ------------------------------------------------------------------
	SaveGame.new_game("metal", "male")
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.gold = 50
	PlayerData.add_item(&"cinder_ore", 3)
	var before := PlayerData.count_of(&"cinder_ore")
	var idx := _bag_index(&"cinder_ore")
	ok(idx >= 0, "ore is in the bag")
	ok(Stash.deposit(idx, 1) != "", "no storing without renting space (scripts/housing/)")
	StorehouseLease.start_free_week()
	ok(Stash.deposit(idx, 1) == "", "deposit one ore")
	ok(PlayerData.count_of(&"cinder_ore") == before - 1, "one ore left the bag")
	ok(Stash.items().size() == 1 and int(Stash.items()[0].count) == 1, "one ore in the stash")
	ok(Stash.deposit_all_loot() >= before - 1, "store all loot moves the rest")
	ok(PlayerData.count_of(&"cinder_ore") == 0, "no ore left in bag")
	ok(int(Stash.items()[0].count) == before, "ore stacked in the stash")
	ok(Stash.withdraw(0, 2) == "", "take two back")
	ok(PlayerData.count_of(&"cinder_ore") == 2, "two ore back in the bag")
	ok(Stash.deposit_gold(30) == "" and PlayerData.gold == 20 and Stash.gold() == 30, "store 30 gold")
	ok(Stash.withdraw_gold(1 << 30) == "" and PlayerData.gold == 50 and Stash.gold() == 0, "take all gold")
	ok(Stash.deposit_gold(0) != "", "storing 0 gold is refused")
	ok(SaveGame.extra.has("stash"), "stash lives in the save")
	ok(Stash.at_risk_value() >= 50, "at-risk value counts the purse")

	# --- Tips -------------------------------------------------------------------
	Tips.reset()
	ok(not Tips.seen("beyond"), "tip not seen yet")
	Tips.mark("beyond")
	ok(Tips.seen("beyond") and SaveGame.extra.get("tips_seen", {}).has("beyond"), "tip remembered in the save")
	ok(Tips.text("heal").contains("Press 5 "), "tip text shows the heal key")

	# --- Settings panel button ------------------------------------------------
	var sp := SettingsPanel.new()
	root.add_child(sp)
	await process_frame
	ok(sp.find_child("KeysAndAccessibility", true, false) != null, "Settings panel has the Keys & accessibility button")
	sp.queue_free()
	ess.panel.open("Accessibility")
	ok(ess.panel.is_open, "keys & accessibility screen opens")
	ess.panel.close()
	EssentialsSettings.set_value("ui_scale", 1.25)
	ok(is_equal_approx(root.content_scale_factor, 1.25), "interface size applies")
	EssentialsSettings.set_value("ui_scale", 1.0)
	EssentialsSettings.set_value("colorblind", 2)
	ok(ess._filter_layer.visible, "colour-blind filter turns on")
	EssentialsSettings.set_value("colorblind", 0)
	ok(not ess._filter_layer.visible, "colour-blind filter turns off")

	# --- The outpost ----------------------------------------------------------
	SaveGame.intro_done = true
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 400:
		await process_frame
		var s := current_scene
		if s and s.get_node_or_null("EssentialsHud") and s.get_node_or_null("StashMenu"):
			break
	var main := current_scene
	ok(main != null and main.scene_file_path == "res://scenes/main.tscn", "main scene loaded")
	var hud: EssentialsHud = main.get_node_or_null("EssentialsHud")
	ok(hud != null, "compass HUD added to the outpost")
	var player: Node3D = main.find_child("PlayerController", true, false).get_parent()
	var assist: PlayerAssist = player.get_node_or_null("PlayerAssist")
	ok(assist != null, "PlayerAssist rides on the player")
	# Stash House interaction.
	var hosts: Node = main.get_node_or_null("OutpostHosts")
	for i in 240:
		await process_frame
		if _has_interaction(hosts, "Open your stash"):
			break
	ok(_has_interaction(hosts, "Open your stash"), "Stash House offers 'Open your stash'")
	var sm: StashMenu = main.get_node("StashMenu")
	sm.open()
	ok(sm.is_open, "stash screen opens")
	ok(sm._pack.get_child_count() > 0, "stash screen lists the pack")
	sm.close()
	ok(not sm.is_open, "stash screen closes")
	# Compass markers.
	hud._scan()
	var kinds := hud._markers.map(func(m): return m.kind)
	ok(kinds.has("stash"), "compass marks the Stash House")
	ok(kinds.has("shaft"), "compass marks the nearest shaft")
	ok(hud.heading() >= 0.0 and hud.heading() < 360.0, "heading in range")
	ok(is_equal_approx(EssentialsHud.bearing(Vector3.ZERO, Vector3(0, 0, -10)), 0.0), "north is -Z")
	ok(is_equal_approx(EssentialsHud.bearing(Vector3.ZERO, Vector3(10, 0, 0)), 90.0), "east is +X")
	# Mark a spot.
	assist.mark_spot()
	ok(hud.pin is Vector3, "mark a spot sets a pin")
	hud._scan()
	ok(hud._markers.any(func(m): return m.kind == "pin"), "pin shows on the compass")
	# Quick heal.
	var h := Combat.health_of(player)
	ok(h != null, "player has Health")
	if h:
		PlayerData.add_item(&"hearthbread", 2)
		h.health = h.max_health * 0.5
		var healed := assist.quick_use()
		ok(healed > 0.0, "quick heal heals (%.1f)" % healed)
		ok(assist.quick_use() == -1.0, "quick heal has a cooldown")
		h.health = h.max_health
	# Music mood.
	var music: MusicDirector = ess.music
	ok(music.pick_mood() == "calm", "outpost music is calm (got %s)" % music.pick_mood())
	music._on_hit(player, null, 5.0, {})
	ok(music.pick_mood() == "fight", "a blow switches to fight music")
	music._last_fight_msec = -100000
	# Autosave.
	SaveGame.loaded = true
	var t0 := SaveGame.last_played_unix
	EssentialsSettings.set_value("autosave_minutes", 2)
	ess._autosave_t = 2 * 60.0 + 1.0
	await process_frame
	await process_frame
	ok(ess._autosave_t < 5.0, "autosave fired")
	ok(SaveGame.exists(), "autosave wrote the slot")
	EssentialsSettings.set_value("autosave_minutes", 3)

	# --- Music generator ------------------------------------------------------
	var t := Time.get_ticks_msec()
	var w := MusicSynth.render("calm")
	ok(w != null and w.data.size() > MusicSynth.RATE * 2 * 30, "calm loop renders (%d ms)" % (Time.get_ticks_msec() - t))
	ok(w.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music loops")

	SaveGame.erase()
	print("essentials_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _has_interaction(hosts: Node, text: String) -> bool:
	if hosts == null:
		return false
	for it in hosts.get("_interactables"):
		if (it.text as Callable).call() == text:
			return true
	return false


func _bag_index(id: StringName) -> int:
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == id:
			return i
	return -1


func _has_pad_button(action: String, b: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and e.button_index == b:
			return true
	return false


func _has_pad_axis(action: String, axis: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadMotion and e.axis == axis:
			return true
	return false
