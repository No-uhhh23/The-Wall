extends SceneTree
## The air (BeyondAir), the fires (FireSound) and the cave (CaveSound): the bed fits the land,
## no flutter at a border, softer in a hollow, at night, under a roof, silent behind a curtain;
## a fire crackles only near it; drops fall where water is and at no beat.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/air_test.gd -- beyond --no-mobs --no-loot
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/air_test.gd -- town

var bad := 0
var scene: Node
var me: Node3D
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)
	bad += int(not good)


func _sec(s: float) -> void:
	for i in int(s * 60.0):
		await process_frame


func _stand(at: Vector3) -> void:
	me.global_position = at
	cam.global_position = at + Vector3(0, 1.6, 0)


func _run() -> void:
	var beyond := "beyond" in OS.get_cmdline_user_args()
	SaveGame.new_game("metal", "male", "T")
	SaveGame.intro_done = true
	var journey := root.get_node("Journey")
	journey.reset_for_new_game()
	journey.finish_intro()
	PlayerData.started = false
	PlayerData.ensure_started()
	GameSettings.load_and_apply()
	if beyond:
		BeyondTravel.pending_spawn = &"glasswind_steppe"
		load("res://scripts/ui/loading/loading_screen.gd").go(self, "res://scenes/beyond/beyond.tscn", {})
	else:
		change_scene_to_file("res://scenes/main.tscn")
	await _sec(0.2)
	while root.get_node("Loading").get("busy") or current_scene == null or current_scene.get_node_or_null("FireSound") == null:
		await process_frame
	scene = current_scene
	me = scene.player if beyond else scene.get_node("Player")
	me.set_physics_process(false)
	for n in me.find_children("*", "", true, false):
		if n.name == "PlayerController":
			n.set_physics_process(false)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for l in root.find_children("*", "AudioListener3D", true, false):
		(l as Node).set_process(false)
		(l as AudioListener3D).clear_current()
	if beyond:
		await _beyond()
	else:
		await _town()
	print("RESULT %s, %d failed" % ["OK" if bad == 0 else "BAD", bad])
	OS.kill(OS.get_process_id())


func _beyond() -> void:
	var air: Node = scene.get_node("Atmosphere/Air")
	var weather: Node = scene.get_node("Atmosphere/Weather")
	weather._left = 9999.0
	var gen: BeyondWorldGen = scene.gen
	WorldTime.set_time(3, 12.0)
	await _sec(3.0)
	ok(air.bed != "" and air._p[air._on].playing, "there is air after arriving: %s" % air.bed)
	ok(air._p.all(func(p: AudioStreamPlayer) -> bool: return p.bus == &"Air") and AudioServer.get_bus_send(AudioServer.get_bus_index("Air")) == &"Ambience", "it goes through Ambience")

	# ---- every land its bed
	var spots := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60000:
		var p := Vector2(rng.randf_range(-BeyondWorldGen.HALF, BeyondWorldGen.HALF), rng.randf_range(-BeyondWorldGen.NORTH, BeyondWorldGen.HALF)) * 0.95
		var b := gen.biome_at(p.x, p.y)
		var h := gen.height_at(p.x, p.y)
		if spots.has(b) or h > 120.0 or absf(air.openness(gen, Vector3(p.x, h, p.y))) > 0.2:
			continue
		if [Vector2(60, 0), Vector2(-60, 0), Vector2(0, 60), Vector2(0, -60)].all(func(d: Vector2) -> bool: return gen.biome_at(p.x + d.x, p.y + d.y) == b) and BeyondTowns.town_at(Vector3(p.x, h, p.y), 120.0) == "":
			spots[b] = Vector3(p.x, h + 0.5, p.y)
	for b: int in spots:
		_stand(spots[b])
		await _sec(9.5)
		var want: String = air.LAND[b][0]
		ok(air.bed == want or want == "grass" and air.bed == "leaves", "%s: %s, %.0f dB%s" % [BeyondWorldGen.BIOME_NAMES[b], air.bed, air._p[air._on].volume_db, " under a roof" if air._covered else ""])
		if b == BeyondWorldGen.Biome.DEEPWOOD:
			print("     trees round you: %d of %d fields" % [air.trunks(spots[b]), load("res://scripts/plants/plant_motion.gd").fields.size()])
	ok(spots.size() >= 9, "%d lands visited" % spots.size())

	# ---- there and back over a border
	var a: Vector3 = spots[BeyondWorldGen.Biome.VALE]
	var c: Vector3 = spots[BeyondWorldGen.Biome.BADLANDS]
	_stand(a)
	await _sec(9.5)
	var was: String = air.bed
	var turns := 0
	for i in 12:
		_stand(c if i % 2 == 0 else a)
		await _sec(1.0)
		if air.bed != was:
			turns += 1
			was = air.bed
	ok(turns == 0, "to and fro each second for 12 s: the bed changes %d times" % turns)
	_stand(c)
	var last: float = air._p[0].volume_db
	var step := 0.0
	var both := 0
	var loud := -99.0
	for i in 600:
		await process_frame
		if air._p[0].playing and air._p[1].playing:
			both += 1
		step = maxf(step, absf(air._base - last) if i > 0 else 0.0)
		last = air._base
		loud = maxf(loud, maxf(air._p[0].volume_db, air._p[1].volume_db))
	ok(air.bed == "dry" and both > 300, "and then over in %.1f s" % (both / 60.0))

	# ---- a wood in open land
	var grove := Vector3.INF
	for i in 20000:
		var x := rng.randf_range(-900.0, 900.0)
		var z := rng.randf_range(-900.0, 900.0)
		if gen.biome_at(x, z) == BeyondWorldGen.Biome.VALE and gen.height_at(x, z) < 140.0:
			var g := Vector3(x, gen.height_at(x, z) + 0.5, z)
			if air.trunks(g) >= 9 and air._land_at(gen, g)[0] == "grass":
				grove = g
				break
	_stand(grove)
	await _sec(10.0)
	ok(grove != Vector3.INF and air.bed == "leaves", "a wood in the Vale rustles (%d trees round you): %s" % [air.trunks(grove), air.bed])

	# ---- how much wind
	_stand(a)
	await _sec(9.0)
	var noon: float = air._want
	var most := -99.0
	for i in 1200:
		await process_frame
		most = maxf(most, maxf(air._p[0].volume_db, air._p[1].volume_db))
	ok(most <= air.MOST + 0.01, "never louder than %.0f dB, gusts and all (%.1f)" % [air.MOST, most])
	WorldTime.set_time(3, 0.5)
	await _sec(1.0)
	ok(air._want < noon - 2.0, "softer at night (%.1f, %.1f)" % [air._want, noon])
	WorldTime.set_time(3, 12.0)
	var lid := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(20, 1, 20)
	lid.add_child(cs)
	scene.add_child(lid)
	lid.global_position = a + Vector3(0, 8, 0)
	await _sec(2.5)
	var dull: AudioEffectLowPassFilter = air.Mix._find(AudioServer.get_bus_index("Air"), "Roof")
	ok(air._want < noon - 5.0 and dull.cutoff_hz < 800.0, "dull under a roof (%.1f dB, %.0f Hz)" % [air._want, dull.cutoff_hz])
	lid.queue_free()
	await _sec(2.5)
	ok(dull.cutoff_hz > 20000.0, "and clear outside")
	var up: float = air.openness(gen, a + Vector3(0, 60, 0))
	ok(up > 0.9 and air.openness(gen, a - Vector3(0, 60, 0)) < -0.9, "high up is open, a hollow isn't")
	weather.bring("blizzard")
	weather.amount = 0.99
	await _sec(4.0)
	ok(air._want < noon - 12.0, "a spell of weather takes over (%.1f)" % air._want)
	weather.bring("")
	weather.amount = 0.0
	await _sec(1.0)
	var play := Node.new()
	play.add_to_group("shadow_play")
	root.add_child(play)
	await _sec(6.0)
	ok(not air._p[0].playing and not air._p[1].playing, "silent in a picture show")
	play.free()
	await _sec(4.0)
	ok(air._p[air._on].playing, "and back after it")
	await _fires(TalkView.FIRE)
	var t := BeyondTowns.frame("stillreed").origin
	_stand(t + Vector3(0, 1, 0))
	await _sec(9.0)
	ok(not air._p[0].playing and not air._p[1].playing, "Stillreed has its own")
	var cost := Time.get_ticks_usec()
	for i in 200:
		air._look(a)
	print("     one look round: %.3f ms, twice a second" % ((Time.get_ticks_usec() - cost) / 200000.0))


