extends SceneTree
## The critic's camera: pictures of any place in the finished game, quickly.
## One run loads the scene once and draws only the frames that are asked for.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/look.gd -- --scene=beyond --out=/tmp/look --no-mobs \
##     --at=millbrook:-300,200,40 --hours=12,23
##   --scene=beyond|outpost
##   --at=name:x,z,dist[,yaw,up]   look at that ground point from `dist` metres off.
##        yaw = the side the camera stands on, in degrees (0 = south of it); up = target's height.
##   --view=name:x,z,up,yaw,pitch  stand there and look (same meaning as qa_shots.gd)
##   --eye=name:Landmark:x,y,z:x,y,z   from one point to another in a landmark's own space (no name: the world's)
##   --site=Name   a landmark beyond, near and far (part of a name is enough; "all" for each)
##   --town=candlewake:gate;street;x,y,z:x,y,z   views in a town's own space (names: tests/town_preview.gd)
##   --random=N --seed=S   N spots picked at random, at a player's eye height
##   --region=SHIMMER   the random spots only there (BeyondWorldGen.Biome names)
##                 (--north=1: in the land north of the mountains)
##   --hours=12,23   every view once per hour given
##   --mobs=id,id:warded  (after the colon: an elite kind)  one picture per monster, standing on every --at spot at a fitting distance
##                 --meet=1: 4 m in front (--meet=20: that many metres) of it at a standing player's eye height, as it comes at you
##   --fx=fire,water,life,void,metal,shards,warn   with --mobs: each school's spell landing on the monster instead
##   --chests=N    N real chests of every kind, where they stand beyond (--kinds=crate,vault: only these)
##   --clock=0.25  seconds the wind and the water go on from one picture to the next (else they stand still)
##   --serve=DIR   stays open: waits for DIR/views.txt with more --at, --view, --site (one a line, without the
##                 dashes, an hour after a bar: "at=mill:-300,200,40 | 23"; also stand=x,z and wait=seconds), writes DIR/done after each, DIR/quit ends it
##   --people=N    N townspeople side by side on every --at spot (names showing), facing the camera;
##                 --away turns their backs, --stride=1 puts them in mid walk
##   --packs=1     a lost pack of the first quest, from 3 m and from 25 m
## Clears the screen of menus. Save folder: set XDG_DATA_HOME to a scratch folder first.

var args := {"scene": "beyond", "hours": "12", "out": "/tmp/look", "seed": "1", "spawn": "verdant_gate"}
var ats: Array[String] = []
var views: Array[String] = []
var sites: Array[String] = []
var eyes: Array[String] = []
var towns: Array[String] = []
var shots: Array = []   # [name, eye, target]
var scene: Node
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"at": ats.append(kv[1])
			"view": views.append(kv[1])
			"site": sites.append(kv[1])
			"eye": eyes.append(kv[1])
			"town": towns.append(kv[1])
			"away": args["away"] = "1"
			_:
				if kv.size() > 1:
					args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, float(args.hours.get_slice(",", 0)))
	if args.scene == "beyond":
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		BeyondTravel.pending_spawn = StringName(args.spawn)
		root.add_child(scene)
		current_scene = scene
		await scene.world_ready
		while not scene.north_ready or not scene.rim_ready:      # the land further off follows
			await process_frame
	else:
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
	for i in 90:
		await process_frame
	for w in root.find_children("*", "", true, false):      # --weather=1 lets it rain; else the sky stays as it is at first
		if not args.has("weather") and w.get_script() and (w.get_script() as Script).resource_path.ends_with("polish/weather.gd"):
			w.set("_left", INF)
	print("LOOK ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p: Node3D = _player()
	if p:
		p.visible = false
		p.set_physics_process(false)
		var pc := p.get_node_or_null("PlayerController")
		if pc:
			pc.set_physics_process(false)
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 65.0
	scene.add_child(cam)
	_collect()
	for t in towns:   # each with its own pictures at once: a town goes when the player is far away
		await _town(t.get_slice(":", 0), t.substr(t.find(":") + 1))
		for hour: String in args.hours.split(","):
			for s in shots:
				await _shoot(s[0] + "_%sh" % hour, s[1], s[2], float(hour))
		shots.clear()
	if args.has("mobs"):
		await _mob_shots()
		shots.clear()
	if args.has("chests"):
		_chests()
	if args.has("packs"):
		_packs(p)
	for hour: String in args.hours.split(","):
		for s in shots:
			await _shoot(s[0] + "_%sh" % hour, s[1], s[2], float(hour))
	if args.has("serve"):
		_player().process_mode = Node.PROCESS_MODE_DISABLED   # left alone it drowns or is eaten, and wakes in the outpost
		await _serve(args.serve)
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud


## The first quest's lost packs, in the open near where the player came out: from 3 m and from 25 m.
func _packs(p: Node3D) -> void:
	var made: Node3D = load("res://scripts/intro/beyond_satchels.gd").new()
	scene.add_child(made)
	made.set_process(false)
	var space := p.get_world_3d().direct_space_state
	var ground := func(at: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 60, 0), at - Vector3(0, 60, 0))
		q.exclude = [(p as CollisionObject3D).get_rid()]
		return space.intersect_ray(q)
	var best := Vector3.INF
	for ring: float in [18.0, 26.0, 34.0]:
		for k in 24:
			var hit: Dictionary = ground.call(p.global_position + Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0)) * ring)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.93 or best.is_finite():
				continue
			var open := true       # nothing between it and somebody 25 m off
			var eye: Vector3 = hit.position + ((hit.position - p.global_position) * Vector3(1, 0, 1)).normalized() * 25.0
			var far: Dictionary = ground.call(eye)
			if far.is_empty():
				continue
			eye = far.position + Vector3(0, 1.8, 0)
			for h: float in [0.4, 1.2]:
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, hit.position + Vector3(0, h, 0))).is_empty():
					open = false
			if open:
				best = hit.position
				seed(6)
				if made.get_script().get_script_method_list().filter(func(m: Dictionary) -> bool: return m.name == "_make_satchel")[0].args.size() == 4:
					made._make_satchel(best, hit.normal, made.FINDS[0], 1)
				else:
					made._make_satchel(best, made.FINDS[0])
				var near: Vector3 = best + (eye - best).normalized() * 2.9
				shots.append(["pack_3m", Vector3(near.x, best.y + 1.55, near.z), best + Vector3(0, 0.4, 0)])
				shots.append(["pack_25m", eye, best + Vector3(0, 0.8, 0)])


