extends SceneTree
## Headless check that a key press moves the player in the SAME physics tick
## (no frame of lag from tick order), that combat intent is written before
## the Combatant reads it, and that V-Sync defaults to low-latency mailbox.
## Run: godot --headless --path . --script res://tests/input_latency_test.gd

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	Controls.apply()   # the game registers its key actions at boot
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)

	var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	for i in 90:   # settle on the floor
		await physics_frame
	var pc := p.get_node("PlayerController")
	var pci := p.get_node("PlayerCombatInput")
	var cb := p.get_node("Combatant")
	_check(pc.process_physics_priority < p.process_physics_priority, "controller ticks before the body")
	_check(pci.process_physics_priority < cb.process_physics_priority, "combat input ticks before the Combatant")
	_check(cb.process_physics_priority < p.process_physics_priority, "Combatant ticks before the body moves")
	_check(p.acceleration >= 60.0, "player accelerates snappily (%.0f)" % p.acceleration)

	var before := p.global_position
	Input.action_press("move_forward")
	await physics_frame
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	_check(v > 0.5, "moving on the first tick after the press (speed %.2f)" % v)
	_check(p.global_position.distance_to(before) > 0.005, "position changed on the first tick")
	for i in 10:
		await physics_frame
	v = Vector2(p.velocity.x, p.velocity.z).length()
	_check(v >= p.walk_speed - 0.01, "full walk speed within ~0.1 s (%.2f)" % v)
	Input.action_release("move_forward")
	for i in 6:
		await physics_frame
	v = Vector2(p.velocity.x, p.velocity.z).length()
	_check(v < 0.01, "stops within ~0.1 s of letting go (%.2f)" % v)

	var vs: int = ProjectSettings.get_setting("display/window/vsync/vsync_mode")
	_check(vs == DisplayServer.VSYNC_MAILBOX, "project V-Sync mode is mailbox (%d)" % vs)

	print("input latency: %d failure(s)" % fails)
	quit(1 if fails else 0)
