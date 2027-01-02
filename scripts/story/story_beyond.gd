class_name StoryBeyond
extends Node3D
## The main questline's side of the land beyond. Journey adds one to the
## beyond scene every time it loads.
##
##   * HUD: quest tracker (top right), a waypoint over the next story place
##     with its distance, thought lines, and the Beacon vision.
##   * Places: the lost crossers' camp on the Glasswind Steppe (built here),
##     the Beacon of Aster and the player's crown castle (BeyondLandmarks).
##   * Story fights: guardians spawned with MobCatalog monsters of the local
##     biome; each kill moves a counted step. If you die or leave, the ones
##     still owed come back next time you are near.
##   * Pick-ups: Wick's journal and lantern at the camp, the Crown Sigil in
##     the castle courtyard.
##
## Words are in StoryLines; quest data in MainQuest.

const L := preload("res://scripts/story/story_lines.gd")
const LongSleep := preload("res://scripts/story/long_sleep.gd")
const Ways := preload("res://scripts/world/ways.gd")

## How close you must be for a site's guardians to appear.
const GUARD_RANGE := 140.0
## Monster level per site (the land's own monsters go 1 by the Wall to 6 far north).
const SITE_LEVEL := {"camp": 1, "beacon": 2, "castle": 3}

var beyond: Node
var player: Node3D
var gen: BeyondWorldGen

var _sites := {}            # site -> Vector3 on the ground
var _guards: Array = []     # living story mobs
var _guard_site := ""       # where the last ones were sent
var _ahead: Array = []      # the next ones, built and waiting
var _ahead_site := ""
var _wings := Node.new()    # where they wait: not in the world
var _wait := 0.0            # seconds without a fair spot for them
var _props := {}            # site -> Node3D
var _pickup: Node3D
var _pickup_site := ""
var _busy := false
var _tick := 0.0
var _greeted := false

var _hud: CanvasLayer
var _tracker: QuestCorner.Part
var _shielded := false         # nothing hurts you while you see something else, or can't move for talking
var _grace := 0.0              # and for so many seconds after a vision, until you have looked round
var _lull := 0.0               # seconds before the light draws anything
var _waypoint: Label3D
var dialogue: DialogueBox


const GRACE := 3.0
const LULL := 5.0


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _ready() -> void:
	beyond = get_parent()
	var sleep := LongSleep.new()
	sleep.name = "LongSleep"
	sleep.beyond = true
	add_child(sleep)
	_build_hud()
	Journey.quest_changed.connect(func(_id: StringName) -> void: _refresh_tracker())
	Journey.story_started.connect(func(id: StringName) -> void:
		toast("New chapter: %s" % MainQuest.def(id).get("title", "")))
	while not ("ready_to_play" in beyond and beyond.ready_to_play and is_instance_valid(beyond.player)):
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	player = beyond.player
	gen = beyond.gen
	dialogue.player = player
	await get_tree().create_timer(1.0, false).timeout   # let terrain collision settle
	await _find_sites()
	if not is_inside_tree():
		return
	_refresh_tracker()


# ------------------------------------------------------------------ sites

func _find_sites() -> void:
	var land := gen
	if land:      # thousands of heights: 30 ms in one piece
		var found := [Vector2.ZERO]
		await Pace.on_worker(func() -> void: found[0] = camp_xz(land), "story: the camp's place")
		if not is_inside_tree():
			return
		_sites["camp"] = _ground(Vector3(found[0].x, 0.0, found[0].y))
	for site in ["camp", "beacon", "castle"]:
		if _sites.has(site):
			continue
		_sites[site] = _site_ground(site)


## Ground position of a story site in this scene.
func site_position(site: String) -> Vector3:
	if not _sites.has(site):
		_sites[site] = _site_ground(site)
	return _sites[site]


## Level ground for the camp (or another site with nothing built there), the same every time.
static func camp_xz(land: BeyondWorldGen, site := "camp") -> Vector2:
	var near := land.find_flat(MainQuest.site_xz(site), 120.0, 2.0)
	if site != "camp":
		return near
	# find_flat looks every 8 m: a step or two aside there is often a better place to lie down
	var best := near
	var least := INF
	for x in range(-14, 15, 2):
		for z in range(-14, 15, 2):
			var q := near + Vector2(x, z)
			var h := land.height_at(q.x, q.y)
			var rough := q.distance_to(near) * 0.004
			for r: float in [2.0, 4.0, 6.0, 9.0]:
				for k in 8:
					var o := Vector2.from_angle(k * TAU / 8.0 + r) * r
					rough = maxf(rough, absf(land.height_at(q.x + o.x, q.y + o.y) - h) / (1.0 + r * 0.25))
			if rough < least:
				least = rough
				best = q
	return best


func _site_ground(site: String) -> Vector3:
	if site.begins_with("lair:"):
		return _lair_ground(StringName(site.substr(5)))
	var landmark := MainQuest.site_landmark(site)
	if landmark != "":
		for n in get_tree().get_nodes_in_group("beyond_landmarks"):
			if String(n.get_meta("landmark_name", "")) == landmark:
				var root := n as Node3D
				if site in ["castle", "caer_vel"]:
					# The great hall's reliquary chest before the throne (BeyondCastles).
					if root.has_meta("chest_spot"):
						return _ground(root.get_meta("chest_spot") + Vector3(0, 2.0, 0), 6.0)
					return _ground(root.global_position + root.global_basis * Vector3(0, 0, 12.0))
				return root.global_position
	var xz := camp_xz(gen, site) if gen else MainQuest.site_xz(site)
	return _ground(Vector3(xz.x, 0.0, xz.y))


## Where a boss lives: its landmark's boss_spot, or near its spawn.
func _lair_ground(boss: StringName) -> Vector3:
	var lair: Dictionary = MobCatalog.get_def(boss).get("lair", {})
	if lair.has("landmark"):
		for n in get_tree().get_nodes_in_group("beyond_landmarks"):
			if String(n.get_meta("landmark_name", "")) == String(lair["landmark"]):
				var p: Vector3 = n.get_meta("boss_spot", (n as Node3D).global_position)
				return _ground(p + Vector3(0, 2.0, 0), 6.0)
	if lair.has("near") and beyond.has_method("spawn_position"):
		var off: Vector2 = lair.get("offset", Vector2.ZERO)
		var at: Vector3 = beyond.spawn_position(lair["near"]) + Vector3(off.x, 0, off.y)
		return _ground(at)
	var xz := MainQuest.site_xz("lair:" + String(boss))
	return _ground(Vector3(xz.x, 0, xz.y))


## Highest walkable surface under a point (terrain or castle floor). With
## `from_above` set, casts down from just over the point (inside buildings).
func _ground(p: Vector3, from_above := 0.0) -> Vector3:
	var space := get_world_3d().direct_space_state
	var top := p.y + from_above if from_above > 0.0 else 900.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, -300.0, p.z))
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	return Vector3(p.x, gen.height_at(p.x, p.z) if gen else p.y, p.z)


