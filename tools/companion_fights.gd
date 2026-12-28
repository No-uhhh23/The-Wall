extends "res://tests/skills_test.gd"
# You stand still at a distance from one creature that minds its own business. With and without a companion: who starts it, and what does it cost?
func _run() -> void:
	_make_world(); _learn_all("metal")
	var tot := {}
	for id in MobCatalog.MOBS:
		var d: Dictionary = MobCatalog.MOBS[id]
		if d.get("boss", false) or float(d.health) > 500: continue
		var row := []
		for with in [false, true]:
			await _clear()
			var p := _spawn_player("metal"); p.set_meta("party", "you")
			var a: Adventurer
			if with:
				a = load("res://scenes/characters/adventurer.tscn").instantiate(); a.class_id = "metal"; a.sex = "male"; a.add_to_group("npcs"); a.set_meta("party", "you"); world.add_child(a); a.global_position = Vector3(1.8, 0.1, 2.6)
				var cb := CompanionBrain.new(); cb.name = "CompanionBrain"; cb.leader = p; a.add_child(cb)
			var far: float = 15.0
			var m := Mob.create(id, 8); m.position = Vector3(0, 0.4, -far); m.home = m.position; m.ground_height = func(_x: float, _z: float) -> float: return 0.0
			world.add_child(m); m.rotation.y = 0.0      # looking away
			var t := 0.0; var struck := -1.0; var noticed := -1.0; var first := false; var hp: float = m.health
			while t < 8.0 and is_instance_valid(m):
				await physics_frame; t += 1.0 / 60.0
				if struck < 0.0 and m.health < hp - 0.5: struck = t; first = noticed < 0.0
				if noticed < 0.0 and m.target != null: noticed = t
				if m.is_dead(): break
			row.append([noticed, first, is_instance_valid(m) and m.is_dead()])
		var kind: String = d.get("temperament", "?")
		if not tot.has(kind): tot[kind] = [0, 0, 0, 0]
		tot[kind][0] += 1; tot[kind][1] += int(row[0][0] >= 0); tot[kind][2] += int(row[1][0] >= 0 and not row[1][1]); tot[kind][3] += int(row[1][1])
	for k in tot: print("CF SUM %s: %d kinds, notice you alone %d, notice you or the companion by themselves %d, attacked unprovoked by the companion %d" % [k, tot[k][0], tot[k][1], tot[k][2], tot[k][3]])
	print("CF end"); OS.kill(OS.get_process_id())
