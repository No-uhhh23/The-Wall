extends SceneTree
## A new hero learns and uses a power by doing only what the screen says: the hint in a quiet moment, the Skills page, the
## key in the first fight. Every class, by keys and by controller, one of them with changed bindings. About a minute:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/first_power_test.gd [-- --shots=DIR --only=metal --scale=1.5]
## Needs a window (a headless run can't catch the mouse), draws nothing without --shots.

const PADS := {"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y}

var fails := 0
var shots := ""
var scale := 1.0
var world: Node3D
var p: Adventurer
var c: Combatant
var foe: CharacterBody3D
var spot := Vector3.INF
var hud: Node
var menu: Node
var lessons: FightLessons


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _tick(n := 1) -> void:
	for i in n:
		if is_instance_valid(foe) and spot.is_finite():
			foe.global_position = spot
		await physics_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _tick(4)


func _button(b: JoyButton, held := false) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _tick(4)
		if held:
			return


func _shot(called: String) -> void:
	if shots == "":
		return
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, called])


## The key somebody reads on the screen, pressed. "LB + A" holds the first.
func _press_named(named: String, pad: bool) -> void:
	if not pad:
		await _key(OS.find_keycode_from_string(named))
		return
	if named.begins_with("LB + "):
		await _button(JOY_BUTTON_LEFT_SHOULDER, true)
		await _button(PADS[named.trim_prefix("LB + ")])
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_LEFT_SHOULDER
		Input.parse_input_event(e)
		await _tick(4)
	else:
		await _button(PADS[named])


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
		elif a.begins_with("--scale="):
			scale = float(a.trim_prefix("--scale="))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	Controls.apply()
	InputMap.add_action("toggle_mouse")
	for cls: String in ["shadow", "life", "metal", "water", "dragon", "apothecary"]:
		if only.is_empty() or cls in only:
			for pad: bool in [false, true]:
				await _play(cls, pad)
	Controls.on_pad = false
	print("first power: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _play(cls: String, pad: bool) -> void:
	var name_ := "%s, %s" % [cls, "controller" if pad else "keys"]
	SaveGame.new_game(cls, "female")
	root.get_node("Journey").finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	Tips.reset()
	SkillRuntime.beyond = false
	SkillRuntime.mark_dirty()
	Controls.on_pad = pad
	if cls == "water" and not pad:      # somebody who has moved the key
		Controls._replace_desktop_events("menu_skills", [{"type": "key", "code": KEY_G}])
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	ground.add_child(shape)
	ground.position.y = -0.5
	world.add_child(ground)
	if shots != "":
		var env := WorldEnvironment.new()
		env.environment = ArtStyle.environment("outpost_day")
		world.add_child(env)
		world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
		var floor_ := MeshInstance3D.new()
		floor_.mesh = PlaneMesh.new()
		(floor_.mesh as PlaneMesh).size = Vector2(200, 200)
		floor_.material_override = ArtStyle.toon(Color(0.36, 0.42, 0.22))
		world.add_child(floor_)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	hud = load("res://scripts/essentials/essentials_hud.gd").new()
	hud.player = p
	hud.controller = p.get_node("PlayerController")
	world.add_child(hud)
	root.get_node("Essentials").hud = hud
	menu = load("res://scripts/ui/menus/game_menu.gd").new()
	world.add_child(menu)
	await _tick(40)
	root.content_scale_factor = scale      # after the settings have been applied
	await _tick(5)
	c = p.get_node("Combatant")
	var caster: SkillCaster = p.get_node_or_null("SkillCaster")
	if caster == null:
		SkillRuntime.set_player(p)
		SkillRuntime.mark_dirty()
		await _tick(10)
		caster = p.get_node("SkillCaster")
	lessons = root.find_children("*", "FightLessons", true, false)[0]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# In town, in a quiet moment.
	var first: FirstPower = caster.find_children("*", "FirstPower", true, false)[0]
	first._quiet = 0.0
	first._wait = 0.0
	DialogueBox.speaking = 1
	await _tick(60 * 20 if cls == "metal" else 60)
	ok(not Tips.seen("power"), "%s: no hint while somebody talks" % name_)
	DialogueBox.speaking = 0
	first._quiet = 0.0 if cls == "metal" else (first.LILYS if cls == "apothecary" else first.QUIET) - 2.0      # one of them waits it out
	var after := 0.0
	while not Tips.seen("power") and after < 60.0:
		await _tick(30)
		after += 0.5
	await _tick(60)
	var said: String = hud._tip_body.text
	ok(hud.tip_visible() and "You have a skill point" in said and not "{" in said, "%s: the hint after %.0f quiet seconds: %s" % [name_, after, said])
	ok(caster.bar._badge.visible and FirstPower.sign_of() in caster.bar._badge_text.text, "%s: the badge: %s" % [name_, caster.bar._badge_text.text])
	await _shot("%s_%s_1_hint" % [cls, "pad" if pad else "keys"])
	# As it says.
	if pad:
		await _button(JOY_BUTTON_BACK)
		var turns := 0
		while menu.current != "skills" and turns < 9:
			await _button(JOY_BUTTON_RIGHT_SHOULDER)
			await _tick(10)
			turns += 1
	else:
		await _key(OS.find_keycode_from_string(said.get_slice("Press ", 1).get_slice(" ", 0)))
	await _tick(30)
	ok(menu.is_open and menu.current == "skills", "%s: the Skills page is open" % name_)
	var tab: Node = menu._tabs["skills"]
	var on: StringName = tab._focus
	var use: Label = null
	for l: Label in tab._detail.find_children("*", "Label", true, false):
		if "use it with" in l.text and not l.is_queued_for_deletion():
			use = l
	ok(on != &"" and SkillTreeData.get_node_info(on).has("ability") and use != null and not use.text.contains("{"), "%s: it rests on %s. %s" % [name_, on, use.text if use else "no key"])
	await _shot("%s_%s_2_page" % [cls, "pad" if pad else "keys"])
	if pad:
		await _button(JOY_BUTTON_A)
	else:
		for b: Button in tab._detail.find_children("*", "Button", true, false):
			if b.text == "LEARN" and not b.disabled:
				b.pressed.emit()
				break
	await _tick(20)
	ok(PlayerData.rank_of(on) == 1 and PlayerData.skill_points == 0 and StringName(PlayerData.ability_slots[0]) == on, "%s: learned with the one point" % name_)
	menu.close()
	await _tick(40)
	ok(not caster.bar._badge.visible, "%s: the badge is gone" % name_)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# The first fight beyond the Wall.
	SkillRuntime.beyond = true
	p.set_safe_zone(false)
	foe = load("res://scenes/characters/npc.tscn").instantiate()
	var ahead := -(p.find_child("Camera3D", true, false) as Camera3D).global_basis.z
	spot = p.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * 1.8
	foe.position = spot
	world.add_child(foe)
	await _tick(20)
	for brain: Node in foe.find_children("*", "NpcCombatBrain", true, false):
		brain.process_mode = Node.PROCESS_MODE_DISABLED
	var it: Combatant = Combat.combatant_of(foe)
	it.health.max_health = 9000.0
	it.health.health = 9000.0
	it.lock_target = p
	var used := false
	var asked := ""
	for i in 40:
		await _tick(15)
		var a: Array = Notices._it._best_ask()
		if a.is_empty():
			continue
		if String(a[1]).begins_with("skill_"):
			asked = "%s  %s" % [Controls.key(a[1]), a[2]]
			await _tick(30)
			await _shot("%s_%s_3_fight" % [cls, "pad" if pad else "keys"])
			await _press_named(Controls.key(a[1]), pad)
			await _tick(10)
			used = Tips.seen("do_" + on)
			if used:
				break
		elif a[1] == "attack":
			var e := InputEventAction.new()
			e.action = "attack"
			e.pressed = true
			Input.parse_input_event(e)
			await _tick(4)
			e = e.duplicate()
			e.pressed = false
			Input.parse_input_event(e)
			await _tick(50)
	ok(used, "%s: used in the first fight (%s)" % [name_, asked])
	caster.reset_cooldown(on)
	c.mana = c.max_mana
	c.stamina = c.max_stamina
	var again := false
	for i in 40:
		await _tick(15)
		again = again or String(lessons._shown).begins_with("do_power")
	ok(not again, "%s: never said again" % name_)
	first._quiet = 100.0
	await _tick(80)
	ok(Tips.seen("power_again") and not hud.tip_visible(), "%s: no second hint once the point is spent" % name_)
	SkillRuntime.beyond = false
	Controls._replace_desktop_events("menu_skills", [{"type": "key", "code": KEY_K}])
	current_scene = null
	foe = null
	spot = Vector3.INF
	world.free()
	await _tick(5)
