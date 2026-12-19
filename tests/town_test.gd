extends SceneTree
## Headless check of the town: every building's doorway is clear and you can
## walk inside, and the intro's walk works (inn door -> stairs -> first-night
## room -> bed). Run: godot --headless --path . --script res://tests/town_test.gd

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	var town := main.find_child("Town", true, false) as TownBuilder
	var p: Adventurer = main.get_node("Player")
	p.get_node("PlayerController").set_physics_process(false)
	for g in ["inn_markers", "tour_stops"]:
		var names := []
		for m in get_nodes_in_group(g):
			names.append(m.name)
		print(g, ": ", names)
	print("arrival: ", main.find_child("OutpostArrival", true, false))
	var ok := 0
	var fails := []
	for b in town.buildings:
		var n: Node3D = b.node
		var door: Vector3 = b.door
		var inside: Vector3 = n.global_transform * Vector3(0, 0, n.to_local(door).z - 4.2)
		await _walk(p, [door + n.global_basis.z * 1.5, door, inside])
		var lp := n.to_local(p.global_position)
		var door_l := n.to_local(door)
		if lp.z < door_l.z - 2.0:
			ok += 1
		else:
			fails.append("%s (stuck at %s)" % [n.name, n.to_local(p.global_position)])
	print("RESULT buildings entered %d/%d" % [ok, town.buildings.size()])
	for f in fails:
		print("  could not enter: ", f)
	var inn := town.building_named("LastHearthInn")
	var m: Dictionary = inn.markers
	var route := [inn.door, m["InnStairsFoot"], m["InnUpstairs"], m["FirstNightRoomDoor"], m["FirstNightBed"]]
	var inn_ok := await _walk(p, route, true)
	print("RESULT first-night walk %s, end=%s bed=%s" % [inn_ok, p.global_position, m["FirstNightBed"]])
	quit()


func _walk(p: Adventurer, pts: Array, verbose: bool = false) -> bool:
	p.global_position = (pts[0] as Vector3) + Vector3(0, 0.6, 0)
	p.velocity = Vector3.ZERO
	await _frames(3)
	for k in range(1, pts.size()):
		var target: Vector3 = pts[k]
		var reached := false
		for f in 360:
			var d := target - p.global_position
			d.y = 0
			if d.length() < 0.7:
				reached = true
				break
			p.move_intent = d.normalized()
			p.wants_sprint = false
			await physics_frame
		if not reached:
			if verbose:
				print("  stuck going to waypoint %d %s at %s" % [k, target, p.global_position])
			p.move_intent = Vector3.ZERO
			return false
	p.move_intent = Vector3.ZERO
	return true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