# ------------------------------------------------------------------- loop

func _process(delta: float) -> void:
	_update_waypoint()
	if _grace > 0.0 and not _busy:
		_grace -= delta
		if _grace <= 0.0:
			_shield(false)
	_lull = maxf(_lull - delta, 0.0)
	if player == null or _busy or Combat.is_dead(player):
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var c := MainQuest.current()
	if c.is_empty():
		return
	var site: String = c["target"].get("site", "")
	_ensure_props(c)
	if site == "":
		return
	var p := site_position(site)
	var d := Vector2(p.x, p.z).distance_to(Vector2(player.global_position.x, player.global_position.z))
	if not _greeted:
		_greeted = true
		if c["key"] == "mq1_dimming_shard/find_camp" and BeyondTravel.last_spawn == MainQuest.CAMP_SPAWN:
			thought(L.STEPPE_ARRIVE)
	if _found_for_you == c["key"] and DialogueBox.speaking == 0 and not Combat.combatant_of(player).in_combat():
		_found_for_you = ""
		_pick_up(site)
		return
	match c["key"]:
		"mq1_dimming_shard/find_camp":
			if d < float(c["target"].get("radius", 55.0)):
				thought(L.CAMP_SPOTTED)
				Journey.complete_step(&"mq1_dimming_shard", "find_camp")
			else:
				_keep_guards("camp", c, d, "clear_camp")
		"mq1_dimming_shard/clear_camp":
			_keep_guards("camp", c, d)
		"mq1_dimming_shard/search_camp":
			_check_pickup(c, "camp")
		"mq2_wall_remembers/reach_beacon":
			if d < 300.0 and not Journey.flags.get("beacon_hum", false):
				Journey.flags["beacon_hum"] = true
				thought(L.BEACON_NEAR)
			if d < float(c["target"].get("radius", 60.0)):
				_run(_beacon_vision)
		"mq2_wall_remembers/defend_beacon":
			_keep_guards("beacon", c, d)
		"mq3_wardens_oath/reach_castle":
			if d < float(c["target"].get("radius", 70.0)):
				thought(MainQuest.lines(L.CASTLE_ARRIVE))
				Journey.complete_step(&"mq3_wardens_oath", "reach_castle")
				toast(L.CASTLE_GUARDED)
			else:
				_keep_guards("castle", c, d, "clear_castle")
		"mq3_wardens_oath/clear_castle":
			_keep_guards("castle", c, d)
		"mq3_wardens_oath/take_sigil":
			_check_pickup(c, "castle")
		_:
			_act_two_step(c, site, p, d)


## A talk or a vision: you can't move, so nothing can hurt you until it is through. `free` when you can walk meanwhile.
func _run(f: Callable, free := false) -> void:
	_busy = true
	if not free:
		_shield(true)
	await f.call()
	_hold_world(false)
	if _grace <= 0.0:
		_shield(false)
	_busy = false


# --------------------------------------------------------------- guardians

## Keeps the guardians a counted step still needs alive near the site: three at most, the rest when those have fallen.
## The first ones are there before you can see the place, busy with it. Later ones, and all at the Beacon, come running
## from somewhere out of the picture.
func _keep_guards(site: String, c: Dictionary, dist: float, step_id := "") -> void:
	NpcBrain.keep_off("story", site_position(site))
	_guards = _guards.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())
	if dist > GUARD_RANGE:
		return
	var quest: StringName = c["quest"]
	if step_id == "":
		step_id = String(c["step"]["id"])
	var step: Dictionary = Journey.quests[String(quest)]["steps"].filter(func(st: Dictionary) -> bool: return st["id"] == step_id)[0]
	var owed := int(step.get("goal", 1)) - int(step.get("count", 0)) - _guards.size()
	_build_ahead(site, mini(owed, 3))
	if not _guards.is_empty() or owed <= 0 or _lull > 0.0:
		return
	var want := mini(owed, 3)
	if _ready_ahead() < want:
		return      # a fifth of a second each, and this looks again every quarter
	_wait += 0.25
	var placed := _place_guards(site, want, quest, step_id)
	if placed.is_empty():
		return
	_wait = 0.0
	if site != _guard_site:
		_guard_site = site
		if site == "beacon":
			toast(L.BEACON_SWARM)


## Built one piece a frame before they are needed, so nothing stops when they come.
func _build_ahead(site: String, count: int) -> void:
	if site != _ahead_site:
		_clear_ahead()
		_ahead_site = site
	_ahead = _ahead.filter(func(m) -> bool: return is_instance_valid(m))
	if _ahead.size() >= count:
		return
	var at := site_position(site)
	var pool: Array = []
	for id in MobCatalog.for_biome(gen.biome_at(at.x, at.z) if gen else 0):
		if MobCatalog.get_def(id).get("temperament", "") != "passive":
			pool.append(id)
	if pool.is_empty():
		pool = [&"hollow_stalker"]
	pool = EconomyBalance.fair_mobs(pool, Vector2(at.x, at.z))
	var spawner := beyond.get_node_or_null("Mobs") as MobSpawner
	var walkers := pool.filter(func(id: StringName) -> bool: return not MobCatalog.get_def(id).get("flying", false))
	while _ahead.size() < count:
		# at the camp the first one is on its feet, over the bedrolls (_over_the_beds)
		var from: Array = walkers if site == "camp" and site != _guard_site and _ahead.is_empty() and not walkers.is_empty() else pool
		var m := Mob.create(from[randi() % from.size()], SITE_LEVEL.get(site, 2))
		m.set_meta("story", true)
		if gen:
			m.ground_height = gen.height_at
		_ahead.append(m)
		if spawner:
			spawner.let_in(m, Callable(), _wings)
		else:
			_wings.add_child(m)


func _ready_ahead() -> int:
	return _ahead.filter(func(m) -> bool: return is_instance_valid(m) and m.get_parent() == _wings).size()


func _clear_ahead() -> void:
	for m in _ahead:
		if is_instance_valid(m) and not m.is_inside_tree():
			m.free()
	_ahead.clear()


func _exit_tree() -> void:
	_hold_world(false)
	_shield(false)
	_clear_ahead()
	_wings.free()


