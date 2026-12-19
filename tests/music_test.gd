extends SceneTree
## The right track for the place, the hour and the fight.
##   godot --headless --path . --script res://tests/music_test.gd

var fails := 0


func ok(v: bool, what: String) -> void:
	print(("  ok    " if v else "  FAIL  ") + what)
	if not v:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var m: Node = root.get_node("Essentials").music
	for t in ["haven", "cave", "vault", "castle", "ruins", "danger", "combat_green", "combat_scorch", "boss_1", "boss_2", "boss_3"]:
		ok(m._file_for(t) != "", "track %s is there" % t)
	ok(m.pick_track("calm") == "haven", "the outpost and the title play haven")
	BeyondTravel.pending_spawn = &"verdant_gate"
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	var p: Node3D = null
	for i in 400:
		await create_timer(0.25).timeout
		p = m._local_player()
		if p and m.region() >= 0:
			break
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	p.set_physics_process(false)
	var gen: Object = current_scene.gen
	var home := p.global_position
	var seen := {}
	for r in 8:
		# A spot in the region, away from every landmark.
		var at := Vector3.INF
		for k in 4000:
			var x := randf_range(-1700, 1700)
			var z := randf_range(-1700, 1700)
			if gen.biome_at(x, z) != r:
				continue
			p.global_position = Vector3(x, gen.height_at(x, z), z)
			if m._place_theme() == "":
				at = p.global_position
				break
		ok(at.is_finite(), "found open ground in %s" % m.REGIONS[r])
		WorldTime.set_time(1, 12.0)
		var d: String = m.pick_track("wild")
		WorldTime.set_time(1, 1.0)
		var n: String = m.pick_track("wild")
		ok(d == m.REGIONS[r] + "_day" and n == m.REGIONS[r] + "_night", "%s: %s / %s" % [m.REGIONS[r], d, n])
		seen[d] = true
		seen[n] = true
	ok(seen.size() == 16, "sixteen different land themes")
	for q in [["Frostfang Citadel", "castle"], ["Ruins of Caer Vel", "ruins"], ["The Drowned Temple", "ruins"]]:
		for l in get_nodes_in_group("beyond_landmarks"):
			if l.get_meta("landmark_name", "") == q[0]:
				p.global_position = l.global_position
		ok(m._place_theme() in [q[1], "vault", "cave"], "%s plays %s" % [q[0], m._place_theme()])
	# The player really hears it change, and the boss layers stack. (Home first:
	# the Bog Mother is already awake at the temple.)
	p.global_position = home
	WorldTime.set_time(1, 12.0)
	m._check_t = 0.0
	await create_timer(0.7).timeout
	ok(m.mood in ["wild", "danger"] and m.track != "", "playing %s" % m.track)
	m.set_boss(true, 1)
	await create_timer(1.2).timeout
	ok(m.mood == "boss" and m._boss_db[1] < -50.0, "stage 1: one layer")
	m.set_boss(true, 3)
	await create_timer(2.6).timeout
	ok(m._boss_db[1] > -1.0 and m._boss_db[2] > -1.0, "stage 3: all three layers (%s)" % [m._boss_db])
	m.set_boss(false)
	ok(m.pick_mood() != "boss", "the boss music lets go")
	print("music_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
