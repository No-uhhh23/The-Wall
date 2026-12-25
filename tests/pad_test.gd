extends "res://tests/playtest.gd"
## Nothing but a controller: title, New Journey, the character, the prologue, talk and choices, the inn, a shop, the
## menus and an ability. The bot walks as in playtest.gd; every press is a controller's.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . \
##       --script res://tests/pad_test.gd [-- --skip-intro --shots=DIR]        (a window, so that the mouse can be held)

const DOWN := JOY_BUTTON_DPAD_DOWN


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	if "--skip-intro" in OS.get_cmdline_user_args():
		if not await _wake_in_town():
			_finish()
			return
	else:
		step("title, character, prologue")
		if not await _new_game():
			_finish()
			return
		step("tour, talk, inn")
		if not await _tour():
			_finish()
			return
	drive(false)
	step("menus")
	await _menus()
	step("shop")
	await _shop()
	step("other menus")
	await _others()
	step("ability")
	await _ability()
	_finish()


func button(b: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	Input.parse_input_event(ev)


func press(b: JoyButton) -> void:
	button(b, true)
	for i in 3:
		await physics_frame
	button(b, false)
	for i in 3:
		await physics_frame


## With --shots=DIR: what the player sees now.
func shot(called: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png("%s/%s.png" % [a.substr(8), called])


func lit() -> Control:
	return root.gui_get_focus_owner()


## Goes to a button by D-pad and presses A on it.
func pick(text: String, ways := [DOWN]) -> bool:
	for i in 60:
		var on := lit()
		if on is Button and (on.text as String).to_lower().contains(text.to_lower()):
			await press(JOY_BUTTON_A)
			return true
		await press(ways[i % ways.size()])
	return ok(false, "the D-pad reaches '%s' (it is on %s)" % [text, lit()])


## As in playtest.gd; loading curtains that wait for a press get A.
func arrive(scene: String) -> bool:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < LOAD_LIMIT * 1000.0:
		await process_frame
		if root.get_node("Loading").get("_waiting_key"):
			await press(JOY_BUTTON_A)
		var s := current_scene
		if s and s.scene_file_path.ends_with(scene) and not root.get_node("Loading").busy \
				and s.get("ready_to_play") != false and s.get("is_built") != false:
			await wait(1.5)
			return true
	return ok(false, "%s finished loading" % scene)


func _new_game() -> bool:
	change_scene_to_file(GameFlow.TITLE)
	if not await arrive("title_menu.tscn"):
		return false
	await press(DOWN)
	await shot("title")
	if not await pick("new journey"):
		return false
	if not await arrive("character_select.tscn"):
		return false
	if not await pick("begin", [DOWN, DOWN, DOWN, JOY_BUTTON_DPAD_RIGHT]):
		return false
	if not await arrive("intro.tscn"):
		return false
	current_scene._hurry = false
	button(JOY_BUTTON_X, true)
	Input.flush_buffered_events()
	ok(current_scene._hurry and not current_scene._skip, "any button hurries the prologue")
	button(JOY_BUTTON_X, false)
	await press(JOY_BUTTON_BACK)
	ok(not is_instance_valid(current_scene) or current_scene.get("_skip") != false, "View skips the climb")
	return await arrive("main.tscn")


## playtest.gd's tour, the talk done with A and the D-pad.
func _tour() -> bool:
	var director: Node = current_scene.get_node("IntroDirector")
	var hosts: Node = current_scene.get_node("OutpostHosts")
	var talk: DialogueBox = hosts.dialogue
	var seen := {"lines": 0, "choices": 0, "hops": 0}
	talk.line_shown.connect(func(_w: String, _t: String) -> void: seen.lines += 1)
	var inside := false
	var stopped := 0
	var t := 0.0
	drive(true)
	while t < 500.0 and director._stage != "bed":
		var mark = hosts._waypoint_target
		var goal: Vector3 = hosts.guide.global_position
		if mark is Node3D and is_instance_valid(mark):
			goal = mark.global_position
		elif mark is Vector3:
			goal = mark
		var door: bool = mark == hosts.innkeeper and not inside
		if door:
			goal = hosts.spot("InnDoor")
		var to := goal - player().global_position
		to.y = 0.0
		inside = inside or (door and to.length() < 0.8)
		player().move_intent = to.normalized() if to.length() > (0.6 if door else 3.0) else Vector3.ZERO
		if to.length() > 9.0:
			put(goal - to.normalized() * 2.5 + Vector3(0, 0.5, 0))
		if talk.is_open:
			if talk._waiting_choice:
				if talk._choices.get_child_count() > 1:
					await press(DOWN)
					ok(lit() == talk._choices.get_child(1), "the D-pad goes down the choices")
					await shot("choice")
					await press(JOY_BUTTON_DPAD_UP)
				seen.choices += 1
				await press(JOY_BUTTON_A)
				ok(not talk._waiting_choice, "A takes a choice")
			else:
				await press(JOY_BUTTON_A)
		elif root.find_child("PracticeBout", true, false) and stopped < 5:
			stopped += 1
			await press(JOY_BUTTON_BACK)
		await wait(0.05)
		t += 0.05
	if not ok(director._stage == "bed", "the tour ends at the inn (stuck at '%s')" % director._stage):
		return false
	ok(seen.lines >= 25, "A goes on in the talk (%d lines)" % seen.lines)
	print("[playtest] %d choices taken" % seen.choices)
	for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
		put(hosts.spot(m) + Vector3(0, 0.3, 0))
		await wait(0.4)
	if not ok(await until(func() -> bool: return SaveGame.intro_done, 40.0), "slept the first night"):
		return false
	await wait(8.0)
	drive(false)
	return true


func _menus() -> void:
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	await press(JOY_BUTTON_BACK)
	ok(menu.is_open and menu.current == "inventory", "View opens the bag")
	var first := menu.current
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	ok(menu.current != first, "RB turns the page")
	await press(JOY_BUTTON_B)
	await wait(0.6)
	ok(not menu.is_open, "B closes the menu")
	ok(player().get_node("Combatant").state != Combatant.State.DODGE, "and doesn't roll")
	await press(JOY_BUTTON_START)
	ok(menu.is_open and menu.current == "settings", "Menu opens the settings")
	await press(DOWN)
	ok(lit() != null, "something is lit in the settings")
	await press(JOY_BUTTON_START)
	await wait(0.6)
	ok(not menu.is_open, "and closes them")


func _shop() -> void:
	var trade: Node = current_scene.find_children("*", "ShopMenu", true, false)[0]
	var hosts: Node = current_scene.get_node("OutpostHosts")
	PlayerData.gold = 500
	var stand := {}
	for st: Dictionary in trade.get_parent().stands:
		if not st.shop.get("sells", []).is_empty() and st.shop.has("stall"):
			stand = st
			break
	put(stand.pos - Vector3(sin(stand.yaw), 0, cos(stand.yaw)) * 2.0 + Vector3(0, 0.4, 0))
	await wait(1.0)
	ok(not hosts._current.is_empty(), "the keeper of %s can be spoken to" % stand.shop.get("title", ""))
	await press(JOY_BUTTON_Y)
	for i in 80:
		if trade.is_open:
			break
		await press(JOY_BUTTON_A)
	if not ok(trade.is_open, "Y and A open the shop"):
		return
	await wait(0.3)
	await press(DOWN)
	ok(lit() != null and lit().has_meta("side"), "the goods are lit")
	await shot("shop")
	var had := PlayerData.gold
	await press(JOY_BUTTON_A)
	ok(PlayerData.gold < had, "A buys one (%d gold, then %d)" % [had, PlayerData.gold])
	var sel: Dictionary = trade._sel.duplicate()
	await press(DOWN)
	ok(trade._sel != sel, "the D-pad goes on through the goods")
	await press(JOY_BUTTON_B)
	await wait(0.4)
	ok(not trade.is_open, "B leaves the shop")
	for i in 40:
		if not hosts.dialogue.is_open and not hosts._busy:
			break
		await press(JOY_BUTTON_A)
	await wait(0.5)
	ok(player().is_on_floor() and player().get_node("Combatant").state != Combatant.State.DODGE, "leaving neither jumps nor rolls")
	ok(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "play goes on")


## The menus made for the mouse: the first press lights something, B leaves.
func _others() -> void:
	if get_nodes_in_group("modal_ui").all(func(m: Node) -> bool: return not m is MountShop):
		current_scene.add_child(MountShop.new())       # the stables make theirs at the first visit
	for m in get_nodes_in_group("modal_ui"):
		var file: String = m.get_script().resource_path.get_file().get_basename()
		match file:
			"bounty_board": m.read(player())
			"mount_shop", "songbook_menu", "stash_menu", "wallbones": m.open()
			_: continue
		await wait(0.4)
		if not ok(m.is_open, "%s opens" % file):
			continue
		await press(DOWN)
		await shot(file)
		ok(lit() != null, "%s: something is lit" % file)
		await press(JOY_BUTTON_B)
		await wait(0.4)
		ok(not m.is_open, "%s: B leaves" % file)
		await wait(0.3)
		ok(player().get_node("Combatant").state != Combatant.State.DODGE, "%s: and doesn't roll" % file)
		print("[playtest] tried ", file)


## LB with A, B, X, Y: abilities 1 to 4, and nothing the buttons do alone.
func _ability() -> void:
	var caster: Node = player().find_children("*", "SkillCaster", true, false)[0]
	var c: Combatant = player().get_node("Combatant")
	var used: Array = []
	# a first ability for the slot under A: the step through the dark, which needs nobody to aim at
	PlayerChoice.class_id = "shadow"
	for n: Dictionary in ClassSkillTrees.nodes("shadow"):
		if n.has("ability"):
			PlayerData.learned[StringName(n.id)] = 1
			PlayerData.ability_slots = [&"", &"", &"", &""]
			PlayerData.ability_slots[0] = StringName(n.id)
			break
	c.mana = c.max_mana
	var jumped := false
	await wait(0.5)
	await shot("ability")
	button(JOY_BUTTON_LEFT_SHOULDER, true)
	await physics_frame
	await physics_frame
	ok(not c.want_block and c.state != Combatant.State.BLOCK, "LB alone doesn't block")
	var i := 0
	for b: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		i += 1
		button(b, true)
		for k in 4:
			await physics_frame
			if Input.is_action_pressed("skill_%d" % i) and not used.has(i):
				used.append(i)
			jumped = jumped or player().velocity.y > 1.0
		ok(c.state != Combatant.State.DODGE and not jumped, "LB and button %d: no roll, no jump" % i)
		button(b, false)
		await wait(0.2)
		ok(not Input.is_action_pressed("skill_%d" % i), "ability %d is let go" % i)
	ok(caster._casts > 0, "LB and A used the first ability (%s)" % PlayerData.ability_slots[0])
	ok(used.size() == 4, "each asks for its ability (%s)" % [used])
	button(JOY_BUTTON_LEFT_SHOULDER, false)
	await physics_frame
	await press(JOY_BUTTON_A)
	ok(player().velocity.y > 1.0 or not player().is_on_floor(), "A alone still jumps")
	await wait(1.5)
	await press(JOY_BUTTON_B)
	ok(c.state == Combatant.State.DODGE or c.want_dodge, "B alone still rolls")
	ok(Controls.key("skill_1") == "LB + A", "the ability's button is named (%s)" % Controls.key("skill_1"))
