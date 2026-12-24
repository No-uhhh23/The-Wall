extends SceneTree
## Who lives in the land round the two old squares, and what they do there:
##   godot --headless --path . --script res://tests/rim_life_test.gd
## Counts the tables of every named land and lake, then stands in the real land:
## families keep together, shy ones run and dive, birds sit and go up, hunters
## lie hidden and break cover, rays follow the brink, Windhallow has its own dead.

var fails: Array[String] = []
var scene: Node3D
var sp: MobSpawner
var gen: BeyondWorldGen
var _seed := 11


func _initialize() -> void:
	Engine.max_fps = 0
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails.append(what)


func _run() -> void:
	BeyondTravel.pending_spawn = &"frostpeak_ledge"
	scene = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	print("land ready after ", Time.get_ticks_msec(), " ms")
	sp = scene.get_node("Mobs")
	gen = scene.gen
	scene.player.set_physics_process(false)
	for h in scene.player.find_children("*", "", true, false):
		if "invulnerable" in h:
			h.invulnerable = true
	sp.set_physics_process(false)
	var only := ""      # --only=camp runs one part
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	for part: String in ["tables", "herd", "water", "lamps", "shy", "birds", "hidden", "rays", "castle", "camp", "homes"]:
		if only == "" or part in only.split(","):
			await call("_" + part)
	print("RIM LIFE TEST: ", "PASS" if fails.is_empty() else "FAIL %s" % [fails])
	OS.kill(OS.get_process_id())


func _tables() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for l: Array in BeyondRim.LANDS + BeyondRim.LAKES.map(func(a: Array) -> Array: return [a[0], a[1], 500.0]):
		var found := {}
		var own := 0.0
		var all := 0.0
		for i in 300:
			var p: Vector2 = l[1] + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(l[2])
			if BeyondWorldGen.inside(p.x, p.y) or not gen.on_land(p.x, p.y, 120.0) or not sp._spot_ok(p) or not l[0] in RimLife.names_at(gen, p):
				continue
			var w := RimLife.weights(gen, p, float(i % 2))
			for id: StringName in w:
				found[id] = float(found.get(id, 0.0)) + float(w[id])
				all += float(w[id])
				if MobCatalog.MOBS[id].has("lands"):
					own += float(w[id])
		var names := found.keys()
		names.sort_custom(func(a: StringName, b: StringName) -> bool: return found[a] > found[b])
		print("      %-20s %s" % [l[0], ", ".join(names.map(func(n: StringName) -> String: return "%s %d%%" % [n, 100.0 * found[n] / all]))])
		_check(all > 0.0 and own / maxf(all, 0.01) > 0.5, "%s: most of what lives there is its own (%.0f%%)" % [l[0], 100.0 * own / maxf(all, 0.01)])


## Puts a pack of these near `at` as the spawner would, with the player `far` m away.
func _pack(id: StringName, at: Vector2, n: int, far: float, flat := true) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	if flat:
		at = gen.find_flat(at, 160.0, 2.0)
	_stand(at + Vector2(far, 0))
	var out: Array = []
	for i in n:
		var p := at + Vector2.from_angle(TAU * i / n) * (3.0 + n)
		var m := Mob.create(id, 20)
		m.ground_height = gen.height_at
		m.position = Vector3(p.x, gen.height_at(p.x, p.y) + 0.3 + (float(m.mob_id != &"") * float(MobCatalog.MOBS[id].get("hover", 0.0))), p.y)
		m.home = Vector3(at.x, gen.height_at(at.x, at.y), at.y)
		out.append(m)
	RimLife.settle(gen, out, at, rng)
	for m: Mob in out:
		sp.let_in(m)
	while not sp.all_in():
		await process_frame
	await _wait(0.5)
	return out


func _stand(p: Vector2) -> void:
	scene.player.global_position = Vector3(p.x, gen.height_at(p.x, p.y) + 0.2, p.y)


func _wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await physics_frame


func _clear(pack: Array) -> void:
	for m in pack:
		if is_instance_valid(m):
			m.queue_free()
	await _wait(0.1)


