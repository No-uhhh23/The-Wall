extends SceneTree
## Headless smoke test: loads the main scene, simulates a few seconds,
## walks the player toward the shaft, and prints what happened.
## Run: godot --headless --path . --script res://tests/smoke_test.gd

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(120)
	var p: Adventurer = main.get_node("Player")
	print("player pos=", p.global_position, " on_floor=", p.is_on_floor(), " safe=", p.in_safe_zone)
	print("npcs=", get_nodes_in_group("npcs").size())
	var reached := [false]
	get_nodes_in_group("shafts")[8].player_reached.connect(func(_s): reached[0] = true)
	# Stand at the mouth of the middle shaft, then walk straight in.
	p.get_node("PlayerController").set_physics_process(false)
	var mouth: Vector3 = main.get_node("Outpost").shafts[8]["mouth"]
	p.global_position = mouth + Vector3(0, 0.5, 2)
	for i in 900:
		p.move_intent = Vector3(0, 0, -1)
		p.wants_sprint = true
		await physics_frame
		if reached[0]:
			break
	print("after walk pos=", p.global_position, " reached_shaft=", reached[0])
	var moved := 0
	for n in get_nodes_in_group("npcs"):
		if n.velocity.length() > 0.1 or n.get_node("NpcBrain")._wait > 0.0:
			moved += 1
	print("npcs active=", moved)
	print("message=", main.get_node("HUD/MessageLabel").text.replace("\n", " | "))
	quit()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
