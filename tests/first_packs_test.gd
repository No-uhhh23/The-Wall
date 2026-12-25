extends SceneTree
## The first quest's three packs: at every gate and for five journeys each they lie beside the trail, on ground a
## person walks to from the gate without a jump. A real body walks every one of them. About 3 minutes, alone.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/first_packs_test.gd -- --no-mobs
## --story (without --no-mobs, about 4 minutes): the quest itself. The creature is there, one pack is taken, the journey
## is saved and loaded, and the other two still lie where they lay; killed, the creature never comes again.
## --plan: only where they would lie (30 s). --gate=<name> for one gate.

const SEEDS := 5
var fails := 0
var plan_only := false
var only := &""


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		plan_only = plan_only or a == "--plan"
		if a.begins_with("--gate="):
			only = StringName(a.get_slice("=", 1))
	_go.call_deferred()


func _go() -> void:
	if "--story" in OS.get_cmdline_user_args():
		await _story()
		return
	var packs: GDScript = load("res://scripts/intro/beyond_satchels.gd")
	var scene: Node3D
	var trails: Node3D
	var gen: BeyondWorldGen
	if plan_only:
		gen = BeyondWorldGen.new()
		gen.load_or_generate()
		trails = load("res://scripts/beyond/beyond_trails.gd").new()
		var d: Dictionary = trails.load_stored()
		trails.nodes = d.nodes
		trails.edges = d.edges
		trails._index()
	else:
		SaveGame.new_game("metal", "male")
		root.get_node("Journey").finish_intro()
		BeyondTravel.pending_spawn = &"glasswind_steppe"
		change_scene_to_file("res://scenes/beyond/beyond.tscn")
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 400000:
			await process_frame
			if current_scene and "ready_to_play" in current_scene and current_scene.ready_to_play:
				break
		scene = current_scene
		trails = scene.trails
		gen = scene.gen
		print("beyond after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for spawn: StringName in BeyondTravel.SPAWNS:
		if only != &"" and spawn != only:
			continue
		var at: Array = gen.arrivals[spawn]
		var gate := Vector2(at[0].x, at[0].z)
		var way: PackedVector2Array = packs._way_out(trails, gen, gate)
		var spots := []
		var short := 0
		var unseen := 0
		for k in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 1000 + k * 77
			var three: Array = packs.lay_out(trails, gen, gate, rng)
			short += int(three.size() < 3)
			var eye: Vector3 = at[0] + Vector3.UP * 1.6
			for s: Dictionary in three:
				unseen += int(not packs._sees(gen, eye, s.at + Vector3.UP * 0.8))
				eye = s.at + Vector3.UP * 1.6
			spots.append_array(three)
		spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.s < b.s)
		var far := 0.0
		for s: Dictionary in spots:
			far = maxf(far, Vector2(s.at.x, s.at.z).distance_to(Vector2(s.trail.x, s.trail.z)))
		var said := "%s: way %d m, %d of %d journeys with fewer than three, at most %.1f m off the trail, %d of %d out of sight" % [spawn, way.size() * 2, short, SEEDS, far, unseen, spots.size()]
		ok(short == 0 and far < 6.0, said)
		if not plan_only and not spots.is_empty():
			await _walk(scene, String(spawn), at[0], way, spots)
	print("first packs: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _enter() -> Node:
	BeyondTravel.pending_spawn = &"glasswind_steppe"
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	var t0 := Time.get_ticks_msec()
	await process_frame
	while Time.get_ticks_msec() - t0 < 300000:
		await process_frame
		if current_scene and "ready_to_play" in current_scene and current_scene.ready_to_play:
			var it := current_scene.find_children("*", "BeyondSatchels", true, false)
			if not it.is_empty() and (it[0].is_processing() or it[0]._player != null and Time.get_ticks_msec() - t0 > 200000):
				for i in 120:
					await physics_frame
				return it[0]
	return null


func _lying(it: Node) -> Dictionary:
	var out := {}
	for one: Dictionary in it._satchels:
		out[one.which] = one.node.global_position
	return out


func _company(it: Node) -> Array:
	return it.get_children().filter(func(n: Node) -> bool: return n is Mob)


## Pictures (drawn runs only): from the gate, then as you come up to each pack.
func _shots(out: String, p: Adventurer, was: Dictionary) -> void:
	var cam := Camera3D.new()
	cam.fov = 70.0
	current_scene.add_child(cam)
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var from: Vector3 = p.global_position
	for i in 4:
		var to: Vector3 = was[i - 1] if i > 0 else was[0]
		var back: Vector3 = ((from if i <= 1 else was[i - 2]) - to) * Vector3(1, 0, 1)
		cam.global_position = (from if i == 0 else to + back.normalized() * 8.0) + Vector3(0, 2.6, 0)
		cam.look_at(to + Vector3(0, 0.4, 0))
		p.global_position = cam.global_position + cam.global_basis.z * 4.0 + Vector3(0, 0.5, 0)
		for k in 20:
			await process_frame
		cam.make_current()
		for k in 3:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/packs_%d.png" % [out, i])


func _story() -> void:
	var J := root.get_node("Journey")
	var flow: GDScript = load("res://scripts/ui/game_flow.gd")
	SaveGame.new_game("metal", "male")
	J.reset_for_new_game()
	J.finish_intro()
	RenderingServer.render_loop_enabled = false
	var it := await _enter()
	var p: Adventurer = current_scene.player
	var was := _lying(it)
	ok(was.size() == 3, "three packs lie there")
	var t := Time.get_ticks_msec()
	while _company(it).is_empty() and Time.get_ticks_msec() - t < 60000:      # it is built a piece a frame
		await process_frame
	var thief := _company(it)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			await _shots(a.substr(8), p, was)
			OS.kill(OS.get_process_id())
	ok(thief.size() == 1 and thief[0].global_position.distance_to(was[1]) < 9.0, "one small creature by the second (%s)" % [thief.map(func(m: Mob) -> String: return "%s, %.1f m from it" % [m.mob_id, m.global_position.distance_to(was[1])])])
	Combat.health_of(p).max_health = 1.0e6
	Combat.health_of(p).health = 1.0e6
	p.global_position = was[0] + Vector3(0, 0.5, 0)
	for i in 30:
		await physics_frame
	ok(_lying(it).size() == 2 and not _lying(it).has(0), "the first is taken")
	was = _lying(it)
	SaveGame.save()
	# The land made anew from other numbers would lay them out elsewhere: they must come from the save.
	J.flags = {}
	SaveGame.load_game(SaveGame.slot)
	flow._fresh_session(self, -1)          # what Continue does
	var back: Dictionary = SaveGame.extra.get("journey", {}).get("flags", {}).get("packs", {})
	ok(back.get("taken", []) == [0], "and stays taken in the save")
	it = await _enter()
	var now := _lying(it)
	ok(now.size() == 2 and now.keys().all(func(k: int) -> bool: return now[k].distance_to(was[k]) < 0.1), "the other two still lie where they lay (%s, were %s)" % [now, was])
	thief = _company(it)
	ok(thief.size() == 1, "the creature is there, once")
	if not thief.is_empty():
		thief[0].take_damage(9999.0, current_scene.player)
		for i in 60:
			await physics_frame
	ok(J.flags.packs.met, "beaten")
	it = await _enter()
	ok(_company(it).is_empty() and _lying(it).size() == 2, "and never comes again")
	print("first packs: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _walk(scene: Node3D, called: String, from: Vector3, way: PackedVector2Array, spots: Array) -> void:
	var p: Adventurer = scene.player
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = from + Vector3(0, 1.0, 0)
	p.velocity = Vector3.ZERO
	await scene.terrain.refresh_now(from)
	for i in 30:
		await physics_frame
	var i := 0
	var missed := []
	for s: Dictionary in spots:
		while i < way.size() and i * 2.0 <= s.s:
			if not await _to(p, way[i], 1.2, 240):
				print("      stuck at %s on the way to point %d, %s" % [p.global_position.round(), i, way[i].round()])
			i += 1
		if not await _to(p, Vector2(s.at.x, s.at.z), 2.0, 300) or absf(p.global_position.y - s.at.y) > 1.5:
			missed.append("%.0f m (you %s, it %s)" % [s.s, p.global_position.round(), s.at.round()])
		await _to(p, Vector2(s.trail.x, s.trail.z), 1.2, 200)
	ok(missed.is_empty(), "%s: all %d walked to%s" % [called, spots.size(), "" if missed.is_empty() else "; missed " + ", ".join(missed)])


func _to(p: Adventurer, goal: Vector2, near: float, ticks: int) -> bool:
	for i in ticks:
		var to := goal - Vector2(p.global_position.x, p.global_position.z)
		if to.length() < near:
			p.move_intent = Vector3.ZERO
			return true
		p.move_intent = Vector3(to.x, 0, to.y).normalized()
		var was := p.global_position
		await physics_frame
		if p.global_position.distance_to(was) > 3.0:
			print("      carried off from %s to %s" % [was.round(), p.global_position.round()])
	p.move_intent = Vector3.ZERO
	return false