func _herd() -> void:
	WorldTime.set_time(5, 12.0)
	var pack: Array = await _pack(&"hoarback_mammoth", Vector2(-3250, -330), 4, 60.0)
	for tries in 6:      # not every herd has one
		if pack.any(func(m: Mob) -> bool: return m.get_node("Habits").young):
			break
		await _clear(pack)
		_seed += 1
		pack = await _pack(&"hoarback_mammoth", Vector2(-3250, -330), 4, 60.0)
	var calves := pack.filter(func(m: Mob) -> bool: return m.get_node("Habits").young)
	_check(calves.size() > 0 and float(calves[0].def.size) < 0.65 * float(pack[0].def.size), "mammoths have a calf (%d)" % calves.size())
	pack[0].get_node("Habits")._pasture_t = 0.0
	var from: Vector3 = pack[0].global_position
	await _wait(22.0)
	var wide := 0.0
	for m: Mob in pack:
		wide = maxf(wide, Mob._flat(m.global_position - pack[0].global_position).length())
	print("      the herd went %.0f m and is %.0f m wide" % [Mob._flat(pack[0].global_position - from).length(), wide])
	_check(wide < 32.0, "the herd keeps together")
	_stand(Vector2(calves[0].global_position.x + 24.0, calves[0].global_position.z))
	calves[0].take_damage(4.0, scene.player)
	await _wait(1.6)
	_check(pack.filter(func(m: Mob) -> bool: return m.target == scene.player).size() >= 2, "hurt the calf and the big ones come")
	_check(calves[0].get_node("Habits").mode == MobHabits.Mode.FLEE or calves[0].get_node("Habits").mode == MobHabits.Mode.LOOK, "the calf runs behind them")
	await _clear(pack)


func _water() -> void:
	WorldTime.set_time(5, 7.0)
	var pack: Array = await _pack(&"hush_elk", Vector2(-3392, -1345), 4, 90.0, false)
	pack[0].get_node("Habits")._pasture_t = 0.0
	for i in 60:
		await _wait(1.0)
		if pack[1].get_node("Habits").mode == MobHabits.Mode.DRINKS:
			break
	await _wait(22.0)
	var drink := pack.slice(1).filter(func(m: Mob) -> bool: return m.get_node("Habits").mode == MobHabits.Mode.DRINKS and m.global_position.y < 0.9)
	print("      elk at heights ", pack.map(func(m: Mob) -> float: return snappedf(m.global_position.y, 0.1)), " muzzles over ", pack.map(func(m: Mob) -> float: return snappedf(gen.height_at(m.rig.mouth.global_position.x, m.rig.mouth.global_position.z), 0.1)))
	_check(drink.size() >= 2, "%d elk of 4 stand at the water and drink" % drink.size())
	_stand(Vector2(drink[0].global_position.x, drink[0].global_position.z) + Vector2(6.0, 0.0))
	await _wait(1.5)
	_check(pack.all(func(m: Mob) -> bool: return m.get_node("Habits").mode != MobHabits.Mode.DRINKS), "you come, and nobody drinks any more")
	await _clear(pack)
	WorldTime.set_time(5, 12.0)


func _lamps() -> void:
	var pack: Array = await _pack(&"false_lamp", Vector2(-2900, -4080), 4, 120.0, false)
	var least := 9999.0
	for a: Mob in pack:
		for b: Mob in pack:
			if a != b:
				least = minf(least, Mob._flat(a.global_position - b.global_position).length())
	_check(least > 14.0, "false lamps stand far apart (%.0f m)" % least)
	await _wait(3.0)
	var still := func() -> bool: return pack.all(func(m: Mob) -> bool: return Mob._flat(m.velocity).length() < 0.3)
	for i in 6:      # one that came down away from its place walks there first
		if still.call():
			break
		await _wait(1.0)
	print("      lamps, mode, speed, off their place: ", pack.map(func(m: Mob) -> Array: return [m.get_node("Habits").mode, snappedf(m.velocity.length(), 0.01), snappedf(Mob._flat(m.global_position - m.get_node("Habits").origin).length(), 0.1)]))
	_check(still.call(), "and still")
	var at: Vector3 = pack[0].global_position
	_stand(Vector2(at.x + 26.0, at.z))
	await _wait(3.0)
	var closer: float = at.distance_to(scene.player.global_position) - pack[0].global_position.distance_to(scene.player.global_position)
	_check(closer > 1.0, "come near and the light comes to you (%.1f m)" % closer)
	_stand(Vector2(pack[0].global_position.x + 12.0, pack[0].global_position.z))
	await _wait(2.0)
	_check(pack[0].target == scene.player, "and at 12 m it is no lamp")
	await _clear(pack)


