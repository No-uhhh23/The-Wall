extends SceneTree
## Headless: warbands march the trails, appear and vanish with distance, march
## in column, wake together, and pay when broken.
##   bash tests/qa_run.sh squads_test

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("  ok   " if cond else "FAIL ", what)
	if not cond:
		bad += 1


func _run() -> void:
	seed(5)
	var scene: Node3D = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	var sp: MobSpawner = scene.get_node("Mobs")
	var sq = sp.squads
	ok(sq != null and sq.squads.size() >= 12, "squads gathered")
	for r in sq.BANDS:
		for b in sq.BANDS[r]:
			for id in [b[1]] + b[2]:
				ok(MobCatalog.has(StringName(id)), "%s exists" % id) if not MobCatalog.has(StringName(id)) else null
	# an hour on the road as bare numbers
	var far := 0.0
	for q in sq.squads:
		var from: Vector2 = sq.squad_xz(q)
		for i in 1200:
			sq._advance(q, 0.5)
			var e: Dictionary = sq.trails.edges[q.edge]
			if float(q.s) < e.open.x - 0.1 or float(q.s) > e.open.y + 0.1:
				ok(false, "%s left its open stretch" % q.name)
				break
		far = maxf(far, from.distance_to(sq.squad_xz(q)))
	ok(far > 150.0, "they get somewhere (%d m)" % far)
	# walk up to one
	var p: Node3D = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	p.set_physics_process(false)
	p.remove_from_group("players")
	p.add_to_group("players")
	p.set("in_safe_zone", true)     # watch them without a fight first
	var q: Dictionary = sq.squads[0]
	q.rest = 0.0
	var at: Vector2 = sq.squad_xz(q) + Vector2(90, 0)
	p.global_position = Vector3(at.x, maxf(sp.gen.height_at(at.x, at.y), 0.0) + 1.0, at.y)
	for i in 90:
		await physics_frame
	while not sp.all_in():   # they arrive one each frame
		await process_frame
	ok(q.mobs.size() == q.ids.size() and q.mobs.size() >= 3, "%s is here: %d strong" % [q.name, q.mobs.size()])
	var start: Vector3 = q.mobs[0].global_position
	q.rest = 0.0
	for i in 900:
		await physics_frame
		if i % 60 == 0:
			p.set("in_safe_zone", true)
			q.rest = 0.0
	var lead: Vector3 = q.mobs[0].global_position
	ok(lead.distance_to(start) > 8.0, "the leader marched %.0f m in 15 s" % lead.distance_to(start))
	var spread := 0.0
	for m in q.mobs:
		spread = maxf(spread, m.global_position.distance_to(lead))
	ok(spread < 26.0, "the column holds together (%.0f m)" % spread)
	ok(sq.live_squads() <= sq.MAX_LIVE, "no more than %d out at once" % sq.MAX_LIVE)
	# leave: put away; come back: same strength
	var n: int = q.ids.size()
	p.global_position += Vector3(0, 900, 0)
	at = sq.squad_xz(q) + Vector2(1200, 0) * (1.0 if sq.squad_xz(q).x < 0.0 else -1.0)
	p.global_position = Vector3(at.x, 600, at.y)
	for i in 60:
		await physics_frame
	ok(q.mobs.is_empty() and q.ids.size() == n, "put away when far")
	# and broken
	at = sq.squad_xz(q) + Vector2(80, 0)
	p.global_position = Vector3(at.x, maxf(sp.gen.height_at(at.x, at.y), 0.0) + 1.0, at.y)
	for i in 60:
		await physics_frame
	while not sp.all_in():
		await process_frame
	var gold := PlayerData.gold
	var fired := [0]
	sq.broken.connect(func(_q: Dictionary) -> void: fired[0] += 1)
	for m in q.mobs.duplicate():
		m._ward = 0.0
		m.take_damage(1.0e7, p, {})
		m.take_damage(1.0e7, p, {}) if not m.is_dead() else null
	await physics_frame
	ok(fired[0] == 1 and PlayerData.gold > gold, "broken, %d gold" % (PlayerData.gold - gold))
	ok(float(q.gone_until) > 0.0, "and gone for a while")
	print("squads_test: %d failed" % bad)
	quit(1 if bad else 0)