## The first ones stand about the camp or the ruins. Whoever has no such spot, or comes later, starts out of the picture
## and runs in, calling. Returns those that found a spot; the others get theirs on the next look.
func _place_guards(site: String, count: int, quest: StringName, step_id: String) -> Array:
	var spots: Array[Vector3] = []
	var running := false
	var far := Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(site_position(site).x, site_position(site).z)) > 60.0
	if site != "beacon" and (far or site != _guard_site):
		spots = _spots(site, count, false)
	if spots.size() < count:
		spots = _spots(site, count, true)
		running = true
	if spots.size() < count and _wait < 2.0:
		return []
	var fade := spots.is_empty() and _wait > 4.0      # nowhere out of sight at all
	if fade:
		spots = _spots(site, count, true, true)
	var out: Array = []
	for p in spots:
		var m: Mob = _ahead.filter(func(x) -> bool: return x.get_parent() == _wings)[0]
		_ahead.erase(m)
		_wings.remove_child(m)
		var hover: float = float(m.def.get("hover", 3.0)) if m.flying else 0.0
		m.position = p + Vector3(0, 0.3 + hover, 0)
		m.home = p if running else site_position(site)
		var to := player.global_position - p
		m.rotation.y = atan2(-to.x, -to.z) if running else randf() * TAU
		add_child(m)
		if fade:
			m.rig.spawn_in()
		_guards.append(m)
		out.append(m)
		m.died.connect(func(_m: Mob) -> void:
			if _m.fell_to_others():
				return      # a traveller's kill, not yours: another one comes
			# shot from afar before the place was reached: found it all the same
			if MainQuest.at(quest, "find_camp"):
				Journey.complete_step(quest, "find_camp")
			elif MainQuest.at(quest, "reach_castle"):
				Journey.complete_step(quest, "reach_castle")
			Journey.add_step_progress(quest, step_id))
		if not running and site == "camp" and not m.flying:
			_over_the_beds(m)
		if running:
			m.startle_at(player, randf_range(0.5, 0.9))
	return out


var _beds_taken := 0


## Head down in the lost crossers' things, back to the way you come from: "something is picking through it".
func _over_the_beds(m: Mob) -> void:
	var at := site_position("camp")
	var a := LostCamp.BEDS[_beds_taken % 3]
	_beds_taken += 1
	var out := Vector3(cos(a), 0, sin(a))
	var g := _open_ground(at + out * (2.9 + m.collision_size().x), at, false)
	if g == Vector3.INF or (g.distance_to(player.global_position) < 50.0 and _seen(g, get_viewport().get_camera_3d())):
		return
	m.global_position = g + Vector3(0, 0.1, 0)
	m.rotation.y = atan2(out.x, out.z)
	m.home = m.global_position
	m.stay_put = true
	m.picks_over = true


## Places on open ground for `count` guardians that nobody can see them appear at: 50 m away, or outside the picture.
## `near_player` looks round the player (they come running), otherwise round the middle of the site.
func _spots(site: String, count: int, near_player: bool, in_sight := false) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := site_position(site)
	var from := player.global_position
	var cam := get_viewport().get_camera_3d()
	for i in 60:
		if out.size() == count:
			break
		var a := randf() * TAU
		# room for 25 m first; closer only if there is nothing out there, and never under 15
		var r := (randf_range(25.0, 38.0) if i < 40 else randf_range(16.0, 25.0)) if near_player else randf_range(5.0, 14.0)
		var p := (from if near_player else at) + Vector3(cos(a) * r, 0, sin(a) * r)
		if Vector2(p.x - at.x, p.z - at.z).length() > (70.0 if near_player else 38.0):
			continue
		var g := _open_ground(p, at, site == "castle")
		if g == Vector3.INF or out.any(func(o: Vector3) -> bool: return o.distance_to(g) < 3.0):
			continue
		var away := g.distance_to(from)
		if away < 15.0 or (away < 50.0 and not in_sight and _seen(g, cam)):
			continue
		if near_player and site != "castle" and not _clear_run(g, from, i > 50):
			continue
		out.append(g)
	return out


## The ground at p if something could stand there: no rock, tent, wall or tree in the way, not a roof, not water.
func _open_ground(p: Vector3, at: Vector3, inside: bool) -> Vector3:
	var g := _ground(Vector3(p.x, at.y, p.z), 3.0) if inside else _ground(p)
	if inside:
		if absf(g.y - at.y) > 1.5:
			return Vector3.INF
	elif gen and (absf(g.y - gen.height_at(p.x, p.z)) > 0.6 or g.y < BeyondWorldGen.SEA_LEVEL + 0.6 or gen.normal_at(p.x, p.z).y < 0.72):
		return Vector3.INF
	var room := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.0
	room.shape = ball
	room.transform.origin = g + Vector3(0, 1.5, 0)
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(room, 1).is_empty():
		return Vector3.INF
	if inside:      # the same hall as the middle of the site, not the next one
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), g + Vector3(0, 1.5, 0))
		q.exclude = [player.get_rid()] if player is CollisionObject3D else []
		if not space.intersect_ray(q).is_empty():
			return Vector3.INF
	return g


## Where someone waits for you at `at`: the nearest open ground on your side of it, from `off` metres out, with `room` metres
## free all round. Never up on what is built there: the Beacon's own top is 120 m up, the gate on the pass 13.
func _waits_at(at: Vector3, off: float, room: float) -> Vector3:
	var to := player.global_position - at
	var mine := atan2(to.z, to.x)
	for need: float in [room, room * 0.5, 0.0]:
		for r in range(int(off), 61, 3):
			for k in 16:
				var a := mine + (k + 1) / 2 * (1 if k % 2 else -1) * TAU / 16.0
				var g := _open_ground(at + Vector3(cos(a), 0, sin(a)) * r, at, false)
				if g == Vector3.INF:
					continue
				var free := true
				for i in (8 if need > 0.0 else 0):
					var beside := _open_ground(g + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * need, at, false)
					if beside == Vector3.INF or absf(beside.y - g.y) > need * 0.5:
						free = false
						break
				if free:
					return g
	return _ground(player.global_position + to.limit_length(1.0) * -6.0)


## Whether a creature gets from a to b in a straight run: no slope too steep, nothing solid in the way.
func _clear_run(a: Vector3, b: Vector3, slope_only: bool) -> bool:
	if gen == null:
		return true
	if Ways.has_land() and not Ways.clear_walk(a, b):
		return false
	if slope_only:
		return true
	var space := get_world_3d().direct_space_state
	var last := a + Vector3.UP
	for i in range(1, 9):
		var p := a.lerp(b, i / 9.0)
		p.y = gen.height_at(p.x, p.z) + 1.0
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(last, p)).is_empty():
			return false
		last = p
	return true


## Whether any of a creature standing there would be in the picture.
func _seen(g: Vector3, cam: Camera3D) -> bool:
	if cam == null:
		return false
	var side := cam.global_basis.x * 2.0      # a big one's flanks, and a little turn of the head
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3(0, 0.3, 0), Vector3(0, 2.2, 0), side + Vector3.UP, Vector3.UP - side]:
		if not cam.is_position_in_frustum(g + off):
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, g + off)
		q.exclude = [player.get_rid()] if player is CollisionObject3D else []
		if space.intersect_ray(q).is_empty():
			return true
	return false


