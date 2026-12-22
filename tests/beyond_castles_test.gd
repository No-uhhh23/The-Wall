extends SceneTree
## Castles, sites and their monsters in the real land beyond (headless):
##   godot --headless --path . --script res://tests/beyond_castles_test.gd
## For every castle: the player stands on the courtyard, the garrison appears
## and stays on its floors (walls, gate towers, hall), and the castle's boss
## waits in the courtyard. Every boss has a lair. Every site has a boss_spot.

var fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	var spawner: MobSpawner = scene.get_node_or_null("Mobs")
	if spawner == null:
		print("BEYOND CASTLES TEST: FAIL (no spawner)")
		quit(1)
		return
	var lairs := spawner.lair_positions()
	print("boss lairs: ", lairs.size(), " of ", MobCatalog.bosses().size())
	for id in MobCatalog.bosses():
		if not lairs.has(id):
			fails.append("no lair for %s" % id)
	var p: Adventurer = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	p.remove_from_group("players")  # monsters ignore the test player
	for h in p.find_children("*", "", true, false):
		if "invulnerable" in h:
			h.invulnerable = true
	var castles := 0
	for l: Node3D in scene.landmarks.get_children():
		if l.get_meta("landmark_kind", "") != "castle":
			if l.has_meta("site_kind") and not l.has_meta("boss_spot"):
				fails.append("%s: no boss_spot" % l.name)
			continue
		castles += 1
		var floor_y := l.global_position.y
		var spot: Vector3 = l.get_meta("boss_spot")
		p.global_position = spot + Vector3(0, 1.0, -6.0)
		p.velocity = Vector3.ZERO
		scene.terrain.refresh_now(p.global_position)
		for i in 150:
			await physics_frame
		while not spawner.all_in():   # they arrive one each frame
			await process_frame
		for i in 60:
			await physics_frame
		var on_floor := p.is_on_floor() and absf(p.global_position.y - floor_y) < 1.5
		var garrison: Array = []
		for g: Dictionary in spawner.garrison_sites():
			if g.name == l.get_meta("landmark_name"):
				garrison = g.mobs
		var fell := 0
		var alive := 0
		for m in garrison:
			if not is_instance_valid(m):
				continue
			alive += 1
			var on_stairs := false    # on the way down, not fallen
			for st: Array in l.get_meta("stairs", []):
				var at := Geometry3D.get_closest_point_to_segment(l.to_local(m.global_position), st[0], st[1])
				on_stairs = on_stairs or at.distance_to(l.to_local(m.global_position)) < 2.5
			if m.global_position.y < m.home.y - 2.5 and not on_stairs:
				fell += 1
				print("  fell: %s home=%s now=%s local_home=%s local_now=%s stairs=%s" % [m.name, m.home, m.global_position, l.to_local(m.home), l.to_local(m.global_position), l.get_meta("stairs")])
		var boss_here := false
		for id in spawner._bosses:
			var b: Mob = spawner._bosses[id]
			if is_instance_valid(b) and b.global_position.distance_to(spot) < 40.0:
				boss_here = true
		print("%-18s theme=%-9s floor=%6.1f player_on_floor=%s garrison=%d fell=%d boss=%s" % [l.name, l.get_meta("castle_theme"), floor_y, on_floor, alive, fell, boss_here])
		# Walk up both flights of stairs and step onto the wall.
		for st: Array in l.get_meta("stairs", []):
			p.global_position = l.to_global(st[0]) + Vector3.UP * 0.2
			p.velocity = Vector3.ZERO
			for leg: int in [1, 2]:
				var to := l.to_global(st[leg])
				for i in 900:
					var d := Vector3(to.x - p.global_position.x, 0, to.z - p.global_position.z)
					if d.length() < 0.3:
						break
					d = d.normalized() * 5.0
					p.velocity = Vector3(d.x, 0.0 if p.is_on_floor() else p.velocity.y - 0.5, d.z)
					p.move_and_slide()
					if i % 6 == 0:
						await physics_frame
			var end := l.to_global(st[2])
			if p.global_position.distance_to(end) > 1.2:
				fails.append("%s (%s): stuck on the wall stairs at %s, wanted %s" % [l.name, l.get_meta("castle_theme"), l.to_local(p.global_position), st[2]])
		if not on_floor:
			fails.append("%s: player not standing on the courtyard (y=%.1f)" % [l.name, p.global_position.y])
		if alive < 6:
			fails.append("%s: garrison only %d" % [l.name, alive])
		if fell > 1:
			fails.append("%s: %d garrison mobs fell off their floors" % [l.name, fell])
	if castles < 6:
		fails.append("only %d castles" % castles)
	if fails.is_empty():
		print("BEYOND CASTLES TEST: PASS")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: ", f)
		print("BEYOND CASTLES TEST: FAIL")
		quit(1)
