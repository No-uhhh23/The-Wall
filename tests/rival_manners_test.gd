extends SceneTree
## Rivals beyond the Wall fight you one at a time and let you go. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tests/rival_manners_test.gd -- --no-mobs   (own XDG_DATA_HOME)

const FIGHT := 1
var fails := 0
var world: Node3D
var you: Adventurer


func ok(good: bool, what: String) -> void:
	print("ok   " if good else "FAIL ", what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


## A rival who is after you. Nothing they do hurts: this is about who does what, not who wins.
func _rival(called: String, at: Vector3, brave: float) -> NpcCombatBrain:
	var who := {"name": called, "class_id": "metal", "sex": "male", "kit": "sword", "shield": false, "look": 1}
	RivalSpawner.at_level(who, 10)
	var npc := RivalSpawner._new_person(who)
	world.add_child(npc)
	npc.add_to_group("rivals")
	npc.set_meta("stranger", true)
	RivalSpawner._arm(npc, who)
	npc.global_position = at
	npc.get_node("NpcBrain").set_physics_process(false)
	await physics_frame
	await physics_frame
	var brain: NpcCombatBrain = npc.get_node("NpcCombatBrain")
	brain.aggression = 0.0
	brain.courage = brave
	brain._fight(you)
	return brain


func _far(b: NpcCombatBrain) -> float:
	return b.body.global_position.distance_to(you.global_position)


func _run() -> void:
	SaveGame.new_game("metal", "male", "T")
	PlayerData.started = false
	PlayerData.ensure_started()
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(600, 1, 600)
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	you = load("res://scenes/characters/adventurer.tscn").instantiate()
	var hands := Node.new()
	hands.name = "PlayerController"
	you.add_child(hands)
	world.add_child(you)
	await physics_frame
	Combat.health_of(you).invulnerable = true

	for brave: bool in [false, true]:
		you.global_position = Vector3(0, 0.1, 0)
		var one := await _rival("One", Vector3(0, 0.1, -4), 1.0)
		await _wait(0.5)
		var two := await _rival("Two", Vector3(5, 0.1, -4), 0.9 if brave else 0.2)
		await _wait(5.0)
		ok(_far(one) < 4.0 and _far(two) > 5.0 and _far(two) < 10.0, "the first is at you, the second stands off (%.1f and %.1f m)" % [_far(one), _far(two)])
		Combat.deal_damage(you, two.body, 1.0, {})
		var nearest := 99.0
		for i in 230:
			await physics_frame
			nearest = minf(nearest, _far(two))
		ok(nearest < 4.0, "struck, the second fights back (%.1f m)" % nearest)
		await _wait(3.0)
		Combat.deal_damage(you, one.body, 9999.0, {})
		if brave:
			nearest = 99.0
			for i in 360:
				await physics_frame
				if i > 60:
					nearest = minf(nearest, _far(two))
			ok(two.mode == FIGHT and nearest > 4.5, "the first is beaten: a brave one leaves you some seconds (%.1f m)" % nearest)
			nearest = 99.0
			for i in 300:
				await physics_frame
				nearest = minf(nearest, _far(two))
			ok(two.mode == FIGHT and nearest < 3.0, "and then comes (%.1f m)" % nearest)
			you.global_position = Vector3(0, 0.1, 60)
			await _wait(0.5)
			ok(two.mode != FIGHT, "lets you go when you are far away")
		else:
			await _wait(1.0)
			ok(two.mode != FIGHT, "the first is beaten: one who isn't brave leaves it")
		one.body.queue_free()
		two.body.queue_free()
		await _wait(0.1)
	# From a wand, too, you can run.
	for n in get_nodes_in_group("rivals"):
		n.queue_free()
	var c := Combat.combatant_of(you)
	c.set_physics_process(true)
	for i in 60 * 5:
		await physics_frame
	var stopped := []
	for i in 7:
		var bolt := {"projectile": true, "stagger": true, "poise": 0.0}
		c.on_hit(1.0, null, bolt)
		stopped.append(c.state == Combatant.State.STAGGER)
		for f in 58:
			await physics_frame
	ok(stopped == [true, false, false, false, false, true, false] or stopped == [true, false, false, false, true, false, false], "of bolts a second apart only one in four or five stops you (%s)" % [stopped])
	c.on_hit(1.0, null, {"projectile": true, "stagger": true, "poise": 999.0})
	ok(c.state == Combatant.State.STAGGER, "but breaking your poise still does")
	for i in 60 * 2:      # still full of breath
		c.stamina = c.max_stamina
		you.move_intent = Vector3(0, 0, 1)
		you.wants_sprint = true
		await physics_frame
	var fast := you.velocity.z
	var slowest := fast
	c.on_hit(1.0, null, {"projectile": true, "poise": 1.0, "knockback": Vector3(0, 0, 2)})
	for i in 30:
		c.stamina = c.max_stamina
		you.move_intent = Vector3(0, 0, 1)
		you.wants_sprint = true
		await physics_frame
		slowest = minf(slowest, you.velocity.z)
	ok(fast > 5.0 and slowest > fast * 0.95, "a blow from behind doesn't brake a runner (%.1f, then %.1f m/s)" % [fast, slowest])
	print("RESULT rival manners: %d failed" % fails)
	OS.kill(OS.get_process_id())