# ---------------------------------------------------------------- pick-ups

## Builds what the current step needs to see in the world (camp, glowing
## pick-ups) and removes what it no longer needs.
func _ensure_props(c: Dictionary) -> void:
	var quest: StringName = c["quest"]
	if quest == &"mq1_dimming_shard" and not _props.has("camp") and _sites.has("camp"):
		_props["camp"] = _build_camp(site_position("camp"))
	if c["target"].get("kind", "") == "pickup":
		return   # Act II pick-ups are handled by _act_two_step
	var want := ""
	if c["key"] == "mq1_dimming_shard/search_camp":
		want = "camp"
	elif c["key"] == "mq3_wardens_oath/take_sigil":
		want = "castle"
	if want != _pickup_site:
		if is_instance_valid(_pickup):
			_pickup.queue_free()
		_pickup = null
		_pickup_site = want
		if want == "camp":
			# On the fallen canvas.
			var camp: Node3D = _props.get("camp")
			_pickup = _lay_out(LostCamp.journal(), _ground(camp.to_global(LostCamp.JOURNAL_AT) if is_instance_valid(camp) else site_position("camp")))
			thought(L.CAMP_CLEARED)
		elif want == "castle":
			_pickup = _lay_out(LostCamp.sigil(_accent()), site_position("castle"))
			thought(MainQuest.lines(L.CASTLE_CLEARED))


## The player's class colour (ClassCatalog "accent"), for the Sigil's glow.
func _accent() -> Color:
	var info := ClassCatalog.get_info(MainQuest.class_id())
	var c = info.get("accent", Color(0.7, 0.85, 1.0))
	return c if c is Color else Color(0.7, 0.85, 1.0)


func _check_pickup(c: Dictionary, site: String) -> void:
	if not is_instance_valid(_pickup):
		return
	# Let the glow be seen before it can be taken (you may be standing on it).
	if Combat.now_msec() < int(_pickup.get_meta("ready_at", 0)):
		return
	if _pickup.global_position.distance_to(player.global_position) > 2.6:
		return
	_pick_up(site)


func _pick_up(site: String) -> void:
	if is_instance_valid(_pickup):
		_pickup.queue_free()
	_pickup = null
	if site == "camp":
		_run(func() -> void:
			await dialogue.say(MainQuest.lines(L.CAMP_JOURNAL))
			PlayerData.add_item(&"wicks_journal")
			PlayerData.add_item(&"unlit_lantern")
			toast("Received: Wick's Journal, Unlit Lantern")
			Journey.complete_step(&"mq1_dimming_shard", "search_camp")
			thought(L.CAMP_DONE))
	else:
		PlayerData.add_item(&"crown_sigil")
		toast("Received: %s" % MainQuest.crown()["sigil"])
		Journey.complete_step(&"mq3_wardens_oath", "take_sigil")
		thought(MainQuest.lines(L.SIGIL_TAKEN))


## A real thing to take, there to be looked at a moment before it can be.
func _lay_out(thing: Node3D, at: Vector3) -> Node3D:
	thing.name = "StoryPickup"
	thing.set_meta("ready_at", Combat.now_msec() + 2500)
	add_child(thing)
	thing.global_position = at
	return thing


func _make_glow_pickup(at: Vector3, color: Color) -> Node3D:
	var s := Node3D.new()
	s.name = "StoryPickup"
	s.set_meta("ready_at", Combat.now_msec() + 2500)
	add_child(s)
	s.global_position = at
	var gem := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.35, 0.5, 0.35)
	gem.mesh = pm
	gem.position.y = 0.9
	gem.material_override = ArtStyle.glow(color, 3.0)
	s.add_child(gem)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.22
	cm.height = 14.0
	beam.mesh = cm
	beam.position.y = 7.0
	beam.material_override = ArtStyle.glow(color, 2.2)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.position.y = 1.2
	s.add_child(light)
	var tw := s.create_tween().set_loops()
	tw.tween_property(gem, "rotation:y", TAU, 3.0).from(0.0)
	return s


## The lost crossers' camp, put up a little at a time long before you come near.
func _build_camp(at: Vector3) -> Node3D:
	var camp := LostCamp.new()
	camp.name = "LostCamp"
	camp.gen = gen
	camp.beyond = beyond
	camp.player = player
	camp.biome = gen.biome_at(at.x, at.z) if gen else 0
	add_child(camp)
	camp.global_position = at
	camp.raise()
	return camp


# ------------------------------------------------------------ the Beacon

func _beacon_vision() -> void:
	await play_vision(L.VISION, StoryVision.BEACON)
	_tint_player(true)
	await dialogue.say(MainQuest.lines(L.VISION_AFTER))
	Journey.complete_step(&"mq2_wall_remembers", "reach_beacon")
	# The guardians are called out now and arrive once you had time to draw (defend_beacon).
	_lull = LULL
	_guard_site = "beacon"
	toast(L.BEACON_SWARM)
	Journey.quest_changed.connect(_on_defend_progress)


## A vision over the whole screen (StoryVision), at the Beacon, the Ribs and the ending. The world stands still behind
## it and behind the talk that follows, until _run is through: what was near you is where you left it. Nothing can hurt
## you until GRACE seconds later.
func play_vision(lines: Array, plates := []) -> void:
	await _kept_from_harm(StoryVision.tell.bind(self, lines, plates))


## An ending: somebody who is there has the word after it, so the world goes on with the picture.
func play_ending(lines: Array, which: String, lying: int) -> void:
	await _kept_from_harm(StoryVision.tell_ending.bind(self, lines, which, lying))
	_hold_world(false)


func _kept_from_harm(what: Callable) -> void:
	_shield(true)
	_grace = GRACE
	dialogue.hush_hud(true)          # the talk that follows brings it back
	var ctl := player.get_node_or_null("PlayerController")
	if ctl:
		ctl.set_physics_process(false)
	if "move_intent" in player:
		player.move_intent = Vector3.ZERO
		player.wants_sprint = false
	_hold_world(true)
	await what.call()
	if ctl:
		ctl.set_physics_process(true)


## The words go on while the world is held.
func _hold_world(on: bool) -> void:
	WorldHold.hold(self, on)
	if is_instance_valid(dialogue):
		dialogue.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT


func _shield(on: bool) -> void:
	var health := Combat.health_of(player) if is_instance_valid(player) else null
	if health == null or on == _shielded:
		return
	_shielded = on
	health.invulnerable = on


## When the last Beacon guardian falls: the lantern figure on the ridge.
func _on_defend_progress(id: StringName) -> void:
	if id != &"mq2_wall_remembers" or MainQuest.at(&"mq2_wall_remembers", "defend_beacon"):
		return
	if Journey.quest_changed.is_connected(_on_defend_progress):
		Journey.quest_changed.disconnect(_on_defend_progress)
	_tint_player(false)
	_run(_vesper_glimpse, true)


