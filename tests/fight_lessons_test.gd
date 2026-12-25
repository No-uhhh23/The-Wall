extends SceneTree
## Fighting keys taught one at a time: each prompt comes when it is of use, until it was done once, then never again.
## Needs a window (a headless run can't catch the mouse), draws nothing, about 20 s:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/fight_lessons_test.gd

var fails := 0
var world: Node3D
var p: Adventurer
var c: Combatant
var foe: CharacterBody3D
var it: Combatant
var spot := Vector3.ZERO
var lessons: FightLessons


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _tick(n := 1) -> void:
	for i in n:
		if foe:
			foe.global_position = spot       # townspeople walk away from a fight
		await physics_frame


func _tap(action: String, ticks := 4) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _tick(ticks)
	await _tick(2)


## The foe, so far off in the middle of the picture.
func _place(away: float) -> void:
	var ahead := -(p.find_child("Camera3D", true, false) as Camera3D).global_basis.z
	spot = p.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * away


func _shown() -> StringName:
	return lessons._shown


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	Controls.apply()
	InputMap.add_action("toggle_mouse")
	Tips.reset()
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
	var words := Notices.new()
	root.add_child(words)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	await _tick(30)
	c = p.get_node("Combatant")
	lessons = world.find_children("*", "FightLessons", true, false)[0] if not world.find_children("*", "FightLessons", true, false).is_empty() else null
	if lessons == null:
		lessons = p.find_children("*", "Node", true, false).filter(func(n: Node) -> bool: return n is FightLessons)[0]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _tick(60)
	ok(_shown() == &"", "nobody about: nothing is said")

	foe = load("res://scenes/characters/npc.tscn").instantiate()
	_place(9.0)
	foe.position = spot
	world.add_child(foe)
	await _tick(5)
	it = foe.get_node_or_null("Combatant")
	if it == null:
		it = Combatant.new()
		it.name = "Combatant"
		foe.add_child(it)
	await _tick(30)
	it.equip(WeaponData.make("sword"))
	for brain: Node in it.find_children("*", "NpcCombatBrain", true, false) + foe.find_children("*", "NpcCombatBrain", true, false):
		brain.process_mode = Node.PROCESS_MODE_DISABLED      # it stands there and does what the test says
	it.health.max_health = 9000.0
	it.health.health = 9000.0
	ok(_shown() == &"", "a stranger standing by is no lesson")
	it.lock_target = p
	await _tick(30)
	ok(_shown() == &"", "too far to strike")
	_place(1.8)
	await _tick(20)
	ok(_shown() == &"do_attack", "in reach: how to strike (%s)" % Notices.asking())

	it.equip(WeaponData.make("greatsword"))
	it._start_attack(true)
	var seen := -1
	for i in 60:
		await _tick()
		if _shown() == &"do_guard":
			seen = i
			break
	ok(seen >= 0 and seen <= 14, "a blow is coming: how to meet it, after %d ticks (%s)" % [seen, Notices.asking()])
	await _tap("dodge")
	ok(FightLessons.learned(&"do_guard"), "rolled: learned")
	ok(_shown() != &"do_guard", "and gone")
	await _tick(90)
	p.look.global_rotation = Vector3.ZERO
	_place(1.8)
	c.health.health = c.health.max_health
	await _tick(20)
	ok(_shown() == &"do_attack", "the first one is still to be learned")
	await _tap("attack")
	await _tick(60)
	ok(FightLessons.learned(&"do_attack"), "struck: learned")
	_place(1.8)
	CombatDepth.expose(foe, 6.0)
	await _tick(20)
	ok(_shown() == &"do_strike", "off balance: strike now (%s)" % Notices.asking())
	_place(1.8)
	await _tap("attack")
	await _tick(60)
	ok(FightLessons.learned(&"do_strike"), "riposte: learned")
	_place(5.0)
	it.lock_target = p
	await _tick(200)
	ok(_shown() == &"do_lock", "a longer fight: keep your eyes on them (%s)" % Notices.asking())
	await _tap("lock_on")
	await _tick(20)
	ok(FightLessons.learned(&"do_lock") and _shown() == &"", "locked on: learned")

	c.lock_target = null
	it._start_attack(true)
	var again := false
	for i in 240:
		await _tick()
		again = again or _shown() != &""
	ok(not again, "never said again")
	ok(not lessons.is_processing(), "and nothing left running")
	Tips.reset()
	Tips.mark("fight")
	ok(FightLessons.LESSONS.all(func(l: StringName) -> bool: return FightLessons.learned(l)), "a journey that read the old card knows it all")
	print("fight lessons: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