func _serve(dir: String) -> void:
	var f := dir + "/views.txt"
	while not FileAccess.file_exists(dir + "/quit"):
		await create_timer(0.3).timeout
		if not FileAccess.file_exists(f):
			continue
		var lines := FileAccess.get_file_as_string(f).split("\n", false)
		DirAccess.remove_absolute(f)
		for line in lines:
			var what := line.get_slice("|", 0).strip_edges()
			var hour: String = line.get_slice("|", 1).strip_edges() if "|" in line else String(args.hours).get_slice(",", 0)
			ats.clear()
			views.clear()
			sites.clear()
			eyes.clear()
			shots.clear()
			match what.get_slice("=", 0):
				"at": ats.append(what.get_slice("=", 1))
				"view": views.append(what.get_slice("=", 1))
				"site": sites.append(what.get_slice("=", 1))
				"eye": eyes.append(what.get_slice("=", 1))
				"wait": await create_timer(float(what.get_slice("=", 1))).timeout
				"stand":      # whoever plays goes there, and what is only built nearby goes up: x,z or the name of a hidden place
					var to := what.get_slice("=", 1).split_floats(",")
					var hidden := scene.get_node_or_null("Secrets/" + what.get_slice("=", 1))
					var xz := Vector2(hidden.global_position.x + 14.0, hidden.global_position.z) if hidden else Vector2(to[0], to[1])
					_player().global_position = Vector3(xz.x, _ground(xz.x, xz.y) + 1.0, xz.y)
			var spare: String = args.get("random", "0")
			args["random"] = "0"
			_collect()
			args["random"] = spare
			for s in shots:
				await _shoot(s[0], s[1], s[2], float(hour))
		FileAccess.open(dir + "/done", FileAccess.WRITE).store_string("ok")