## A figure with a steady lantern on the high ground nearby, gone in a flare.
func _vesper_glimpse() -> void:
	await get_tree().create_timer(1.5, false).timeout
	thought(L.BEACON_CLEARED)
	var at := site_position("beacon")
	var to_player := (player.global_position - at)
	to_player.y = 0.0
	var dir := to_player.normalized() if to_player.length() > 1.0 else Vector3.FORWARD
	# Behind and to the side of the player, up a little if the ground rises.
	var p := _ground(player.global_position + dir.rotated(Vector3.UP, 0.9) * 38.0)
	var v := Vesper.make(self, p, player, true)
	v.display_name = ""      # nobody here knows the name yet
	v.name = "LanternFigure"
	while is_instance_valid(v) and not v.visible:
		await get_tree().process_frame
	if not is_instance_valid(v):
		return
	thought(L.VESPER_GLIMPSE)
	# She waits until you get close or a few seconds pass, then is gone.
	var t := 0.0
	while t < 7.0 and is_instance_valid(player) and player.global_position.distance_to(v.global_position) > 14.0:
		await get_tree().create_timer(0.2, false).timeout
		t += 0.2
	await Vesper.leave(v)
	thought(L.VESPER_GONE)


## While the Beacon's light is in you, your class accent glows a little.
func _tint_player(on: bool) -> void:
	var glow_name := "BeaconGlow"
	var old := player.get_node_or_null(glow_name)
	if not on:
		if old:
			old.queue_free()
		return
	if old:
		return
	var l := OmniLight3D.new()
	l.name = glow_name
	l.light_color = Color(0.65, 0.85, 1.0)
	l.light_energy = 1.6
	l.omni_range = 4.0
	l.position.y = 1.2
	player.add_child(l)


# --------------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 14
	_hud.add_to_group(DeathCard.ASIDE)
	add_child(_hud)
	dialogue = DialogueBox.new()
	add_child(dialogue)


	_tracker = QuestCorner.of(get_parent()).part(Color(0.95, 0.76, 0.42), true)

	_waypoint = Label3D.new()
	_waypoint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_waypoint.no_depth_test = true
	_waypoint.fixed_size = true
	_waypoint.pixel_size = 0.0009
	_waypoint.font_size = 30
	_waypoint.outline_size = 10
	_waypoint.modulate = Color(1, 0.82, 0.42)
	_waypoint.outline_modulate = Color(0.12, 0.06, 0.02, 0.9)
	_waypoint.render_priority = 10
	_waypoint.visible = false
	add_child(_waypoint)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh_tracker() -> void:
	var id := Journey.active_quest_id()
	if id == &"":
		_tracker.put("", "")
		return
	_tracker.put(Journey.quests[String(id)]["title"], Journey.step_label(Journey.current_step(id)))


func _update_waypoint() -> void:
	if player == null:
		return
	if QuestCorner.hidden():
		_waypoint.visible = false
		return
	var c := MainQuest.current()
	var site: String = c.get("target", {}).get("site", "") if not c.is_empty() else ""
	var p := Vector3.ZERO
	var label := ""
	if site != "":
		p = site_position(site)
		label = _site_label(site)
		if is_instance_valid(_pickup):
			p = _pickup.global_position
		elif is_instance_valid(_light):
			p = _light.global_position
			label = "Warden mark" if site == "ribs" else "Lantern light"
		elif is_instance_valid(_claimant) and not Combat.is_dead(_claimant):
			p = _claimant.global_position
			label = L.VESPER
		elif is_instance_valid(_boss) and not _boss.is_dead():
			p = (_boss as Node3D).global_position
			label = String(_boss.get("display_name"))
	elif not c.is_empty() and c["target"].has("npc"):
		# The next step is back home: point at the nearest gate that is open.
		var gate := GateLocks.nearest_open(get_tree(), player.global_position)
		if gate:
			p = gate.global_position
			label = GateLocks.title(StringName(gate.name))
	if p == Vector3.ZERO:
		_waypoint.visible = false
		return
	_waypoint.visible = true
	# The compass (EssentialsHud) reads these to show the quest marker here too.
	_waypoint.set_meta("target", p)
	_waypoint.set_meta("label", label)
	var d := player.global_position.distance_to(p)
	# Far away, float the marker over the horizon line toward the target.
	var show := p + Vector3(0, 6.0, 0)
	if d > 400.0:
		show = player.global_position + (p - player.global_position).normalized() * 400.0 + Vector3(0, 40, 0)
	_waypoint.global_position = show
	_waypoint.text = "▼"   # the words are in the tracker and on the compass
	_waypoint.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.003))


func _site_label(site: String) -> String:
	if site.begins_with("lair:"):
		var lm := MainQuest.lair_landmark(StringName(site.substr(5)))
		return lm if lm != "" else String(MobCatalog.get_def(StringName(site.substr(5))).get("name", "Lair"))
	match site:
		"camp": return "Lost camp"
		"beacon": return "The Beacon"
		"castle": return MainQuest.crown()["castle"]
		"temple": return "The Drowned Temple"
		"caer_vel": return "Ruins of Caer Vel"
		"ribs": return "Titan's Ribs"
		"highcrag": return "Highcrag Pass"
	return ""


## Thought lines at the bottom of the screen (do not stop the player).
## Queued, so lines from back-to-back events never overlap.
func thought(lines: Array) -> void:
	for line: Array in lines:
		Notices.say(line[0], MainQuest.fmt(line[1]), 2.4 + String(line[1]).length() * 0.035)


func toast(text: String) -> void:
	Notices.tell(MainQuest.fmt(text))


# =====================================================================
# Act II: generic steps (MainQuest.TARGETS "kind")
# =====================================================================

const REACH_LINES := {
	"mq5_gardeners_grief/reach_grove": L.GROVE_ARRIVE,
	"mq6_ash_and_oath/reach_hollow": L.HOLLOW_ARRIVE,
	"mq9_titans_ribs/reach_ribs": L.RIBS_ARRIVE,
	"mq10_highcrag/reach_pass": L.PASS_ARRIVE,
	"mq11_beacon/reach_beacon": L.BEACON_RETURN,
}
const PICKUP_LINES := {
	"mq5_gardeners_grief/race_spark": L.SPARK_TAKEN,
	"mq6_ash_and_oath/take_bridle": L.BRIDLE_TAKEN,
	"mq6_ash_and_oath/take_spark": [["", "The Wyrm spark. Odric should see this."]],
}
const BOSS_LINES := {
	&"rootwarden": L.ROOTWARDEN_FALLS,
	&"ashmaw": L.ASHMAW_FALLS,
}