func _shy() -> void:
	var pack: Array = await _pack(&"veilneck", Vector2(2900, -4450), 4, 40.0)
	_check(pack.all(func(m: Mob) -> bool: return m.state in [Mob.State.IDLE, Mob.State.WANDER]), "veilnecks graze in peace at 40 m")
	var at: Vector3 = pack[0].global_position
	_stand(Vector2(at.x + 9.0, at.z))
	await _wait(4.0)
	var gone: float = pack[0].global_position.distance_to(scene.player.global_position)
	_check(gone > 20.0, "they run from you (%.0f m after 4 s)" % gone)
	await _clear(pack)
	var shore := RimLife.shore_near(gen, Vector3(2700, 0, -3000), 500.0)
	_check(shore != Vector3.INF, "Moon Lake has a shore")
	pack = await _pack(&"moon_otter", Vector2(shore.x, shore.z), 4, 40.0, false)
	await _wait(1.0)
	var afloat := pack.filter(func(m: Mob) -> bool: return m.get_node("Habits").mode == MobHabits.Mode.FLOATS)
	_check(afloat.size() > 0 and afloat.all(func(m: Mob) -> bool: return absf(m.global_position.y) < 0.3 and m.rig.afloat > 0.9), "%d otters lie on their backs in the lake" % afloat.size())
	at = pack[0].global_position
	_stand(Vector2(at.x, at.z) + (Vector2(at.x, at.z) - Vector2(3000, -3000)).normalized() * 5.0)
	await _wait(6.0)
	var modes := pack.map(func(m: Mob) -> int: return m.get_node("Habits").mode)
	print("      otters: ", modes, " at ", pack.map(func(m: Mob) -> String: return "%.0f m" % m.global_position.distance_to(scene.player.global_position)))
	_check(modes.has(int(MobHabits.Mode.DIVED)), "an otter dives when it reaches the water")
	await _clear(pack)


func _birds() -> void:
	var pack: Array = await _pack(&"storm_skua", Vector2(-2900, -4080), 4, 60.0)
	await _wait(5.0)
	_check(pack.all(func(m: Mob) -> bool: return m.get_node("Habits")._down() < 1.0 and m.rig.perched > 0.9), "skuas sit (feet %s m up, wings %s)" % [pack.map(func(m: Mob) -> String: return "%.1f" % m.get_node("Habits")._down()), pack.map(func(m: Mob) -> String: return "%.1f" % m.rig.perched)])
	var at: Vector3 = pack[1].global_position
	_stand(Vector2(at.x + 15.0, at.z))
	await _wait(1.8)
	_check(pack.all(func(m: Mob) -> bool: return m.get_node("Habits")._down() > 1.0), "they go up together")
	await _clear(pack)


func _hidden() -> void:
	for row: Array in [[&"drift_lynx", Vector2(-3250, -330)], [&"veil_cobra", Vector2(2900, -4450)], [&"lakemaw", Vector2(-3000, -1300)]]:
		var pack: Array = await _pack(row[0], row[1], 1, 45.0)
		var m: Mob = pack[0]
		_check(m.rig._sink > 0.2 and m.brain != null, "%s lies hidden at %.1f m of height" % [row[0], m.global_position.y])
		_stand(Vector2(m.global_position.x + 20.0, m.global_position.z))
		await _wait(1.0)
		_check(m.brain != null, "%s waits while you are 20 m off" % row[0])
		_stand(Vector2(m.global_position.x + 5.0, m.global_position.z))
		await _wait(1.4)
		_check(m.brain == null and m.rig._sink == 0.0 and m.target == scene.player, "%s breaks cover" % row[0])
		await _clear(pack)


func _rays() -> void:
	var p := Vector3(4418, 0, -1100)
	p.y = gen.height_at(p.x, p.z)
	var rays: Array = []
	while gen.rim.inside_by(p.x, p.z) < 90.0:      # stand on the land, not over the edge
		p.x -= 10.0
	_stand(Vector2(p.x, p.z))
	p = scene.player.global_position
	RimLife.flights(sp, p, rays)
	while not sp.all_in():
		await process_frame
	_check(rays.size() == 3, "three rays near the brink")
	if rays.is_empty():
		return
	var worst := 0.0
	var from: Vector3 = rays[0].global_position
	for i in 8:
		await _wait(4.0)
		for m: Mob in rays:
			worst = maxf(worst, absf(gen.rim.inside_by(m.global_position.x, m.global_position.z) + 58.0))
	print("      the first went %.0f m, at %.0f m of height (brink %.0f), at most %.0f m off its line" % [rays[0].global_position.distance_to(from), rays[0].global_position.y, p.y, worst])
	_check(rays[0].global_position.distance_to(from) > 60.0 and worst < 95.0, "they follow the brink")
	await _clear(rays)