## Has the town up and its people about, then its views.
func _town(id: String, names: String) -> void:
	var life: Node = scene.get_node("Towns")
	var t0 := Time.get_ticks_msec()
	_player().global_position = BeyondTowns.spot(id, "gate").origin + Vector3.UP
	while (life._named.get(id, []).size() < BeyondTowns.TOWNS[id].people.size() or life._walkers[id].size() < (TownFolk.WALKERS[id].night if WorldTime.night_amount() > 0.45 else 8)) and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	var at_work := -1
	while at_work != life._workers[id].count(null):   # until nobody more has come for a second and a half
		at_work = life._workers[id].count(null)
		await create_timer(1.5).timeout
	print("LOOK town after %d ms" % (Time.get_ticks_msec() - t0))
	var known: Dictionary = load("res://tests/town_preview.gd").VIEWS[id]
	for n in names.split(";"):
		if n.begins_with("finds"):           # everything there is to find: "finds", or "finds_home" for those in the homes
			for f: Array in JSON.parse_string(FileAccess.get_file_as_string(TownFinds.FILE))[id]:
				if not String(f[5]).begins_with(n.trim_prefix("finds").trim_prefix("_")):
					continue
				var t: Transform3D = BeyondTowns.frame(id) * Transform3D(Basis(Vector3.UP, deg_to_rad(f[3])), Vector3(f[0], f[1], f[2]))
				shots.append(["%s_find%02d_%s" % [id, shots.size(), f[5]], t * Vector3(0.3, 1.3, 1.25), t * Vector3(0, 0.15, 0)])
			continue
		if n.begins_with("work_"):          # somebody at that work, from the front and a little aside
			var some := TownWork.places(life.bodies[id].plan).filter(func(j: Array) -> bool: return "work_" + j[0] == n.get_slice("/", 0))
			if not some.is_empty():
				var t: Transform3D = BeyondTowns.frame(id) * (some[int(n.get_slice("/", 1)) % some.size()][1] as Transform3D)
				shots.append([id + "_" + n.replace("/", "_"), t * Vector3(1.6, 1.55, -2.3), t * Vector3(0, 0.75, -0.25)])
			continue
		var v: PackedStringArray = String(known.get(n, n)).split(":")
		var a := v[0].split_floats(",")
		var b := v[1].split_floats(",")
		shots.append([id + "_" + n.replace(":", "_").replace(",", "_"), BeyondTowns.frame(id) * Vector3(a[0], a[1], a[2]), BeyondTowns.frame(id) * Vector3(b[0], b[1], b[2])])


func _player() -> Node3D:
	var p: Node3D = scene.get_node_or_null("Player")
	return p if p else scene.get("player")


func _ground(x: float, z: float) -> float:
	if args.scene == "beyond":
		return maxf(scene.gen.height_at(x, z), 0.0)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 120, z), Vector3(x, -50, z))
	q.exclude = get_nodes_in_group("npcs").map(func(n: Node) -> RID: return n.get_rid() if n is CollisionObject3D else RID())
	var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0


func _around(nm: String, at: Vector3, dist: float, yaw: float, up: float) -> void:
	var eye := at + Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw))) * dist
	eye.y = maxf(_ground(eye.x, eye.z) + 1.7, at.y - dist * 0.2) + maxf(0.0, dist - 25.0) * 0.12
	shots.append([nm, eye, at + Vector3.UP * up])


func _collect() -> void:
	for a in ats:
		var n := a.get_slice(":", 1).split_floats(",")
		_around(a.get_slice(":", 0), Vector3(n[0], _ground(n[0], n[1]), n[1]), n[2], n[3] if n.size() > 3 else 35.0, n[4] if n.size() > 4 else 1.5)
	for v in views:
		var n := v.get_slice(":", 1).split_floats(",")
		var eye := Vector3(n[0], _ground(n[0], n[1]) + n[2], n[1])
		shots.append([v.get_slice(":", 0), eye, eye - Basis.from_euler(Vector3(deg_to_rad(n[4]), deg_to_rad(n[3]), 0)).z * 10.0])
	for e in eyes:
		var of := e.get_slice(":", 1)
		var a := e.get_slice(":", 2).split_floats(",")
		var b := e.get_slice(":", 3).split_floats(",")
		var own := Transform3D.IDENTITY
		var hidden := scene.get_node_or_null("Secrets")
		for l: Node3D in get_nodes_in_group("beyond_landmarks") + get_nodes_in_group("beyond_pois") + (hidden.get_children() if hidden else []):
			if of.length() > 1 and String(l.name).to_lower().contains(of.to_lower()):
				own = l.global_transform
				break
		shots.append([e.get_slice(":", 0), own * Vector3(a[0], a[1], a[2]), own * Vector3(b[0], b[1], b[2])])
	for s in sites:
		for l: Node3D in get_nodes_in_group("beyond_landmarks") + get_nodes_in_group("beyond_pois"):
			if s == "all" or String(l.name).to_lower().contains(s.to_lower()):
				_around("%s_near" % l.name, l.global_position, 22.0, 35.0, 3.0)
				_around("%s_far" % l.name, l.global_position, 120.0, 35.0, 8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.seed)
	for i in int(args.get("random", "0")):
		var eye := Vector3.ZERO
		for k in 200:
			if args.scene == "beyond":
				var half: float = float(args.get("reach", "1800"))
				eye = Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
				if args.has("north"):
					eye.z = rng.randf_range(-5600.0, -2300.0)
				if scene.gen.height_at(eye.x, eye.z) > 2.0 and scene.gen.normal_at(eye.x, eye.z).y > 0.88 \
						and (not args.has("region") or BeyondWorldGen.Biome.keys()[scene.gen.biome_at(eye.x, eye.z)] == args.region):
					break
			else:
				eye = Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-150, 32))
				if _ground(eye.x, eye.z) < 1.5:
					break
		eye.y = _ground(eye.x, eye.z) + 1.8
		var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		shots.append(["%s%s_%02d" % [args.get("region", "r"), args.seed, i], eye, eye + way * 10.0 + Vector3.DOWN * 0.6])


