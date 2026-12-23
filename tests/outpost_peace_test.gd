extends SceneTree
## Weapons do nothing in the outpost: every kind of weapon, with the real mouse
## buttons, in every state it can be caught in; they work in an accepted duel,
## beyond the Wall, and on the night the Accord fails. Needs a window:
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/outpost_peace_test.gd

const KINDS := ["sword", "greatsword", "hammer", "spear", "dagger", "fists", "crossbow", "bow", "staff", "wand"]

var world: Node3D
var p: Adventurer
var c: Combatant
var blows := 0
var fails := 0


func check(what: String, good: bool, extra := "") -> void:
	print(("PASS  " if good else "FAIL  ") + what + ("  " + extra if extra != "" else ""))
	if not good:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func button(which: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = down
	e.position = Vector2(200, 200)
	Input.parse_input_event(e)


## A tap, a long hold and a hold with the right button down: every way to attack.
## Returns blows struck plus arrows, bolts and spells seen in the air.
func attack_all_ways() -> int:
	blows = 0
	for way: Array in [[4, false], [60, false], [60, true]]:
		if way[1]:
			button(MOUSE_BUTTON_RIGHT, true)
			await frames(8)
		button(MOUSE_BUTTON_LEFT, true)
		await frames(way[0])
		button(MOUSE_BUTTON_LEFT, false)
		await frames(50)
		button(MOUSE_BUTTON_RIGHT, false)
		await frames(20)
	return blows


func ready_again() -> void:
	c.stamina = c.max_stamina
	c.mana = c.max_mana
	c.loaded = true
	c._set_state(Combatant.State.IDLE)
	await frames(2)


func _initialize() -> void:
	Controls.apply()
	InputMap.add_action("toggle_mouse")   # main.gd's
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	await frames(60)
	PlayerData.add_item(PlayerData.ARROW, 500)      # bows and crossbows use them up
	var clear := 0       # the loading curtain swallows presses while it warms up
	while clear < 20:
		await process_frame
		clear = 0 if root.get_node("Loading")._curtain else clear + 1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await process_frame
	check("the mouse is captured", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	c = p.get_node("Combatant")
	c.struck.connect(func(_m: Dictionary) -> void: blows += 1)

	for kind: String in KINDS:
		c.equip(WeaponData.make(kind))
		p.in_safe_zone = false
		await ready_again()
		var out := await attack_all_ways()
		check(kind + " attacks beyond the Wall", out > 0, str(out))
		p.in_safe_zone = true
		await ready_again()
		var mana := c.mana
		out = await attack_all_ways()
		check(kind + " does nothing in the outpost", out == 0 and c.state == Combatant.State.IDLE and is_equal_approx(c.mana, mana), str(out))

	# Caught in the middle of something at the gate.
	p.in_safe_zone = false
	c.equip(WeaponData.make("bow"))
	await ready_again()
	button(MOUSE_BUTTON_LEFT, true)
	await frames(30)
	check("bow drawn beyond", c.state == Combatant.State.DRAW)
	blows = 0
	p.in_safe_zone = true
	await frames(3)
	check("a drawn bow is lowered on coming home", c.state == Combatant.State.IDLE)
	button(MOUSE_BUTTON_LEFT, false)
	await frames(30)
	check("and letting go looses nothing", blows == 0)
	c.equip(WeaponData.make("crossbow"))
	c.loaded = false
	await frames(10)
	check("no winding of a crossbow nobody holds", c.state == Combatant.State.IDLE)
	c.want_dodge = true
	await frames(3)
	check("rolling still works in the outpost", c.state == Combatant.State.DODGE)
	await frames(60)

	# An accepted duel.
	var foe: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	world.add_child(foe)
	foe.global_position = Vector3(0, 0.1, -6)
	foe.in_safe_zone = true
	foe.get_node("NpcCombatBrain").set_physics_process(false)
	await frames(5)
	Combat.start_duel(p, foe)
	await frames(180)
	check("the crossbow is wound once the duel is on", c.loaded)
	for kind: String in KINDS:
		c.equip(WeaponData.make(kind))
		Combat.health_of(foe).revive(1.0)
		await ready_again()
		var out := await attack_all_ways()
		check(kind + " works in a duel", out > 0, str(out))
		if not c.in_duel():      # won it
			Combat.start_duel(p, foe)
			await frames(180)
	Combat.end_duel(Combat.duel_of(p), p, foe)
	await frames(60)
	check("and nothing again after it", await attack_all_ways() == 0)

	# The night the Accord fails: raiders in the plaza, and arms to meet them.
	var eq := Equipment.of(p)
	eq.equip("arming_sword")
	await frames(10)
	check("sheathed in the outpost", not eq.is_drawn())
	Combat.accord_failing = true
	await frames(10)
	check("drawn on the night the Accord fails", eq.is_drawn())
	await ready_again()
	check("and it strikes", await attack_all_ways() > 0)
	Combat.accord_failing = false
	await frames(10)
	check("sheathed again after", not eq.is_drawn())
	print("%d failed" % fails)
	quit(1 if fails else 0)
