extends SceneTree
## Headless check of reacting water (scripts/water/): nothing runs when dry;
## stepping, wading, plunging, swimming, leaving and dripping fire events for the
## player; a ridden and a waiting mount, a mob and an arrow do too; the town's
## stream, Moonwell, baths and fountain are found; sounds get made off-thread.
## Run: godot --headless --path . --script res://tests/water_test.gd -- --no-mobs --no-loot
## Add --outpost-only or --beyond-only for half of it.

const Water := preload("res://scripts/water/water_world.gd")
const Sfx := preload("res://scripts/water/water_sfx.gd")

var fails := 0
var log_: Array = []     # [kind, body, strength]


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _heard(kind: StringName, body: Node3D) -> int:
	return log_.filter(func(e: Array) -> bool: return e[0] == kind and e[1] == body).size()


func _strongest(kind: StringName, body: Node3D) -> float:
	var best := -1.0
	for e in log_:
		if e[0] == kind and e[1] == body:
			best = maxf(best, e[2])
	return best


func _hook(w: Node3D) -> void:
	w.event.connect(func(k: StringName, b: Node3D, _at: Vector3, s: float) -> void: log_.append([k, b, s]))


func _walk(p: Adventurer, dir: Vector3, ticks: int, sprint := false) -> void:
	for i in ticks:
		p.move_intent = dir
		p.wants_sprint = sprint
		await physics_frame
	p.move_intent = Vector3.ZERO
	p.wants_sprint = false


