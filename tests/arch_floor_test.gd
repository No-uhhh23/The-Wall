extends SceneTree
## You never sink into the stones at a way back: at every arch beyond, drop
## the player at points on the forecourt and in the tunnel and compare their
## feet with the top of the floor you can see. Also: your own back is not
## under the crosshair. (headless)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := 0
	var scene: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	var p: CharacterBody3D = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	var n := 0
	for m: Node in scene.spawns_root.get_children():
		var arch := m.get_node_or_null("WayBack") as Node3D
		if arch == null:
			continue
		n += 1
		(arch.get("area") as Area3D).monitoring = false
		scene.terrain.refresh_now(arch.global_position)
		for spot: Vector3 in [Vector3(0, 0, 5), Vector3(-9, 0, 5), Vector3(9, 0, 5), Vector3(0, 0, 10), Vector3(0, 0, -8), Vector3(3, 0, -15)]:
			p.global_position = arch.to_global(spot + Vector3(0, 1.4, 0))
			p.velocity = Vector3.ZERO
			for i in 60:
				await physics_frame
			var floor_y := arch.to_global(Vector3(0, -0.12 + 0.04, 0)).y
			if p.global_position.y < floor_y - 0.12:
				print("FAIL %s: feet %.2f m under the stones at %s" % [m.name, floor_y - p.global_position.y, spot])
				bad += 1
	var pc := p.get_node("PlayerController")
	for i in 40:
		await process_frame
	var cam: Camera3D = pc.camera
	var chest := p.global_position + Vector3(0, 1.3, 0)
	var off := absf(cam.to_local(chest).x)
	print("your back is %.2f m left of the crosshair" % off)
	if off < 0.3:
		bad += 1
	print("arches: ", n, "  problems: ", bad)
	quit(1 if bad or n == 0 else 0)
