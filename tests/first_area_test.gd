extends SceneTree
## Can a brand-new character survive the first area?
##   godot --headless --fixed-fps 60 --path . --script res://tests/first_area_test.gd [-- --fights] [-- --land]
## --fights  a level 1 stand-in with the starter kit against every START_MOBS
##           kind, alone and in twos (win rate, health left, blows to die)
## --land    the real first area: what the spawner puts there for level 1,
##           and that killing it levels you up on the spot
## --play    the player's own body, driven by a fighting brain from a standing
##           start at the first gate: hunt, rest, level up, no help
## --of=a,b    with --fights: against three of each of these instead
## No option runs all three.

const ADV := "res://scenes/characters/adventurer.tscn"
const TRIES := 6
const LAND_SECONDS := 20.0
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(v: bool, what: String) -> void:
	print(("ok    " if v else "FAIL  ") + what)
	if not v:
		fails += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var all := not ("--fights" in args or "--land" in args or "--play" in args)
	PlayerData.ensure_started()
	PlayerData._start_fresh(0)
	if all or "--fights" in args:
		await _fights()
	if all or "--land" in args:
		await _land()
	if all or "--play" in args:
		await _play()
	print("first_area_test: %d failed" % fails)
	OS.kill(OS.get_process_id())   # a normal quit hangs in the cloud


# ---------------------------------------------------------------------- fights

func _fights() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	var weapon: StringName = PlayerData.equipment.get("main_hand", &"skinning_knife")
	print("starter weapon: %s" % weapon)
	var ids: Array = EconomyBalance.START_MOBS.keys() if EconomyBalance.START_MOBS is Dictionary else EconomyBalance.START_MOBS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--of="):      # others than the first area's, by name
			ids = Array(a.substr(5).split(","))
	for id: StringName in ids:
		for n: int in [1, EconomyBalance.START_PACK_MAX] if ids == EconomyBalance.START_MOBS.keys() else [3]:
			var wins := 0
			var left := 0.0
			var time := 0.0
			for i in TRIES:
				var r := await _fight(world, id, n, weapon)
				wins += 1 if r.won else 0
				left += r.left
				time += r.t
			print("%-12s x%d  wins %d/%d  health left %3.0f%%  %4.1f s" % [id, n, wins, TRIES, 100.0 * left / TRIES, time / TRIES])
			ok(wins >= (TRIES - 1 if n == 1 else ceili(TRIES * 0.5)), "a new character can beat %d %s" % [n, id])


func _fight(world: Node3D, id: StringName, n: int, weapon: StringName) -> Dictionary:
	var a: Adventurer = load(ADV).instantiate()
	a.class_id = "shadow"
	a.sex = "male"
	world.add_child(a)
	a.global_position = Vector3(0, 0.1, 0)
	var npc := a.get_node_or_null("NpcBrain")
	if npc:
		npc.set_physics_process(false)
		npc.set_process(false)
	Combat.combatant_of(a).equip(ItemCatalog.weapon_data(weapon))
	var brain := a.get_node("NpcCombatBrain") as NpcCombatBrain
	brain.style = "brawler"
	brain.courage = 1.0
	brain.honor = 1.0
	var mobs: Array = []
	for i in n:
		var m := Mob.create(id, 1)
		var hover: float = float(m_def(id).get("hover", 0.0))
		m.position = Vector3(i * 2.5, 0.4 + hover, -10)
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		m.home = m.position
		world.add_child(m)
		mobs.append(m)
	await physics_frame
	for m in mobs:
		m.target = a
		m._set_state(Mob.State.CHASE)
	var t := 0.0
	while t < 90.0 and not Combat.is_dead(a):
		var alive := mobs.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())
		if alive.is_empty():
			break
		if brain.mode != NpcCombatBrain.Mode.FIGHT or not alive.has(brain.target):
			brain._fight(alive[0])
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var h := Combat.health_of(a)
	var out := {"won": not h.dead and t < 90.0, "left": h.ratio(), "t": t}
	for c in world.get_children():
		if not c is StaticBody3D:
			c.queue_free()
	await process_frame
	await process_frame
	return out


func m_def(id: StringName) -> Dictionary:
	return MobCatalog.MOBS[id]


# ------------------------------------------------------------------------ land