## Every uniform the script sets must exist in the shader, and sizes must match.
func _check_shader() -> void:
	var code := FileAccess.get_file_as_string("res://art/shaders/include/water_touch.gdshaderinc") + FileAccess.get_file_as_string("res://art/shaders/water_pbr.gdshader")
	var src := FileAccess.get_file_as_string("res://scripts/water/water_world.gd")
	var re := RegEx.create_from_string("set_shader_parameter\\(\"(\\w+)\"")
	var missing := []
	for m in re.search_all(src):
		if RegEx.create_from_string("uniform \\w+ " + m.get_string(1) + "\\b").search(code) == null:
			missing.append(m.get_string(1))
	_check(missing.is_empty(), "shader has every uniform the script sets %s" % [missing])
	_check(code.contains("touch_rings[%d]" % Water.MAX_RINGS) and code.contains("touch_bodies[%d]" % Water.MAX_BODIES)
		and code.contains("touch_trails[%d]" % Water.MAX_TRAILS) and code.contains("touch_path[%d]" % Water.MAX_PATH), "array sizes match the shader")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_check_shader()
	if not "--outpost-only" in args:
		await _beyond()
	if not "--beyond-only" in args:
		await _outpost()
	print("water test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)


# ------------------------------------------------------------------ land beyond

## Open water at least `deep` metres deep for `run` metres toward +x.
func _find_water(gen, deep: float, shoal: float, run: float) -> Vector3:
	for r in range(0, 1900, 12):
		for k in 24:
			var a := TAU * k / 24.0
			var x := cos(a) * r
			var z := sin(a) * r
			var ok := true
			for i in 5:
				var h: float = gen.height_at(x + run * i / 4.0, z)
				if h > -deep or h < -shoal:
					ok = false
					break
			if ok:
				return Vector3(x, 0, z)
	return Vector3.INF


func _beyond() -> void:
	SaveGame.extra = {}
	PlayerData.gold = 100000
	MountCatalog.buy("pony")
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	var w: Node3D = scene.get_node_or_null("WaterWorld")
	_check(w != null, "the land beyond has a WaterWorld")
	if w == null:
		return
	_hook(w)
	var p: Adventurer = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	await _frames(30)
	var mount: Node3D = scene.get_node("Mount")

	# Dry: walk about on land.
	log_.clear()
	var ups: int = w.uploads
	await _walk(p, Vector3(1, 0, 0), 60)
	_check(log_.is_empty() and w.uploads == ups and not w.is_processing() and w.ring_count() == 0,
		"on dry land nothing runs (events %d, uploads %d)" % [log_.size(), w.uploads - ups])
	_check(w.pools >= 1, "landmark water found: %d surface(s)" % w.pools)

	# A dive into deep water, then swimming, then idling.
	var deep := _find_water(scene.gen, 3.5, 60.0, 16.0)
	_check(deep != Vector3.INF, "found deep water at %s" % deep)
	scene.terrain.viewer = p
	p.global_position = deep + Vector3(0, 9, 0)
	p.velocity = Vector3.ZERO
	await _frames(150)
	_check(_heard(&"enter", p) == 1 and _strongest(&"enter", p) > 0.5, "a 9 m fall plunges (strength %.2f)" % _strongest(&"enter", p))
	_check(p.swimming, "and the player floats (y %.2f)" % p.global_position.y)
	_check(w.is_processing() and w.uploads > ups, "the surface is being drawn (%d uploads)" % (w.uploads - ups))
	var lake := load("res://art/materials/water_lake.tres") as ShaderMaterial
	var bodies: PackedVector4Array = lake.get_shader_parameter("touch_bodies")
	_check(int(lake.get_shader_parameter("touch_body_count")) >= 1
		and Vector2(bodies[0].x, bodies[0].y).distance_to(Vector2(p.global_position.x, p.global_position.z)) < 0.5,
		"the lake shader knows where the player is")
	await _walk(p, Vector3(1, 0, 0), 180, true)
	_check(_heard(&"stroke", p) >= 2, "swim strokes: %d" % _heard(&"stroke", p))
	var info: PackedVector4Array = lake.get_shader_parameter("touch_trails")
	var path: PackedVector4Array = lake.get_shader_parameter("touch_path")
	var old: Vector4 = path[int(info[0].x)]
	_check(int(lake.get_shader_parameter("touch_trail_count")) >= 1 and info[0].y > 4.0 and old.z > 1.0
		and old.x < p.global_position.x - 2.0, "a wake lies along the path travelled (%d points, %.1f m back)" % [int(info[0].y), p.global_position.x - old.x])
	var spot := Vector2(old.x, old.y)
	await _walk(p, Vector3(0, 0, 1), 20, true)
	info = lake.get_shader_parameter("touch_trails")
	path = lake.get_shader_parameter("touch_path")
	var stays := false
	for i in int(info[0].y):
		var q := path[int(info[0].x) + i]
		stays = stays or Vector2(q.x, q.y).distance_to(spot) < 0.01 or (q.x < p.global_position.x - 1.0 and absf(q.y - spot.y) < 0.6)
	_check(stays, "turning leaves the old wake where it was made")
	var plunge := _strongest(&"enter", p)

	# A small hop makes a smaller splash than the dive.
	log_.clear()
	p.global_position = Vector3(deep.x, 0.6, deep.z)
	p.velocity = Vector3.ZERO
	await _frames(60)
	_check(_strongest(&"enter", p) < plunge * 0.7, "a short drop splashes less (%.2f)" % _strongest(&"enter", p))

	# Wading and shallows.
	var wade := _find_water(scene.gen, 0.45, 0.95, 5.0)
	if wade != Vector3.INF:
		p.global_position = wade + Vector3(0, 0.3, 0)
		await _frames(40)
		log_.clear()
		await _walk(p, Vector3(1, 0, 0), 60)
		_check(_heard(&"wade", p) + _heard(&"step", p) >= 2, "wading: %d wade, %d step events" % [_heard(&"wade", p), _heard(&"step", p)])
	else:
		print("note  no wading-depth spot found beyond; the stream covers it")

	# Out of the water: exit, then dripping, then silence.
	p.global_position = deep + Vector3(0, -1.3, 0)
	await _frames(30)
	log_.clear()
	scene._place_player(scene.spawn_name)
	await _frames(20)
	_check(_heard(&"exit", p) >= 1 and _heard(&"drip", p) >= 1, "leaving drips")
	await _frames(60 * 11)
	ups = w.uploads
	log_.clear()
	await _frames(60)
	_check(w.uploads == ups and not w.is_processing() and log_.is_empty(), "dry again: nothing runs")

	# Mount: ridden into the water, and waiting in it.
	mount.call_to(p.global_position)
	await _frames(10)
	mount.ride(p)
	p.global_position = deep + Vector3(0, 4, 0)
	log_.clear()
	await _frames(90)
	await _walk(p, Vector3(1, 0, 0), 150, true)
	_check(mount.is_ridden() and _heard(&"enter", p) >= 1 and _heard(&"stroke", p) >= 1,
		"riding the pony: enter and %d strokes" % _heard(&"stroke", p))
	bodies = lake.get_shader_parameter("touch_bodies")
	_check(bodies[0].z > 0.5, "a ridden mount makes a wider wake (%.2f m)" % bodies[0].z)
	mount.dismount(false)
	log_.clear()
	mount.global_position = Vector3(p.global_position.x + 2.0, -0.5, p.global_position.z)
	await _frames(60)
	_check(_heard(&"enter", mount) >= 1, "a mount on its own disturbs the water")

	# An arrow from the player into the lake, away from the pony.
	log_.clear()
	Projectile.fire(p, p.global_position + Vector3(0, 3, 0), Vector3(-1, -0.6, -0.2), 40.0, 1.0, {}, "arrow")
	await _frames(30)
	_check(_heard(&"impact", null) == 1, "an arrow splashes once")

	# A person (any Adventurer) and a monster next to the player.
	var npc: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
	npc.position = p.global_position + Vector3(0, 3, 3)
	scene.add_child(npc)
	var mob := Mob.create(MobCatalog.ids()[0], 1)
	if mob:
		scene.add_child(mob)
		mob.global_position = p.global_position + Vector3(0, 1.5, -3)
	await _frames(90)
	_check(_heard(&"enter", npc) >= 1, "people splash too")
	if mob:
		_check(_heard(&"enter", mob) >= 1, "monsters splash too")
	for n in Sfx.RECIPES:
		_check(Sfx.take(n) != null, "sound ready: %s (%.2f s)" % [n, Sfx.take(n).get_length() if Sfx.take(n) else 0.0])

	# Cost of the busiest case here.
	var t0 := Time.get_ticks_usec()
	for i in 200:
		w._physics_process(1.0 / 60.0)
		w._process(0.0)
	print("note  %d bodies tracked: %.0f us per frame" % [w.waders.size(), (Time.get_ticks_usec() - t0) / 200.0])
	scene.queue_free()
	await _frames(5)
	_check(int(lake.get_shader_parameter("touch_body_count")) == 0 and Water.current == null, "leaving cleans the shared material")


# ---------------------------------------------------------------------- outpost

func _outpost() -> void:
	root.get_node("Journey").finish_intro()      # or the first evening takes the player by the hand
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(30)
	var w: Node3D = scene.get_node_or_null("WaterWorld")
	var until := Time.get_ticks_msec() + 150000      # an unbuilt town takes a while
	while Time.get_ticks_msec() < until and (w == null or w.pools < 4 or not scene.is_built):
		await _frames(30)
		w = scene.get_node_or_null("WaterWorld")
	_check(w != null and w.pools >= 4, "outpost water found: %d surfaces" % (w.pools if w else 0))
	if w == null:
		return
	_hook(w)
	var t0 := Time.get_ticks_usec()
	var probe: Node3D = Water.new()
	root.add_child(probe)
	var t1 := Time.get_ticks_usec()
	probe.scan_pools(scene.get_node("Outpost"))
	print("note  set-up %.1f ms, scan of the outpost %.1f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
	probe.free()
	Water.current = w
	var p: Adventurer = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	var town = scene.outpost.town
	var found := {}
	for n in ["Moonwell", "Bathhouse", "Fountain"]:
		found[n] = Vector3.INF
	var bath := town.get_node("Bathhouse") as Node3D
	for t in w._tri_y.size():   # where the town really put its pools
		var c: Vector2 = (w._tri[t * 3] + w._tri[t * 3 + 1] + w._tri[t * 3 + 2]) / 3.0
		var at := Vector3(c.x, w._tri_y[t], c.y)
		if at.distance_to(Vector3(68, at.y, -178)) < 4.0:
			found.Moonwell = at
		elif at.distance_to(Vector3(10, at.y, -92)) < 6.0:
			found.Fountain = at
		elif at.distance_to(bath.global_position) < 12.0:
			found.Bathhouse = at
	for n in found:
		_check(found[n] != Vector3.INF and absf(w.level_at(found[n]) - found[n].y) < 0.01, "%s is water at %s" % [n, found[n]])
	_check(w.level_at(Vector3(0, 0, -60)) == -INF, "and the street is not")
	var well: Vector3 = found.Moonwell

	var pts: PackedVector2Array = town.stream_pts
	var i := pts.size() / 2
	for k in range(5, pts.size() - 5):   # the middle of a stretch with a real bed
		if town.ground.height(pts[k].x, pts[k].y) < -0.8:
			i = k
			break
	var mid := pts[i]
	log_.clear()
	p.global_position = Vector3(mid.x, 1.8, mid.y)
	p.velocity = Vector3.ZERO
	for q in 60:
		await physics_frame
	_check(_heard(&"enter", p) >= 1, "jumping into the stream splashes (%.2f), feet at %.2f" % [_strongest(&"enter", p), p.global_position.y])
	var along := (pts[i + 1] - mid).normalized()
	await _walk(p, Vector3(along.x, 0, along.y), 60)
	_check(_heard(&"wade", p) + _heard(&"step", p) >= 2, "stream: %d wade, %d step events" % [_heard(&"wade", p), _heard(&"step", p)])
	_check(not p.swimming, "the stream is for wading, not swimming")
	log_.clear()
	p.global_position = well + Vector3(0, 1.0, 0)
	p.velocity = Vector3.ZERO
	await _frames(60)
	_check(_heard(&"enter", p) >= 1, "the Moonwell ripples (feet at %.2f)" % p.global_position.y)
	scene.queue_free()
	await _frames(5)