## One real chest of every kind, where the game put it, as you walk up to it.
func _chests() -> void:
	var seen := {}
	var all := scene.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is LootCache)
	print("LOOK %d chests stand beyond" % all.size())
	for c: LootCache in all:
		var kind := c.kind if c.kind != "" else ChestModels.pick(c.tier, c.theme, ChestModels.seed_at(c.global_position))
		if seen.get(kind, 0) >= int(args.chests) or (args.has("kinds") and not kind in args.kinds.split(",")):
			continue
		seen[kind] = int(seen.get(kind, 0)) + 1
		var at := c.global_position
		var front := c.global_basis.z.normalized()
		var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.UP + front * 3.2, 1))
		var eye := at + front * (maxf(at.distance_to(hit.position) - 1.0, 1.2) if hit else 2.6) + c.global_basis.x * 0.8 + Vector3.UP * 1.55
		shots.append(["chest_%s_%d" % [kind, seen[kind]], eye, at + Vector3.UP * 0.35])


## Each monster alone on every --at spot, out of its brain's hands.
func _mob_shots() -> void:
	for s: Array in shots:
		await _mobs_at(s, "" if shots.size() == 1 else String(s[0]) + "_")


func _mobs_at(shot: Array, pre: String) -> void:
	var spot: Vector3 = shot[2] - Vector3.UP * 1.5
	for i in 400:   # the nearest level ground
		var at := spot + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(i) * 5.0
		if args.scene != "beyond" or (scene.gen.normal_at(at.x, at.z).y > 0.985 and scene.gen.height_at(at.x, at.z) > 2.0):
			shot[1] += at - spot
			spot = at
			break
	for id: String in args.mobs.split(","):
		var m := Mob.create(StringName(id.get_slice(":", 0)), 1)
		m.elite = id.get_slice(":", 1) if ":" in id else ""
		scene.add_child(m)
		m.set_physics_process(false)
		var size := m.collision_size()
		m.global_position = Vector3(spot.x, _ground(spot.x, spot.z), spot.z)
		var way: Vector3 = (shot[1] - spot) * Vector3(1, 0, 1)
		var eye := m.global_position + way.normalized() * (2.0 + size.y * 1.3 + size.x * 1.3)
		eye.y = maxf(_ground(eye.x, eye.z), m.global_position.y) + maxf(1.7, size.y * 0.5)
		m.rotation.y = atan2(-way.x, -way.z) + (0.0 if args.has("meet") else 0.6)
		if args.has("meet"):
			eye = m.global_position + way.normalized() * (maxf(float(args.meet), 4.0) + size.x * 0.5)
			eye.y = maxf(_ground(eye.x, eye.z), m.global_position.y) + 1.65
		for hour: String in args.hours.split(","):
			if args.has("fx"):
				for f: String in args.fx.split(","):
					await _shoot("%s%s_%s_%sh" % [pre, id, f, hour], eye, m.global_position + Vector3.UP * size.y * 0.5, float(hour), _spell.bind(f, m, -way.normalized()))
				continue
			await _shoot("%s%s_%sh" % [pre, id.replace(":", "_"), hour], eye, m.global_position + Vector3.UP * size.y * 0.5, float(hour))
		m.queue_free()