func _land() -> void:
	var scene := await _arrive()
	ok(PlayerData.level == 1, "starts at level 1")
	scene.player.set_physics_process(false)
	Combat.health_of(scene.player).invulnerable = true
	var spawner := scene.get_node("Mobs") as MobSpawner
	var t := 0.0
	while t < LAND_SECONDS:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var here := Vector2(scene.player.global_position.x, scene.player.global_position.z)
	ok(EconomyBalance.start_distance(here) < EconomyBalance.START_RADIUS * 0.5, "the first gate comes out well inside the first area (%.0f m off)" % EconomyBalance.start_distance(here))
	var near: Array = []
	for m: Mob in spawner.all_mobs():
		if m.is_boss:
			continue
		var xz := Vector2(m.home.x, m.home.z)
		var d := EconomyBalance.start_distance(xz)
		print("  %-22s level %d  %-10s %4.0f m from the gate, %4.0f hp" % [m.mob_id, m.level, m.elite, d, m.max_health])
		if d < EconomyBalance.START_RADIUS:
			near.append(m)
			ok(EconomyBalance.START_MOBS.has(m.mob_id) and m.level <= 2 and m.elite == "", "%s is a fair first foe" % m.mob_id)
	ok(near.size() >= 6, "enough to fight near the first gate (%d)" % near.size())
	var kills := 0
	for m: Mob in near:
		if PlayerData.level > 1:
			break
		Combat.deal_damage(scene.player, m, 9999.0, {"type": "slash", "true_damage": true})
		kills += 1
		await physics_frame
	ok(PlayerData.level >= 2, "level 2 after %d kills, still beyond the Wall" % kills)


func _arrive() -> Node3D:
	if current_scene:
		current_scene.free()
	PlayerData._start_fresh(0)
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	var scene: Node3D = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	return scene


# ------------------------------------------------------------------------ play

const PLAY_SECONDS := 900.0
const PLAY_LEVEL := 2
const REST_BELOW := 0.6      # sits out until this healthy, like a careful player

## Nothing is staged: whatever the land sends is what it fights. The brain has
## no eyes for danger, so a real player should do at least this well.
func _play() -> void:
	var scene := await _arrive()
	_map(scene.gen)
	var body: Adventurer = scene.player
	for n in ["PlayerController", "PlayerCombatInput"]:
		var c := body.get_node_or_null(n)
		if c:
			c.set_process(false)
			c.set_physics_process(false)
	for area: Area3D in scene.spawns_root.find_children("*", "Area3D", true, false):
		area.monitoring = false      # or a gate takes it home
	var brain := NpcCombatBrain.new()
	brain.name = "NpcCombatBrain"
	brain.style = "brawler"
	body.add_child(brain)
	brain.courage = 1.0
	brain.honor = 1.0
	var h := Combat.health_of(body)
	var spawner := scene.get_node("Mobs") as MobSpawner
	var deaths := 0
	var kills := [0]
	var worst := [0.0]
	Combat.events.killed.connect(func(_v: Node, k: Node) -> void: kills[0] += 1 if k == body else 0)
	Combat.events.hit_landed.connect(func(a: Node, v: Node, amount: float, _i: Dictionary) -> void:
		if v == body and amount > worst[0]:
			worst[0] = amount
			print("  hardest blow so far: %.0f of %.0f health, from %s" % [amount, h.max_health, Combat.display_name_of(a)]))
	var t := 0.0
	var start := body.global_position
	var chase: Mob = null       # walking to this one ...
	var chase_t := 0.0          # ... for this long; out of reach after 40 s
	var skip := {}
	while t < PLAY_SECONDS and PlayerData.level < PLAY_LEVEL and deaths == 0:
		await physics_frame
		if not is_instance_valid(body) or not body.is_inside_tree():
			ok(false, "still beyond the Wall")
			return
		t += 1.0 / Engine.physics_ticks_per_second
		if h.dead:
			deaths += 1
			break
		var foe: Mob = null
		var best := 400.0
		for m: Mob in spawner.all_mobs():
			if m.is_dead() or m.is_boss or skip.has(m) or EconomyBalance.start_distance(Vector2(m.home.x, m.home.z)) > EconomyBalance.START_RADIUS:
				continue
			var d := m.global_position.distance_to(body.global_position)
			if m.target == body:
				d -= 100.0      # deal with what is already on you
			if d < best:
				best = d
				foe = m
		if foe != chase:
			chase = foe
			chase_t = 0.0
		if foe == null:
			body.move_intent = Vector3.ZERO
			continue
		var gap := foe.global_position.distance_to(body.global_position)
		if foe.target != body and h.ratio() < REST_BELOW:
			body.move_intent = Vector3.ZERO
		elif gap < 20.0:
			if brain.mode != NpcCombatBrain.Mode.FIGHT or brain.target != foe:
				brain._fight(foe)
		else:
			brain._calm()
			chase_t += 1.0 / Engine.physics_ticks_per_second
			if chase_t > 40.0:
				skip[foe] = true
			_walk(body, foe.global_position)
	print("  played %.0f s: %d kills, level %d, %d deaths, health %.0f%%, %.0f m from the gate" % [t, kills[0], PlayerData.level, deaths, 100.0 * h.ratio(), start.distance_to(body.global_position)])
	ok(deaths == 0, "a new character lives through its first hunt")
	ok(PlayerData.level >= PLAY_LEVEL, "and comes out of it at level %d" % PLAY_LEVEL)
	if h.dead:
		return
	# Out of the first area on foot, along the trail to the nearest gate.
	var goal: Vector3 = scene.spawns_root.get_node(String(NEXT_GATE)).global_position
	body.global_position = start
	body.velocity = Vector3.ZERO
	var way := _trail(scene.trails, start)
	t = 0.0
	while t < WALK_SECONDS and not h.dead and _flat(body.global_position, goal) > ARRIVED:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var foe: Mob = null
		for m: Mob in spawner.all_mobs():
			if not m.is_dead() and m.target == body and m.global_position.distance_to(body.global_position) < 20.0:
				foe = m
		if foe:
			if brain.mode != NpcCombatBrain.Mode.FIGHT or brain.target != foe:
				brain._fight(foe)
		elif h.ratio() < REST_BELOW:
			brain._calm()
			body.move_intent = Vector3.ZERO
		else:
			brain._calm()
			_walk(body, goal, way)
	print("  walked %.0f s: %d kills in all, level %d, health %.0f%%, %.0f m from %s" % [t, kills[0], PlayerData.level, 100.0 * h.ratio(), _flat(body.global_position, goal), NEXT_GATE])
	ok(not h.dead and _flat(body.global_position, goal) <= ARRIVED, "walks out of the first area to %s" % NEXT_GATE)