var _light: Node3D
var _vesper: Adventurer
var _rivals: Array = []
var _rivals_key := ""
var _boss: Node
var _boss_wait := 0.0
var _fall_spot := {}         # boss id -> where it died (its spark rises there)
var _act2_pickup_key := ""


func _act_two_step(c: Dictionary, site: String, p: Vector3, d: float) -> void:
	var key: String = c["key"]
	var t: Dictionary = c["target"]
	var step: Dictionary = c["step"]
	match t.get("kind", ""):
		"reach":
			if d < float(t.get("radius", 80.0)):
				thought(MainQuest.lines(REACH_LINES.get(key, [])))
				Journey.complete_step(c["quest"], String(step["id"]))
		"lights":
			_tick_lights(c, p)
		"meet":
			_tick_meet(c, p)
		"rivals":
			_tick_rivals(c, p, int(step.get("goal", 3)) - int(step.get("count", 0)), true)
		"boss":
			_tick_boss(c, p, d)
		"pickup":
			_tick_pickup(c, p)
		"echo":
			_tick_echo(c, p, d)
		"claim":
			_tick_claim(c, p)
		"ending":
			_tick_ending(c, p)


# --- lantern lights ---------------------------------------------------------

## Where light k (0-based) of the chain sits: a line from out in the fen
## toward the temple, wobbling like something that does not walk straight.
func light_position(k: int, goal: int, site := "temple", ring := 0.0) -> Vector3:
	if ring > 0.0:
		# Marks around a site, walking round it.
		var c := site_position(site)
		var a := 0.6 + float(k) * TAU / float(maxi(goal, 1))
		return _ground(c + Vector3(cos(a) * ring, 0, sin(a) * ring), 0.0)
	var temple := site_position("temple")
	var from := temple + Vector3(170, 0, 160)   # south-east of the temple, toward the fen's shafts
	var sp := MainQuest.nearest_spawn(Vector2(temple.x, temple.z))
	if beyond.has_method("spawn_position"):
		var s: Vector3 = beyond.spawn_position(sp)
		if s != Vector3.ZERO and s.distance_to(temple) < 700.0:
			from = temple.lerp(s, 0.6)
	var f := float(k + 1) / float(goal + 1)
	var p := from.lerp(temple, f)
	var side := (temple - from).cross(Vector3.UP).normalized()
	p += side * sin(f * 9.0) * 22.0
	return _ground(p)


func _tick_lights(c: Dictionary, _temple: Vector3) -> void:
	var step: Dictionary = c["step"]
	var t: Dictionary = c["target"]
	var k := int(step.get("count", 0))
	var goal := int(step.get("goal", 5))
	var marks := t.has("ring")
	if not is_instance_valid(_light) or int(_light.get_meta("k", -1)) != k or String(_light.get_meta("key", "")) != c["key"]:
		if is_instance_valid(_light):
			_light.queue_free()
		var at := light_position(k, goal, String(t.get("site", "temple")), float(t.get("ring", 0.0)))
		_light = _make_glow_pickup(at, Color(1.0, 0.78, 0.45) if marks else Color(0.7, 0.95, 1.0))
		_light.set_meta("k", k)
		_light.set_meta("key", c["key"])
		if k == 0 and not marks:
			thought(L.FEN_ARRIVE)
		return
	if _light.global_position.distance_to(player.global_position) < 5.0:
		_light_found(c)


func _light_found(c: Dictionary) -> void:
	if is_instance_valid(_light):
		_light.queue_free()
	_light = null
	var k := int(c["step"].get("count", 0))
	var marks: bool = c["target"].has("ring")
	var found: Array = L.RIB_MARKS if marks else L.LIGHT_FOUND
	if k < found.size():
		thought(found[k])
	Journey.add_step_progress(c["quest"], String(c["step"]["id"]))


# --- Vesper at the temple ---------------------------------------------------

func _tick_meet(c: Dictionary, temple: Vector3) -> void:
	if not is_instance_valid(_vesper):
		_vesper = Vesper.make(self, _ground(temple + Vector3(0, 0, 6)), player)
	if not _vesper.visible or _vesper.global_position.distance_to(player.global_position) > 9.0:
		return
	_run(func() -> void:
		await dialogue.say(MainQuest.lines(L.VESPER_MEET))
		var pick := await dialogue.ask(L.VESPER, MainQuest.fmt(L.VESPER_ASK), L.VESPER_OPTIONS)
		var picks := [&"listened", &"accused", &"warned"]
		var sway := [{"vesper": 1}, {"vesper": -1, "maren": 1}, {"vesper": -1, "odric": 1}]
		MainQuest.choose(&"vesper_offer", picks[pick], sway[pick])
		await dialogue.say(MainQuest.lines([L.VESPER_HOW, L.VESPER_WICK, L.VESPER_WALL][pick]))
		await dialogue.say(MainQuest.lines(L.VESPER_LEAVES))
		await Vesper.leave(_vesper)
		_vesper = null
		Journey.complete_step(c["quest"], "meet_vesper"))


# --- Lanternbound -------------------------------------------------------------

## Keeps `owed` Lanternbound hunting the player. counted = each death moves
## the current step along.
func _tick_rivals(c: Dictionary, at: Vector3, owed: int, counted: bool) -> void:
	_rivals = _rivals.filter(func(n) -> bool: return is_instance_valid(n) and not Combat.is_dead(n))
	if _rivals_key == c["key"] and not _rivals.is_empty():
		return
	if _rivals_key == c["key"] and not counted:
		return   # an uncounted pack comes once
	if owed <= 0:
		return
	_rivals_key = c["key"]
	var shout := {&"mq4_lantern_mirefen": L.AMBUSH, &"mq9_titans_ribs": L.RIBS_WATCHED}
	toast(shout.get(c["quest"], L.SPARK_RACE))
	var quest: StringName = c["quest"]
	var step_id := String(c["step"]["id"])
	var on_death := func() -> void:
		if counted:
			Journey.add_step_progress(quest, step_id)
	var center := player.global_position if counted else at
	var level := int(c["target"].get("level", 2))
	if counted and c["quest"] == &"mq9_titans_ribs":
		on_death = func() -> void:
			Journey.add_step_progress(quest, step_id)
			if not MainQuest.at(quest, step_id):
				thought(L.RIBS_DONE)
	_rivals = Lanternbound.ambush(self, center, mini(owed, 3), player, on_death, 18.0, level)


# --- bosses -----------------------------------------------------------------

func _find_boss(id: StringName, near: Vector3) -> Node:
	for m in get_tree().get_nodes_in_group("mobs"):
		if is_instance_valid(m) and m.get("mob_id") == id and not m.is_dead() and (m as Node3D).global_position.distance_to(near) < 400.0:
			return m
	return null


