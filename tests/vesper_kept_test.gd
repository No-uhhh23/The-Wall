extends SceneTree
## Vesper on Highcrag Pass with everything that roams there about (headless, about 3 min):
## nobody but the player hurts them, they stay where they wait, a player who walks up from
## any side gets to talk, creatures keep off the Claim, and only the player can break it.
##   godot --headless --fixed-fps 60 --path . --script res://tests/vesper_kept_test.gd [-- --wait=60 --sides=0,90,180,270]

var MQ: Script      # loaded once the autoloads stand
const KEY := "mq10_highcrag/win_claim"
var bad := 0
var story: Node
var p: CharacterBody3D
var combat: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("KEPT ", "ok   " if ok else "FAIL ", what)


func _flat(v: Vector3) -> Vector3:
	return v * Vector3(1, 0, 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var opt := {"wait": "60", "sides": "0,90,180,270"}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1)
	MQ = load("res://scripts/story/main_quest.gd")
	combat = load("res://scripts/combat/combat.gd")
	var J := root.get_node("Journey")
	SaveGame.new_game("water", "female")
	J.reset_for_new_game()
	J.finish_intro()
	J.start_quest(J.QUEST)
	for s in ["rest", "cross", "loot", "return", "sell", "pay"]:
		J.complete_step(J.QUEST, s)
	while not MQ.current().is_empty() and MQ.current()["key"] != KEY:
		J.complete_step(StringName(MQ.current()["quest"]), String(MQ.current()["step"]["id"]))
		await process_frame
	J.flags["act1_done"] = true
	load("res://scripts/beyond/beyond_travel.gd").pending_spawn = MQ.PASS_SPAWN
	var beyond: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(beyond)
	current_scene = beyond
	while not beyond.ready_to_play:
		await process_frame
	p = beyond.player
	while beyond.get_node_or_null("StoryBeyond") == null or beyond.get_node("StoryBeyond")._sites.size() < 3:
		await process_frame
	story = beyond.get_node("StoryBeyond")
	combat.health_of(p).invulnerable = true
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	while not is_instance_valid(story._claimant):
		await physics_frame
	var v: Node3D = story._claimant
	var h = combat.health_of(v)
	await _frames(60)
	var place := v.global_position
	var from := p.global_position
	var strayed := 0.0
	var least := 1.0
	for i in int(opt.wait) * 6:       # standing at the gate
		await _frames(10)
		strayed = maxf(strayed, _flat(v.global_position - place).length())
		least = minf(least, h.health / h.max_health)
	_check(least >= 1.0 and strayed < 5.0, "%s s at the gate: lowest health %.0f %%, strayed %.1f m, creatures about: %d (you were thrown %.0f m)" % [opt.wait, least * 100.0, strayed, _near(place, 60.0), _flat(p.global_position - from).length()])
	for side: String in String(opt.sides).split(","):
		await _walk(v, _flat(from - place).normalized().rotated(Vector3.UP, deg_to_rad(float(side))), side, place)
	await _claim(v)
	print("vesper_kept_test: %d failed" % bad)
	OS.kill(OS.get_process_id())


func _near(at: Vector3, r: float) -> int:
	return get_nodes_in_group("mobs").filter(func(m: Node3D) -> bool: return m.global_position.distance_to(at) < r and not m.is_dead()).size()


func _walk(v: Node3D, dir: Vector3, side: String, place: Vector3) -> void:
	story.set_process(false)
	var start := Vector3.INF
	var cliff := 0
	for da in [0.0, 0.15, -0.15, 0.3, -0.3, 0.5, -0.5, 0.7, -0.7]:
		for r in [60, 66, 54, 72, 48]:
			if start == Vector3.INF:
				start = story._open_ground(place + dir.rotated(Vector3.UP, da) * r, place, false)
				if start != Vector3.INF and not story._clear_run(start, place, true):
					start = Vector3.INF
					cliff += 1
	if start == Vector3.INF:
		print("KEPT      side %s°: only cliffs (%d places tried), nobody can come up there" % [side, cliff])
		return
	p.global_position = start + Vector3(0, 0.5, 0)
	p.velocity = Vector3.ZERO
	story._claim_cooldown = 0.0
	story.set_process(true)
	var h = combat.health_of(v)
	var t := 0.0
	var least := 1.0
	var strayed := 0.0
	var way := _way(start, place)
	if way.is_empty():
		_check(false, "from %s°: no way there" % side)
		return
	while t < 60.0 and not story.dialogue.is_open:
		var to := way[0] - Vector2(p.global_position.x, p.global_position.z)
		if to.length() < 1.2 and way.size() > 1:
			way.remove_at(0)
			continue
		p.move_intent = Vector3(to.x, 0, to.y).normalized()
		await _frames(6)
		t += 0.1
		least = minf(least, h.health / h.max_health)
		strayed = maxf(strayed, _flat(v.global_position - place).length())
	if not story.dialogue.is_open:
		var on := p.get_last_slide_collision()
		print("KEPT      stopped at %s, next %s, %d left, against %s at %s, speed %s" % [p.global_position.snapped(Vector3.ONE * 0.1), way[0], way.size(), (on.get_collider() as Node).get_path() if on else "nothing", on.get_position() if on else "", p.velocity.length()])
	p.move_intent = Vector3.ZERO
	_check(story.dialogue.is_open and least >= 1.0 and strayed < 5.0, "from %s°, %.0f m on foot: %s after %.0f s, lowest health %.0f %%, strayed %.1f m" % [side, _flat(start - place).length(), "talks" if story.dialogue.is_open else "NOT REACHED", t, least * 100.0, strayed])
	await _talk(1, func() -> bool: return not story._busy)