# --- finding a way on foot: A* over the ground heights

const NEXT_GATE := &"stonehorn_rise"
const WALK_SECONDS := 900.0
const ARRIVED := 150.0       # outside the wardens' reach
const STEP := 6.0
const STEEP := 1.1           # rise over run a walker manages
var _grid: AStarGrid2D
var _path := PackedVector2Array()
var _path_to := Vector3.INF
var _best := INF
var _still := 0


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _map(gen: BeyondWorldGen) -> void:
	var c: Vector2 = BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz
	var n: Vector2 = BeyondTravel.SPAWNS[NEXT_GATE].xz
	var area := Rect2(c, Vector2.ZERO).expand(n).grow(450.0)
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i(area.position / STEP), Vector2i(area.size / STEP))
	_grid.cell_size = Vector2(STEP, STEP)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in range(_grid.region.position.x, _grid.region.end.x):
		for y in range(_grid.region.position.y, _grid.region.end.y):
			var at := Vector2(x, y) * STEP
			var hgt := gen.height_at(at.x, at.y)
			var rise := maxf(absf(gen.height_at(at.x + STEP, at.y) - hgt), absf(gen.height_at(at.x, at.y + STEP) - hgt)) / STEP
			if rise > STEEP or hgt < BeyondWorldGen.SEA_LEVEL - 0.5:
				_grid.set_point_solid(Vector2i(x, y))
			else:
				_grid.set_point_weight_scale(Vector2i(x, y), 1.0 + rise * 4.0)


func _walk(body: Adventurer, to: Vector3, way := PackedVector2Array()) -> void:
	var here := Vector2(body.global_position.x, body.global_position.z)
	if not way.is_empty():
		if _path_to != to:
			_path_to = to
			_path = way
			_best = INF
			_still = 0
	elif _path_to.distance_to(to) > 8.0 or _path.is_empty() or _still > 60 * 15:
		_path_to = to
		_best = INF
		_still = 0
		_path = _grid.get_point_path(_cell(here), _cell(Vector2(to.x, to.z)), true)
	while _path.size() > 1 and here.distance_to(_path[0]) < 5.0:
		_path = _path.slice(1)
		_best = INF
		_still = 0
	if _path.is_empty():
		body.move_intent = Vector3.ZERO
		return
	var d := here.distance_to(_path[0])
	if d < _best - 0.2:
		_best = d
		_still = 0
	_still += 1
	var dir := (_path[0] - here).normalized()
	if _still > 60 and _still % 100 < 60:     # something in the way: round it
		dir = dir.rotated(1.2 if (_still / 100) % 2 == 0 else -1.2)
	body.move_intent = Vector3(dir.x, 0, dir.y)
	body.wants_sprint = false
	body.wants_jump = body.is_on_wall() and body.is_on_floor()


## The marked trail from the first gate to the next one (beyond_trails.gd).
func _trail(trails: Node3D, from: Vector3) -> PackedVector2Array:
	var net := AStar2D.new()
	var a := -1
	var z := -1
	for i in trails.nodes.size():
		net.add_point(i, trails.nodes[i].xz)
		if trails.nodes[i].name == GateLocks.title(GateLocks.FIRST_GATE):
			a = i
		elif trails.nodes[i].name == GateLocks.title(NEXT_GATE):
			z = i
	for e: Dictionary in trails.edges:
		net.connect_points(e.a, e.b)
	var out := PackedVector2Array([Vector2(from.x, from.z)])
	var stops := net.get_id_path(a, z)
	for i in stops.size() - 1:
		for e: Dictionary in trails.edges:
			if (e.a == stops[i] and e.b == stops[i + 1]) or (e.b == stops[i] and e.a == stops[i + 1]):
				var pts: PackedVector2Array = (e.pts as PackedVector2Array).duplicate()
				if e.b == stops[i]:
					pts.reverse()
				out.append_array(pts)
				break
	return out


## The open cell nearest to a spot.
func _cell(at: Vector2) -> Vector2i:
	var c := Vector2i((at / STEP).round())
	for ring in 12:
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				var k := c + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == ring and _grid.is_in_boundsv(k) and not _grid.is_point_solid(k):
					return k
	return c.clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