## What the player would see a third of a second after casting at it.
func _spell(school: String, m: Node3D, dir: Vector3) -> void:
	if school == "warn":      # the disc that says "get out", most of the way to the blow
		var h: Node3D = load("res://scripts/bosses/boss_fight_hazards.gd").new()
		h.mob = m
		scene.add_child(h)
		h.rain(null, m.global_position, {"count": 1, "delay": 0.5, "drop_radius": 3.0}, 0.0, {"type": &"fire"})
		create_timer(0.45).timeout.connect(h.queue_free)
		return
	if school == "shards":
		SkillFx.shards(m, dir.rotated(Vector3.UP, 1.2), 5.0, 60.0, SkillFx.METAL, 14)
		return
	var col: Color = {"fire": SkillFx.FIRE, "water": SkillFx.WATER, "life": SkillFx.LIFE, "void": SkillFx.VOID, "metal": SkillFx.METAL}[school]
	var at := m.global_position
	SkillFx.ring(m, at, 3.5, col)
	SkillFx.burst(m, at + Vector3(0, 0.6, 0), col, 1.4)
	match school:
		"water":
			SkillFx.streak(m, at - dir * 5.0 + Vector3(-1.5, 1.4, 0), at + Vector3(0, 1.0, 0), col, 0.22, 0.6)
		"life", "void":
			SkillFx.spikes(m, SkillFx.ring_points(at, 3.2, 12), col, 1.3)


func _line_up(eye: Vector3, at: Vector3) -> void:
	var way := ((eye - at) * Vector3(1, 0, 1)).normalized()
	var i := 0
	for n: Adventurer in get_nodes_in_group("npcs").slice(0, int(args.people)):
		var pos := at + way.cross(Vector3.UP) * (i - (int(args.people) - 1) * 0.5) * 1.05
		n.global_position = Vector3(pos.x, _ground(pos.x, pos.z), pos.z)
		n.rotation.y = atan2(-way.x, -way.z) + (PI if args.has("away") else 0.0)
		n.velocity = Vector3.ZERO
		for c in n.get_children():
			if c is NpcBrain:
				c.set_physics_process(false)
		n.move_intent = Vector3.ZERO
		n.set_physics_process(false)
		if args.has("stride"):
			n.velocity = -n.global_basis.z * n.walk_speed
		i += 1


## A view named duel...: the Duel Ring, --duel= seconds into a duel, two in their circles and the others looking on.
func _duel() -> void:
	var ring: Node3D = root.find_child("DuelArena", true, false)
	var i := 0
	for n: Adventurer in get_nodes_in_group("npcs").slice(0, 12):
		var q := i * 0.21 - 1.9
		var pos := ring.global_position + (Vector3(0, -0.6, 5.4 - 10.8 * i) if i < 2 else Vector3(cos(q), 0, sin(q)) * (14.2 + 0.3 * (i % 3)))
		for c in n.get_children():
			if c is NpcBrain:
				c.set_physics_process(false)
		n.set_physics_process(false)
		n.velocity = Vector3.ZERO
		n.global_position = pos
		n.look_at(Vector3(ring.global_position.x, pos.y, ring.global_position.z))
		i += 1
	if args.has("duel"):
		ring.set_process(false)
		ring.set_state(float(args.duel))


func _shoot(nm: String, eye: Vector3, target: Vector3, hour: float, act := Callable()) -> void:
	cam.global_position = eye
	cam.look_at(target)
	cam.make_current()
	var p := _player()
	if p:   # what streams in follows the player
		p.global_position = eye + cam.global_basis.z * 3.0
	if args.scene == "beyond":
		scene.terrain.viewer = cam
		scene.rim_land.viewer = cam
		scene.terrain.refresh_now(eye)
		var gc := scene.get_node_or_null("GroundCover")
		if gc:
			await gc.refresh_now()
	if args.has("people"):
		_line_up(eye, target)
	if nm.begins_with("duel"):
		_duel()
	var air := scene.get_node_or_null("Atmosphere")
	if air:      # the region's mood takes a while to settle: here it is there at once
		air._target = air._mood_at(eye)
		air._cur = air._target.duplicate(true)
	var t0 := Time.get_ticks_msec()
	for i in 1000:   # some things look at the clock only twice a second
		if i >= 30 and Time.get_ticks_msec() - t0 > 1500:
			break
		WorldTime.set_time(2, hour)
		await process_frame
	if act.is_valid():
		act.call()
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 330:
			await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	cam.make_current()
	RenderingServer.force_draw(false, float(args.get("clock", "0")))
	RenderingServer.force_draw(false, 0.0)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, nm], 0.88)
	print("LOOK %s eye %.0f,%.1f,%.0f  %d draws  %.1fM tris  t=%.0f s" % [nm, eye.x, eye.y, eye.z,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, Time.get_ticks_msec() / 1000.0])