func _castle() -> void:
	var g: Dictionary = {}
	for s: Dictionary in sp.garrison_sites():
		if s.name == "Windhallow":
			g = s
	_check(not g.is_empty(), "Windhallow has a garrison")
	if g.is_empty():
		return
	_stand(Vector2(g.pos.x + 120.0, g.pos.z))
	sp._fill_garrison(g)
	while not sp.all_in():
		await process_frame
	await _wait(0.5)
	var ids := {}
	var out := 0
	for m: Mob in g.mobs:
		ids[m.mob_id] = int(ids.get(m.mob_id, 0)) + 1
		if (-m.global_basis.z).dot(Mob._flat(m.global_position - g.pos).normalized()) > 0.6:
			out += 1
	print("      ", ids)
	_check(ids.keys().all(func(i: StringName) -> bool: return String(i).begins_with("gale_")), "Windhallow keeps its own dead")
	_check(out > g.mobs.size() * 0.8, "%d of %d look out over the wall" % [out, g.mobs.size()])
	_check(sp.lair_positions().has(&"ysolde_gale"), "the last reeve waits in her court")
	await _clear(g.mobs)
	g.mobs = []


func _camp() -> void:
	var in_new := sp.poi_sites().filter(func(g: Dictionary) -> bool: return not BeyondWorldGen.inside(g.pos.x, g.pos.z))
	print("      small places in the round land: ", in_new.map(func(g: Dictionary) -> String: return "%s (%s)" % [g.name, g.kind]))
	var c := gen.find_flat(Vector2(2900, -4450), 120.0, 2.0)
	var g := {"name": "Test Camp", "kind": "camp", "pos": Vector3(c.x, gen.height_at(c.x, c.y), c.y), "radius": 18.0, "mobs": [], "until": -1.0}
	_stand(c + Vector2(32, 0))
	sp._fill_poi(g)
	while not sp.all_in():
		await process_frame
	await _wait(2.0)
	print("      raiders: ", g.mobs.map(func(m: Mob) -> Array: return [m.state, m.at_ease, m.rig.ease, m.rig.ease_goal, m.brain != null]))
	_check(g.mobs.size() > 1 and g.mobs[0].rig.ease > 0.5, "raiders crouch at the fire (%s)" % [g.mobs.map(func(m: Mob) -> StringName: return m.mob_id)])
	await _clear(g.mobs)


## Every home stands on open ground, holds something, and its own creatures go there.
func _homes() -> void:
	var regions: Script = load("res://scripts/beyond/rim/rim_regions.gd")
	var rocks: Array = regions.taken()
	for h: Array in RimHomes.AT:
		var xz := Vector2(h[1], h[2])
		var y: float = gen.height_at(xz.x, xz.y)
		var label := "%s at %d, %d" % h.slice(0, 3)
		_check(gen.on_land(xz.x, xz.y, 25.0) and y > 0.3, label + ": dry land (%.1f)" % y)
		_check(not rocks.any(func(r: Array) -> bool: return xz.distance_to(r[0]) < float(r[1]) + 3.0), label + ": clear of the great rocks")
		_check(sp._spot_ok(xz) or h[0] in ["false_beacon", "tide_heap", "mud_slide", "otter_holt", "skua_ledge", "crawler_cone"], label + ": its creatures can come")
	for kind: String in RimHomes.KINDS:
		var h: Array = RimHomes.AT.filter(func(a: Array) -> bool: return a[0] == kind)[0]
		var at := Vector2(h[1], h[2])
		var pack: Array = await _pack(RimHomes.KINDS[kind].mob, at + Vector2(70, 40), 3, 30.0, false)
		for m: Mob in pack:
			m.ai_enabled = false           # or they are the end of the visitor
		_stand(at + Vector2(14, 9))
		var homes: Node = scene.find_child("Homes", true, false)
		for i in 40:
			await _wait(0.5)
			if homes.get_children().any(func(n: Node3D) -> bool: return Vector2(n.position.x, n.position.z).distance_to(at) < 1.0 and n.has_meta("finds_made")):
				break
		var there: Array = homes.get_children().filter(func(n: Node3D) -> bool: return n.name.begins_with(kind.to_pascal_case()) and Vector2(n.position.x, n.position.z).distance_to(at) < 1.0)
		_check(there.size() == 1, kind + " stands there")
		var near := pack.filter(func(m: Mob) -> bool: return is_instance_valid(m) and Vector2(m.home.x, m.home.z).distance_to(at) < 45.0).size()
		_check(near >= 2 or kind in ["owl_roost", "skua_ledge"], "%s: its creatures live there (%d)" % [kind, near])
		if there.size() == 1:
			var finds: int = there[0].get_children().filter(func(n: Node) -> bool: return n is LootCache or n.is_in_group("place_finds")).size()
			_check(finds >= 1 or there[0].has_meta("finds_made"), "%s: something to find (%d)" % [kind, finds])
		await _clear(pack)