func _tick_boss(c: Dictionary, lair: Vector3, d: float) -> void:
	var t: Dictionary = c["target"]
	var id: StringName = t["boss"]
	if not is_instance_valid(_boss) or _boss.is_dead() or _boss.get("mob_id") != id:
		_boss = _find_boss(id, lair)
		if _boss:
			_hook_boss(_boss, c)
	if _boss != null or d > 220.0:
		_boss_wait = 0.0
		return
	# The land's own spawner puts bosses in their lairs; if it hasn't (cooldown
	# after a kill, or --no-mobs), the story brings this one back.
	_boss_wait += 0.25
	if _boss_wait < 3.0:
		return
	var b := Mob.create(id, 5)
	if gen:
		b.ground_height = gen.height_at
	b.position = lair + Vector3(0, 0.5, 0)
	b.home = lair
	b.set_meta("story", true)
	add_child(b)
	_boss = b
	_hook_boss(b, c)


func _hook_boss(b: Node, c: Dictionary) -> void:
	if b.has_meta("story_hooked"):
		return
	b.set_meta("story_hooked", true)
	var quest: StringName = c["quest"]
	var step_id := String(c["step"]["id"])
	var t: Dictionary = c["target"]
	b.died.connect(func(m: Mob) -> void:
		if MainQuest.at(quest, step_id):
			_boss_fell(quest, step_id, t, m.global_position))


func _boss_fell(quest: StringName, step_id: String, t: Dictionary, where: Vector3) -> void:
	_fall_spot[t["boss"]] = where
	thought(MainQuest.lines(BOSS_LINES.get(t["boss"], L.BOSS_FALLS)))
	if t.has("spark"):
		PlayerData.add_item(t["spark"])
		toast("Received: %s" % PlayerData.item(t["spark"]).name)
		if quest == &"mq7_frost_dusk_mere" and PlayerData.count_of(&"crown_letters") == 0:
			PlayerData.add_item(&"crown_letters")
			thought(L.LETTERS_FOUND)
	Journey.complete_step(quest, step_id)


const FELLED := ["clear_camp", "clear_castle", "defend_beacon"]
const FOUND := ["search_camp", "take_sigil"]

var _found_for_you := ""


## Is this a step that two can do together (friend_did)?
static func can_share(step_id: String, target: Dictionary) -> bool:
	return target.get("kind", "") in ["lights", "boss", "pickup"] or step_id in FELLED or step_id in FOUND


## The other player did it, near you, and you are at the same step (SharedQuests).
func friend_did(quest: StringName, step_id: String, count: int) -> void:
	var c := MainQuest.current()
	if player == null or c.is_empty() or c["quest"] != quest:
		return
	var now := String(c["step"]["id"])
	if [now, step_id] in [["find_camp", "clear_camp"], ["reach_castle", "clear_castle"]]:      # felled from afar: found it all the same
		Journey.complete_step(quest, now)
	elif now != step_id:
		return
	var t: Dictionary = c["target"]
	match t.get("kind", ""):
		"lights":
			if count > int(c["step"].get("count", 0)):      # not the one you have both just walked up to
				_light_found(c)
		"boss":
			_boss_fell(quest, step_id, t, site_position(t["site"]))
		"pickup":
			_take_pickup(c)
		"":
			if step_id in FELLED:
				Journey.add_step_progress(quest, step_id)
			elif step_id in FOUND:
				_found_for_you = c["key"]      # its words wait until you can read them (_process)


# --- Act II pick-ups ----------------------------------------------------------

func _tick_pickup(c: Dictionary, site_pos: Vector3) -> void:
	var t: Dictionary = c["target"]
	var key: String = c["key"]
	if _act2_pickup_key != key or not is_instance_valid(_pickup):
		if is_instance_valid(_pickup):
			_pickup.queue_free()
		var at := site_pos
		var site: String = t.get("site", "")
		if site.begins_with("lair:") and _fall_spot.has(StringName(site.substr(5))):
			at = _ground(_fall_spot[StringName(site.substr(5))] + Vector3(0, 2.0, 0), 4.0)
		var col := Color(1.0, 0.6, 0.25) if String(t["item"]).begins_with("spark") else Color(1.0, 0.82, 0.45)
		if t["item"] == &"spark_thorn":
			col = Color(0.55, 1.0, 0.45)
		_pickup = _make_glow_pickup(at, col)
		_act2_pickup_key = key
		if int(t.get("rivals", 0)) > 0:
			_tick_rivals(c, at, int(t["rivals"]), false)
		return
	if Combat.now_msec() < int(_pickup.get_meta("ready_at", 0)):
		return
	if _pickup.global_position.distance_to(player.global_position) > 2.6:
		return
	_take_pickup(c)


func _take_pickup(c: Dictionary) -> void:
	var t: Dictionary = c["target"]
	if is_instance_valid(_pickup):
		_pickup.queue_free()
	_pickup = null
	PlayerData.add_item(t["item"])
	toast("Received: %s" % PlayerData.item(t["item"]).name)
	thought(MainQuest.lines(PICKUP_LINES.get(c["key"], [])))
	Journey.complete_step(c["quest"], String(c["step"]["id"]))


# =====================================================================
# Act III: the Ribs, the Claim, the Beacon
# =====================================================================

var _claimant: Node3D        # Vesper as a fighter on Highcrag Pass
var _claim_cooldown := 0.0
var _claim_spoken := false
var _claim_settled := false


# --- the bones remember -------------------------------------------------------

func _tick_echo(c: Dictionary, ribs: Vector3, d: float) -> void:
	if d > 40.0:
		return
	_run(func() -> void:
		await play_vision(L.RIBS_ECHO, StoryVision.RIBS)
		await dialogue.say(MainQuest.lines(L.SIBLING_ASKS))
		var pick := await dialogue.ask(L.SIBLING, MainQuest.fmt(L.SIBLING_ASK), L.SIBLING_OPTIONS)
		var picks := [&"promised", &"truth", &"refused"]
		var sway := [{"odric": 1, "vesper": 1}, {"odric": 1, "maren": 1}, {"vesper": -1}]
		MainQuest.choose(&"sleeper_promise", picks[pick], sway[pick])
		await dialogue.say(MainQuest.lines([L.SIBLING_PROMISE, L.SIBLING_TRUTH, L.SIBLING_REFUSE][pick]))
		Journey.complete_step(c["quest"], String(c["step"]["id"])))


# --- the Claim on Highcrag Pass ----------------------------------------------------

## Vesper as a real fighter (the npc.tscn crosser the rivals use), calm until
## the Claim is invoked. The Claim is an ordinary duel from Combat: ring,
## yield at 1 HP, forfeit if you leave the ring.
func _make_claimant(at: Vector3) -> Node3D:
	var v := Lanternbound.spawn(self, at, null, Callable(), 6, true)
	if v == null:
		return null
	v.set_meta(Combat.KEPT, true)      # what roams the pass leaves the two of them alone
	var cb := v.get_node_or_null("NpcCombatBrain")
	if cb:
		cb.aggression = 0.0
		cb.duel_willingness = 1.0
	var h := Combat.health_of(v)
	if h:
		h.max_health *= 1.5
		h.health = h.max_health
		# Killed outside the Claim (someone hit her before it was invoked).
		h.died.connect(func(k: Node) -> void: _on_claimant_killed(k), CONNECT_ONE_SHOT)
	return v


