extends SceneTree
## Headless check of the outpost: every shaft exists, leads somewhere
## different, and can be reached on foot by following its forest trail.
## Run: godot --headless --path . --script res://tests/outpost_test.gd

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	print("outpost built in %d ms" % (Time.get_ticks_msec() - t0))
	var outpost: OutpostBuilder = main.get_node("Outpost")
	var spawns := {}
	for s in outpost.shafts:
		spawns[s["spawn"]] = true
	print("shafts=", outpost.shafts.size(), " distinct destinations=", spawns.size(),
		" entrances=", get_nodes_in_group("shafts").size())
	await _frames(60)
	var p: Adventurer = main.get_node("Player")
	print("player pos=", p.global_position, " on_floor=", p.is_on_floor(), " safe=", p.in_safe_zone)
	p.get_node("PlayerController").set_physics_process(false)
	# main.gd would change scene on arrival; count arrivals instead.
	var reached := []
	for e in get_nodes_in_group("shafts"):
		for c in e.player_reached.get_connections():
			e.player_reached.disconnect(c["callable"])
		e.player_reached.connect(func(s: ShaftEntrance) -> void: reached.append(s.shaft_name))
	var ok := 0
	for i in [0, 5, 10, 15]:
		var trail: PackedVector2Array = outpost._paths[i]
		p.global_position = Vector3(trail[0].x, 1.0, trail[0].y)
		p.velocity = Vector3.ZERO
		await _frames(5)
		var before := reached.size()
		for k in range(1, trail.size()):
			var target := Vector3(trail[k].x, 0, trail[k].y)
			for f in 400:
				var d := target - p.global_position
				d.y = 0
				if d.length() < 1.2 or reached.size() > before:
					break
				p.move_intent = d.normalized()
				p.wants_sprint = true
				await physics_frame
		# walk the last bit into the tunnel
		for f in 240:
			if reached.size() > before:
				break
			p.move_intent = Vector3(0, 0, -1)
			await physics_frame
		var got := reached.size() > before
		ok += int(got)
		print("trail %d (%s): reached=%s pos=%s" % [i, outpost.shafts[i]["name"], got, p.global_position])
	print("RESULT trails reached %d/4" % ok)
	print("return point for %s -> %s" % [outpost.shafts[3]["spawn"], outpost.return_point(outpost.shafts[3]["spawn"]).get("name")])
	quit()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
