extends SceneTree
## Screenshots the character select screen for each class, then enters the
## game and grabs the player walking and sprinting.
## Run: godot --audio-driver Dummy --path . --script res://tests/character_select_shot.gd

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var sel: Node = load("res://scenes/ui/character_select.tscn").instantiate()
	root.add_child(sel)
	current_scene = sel
	await process_frame
	for i in 5:
		sel._select_class(i)
		if i == 3:
			sel._select_sex("female")
		for k in 12:
			await process_frame
		await _shot("select_%d" % i)
	sel._select_class(4)
	sel._start_game()
	for k in 60:
		await process_frame
	var main := current_scene
	var p: Adventurer = main.get_node("Player")
	print("player class=", p.class_id, " sex=", p.sex)
	var npcs := get_nodes_in_group("npcs")
	var classes := {}
	for n in npcs:
		classes[n.class_id + "/" + n.sex] = true
	print("npc looks=", classes.keys())
	var ctl = p.get_node("PlayerController")
	ctl.set_physics_process(false)
	ctl._yaw = 0.6
	for k in 50:
		p.move_intent = Vector3(-1, 0, -0.3).normalized()
		p.wants_sprint = k > 25
		await physics_frame
	await _shot("game_run")
	for k in 40:
		p.move_intent = Vector3.ZERO
		await physics_frame
	await _shot("game_idle")
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/%s.png" % name)
	print("saved ", name)