## The shortest way on foot between two places, round what stands there and off the cliffs:
## what anybody sees at a glance, and a straight line does not.
func _way(from: Vector3, to: Vector3) -> PackedVector2Array:
	const CELL := 1.5
	var g := AStarGrid2D.new()
	var mid := Vector2i(roundi(place_of(from, to).x / CELL), roundi(place_of(from, to).y / CELL))
	g.region = Rect2i(mid - Vector2i(50, 50), Vector2i(100, 100))
	g.cell_size = Vector2(CELL, CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var space := p.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 1.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.shape = ball
	q.exclude = [p.get_rid()]
	for z in range(g.region.position.y, g.region.end.y):
		for x in range(g.region.position.x, g.region.end.x):
			var at := Vector2(x, z) * CELL
			q.transform.origin = Vector3(at.x, story.gen.height_at(at.x, at.y) + 1.5, at.y)
			if story.gen.normal_at(at.x, at.y).y < 0.78 or not space.intersect_shape(q, 1).is_empty():
				g.set_point_solid(Vector2i(x, z))
	var a := Vector2i(roundi(from.x / CELL), roundi(from.z / CELL))
	var b := Vector2i(roundi(to.x / CELL), roundi(to.z / CELL))
	for end: Vector2i in [a, b]:
		for x in range(-1, 2):
			for z in range(-1, 2):
				g.set_point_solid(end + Vector2i(x, z), false)
	return g.get_point_path(a, b)


static func place_of(a: Vector3, b: Vector3) -> Vector2:
	return Vector2(a.x + b.x, a.z + b.z) * 0.5


## Clicks through what is said, and picks `answer` when asked.
func _talk(answer: int, done: Callable) -> void:
	for i in 900:
		if done.call():
			return
		if story.dialogue.is_open:
			if story.dialogue._waiting_choice:
				story.dialogue._picked.emit(answer)
			else:
				story.dialogue._finish_typing()
				story.dialogue._advanced.emit()
		await _frames(3)


func _claim(v: Node3D) -> void:
	var h = combat.health_of(v)
	# What roams: refused, and no death but by the player's hand moves the story.
	var beast: Node3D = load("res://scripts/mobs/mob.gd").create(&"rimefang_wolf", 10)
	story.get_parent().add_child(beast)
	beast.global_position = v.global_position + Vector3(4, 1, 0)
	combat.deal_damage(beast, v, 50.0, {})
	combat.deal_damage(null, v, 50.0, {})
	_check(h.health >= h.max_health and not beast._valid_target(v), "a wolf beside them neither hunts nor hurts them")
	p.global_position = v.global_position + Vector3(3, 1, 0)
	story._claim_cooldown = 0.0
	beast.target = p
	beast._set_state(3)
	await _talk(0, func() -> bool: return combat.are_dueling(p, v))
	_check(combat.are_dueling(p, v), "the Claim begins")
	h.invulnerable = true
	await _frames(300)
	_check(beast.target != p, "the wolf lets go of you while it runs")
	h.invulnerable = false
	combat.end_duel(combat.duel_of(p), null, null)
	await _frames(30)
	await _talk(1, func() -> bool: return not story._busy)
	_check(MQ.current()["key"] == KEY, "walking away from it settles nothing")
	combat.health_of(v).take_damage(1.0e6, null, {})
	await _frames(120)
	_check(MQ.current()["key"] == KEY and is_instance_valid(story._claimant) and story._claimant != v and not combat.is_dead(story._claimant), "a death that is nobody's doing: the story waits, and they come back")
	v = story._claimant
	combat.deal_damage(p, v, 1.0e6, {})
	await _frames(60)
	_check(MQ.current()["key"] != KEY and String(root.get_node("Journey").flags.get("choices", {}).get("claim", "broken")) == "broken", "killed by your hand before the Claim: broken (%s)" % MQ.current().get("key"))