## A fire near you crackles, and stops when it is out.
func _fires(_layer: int) -> void:
	var f: Node3D = scene.get_node("FireSound")
	await _sec(2.0)
	var fires := scene.find_children("*Flames", "StaticBody3D", true, false)
	print("     fires standing: %d" % fires.size())
	if fires.is_empty():
		return
	var body: StaticBody3D = fires[0]
	for x: StaticBody3D in fires:
		if x.is_visible_in_tree() and not (scene.name != "Main" and BeyondTowns.town_at(x.get_child(0).global_position, 90.0) == "candlewake"):
			body = x
			break
	var at: Vector3 = body.get_child(0).global_position
	_stand(at + Vector3(2.0, -0.5, 0.5))
	await _sec(3.0)
	ok(f._p.playing and f.at.distance_to(cam.global_position) < 4.0, "a fire crackles beside you (%s, %.0f dB)" % [body.name, f._p.volume_db])
	_stand(at + Vector3(2.0, 20.0, 0.5))
	await _sec(2.0)
	ok(not f._p.playing, "not 20 m above it")
	_stand(at + Vector3(2.0, -0.5, 0.5))
	await _sec(2.0)
	for x: StaticBody3D in fires:
		x.visible = false
	await _sec(2.0)
	ok(not f._p.playing, "and not when it is out")
	for x: StaticBody3D in fires:
		x.visible = true


func _town() -> void:
	var cave: Node = scene.get_node("CaveSound")
	await _sec(2.0)
	ok(not cave.inside and not cave._bed.playing and WallAmbience.shut == 0.0, "in town the cave is silent")
	await _fires(0)
	var c: Node3D = cave.cavern
	_stand(c.to_global(Vector3(-8, 2.0, -392)))
	await _sec(45.0)
	ok(cave._bed.playing and cave.drops.size() >= 4 and cave.drops.size() <= 15, "in the first hall: the bed (%.0f dB) and %d drops in 45 s" % [cave._bed.volume_db, cave.drops.size()])
	var at := 1e9
	for d: Array in cave.drops:
		at = minf(at, 40.0 - cam.global_position.distance_to(d[1]))
	ok(at > 0.0, "all from the water in this hall")
	var bend := {}
	for d: Array in cave.drops:
		bend[(d[1] as Vector3).snapped(Vector3.ONE * 8.0)] = true
	ok(bend.size() > 1, "from different sides (%d)" % bend.size())
	_stand(c.to_global(Vector3(10, 2.0, -590)))
	await _sec(4.0)
	ok(WallAmbience.shut > 0.35, "the outside wind stays behind (%.2f)" % WallAmbience.shut)
	_stand(c.to_global(Vector3(0, 2.0, -290)))
	await _sec(9.0)
	ok(not cave._bed.playing and WallAmbience.shut == 0.0, "and is there again before the crack")
