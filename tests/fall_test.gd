extends SceneTree
## What falls cost the player: off ledges, down hills, into water, in the saddle.
##   godot --headless --path . --fixed-fps 60 --script res://tests/fall_test.gd [-- --town | --land]
## --town  the real outpost instead: over the cliff wall, then through the ground
## --land  the real land beyond: sprinting and hopping down its steepest hills

var fails := 0
var p: Adventurer
var h: Health
var world: Node3D
var stand: StaticBody3D      # moved about: a ledge, a slope


func _initialize() -> void:
	_run.call_deferred()


func ok(v: bool, what: String) -> void:
	print(("ok    " if v else "FAIL  ") + what)
	if not v:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Controls.apply()
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	SaveGame.loaded = true
	PlayerData.ensure_started()
	if "--town" in args:
		await _town()
	elif "--land" in args:
		await _land()
	else:
		await _small()
	print("fall_test: %d failed" % fails)
	OS.kill(OS.get_process_id())


func _box(size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	world.add_child(b)
	return b


## Puts the player somewhere as the game does, standing, whole.
func _put(at: Vector3) -> void:
	if h.dead:
		h.revive()
	h.health = h.max_health
	p.velocity = Vector3.ZERO
	p.move_intent = Vector3.ZERO
	p.global_position = Vector3(0, 900, 0)
	await _frames(2)
	p.global_position = at + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	await _frames(20)


## Runs +x (hopping if asked) until back on the ground for good. Share of health lost.
func _run_off(seconds: float, hop := false, sprint := true) -> float:
	var worst := 0.0
	for i in int(seconds * 60.0):
		p.move_intent = Vector3.RIGHT if not p.is_dead() else Vector3.ZERO
		p.wants_sprint = sprint
		p.wants_jump = hop and p.is_on_floor()
		var was := h.health
		await physics_frame
		worst = maxf(worst, (was - h.health) / h.max_health)
	p.move_intent = Vector3.ZERO
	return worst


func _ledge(height: float) -> float:
	stand.global_position = Vector3(-10, height - 200.0, 0)
	stand.rotation = Vector3.ZERO
	await _put(Vector3(-2, height, 0))
	return await _run_off(1.0 + sqrt(height / 4.9), false, false)


func _small() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := _box(Vector3(4000, 2, 4000))
	ground.position.y = -1.0
	stand = _box(Vector3(20, 400, 20))
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	h = Combat.health_of(p)
	h.regen_per_second = 0.0

	for c: Array in [[1.5, 0.0, 0.0], [4.0, 0.0, 0.0], [6.0, 0.0, 0.06], [9.0, 0.04, 0.16], [13.0, 0.2, 0.4], [18.0, 0.5, 0.8], [25.0, 1.0, 1.0], [60.0, 1.0, 1.0]]:
		var lost := await _ledge(c[0])
		ok(lost >= c[1] and lost <= c[2] + 0.001, "off a %.0f m ledge: %.0f%%" % [c[0], lost * 100.0])
		ok(h.dead == (c[0] > 22.0), "  %s" % ("dead" if h.dead else "alive"))

	# nearly dead already: only a deadly drop finishes you
	stand.global_position.y = 15.0 - 200.0
	await _put(Vector3(-2, 15, 0))
	h.health = 2.0
	await _run_off(3.0, false, false)
	ok(not h.dead and h.health >= 1.0, "a 15 m drop never takes the last health")

	# hills: a sprint and hop all the way down
	for deg: float in [20.0, 30.0, 40.0, 48.0]:
		stand.rotation = Vector3(0, 0, -deg_to_rad(deg))
		var n := Vector3(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)), 0)
		(stand.get_child(0) as CollisionShape3D).shape.size = Vector3(400, 2, 60)
		stand.global_position = Vector3(0, 400, 0) - n
		var top := Vector3(-cos(deg_to_rad(deg)), sin(deg_to_rad(deg)), 0) * 60.0 + Vector3(0, 400, 0)
		await _put(top + Vector3.UP * 0.4)
		var run := await _run_off(4.0)
		await _put(top + Vector3.UP * 0.4)
		var hop := await _run_off(7.0, true)
		ok(run <= 0.02, "sprinting down %.0f degrees: %.0f%% at worst" % [deg, run * 100.0])
		ok(hop <= 0.22, "hopping down %.0f degrees: %.0f%% a hop at worst" % [deg, hop * 100.0])
	(stand.get_child(0) as CollisionShape3D).shape.size = Vector3(20, 400, 20)

	# a cliff with a steep foot is still a cliff
	var foot := _box(Vector3(60, 2, 60))
	foot.rotation.z = -deg_to_rad(45.0)
	foot.global_position = Vector3(12, 0, 0)
	ok(await _ledge(60.0) >= 1.0, "off a cliff onto a steep foot: dead")
	foot.free()

	# arriving in the air (spawn, gate, a moved player) is free
	stand.global_position.y = -500.0
	h.revive()
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(300, 40, 0)
	await _frames(240)
	ok(h.health == h.max_health, "the first landing after being moved is free")

	# water
	Adventurer.water_level = 6.0
	ok(await _ledge(60.0) == 0.0, "60 m into deep water: nothing")
	Adventurer.water_level = 0.5
	ok(await _ledge(60.0) >= 1.0, "60 m into a puddle: dead")
	Adventurer.water_level = -INF

	# skills: a leap is free, and a blink over the edge is no way down
	stand.global_position = Vector3(-10, 40.0 - 200.0, 0)
	await _put(Vector3(-2, 40, 0))
	p.velocity = Vector3.ZERO
	p.global_position += Vector3(9, 0, 0)
	await _frames(240)
	ok(h.dead, "blinking off a 40 m cliff: dead")
	await _put(Vector3(200, 0, 0))
	var from := p.global_position
	for i in 33:
		p.global_position = from + Vector3(i * 0.36, sin(i / 33.0 * PI) * 3.2, 0)
		await physics_frame
	await _frames(60)
	ok(h.health == h.max_health, "a wingbeat's leap: nothing")

	# the intro
	p.fall.off = true
	ok(await _ledge(60.0) == 0.0, "nothing hurts while the intro runs")
	p.fall.off = false

	# mounts
	for info: Dictionary in MountCatalog.MOUNTS:
		var flies := String(info.get("ability", "")) == "fly"
		if not (flies or info == MountCatalog.MOUNTS[0]):
			continue
		var m := Mount.new()
		m.info = info
		m.player = p
		world.add_child(m)
		stand.global_position = Vector3(-10, -190.0 + 2.0, 0)
		await _put(Vector3(200, 0, 0))
		m.global_position = p.global_position
		await _frames(2)
		m.ride()
		await _frames(5)
		stand.global_position = Vector3(190, 12.0 - 200.0, 0)
		p.global_position = Vector3(198, 12.2, 0)
		await _frames(20)
		var small := await _run_off(3.0, false, false)
		ok(small < 0.05, "%s off 12 m: %.0f%%" % [info.name, small * 100.0])
		if flies:
			p.global_position.y += 14.0
			m.take_off()
			p.velocity.y = -20.0
			for i in 600:
				await physics_frame
				if m.flying:
					p.velocity.y = -20.0
				else:
					break
			ok(not m.flying and h.health > h.max_health * 0.95, "%s lands hard from flight: nothing" % info.name)
		h.health = h.max_health
		stand.global_position = Vector3(190, 60.0 - 200.0, 0)
		p.global_position = Vector3(198, 60.2, 0)
		await _frames(20)
		if not flies:
			ok(await _run_off(5.0, false, false) >= 1.0, "%s off 60 m: dead" % info.name)
		if m.rider:
			m.dismount(false)
		m.queue_free()
		stand.global_position = Vector3(-10, -500, 0)