func _tick_claim(c: Dictionary, pass_pos: Vector3) -> void:
	if _claim_settled:
		return
	if not is_instance_valid(_claimant):
		_claimant = _make_claimant(_waits_at(pass_pos, 0.0, 6.0) + Vector3(0, 0.5, 0))
		if _claimant == null:
			# No fighter scene: the Claim can't be fought, so it is conceded.
			_claim_result(true)
			return
	if Combat.duel_of(_claimant) or Combat.duel_of(player):
		return
	_claim_cooldown -= 0.25
	if _claim_cooldown > 0.0 or Combat.is_dead(_claimant) or not _claimant.visible:
		return
	if _claimant.global_position.distance_to(player.global_position) > 8.0:
		return
	_run(func() -> void:
		var look := player.global_position - _claimant.global_position
		create_tween().tween_property(_claimant, "rotation:y", _claimant.rotation.y + angle_difference(_claimant.rotation.y, atan2(-look.x, -look.z)), 0.35).set_trans(Tween.TRANS_SINE)
		if not _claim_spoken:
			_claim_spoken = true
			await dialogue.say(MainQuest.lines(L.VESPER_PASS))
		var pick := await dialogue.ask(L.VESPER, MainQuest.fmt(L.VESPER_CLAIM_ASK), L.VESPER_CLAIM_OPTIONS)
		if pick != 0:
			await dialogue.say(MainQuest.lines(L.VESPER_NOT_YET))
			_claim_cooldown = 8.0
			return
		if not is_instance_valid(_claimant) or Combat.is_dead(_claimant):
			return
		if not Combat.events.duel_ended.is_connected(_on_claim_ended):
			Combat.events.duel_ended.connect(_on_claim_ended)
		toast(L.CLAIM_BEGINS)
		Combat.start_duel(player, _claimant))


func _on_claim_ended(winner: Node, _loser: Node, d: Dictionary) -> void:
	if d.a != player and d.b != player:
		return
	if d.a != _claimant and d.b != _claimant:
		return
	if Combat.events.duel_ended.is_connected(_on_claim_ended):
		Combat.events.duel_ended.disconnect(_on_claim_ended)
	if winner == player:
		_claim_result(true)
	else:
		_run(func() -> void:
			await get_tree().create_timer(1.2, false).timeout
			await dialogue.say(MainQuest.lines(L.CLAIM_LOST))
			Journey.flags["claims_lost"] = int(Journey.flags.get("claims_lost", 0)) + 1
			_claim_cooldown = 10.0)


func _on_claimant_killed(by: Node) -> void:
	if _claim_settled or not MainQuest.at(&"mq10_highcrag", "win_claim"):
		return
	if not Combat.is_yours(by):      # a fall, the water: no doing of yours, and they come back
		_claimant = null
		return
	_claim_settled = true
	thought(L.CLAIM_BROKEN)
	MainQuest.choose(&"claim", &"broken", {"hask": -2, "vesper": -2})
	_return_spark()
	Journey.complete_step(&"mq10_highcrag", "win_claim")


func _claim_result(won: bool) -> void:
	if _claim_settled or not won:
		return
	_claim_settled = true
	_run(func() -> void:
		await get_tree().create_timer(1.0, false).timeout
		await dialogue.say(MainQuest.lines(L.CLAIM_WON))
		MainQuest.choose(&"claim", &"won", {"vesper": 1, "hask": 1})
		_return_spark()
		if is_instance_valid(_claimant):
			await Vesper.leave(_claimant)
		_claimant = null
		Journey.complete_step(&"mq10_highcrag", "win_claim"))


## The spark Vesper took at the Shrine comes back.
func _return_spark() -> void:
	var id := StringName(String(Journey.flags.get("vesper_took", "spark_frost")))
	if PlayerData.count_of(id) == 0:
		PlayerData.add_item(id)
		toast("Received: %s" % PlayerData.item(id).name)
	Journey.flags["spark_reclaimed"] = true


# --- the Beacon ---------------------------------------------------------------

const ENDING_SWAY := {
	&"dawn": {"vesper": 2, "maren": -1, "odric": -1},
	&"warden": {"odric": 2, "vesper": -2, "maren": 1},
	&"home": {"odric": 1, "maren": 1, "vesper": 1, "hask": 1},
}


func _tick_ending(c: Dictionary, beacon: Vector3) -> void:
	if not is_instance_valid(_vesper):
		_vesper = Vesper.make(self, _waits_at(beacon, 12.0, 2.0), player, true)
	if not _vesper.visible or _vesper.global_position.distance_to(player.global_position) > 10.0:
		return
	_run(func() -> void:
		await dialogue.say(MainQuest.lines(L.VESPER_BEACON))
		var open := MainQuest.endings_open()
		if open.has(&"home"):
			await dialogue.say(MainQuest.lines(L.VESPER_BEACON_THIRD))
		var lying := LongSleep.sleepers()
		var d := {"who": LongSleep.names(lying), "first": PeopleRoster.display(lying[0]) if not lying.is_empty() else ""}
		if not lying.is_empty():
			await dialogue.say(L.VESPER_BEACON_SLEEPERS.map(func(l: Array) -> Array: return [l[0], String(l[1]).format(d)]))
		var names := {&"dawn": L.ENDING_DAWN, &"warden": L.ENDING_WARDEN, &"home": L.ENDING_HOME}
		var options := []
		for e in open:
			options.append(names[e])
		var pick := await dialogue.ask("", MainQuest.fmt(L.ENDING_ASK), options)
		var ending: StringName = open[pick]
		Journey.flags["ending"] = String(ending)
		MainQuest.choose(&"ending", ending, ENDING_SWAY[ending])
		var vision: Array = L.ENDING_VISION[String(ending)].duplicate()
		if not lying.is_empty():
			var k := "dawn_one" if ending == &"dawn" and lying.size() == 1 else "warden_more" if ending == &"warden" and lying.size() > 1 else String(ending)
			vision.append_array(L.VISION_SLEEPERS[k].map(func(s: String) -> String: return s.format(d)))
		await play_ending(vision, String(ending), lying.size())
		await dialogue.say(MainQuest.lines(L.VESPER_AFTER[String(ending)]))
		await Vesper.leave(_vesper)
		_vesper = null
		thought(L.ENDING_GO_HOME)
		Journey.complete_step(c["quest"], String(c["step"]["id"])))