# ---------------------------------------------------------------------- the outpost

func _wait_for(what: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if what.call():
			return true
		await physics_frame
	return what.call()


func _town() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait_for(func() -> bool: return main.is_built, 120.0)
	p = main.player
	h = Combat.health_of(p)
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	ok(h.health == h.max_health, "arriving costs nothing")
	PlayerData.add_gold(77)
	var gold: int = PlayerData.gold
	# over the Lookout's parapet
	var edge: Vector3 = main.outpost.town.to_global(Vector3(0, 0.6, 38.5))
	p.global_position = edge
	await _frames(30)
	print("standing at ", p.global_position, " on floor ", p.is_on_floor())
	p.global_position += Vector3(0, 1.6, 4.5)
	p.velocity = Vector3(0, 0, 4)
	var died := await _wait_for(func() -> bool: return h.dead, 8.0)
	ok(died, "over the edge of the cliff: dead (at y %.0f)" % p.global_position.y)
	ok(PlayerData.gold == gold, "the pack stays with you")
	ok(await _wait_for(func() -> bool: return not h.dead, 12.0), "the Moonwell brings you back")
	await _frames(120)
	ok(p.global_position.distance_to(MoonwellWake.well_point(main.outpost.town)) < 6.0 and h.health > h.max_health * 0.99, "in the Moonwell, whole")
	await _wait_for(func() -> bool: return p.get_node_or_null("MoonwellWake") == null, 20.0)
	# the ground lets you through: put back, not killed
	p.global_position = main.spawn_point.global_position
	await _frames(40)
	p.global_position.y -= 6.0
	await _wait_for(func() -> bool: return p.global_position.y > -1.0 or h.dead, 10.0)
	await _frames(60)
	ok(not h.dead and h.health > h.max_health * 0.99, "through the ground: put back unhurt")


# ---------------------------------------------------------------------- the land beyond

func _land() -> void:
	var land: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(land)
	current_scene = land
	await _wait_for(func() -> bool: return land.ready_to_play, 240.0)
	p = land.player
	h = Combat.health_of(p)
	h.regen_per_second = 0.0
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	ok(h.health == h.max_health, "arriving costs nothing")
	for m in get_nodes_in_group("mobs"):
		m.process_mode = Node.PROCESS_MODE_DISABLED
	var gen: BeyondWorldGen = land.gen
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var done := {}
	var tally := {}
	var tries := 0
	while tries < 60000 and done.size() < 24:
		tries += 1
		var at := Vector2(rng.randf_range(-1700, 1700), rng.randf_range(-1700, 1500))
		var y := gen.height_at(at.x, at.y)
		var n := gen.normal_at(at.x, at.y)
		var down := Vector2(n.x, n.z).normalized()
		var far := gen.height_at(at.x + down.x * 40.0, at.y + down.y * 40.0)
		var drop := y - far
		var kind := "hill" if drop > 18.0 and drop < 38.0 and n.y > 0.65 else ("cliff" if drop > 55.0 and n.y > 0.8 else "")
		if kind == "" or far < 3.0 or y < 3.0 or int(tally.get(kind, 0)) >= 12:
			continue
		tally[kind] = int(tally.get(kind, 0)) + 1
		done[at] = kind
		h.health = h.max_health
		if h.dead:
			h.revive()
		p.global_position = Vector3(at.x, y + 0.5, at.y)
		p.velocity = Vector3.ZERO
		await land.terrain.refresh_now(p.global_position)
		await _frames(20)
		p.fall._footing = true      # some spots are too steep to stand on: the drop from there counts all the same
		var worst := 0.0
		var sum := 0.0
		var high := 0.0
		for i in 60 * 6:
			var dir := gen.normal_at(p.global_position.x, p.global_position.z)
			p.move_intent = Vector3(down.x, 0, down.y) if kind == "cliff" else Vector3(dir.x, 0, dir.z).normalized()
			p.wants_sprint = true
			p.wants_jump = p.is_on_floor()
			high = maxf(high, p.global_position.y - gen.height_at(p.global_position.x, p.global_position.z))
			var was := h.health
			await physics_frame
			worst = maxf(worst, (was - h.health) / h.max_health)
			sum += maxf((was - h.health) / h.max_health, 0.0)
			if h.dead:
				break
		p.move_intent = Vector3.ZERO
		print("%-5s %3.0f m down in 40: worst hop %3.0f%%, six seconds %3.0f%%, highest %4.1f m%s" % [kind, drop, worst * 100.0, sum * 100.0, high,
				"  DEAD" if h.dead else ("  in water" if p.swimming else ("" if p.is_on_floor() else "  still in the air, %.0f m/s" % p.velocity.y))])
		if high < 13.0:      # some hills hide a ledge: that one is a real drop
			ok(not h.dead or kind == "cliff", "  close to the ground all the way: alive")
		if kind == "hill" and high < 13.0:
			ok(worst < 0.3, "  a hill is only a hill")
		if h.dead:
			p.get_node("PlayerCombatInput")._dead_t = -1.0      # stay here
			h.revive()
