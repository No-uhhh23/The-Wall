class_name MobSpawner
extends Node3D
## Fills the land beyond with monsters around the player, and keeps the boss lairs.
##
## The land is cut into CELL-sized squares. When the player comes within
## ACTIVE_RADIUS of a cell, it may get a pack of the monsters that live in its
## biome (MobCatalog "biomes"), placed on dry, walkable ground, more often than
## not beside a trail if one crosses the cell. Cells beyond CELL_GONE are
## emptied again. Small cells close by, rather than wide ones far out: you meet
## many, and few stand where you would never see them (tests/mob_density_test.gd). A cleared cell stays empty for
## RESPAWN_TIME seconds. Monsters get tougher the further you go from the first
## gate (EconomyBalance.zone_t), which starts gentle for new players.
##
## Hook (one line in beyond.gd, after the player exists):
##     MobSpawner.attach(self)
## Run the beyond scene with  -- --no-mobs  to turn monsters off.

const CELL := 100.0
const ACTIVE_RADIUS := 215.0
const CELL_GONE := 275.0           # cells this far behind you are emptied
const DESPAWN_RADIUS := 420.0      # and bosses, garrisons and keepers here
const MAX_MOBS := 54
const BY_TRAIL := 0.65             # chance that a pack keeps near the trail through its cell ...
const TRAIL_SIDE := Vector2(16.0, 38.0)   # ... this far to one side of it
const APART := 42.0                # packs stand at least this far from one another
const SAFE_RADIUS := 70.0          # no monsters this close to a way-back shaft
const NOT_IN_VIEW := 50.0           # a pack never appears closer than this
const RESPAWN_TIME := 240.0
const START_RESPAWN := 90.0        # the first area, for new players
const BOSS_RESPAWN_TIME := 900.0
const BOSS_RADIUS := 330.0
const PACK_CHANCE := 0.9
const GARRISON_RADIUS := 240.0     # castles fill with their garrison inside this
const GARRISON_RESPAWN := 600.0
const BOSS_BAR_RANGE := 70.0
const WORLD_TIME_PATH := "res://scripts/time/world_time.gd"

const Bands := preload("res://scripts/net/bands.gd")

static var _world_time: GDScript = null

var gen: BeyondWorldGen
var player: Node3D
var safe_points: Array = []       # Vector2 xz
var clear_points: Array = []      # [Vector2 xz, radius]

var _cells := {}                  # Vector2i -> Array[Mob]
var _by_trail := {}               # Vector2i -> PackedVector2Array: the trail points in that cell
var _cleared := {}                # Vector2i -> time when it may refill
var squads: Node3D                # wandering warbands (mob_squads.gd), null without trails
var _bosses := {}                 # id -> Mob
var _waiting: Array = []          # [Mob, Callable] on their way in, one each frame
var _models := {}                 # path -> the sculpted model, read beforehand
var _asked := ""                  # the model being read now
var _boss_dead_until := {}        # id -> time
var _lairs := {}                  # id -> Vector3
var _tick := 0.0
var _time := 0.0
var landmarks_node: Node3D
var _built_lairs := {}             # boss id -> true when its lair is a built place (floors, not terrain)
const OWN_LEAST := 3
var _garrisons: Array = []        # {name, pos: Vector3, spots: Array, mobs: Array, until: float}
var _pois: Array = []             # smaller places (BeyondStructures): {name, pos, kind, radius, mobs, until}
var _pois_read := false
var _rays: Array = []             # sailing along the brink (RimLife)
const POI_RADIUS := 200.0
const POI_RESPAWN := 600.0
var _bar: CanvasLayer
var _bar_name: Label
var _bar_fill: ColorRect
var _bar_back: ColorRect
var _bar_boss: Mob


## Adds a spawner to the beyond scene. Returns it (or null with --no-mobs).
static func attach(beyond: Node3D) -> MobSpawner:
	if "--no-mobs" in OS.get_cmdline_user_args():
		return null
	var s := MobSpawner.new()
	s.name = "Mobs"
	s.gen = beyond.gen
	s.player = beyond.player
	var spawns := beyond.get_node_or_null("Spawns")
	if spawns:
		for m: Node3D in spawns.get_children():
			s.safe_points.append(Vector2(m.global_position.x, m.global_position.z))
	var landmarks := beyond.get_node_or_null("Landmarks")
	if landmarks:
		s.landmarks_node = landmarks
		for l: Node3D in landmarks.get_children():
			if String(l.name).begins_with("FloatingIsland"):
				continue  # up in the air: the ground under it is fair game
			s.clear_points.append([Vector2(l.global_position.x, l.global_position.z), 75.0 if l.get_meta("landmark_kind", "") == "castle" else 60.0])
			if l.has_meta("garrison_spots"):
				s._garrisons.append({"name": l.get_meta("landmark_name", l.name), "pos": l.global_position,
					"spots": l.get_meta("garrison_spots"), "high": l.get_meta("garrison_high", []), "mobs": [], "until": -1.0})
	for t: String in BeyondWorldGen.TOWNS:
		s.clear_points.append([BeyondWorldGen.TOWNS[t][0], 115.0])
	for k: StringName in BeyondPlaces.PLACES:
		var place: Dictionary = BeyondPlaces.PLACES[k]
		if place.kind != "pass":
			s.clear_points.append([place.xz, float(place.radius) + 8.0])
	s.clear_points.append_array(RimLife.QUIET)
	for c: Array in HiddenMounts.clearings():
		s.clear_points.append([c[0], float(c[1]) + 14.0])
	for c: Array in beyond.wonders.clearings():   # nobody lies in wait inside a wonder
		s.clear_points.append([c[0], float(c[1]) + 14.0])
	for e: Dictionary in (beyond.trails.edges if beyond.get("trails") else []):
		for p: Vector2 in e.pts:
			var c := Vector2i((p / CELL).floor())
			if not s._by_trail.has(c):
				s._by_trail[c] = PackedVector2Array()
			s._by_trail[c].append(p)
	beyond.add_child(s)
	s.squads = load("res://scripts/mobs/mob_squads.gd").attach(beyond, s)   # warbands on the trails
	load("res://scripts/mobs/filch_visits.gd").attach(beyond, s)   # the thief with the sack
	return s


func _ready() -> void:
	for id: StringName in HiddenMounts.LAIRS:
		var at: Vector2 = HiddenMounts.LAIRS[id].at
		_lairs[id] = Vector3(at.x, gen.height_at(at.x, at.y), at.y)
	for id in MobCatalog.bosses():
		var d: Dictionary = MobCatalog.MOBS[id]
		var lair: Dictionary = d.get("lair", {})
		if lair.has("landmark"):
			var l: Node3D = null
			if landmarks_node and landmarks_node.has_method("find_landmark"):
				l = landmarks_node.find_landmark(String(lair.landmark))
			if l:
				_lairs[id] = l.get_meta("boss_spot", l.global_position)
				_built_lairs[id] = true
			continue
		var near: StringName = lair.get("near", &"")
		if not BeyondTravel.SPAWNS.has(near):
			continue
		var xz: Vector2 = BeyondTravel.SPAWNS[near].xz + lair.get("offset", Vector2.ZERO)
		xz = gen.find_flat(xz, 80.0, 2.0)
		_lairs[id] = Vector3(xz.x, gen.height_at(xz.x, xz.y), xz.y)


func _physics_process(delta: float) -> void:
	_time += delta
	_tick -= delta
	if _tick > 0.0 or player == null or not is_instance_valid(player):
		return
	_tick = 0.5
	var p := player.global_position
	var pc := _cell_of(p)
	var reach := int(ceil(ACTIVE_RADIUS / CELL))
	# Fill nearby cells, the nearest first.
	var empty: Array = []
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var c := pc + Vector2i(dx, dz)
			if _cells.has(c):
				continue
			if _cell_centre(c).distance_to(Vector2(p.x, p.z)) > ACTIVE_RADIUS:
				continue
			if _time < float(_cleared.get(c, -1.0)) or Bands.taken(_cell_key(c)):
				continue
			empty.append(c)
	if not empty.is_empty():
		var far := func(c: Vector2i) -> float: return _cell_centre(c).distance_squared_to(Vector2(p.x, p.z))
		empty.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far.call(a) < far.call(b))
		for c: Vector2i in empty:
			if count() >= MAX_MOBS:
				break
			_populate(c)
	# Empty far cells.
	for c: Vector2i in _cells.keys():
		if _cell_centre(c).distance_to(Vector2(p.x, p.z)) > CELL_GONE:
			for m in _cells[c]:
				if is_instance_valid(m) and not m.is_dead():
					Bands.let_go(m)
			_cells.erase(c)
		elif _cleared.has(c) and _time >= float(_cleared[c]):
			_cells.erase(c)      # rested long enough: the next tick refills it
			_cleared.erase(c)
	_update_bosses(p)
	_update_garrisons(p)
	_update_pois(p)
	RimLife.flights(self, p, _rays)


func _process(_delta: float) -> void:
	_let_one_in()
	_update_boss_bar()


func _exit_tree() -> void:
	for w: Array in _waiting:   # not in the tree, so nobody else would free them
		if is_instance_valid(w[0]) and not w[0].is_inside_tree():
			w[0].free()
	_waiting.clear()


## Puts a monster into the world, one after another and each built over five
## frames (Mob.build_next): a whole pack or garrison at once stops the picture. Its model is read on another
## thread first. `ready` is called once it stands there. Until then it is not
## in the tree, so look at is_inside_tree() before asking where it is.
func let_in(m: Mob, ready := Callable(), to: Node = self, first := false) -> void:
	if first:      # somebody is on the way to it
		_waiting.push_front([m, ready, to])
	else:
		_waiting.append([m, ready, to])


## Nobody is on the way in any more.
func all_in() -> bool:
	return _waiting.is_empty()


## Those on the way in: not in the land yet, so in no group.
func waiting() -> Array:
	return _waiting.map(func(w: Array) -> Variant: return w[0])


func _let_one_in() -> void:
	while not _waiting.is_empty():
		var m = _waiting[0][0]
		if not is_instance_valid(m) or m.is_queued_for_deletion() or not is_instance_valid(_waiting[0][2]):
			_waiting.pop_front()
			continue
		var path := MobBody.path_of(MobCatalog.get_def(m.mob_id))
		if not _models.has(path):
			if _asked != path:
				_asked = path
				if ResourceLoader.exists(path) and Reads.ask(path) == OK:
					return
			elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			_models[path] = ResourceLoader.load_threaded_get(path) if ResourceLoader.exists(path) else null
			_asked = ""
		if (m as Mob)._built < 4:      # a piece a frame, then into the world
			(m as Mob).build_next()
			return
		var next: Array = _waiting.pop_front()
		(next[2] as Node).add_child(m)
		var ready: Callable = next[1]
		if ready.is_valid():
			ready.call()
		return


## Live monsters.
func count() -> int:
	var n := 0
	for c in _cells:
		for m in _cells[c]:
			if is_instance_valid(m) and not m.is_dead():
				n += 1
	return n


## All monsters this spawner has out (including corpses).
func all_mobs() -> Array:
	var out: Array = []
	for c in _cells:
		for m in _cells[c]:
			if is_instance_valid(m) and m.is_inside_tree():
				out.append(m)
	for id in _bosses:
		if is_instance_valid(_bosses[id]) and _bosses[id].is_inside_tree():
			out.append(_bosses[id])
	for g in _garrisons:
		for m in g.mobs:
			if is_instance_valid(m) and m.is_inside_tree():
				out.append(m)
	for m in _rays:
		if is_instance_valid(m) and m.is_inside_tree():
			out.append(m)
	if squads:
		out.append_array(squads.all_mobs())
	return out


func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _cell_centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _populate(c: Vector2i) -> void:
	var list: Array = []
	_cells[c] = list
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.x, c.y, int(_time / RESPAWN_TIME)])
	# Small packs in the first area, but always one to find.
	if rng.randf() > PACK_CHANCE and not EconomyBalance.is_start_area(_cell_centre(c)):
		return
	# A few tries to find walkable ground in the cell (mountain cells are mostly cliff).
	var centre := Vector2.INF
	var trail: PackedVector2Array = _by_trail.get(c, PackedVector2Array())
	var beside := not trail.is_empty() and rng.randf() < BY_TRAIL
	for attempt in 12:
		var c2 := _cell_centre(c) + Vector2(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.42, 0.42)) * CELL
		if beside and attempt < 8:
			c2 = trail[rng.randi() % trail.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(TRAIL_SIDE.x, TRAIL_SIDE.y)
		if not gen.on_land(c2.x, c2.y, 120.0):
			continue
		if player and c2.distance_to(Vector2(player.global_position.x, player.global_position.z)) < NOT_IN_VIEW:
			continue
		if _spot_ok(c2) and not _crowded(c2):
			centre = c2
			break
	if centre == Vector2.INF:
		return
	var biome := gen.biome_at(centre.x, centre.y)
	var start := EconomyBalance.is_start_area(centre)
	var weights := {}
	if start:
		weights = EconomyBalance.START_MOBS
	else:
		for cid in EconomyBalance.fair_mobs(MobCatalog.for_biome(biome), centre):
			weights[cid] = float(MobCatalog.MOBS[cid].get("weight", 1.0))
	var round_land := {} if start else RimLife.weights(gen, centre, night_amount())
	if not round_land.is_empty():
		weights = {}
		for cid in EconomyBalance.fair_mobs(round_land.keys(), centre):
			weights[cid] = round_land[cid]
	if weights.is_empty():
		return
	var total := 0.0
	for cid in weights:
		total += float(weights[cid])
	var pick := rng.randf() * total
	var id: StringName = weights.keys()[0]
	for cid in weights:
		pick -= float(weights[cid])
		if pick <= 0.0:
			id = cid
			break
	var d: Dictionary = MobCatalog.MOBS[id]
	var pack: Array = d.get("pack", [1, 1])
	var n := rng.randi_range(int(pack[0]), int(pack[1]))
	var level := level_at(centre, rng.randi_range(-1, 1))
	# Night (day/night thread's WorldTime): bigger packs, a level tougher.
	var night := night_amount()
	if start:
		n = 1 if d.get("flying", false) else rng.randi_range(1, EconomyBalance.START_PACK_MAX)
	elif night > 0.5:
		if int(pack[1]) > 1 or rng.randf() < 0.5:
			n += 1
		level += 1
	var many: Array = []
	many.resize(n)
	many.fill(id)
	n = EconomyBalance.fair_pack(many, centre).size()
	var calm := EconomyBalance.is_calm_area(centre)
	var home := Vector3(centre.x, gen.height_at(centre.x, centre.y), centre.y)
	for i in n:
		var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 4.0 + n * 2.0)
		var xz := centre + off
		if not _spot_ok(xz):
			xz = centre
		var m := Mob.create(id, level)
		m.ground_height = gen.height_at
		var y := gen.height_at(xz.x, xz.y) + 0.3
		if d.get("flying", false):
			y += float(d.get("hover", 3.0))
		m.position = Vector3(xz.x, y, xz.y)
		m.rotation.y = rng.randf() * TAU
		m.home = home
		m.elite = "" if calm else roll_elite(rng, level, night)
		m.set_meta(Bands.BAND, _cell_key(c))
		list.append(m)
		m.died.connect(_on_died.bind(c))
	if not round_land.is_empty():
		RimLife.settle(gen, list, centre, rng)
		var den := Vector2(list[0].home.x, list[0].home.z)
		if den != centre and _crowded(den, list):   # somebody lives there already
			for m: Mob in list:
				m.free()
			list.clear()
	for m: Mob in list:
		let_in(m)


## One monster in ~14 is an elite (more by night and in harder lands): a
## named affix, an aura, twice the loot. Returns "" for an ordinary one.
static func roll_elite(rng: RandomNumberGenerator, level: int, night: float) -> String:
	var chance := 0.07 + clampf(level / 40.0, 0.0, 1.0) * 0.06 + (0.05 if night > 0.5 else 0.0)
	if rng.randf() >= chance:
		return ""
	var keys := Mob.ELITES.keys()
	return String(keys[rng.randi() % keys.size()])


## Another pack (not `own`) lives closer than APART.
func _crowded(xz: Vector2, own: Array = []) -> bool:
	for pack: Array in _cells.values():
		if is_same(pack, own):
			continue
		for m in pack:
			if is_instance_valid(m) and not m.is_dead() and Vector2(m.home.x, m.home.z).distance_squared_to(xz) < APART * APART:
				return true
	return false


func _spot_ok(xz: Vector2) -> bool:
	if gen.height_at(xz.x, xz.y) < BeyondWorldGen.SEA_LEVEL + 0.6:
		return false
	if gen.normal_at(xz.x, xz.y).y < 0.72:
		return false
	for s in safe_points:
		if (s as Vector2).distance_to(xz) < SAFE_RADIUS:
			return false
	for cp in clear_points:
		if (cp[0] as Vector2).distance_to(xz) < float(cp[1]):
			return false
	return true


## 0 by day, 1 at full night. Reads WorldTime (scripts/time/) if it exists, so
## the spawner still works in tests or builds without the day/night cycle.
static func night_amount() -> float:
	if _world_time == null:
		if not ResourceLoader.exists(WORLD_TIME_PATH):
			return 0.0
		_world_time = load(WORLD_TIME_PATH)
	return float(_world_time.night_amount())


## Monsters match your level inside each region's band: 1..12 around the
## first gate, rising to 13..40 in the lands farthest from it (EconomyBalance).
func level_at(xz: Vector2, jitter := 0) -> int:
	return EconomyBalance.mob_level(EconomyBalance.zone_t(xz), -1, jitter)


func _on_died(_mob: Mob, c: Vector2i) -> void:
	if not _cells.has(c):
		return
	for m in _cells[c]:
		if is_instance_valid(m) and not m.is_dead():
			return
	_cleared[c] = _time + (START_RESPAWN if EconomyBalance.is_start_area(_cell_centre(c)) else RESPAWN_TIME)


func _update_bosses(p: Vector3) -> void:
	for id in _lairs:
		var lair: Vector3 = _lairs[id]
		var near := Vector2(lair.x, lair.z).distance_to(Vector2(p.x, p.z)) < BOSS_RADIUS
		if _bosses.has(id) and not is_instance_valid(_bosses[id]):   # gone some other way (a mount taken)
			_bosses.erase(id)
		var b: Mob = _bosses.get(id)
		var kept: bool = HiddenMounts.LAIRS.has(id)
		if kept and b == null and not HiddenMounts.at_home(id):
			continue
		if near and b == null and _time >= float(_boss_dead_until.get(id, -1.0)) and not Bands.taken("b:" + String(id)):
			b = Mob.create(id, EconomyBalance.boss_level(EconomyBalance.zone_t(Vector2(lair.x, lair.z))))
			if not _built_lairs.has(id):
				b.ground_height = gen.height_at
			b.position = lair + Vector3(0, 0.5, 0)
			b.home = lair
			b.set_meta(Bands.BAND, "b:" + String(id))
			if kept:
				b.rotation.y = float(HiddenMounts.LAIRS[id].yaw)
			let_in(b, HiddenMounts.meet.bind(b, get_parent()) if kept else Callable())
			_bosses[id] = b
			if not kept:
				b.died.connect(func(_m: Mob) -> void: _boss_dead_until[id] = _time + BOSS_RESPAWN_TIME)
		elif not near and b != null and Vector2(lair.x, lair.z).distance_to(Vector2(p.x, p.z)) > DESPAWN_RADIUS and (kept or not b.is_dead()):
			Bands.let_go(b)
			_bosses.erase(id)


## Where each boss lives (for maps and quests).
func lair_positions() -> Dictionary:
	return _lairs.duplicate()


# --- Castle garrisons --------------------------------------------------------

## Castles (landmarks with garrison_spots) fill with revenants when the player
## comes near: archers up on the walls and gate towers, swordsmen in the
## courtyard and the hall. A cleared castle stays empty for GARRISON_RESPAWN s.
func _update_garrisons(p: Vector3) -> void:
	for g: Dictionary in _garrisons:
		var c: Vector3 = g.pos
		var d := Vector2(c.x, c.z).distance_to(Vector2(p.x, p.z))
		var alive := 0
		for m in g.mobs:
			if is_instance_valid(m) and not m.is_dead():
				alive += 1
		if d < GARRISON_RADIUS and (g.mobs as Array).is_empty() and _time >= float(g.until) and not Bands.taken("g:" + String(g.name)):
			_fill_garrison(g)
		elif d > DESPAWN_RADIUS and not (g.mobs as Array).is_empty():
			for m in g.mobs:
				if is_instance_valid(m):
					Bands.let_go(m)
			g.mobs = []
		elif not (g.mobs as Array).is_empty() and alive == 0:
			g.until = _time + GARRISON_RESPAWN
			var all_gone := true
			for m in g.mobs:
				if is_instance_valid(m):
					all_gone = false
			if all_gone:
				g.mobs = []


## One above the land they stand in; at your own crown's castle no stronger than you, until you have its Sigil
## (MainQuest is read at run time: it names autoloads).
static func garrison_level(landmark: String, xz: Vector2) -> int:
	var level := EconomyBalance.mob_level(EconomyBalance.zone_t(xz)) + 1
	return mini(level, maxi(PlayerData.level, OWN_LEAST)) if load("res://scripts/story/main_quest.gd").own_castle(landmark) else level


func _fill_garrison(g: Dictionary) -> void:
	var c: Vector3 = g.pos
	var level := garrison_level(String(g.name), Vector2(c.x, c.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(g.name), int(_time / GARRISON_RESPAWN)])
	var list: Array = []
	var highs: Array = g.get("high", [])
	for i in (g.spots as Array).size():
		var spot: Vector3 = g.spots[i]
		# archers on the walls and towers (a castle's upper court is high ground, not a wall)
		var high: bool = highs[i] if i < highs.size() else spot.y > c.y + 3.0
		var id: StringName = &"revenant_archer" if high else &"revenant"
		if not high and rng.randf() < 0.3:
			id = &"revenant_archer"
		elif not high and rng.randf() < 0.35:
			id = &"revenant_shieldbearer"
		var m := Mob.create(RimLife.garrison_kind(String(g.name), id), level)
		spot = RimLife.elbow_room(self, spot, c)
		if high:
			spot = RimLife.at_parapet(self, spot, c)
			m.lookout = true
		m.position = spot + Vector3(0, 0.4, 0)
		m.home = spot
		RimLife.post(m, c, high, rng)
		m.stay_put = true
		m.set_meta(Bands.BAND, "g:" + String(g.name))
		let_in(m)
		list.append(m)
	g.mobs = list


# --- Smaller places (camps, watchtowers, forts, dig sites...) ---------------

## Every BeyondStructures place (group "beyond_pois") gets keepers fitting its
## kind and region when the player comes within POI_RADIUS: fort ruins and
## watchtowers hold revenants (shieldbearers, archers), camps and dig sites
## the region's raiders, shrines and cairns a guardian beast. The strongest
## of each band is often an elite. Cleared places refill after POI_RESPAWN s.
func _update_pois(p: Vector3) -> void:
	if not _pois_read:
		_pois_read = true
		for n in get_tree().get_nodes_in_group("beyond_pois"):
			if n is Node3D:
				_pois.append({"name": String(n.get_meta("poi_name", n.name)), "pos": (n as Node3D).global_position,
					"kind": String(n.get_meta("poi_kind", "camp")), "radius": float(n.get_meta("poi_radius", 18.0)),
					"mobs": [], "until": -1.0})
	for g: Dictionary in _pois:
		var c: Vector3 = g.pos
		var d := Vector2(c.x, c.z).distance_to(Vector2(p.x, p.z))
		var alive := 0
		var any := false
		for m in g.mobs:
			if is_instance_valid(m):
				any = true
				if not m.is_dead():
					alive += 1
		if d < POI_RADIUS and (g.mobs as Array).is_empty() and _time >= float(g.until) and count() < MAX_MOBS + 12 and not Bands.taken(_poi_key(g)):
			_fill_poi(g)
		elif d > DESPAWN_RADIUS and not (g.mobs as Array).is_empty():
			for m in g.mobs:
				if is_instance_valid(m):
					Bands.let_go(m)
			g.mobs = []
		elif not (g.mobs as Array).is_empty() and alive == 0:
			g.until = _time + POI_RESPAWN
			if not any:
				g.mobs = []


## Which monsters keep a place of this kind in this biome: [id, ...]. With `at`,
## only ones a green player can stand up to there.
func poi_keepers(kind: String, biome: int, rng: RandomNumberGenerator, at := Vector2.INF) -> Array:
	if at != Vector2.INF and EconomyBalance.is_start_area(at):
		var ids: Array = EconomyBalance.START_MOBS.keys()
		var keeper: StringName = ids[rng.randi() % ids.size()]
		return [keeper] if kind in ["shrine", "cairn"] else [keeper, keeper]
	match kind:
		"fort_ruin", "watchtower":
			var out: Array = [&"revenant_shieldbearer", &"revenant_archer", &"revenant"]
			if kind == "fort_ruin":
				out.append(&"revenant_archer" if rng.randf() < 0.5 else &"revenant")
			return out if at == Vector2.INF else EconomyBalance.fair_mobs(out, at)
	var choices := MobCatalog.for_biome(biome)
	var round_land := {} if at == Vector2.INF else RimLife.weights(gen, at, 0.0)
	if not round_land.is_empty():
		choices = round_land.keys().filter(func(i: StringName) -> bool: return float(MobCatalog.MOBS[i].get("shy", 0.0)) == 0.0)
		if kind == "camp" and &"sandscale_raider" in choices:
			choices = [&"sandscale_raider"]
	if at != Vector2.INF:
		choices = EconomyBalance.fair_mobs(choices, at)
	if choices.is_empty():
		return []
	var tough: Array = choices.duplicate()
	tough.sort_custom(func(a, b) -> bool: return float(MobCatalog.MOBS[a].get("health", 50)) > float(MobCatalog.MOBS[b].get("health", 50)))
	match kind:
		"shrine", "cairn":
			return [tough[0]]                       # one big guardian
		_:
			var id: StringName = choices[rng.randi() % choices.size()]
			var pack: Array = MobCatalog.MOBS[id].get("pack", [1, 2])
			var out: Array = []
			for i in clampi(rng.randi_range(int(pack[0]), int(pack[1])) + 1, 2, 4):
				out.append(id)
			return out


func _fill_poi(g: Dictionary) -> void:
	var c: Vector3 = g.pos
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(g.name), int(_time / POI_RESPAWN)])
	var biome := gen.biome_at(c.x, c.z)
	var here := Vector2(c.x, c.z)
	var start := EconomyBalance.is_start_area(here)
	var calm := EconomyBalance.is_calm_area(here)
	var ids := EconomyBalance.fair_pack(poi_keepers(String(g.kind), biome, rng, here), here)
	var level := level_at(here) + EconomyBalance.guard_levels(here, 1)
	var night := night_amount()
	var list: Array = []
	for i in ids.size():
		var id: StringName = ids[i]
		var ang := TAU * float(i) / maxf(ids.size(), 1) + rng.randf() * 0.5
		var xz := Vector2(c.x, c.z) + Vector2.from_angle(ang) * float(g.radius) * rng.randf_range(0.25, 0.6)
		var m := Mob.create(id, level)
		m.ground_height = gen.height_at
		var y := gen.height_at(xz.x, xz.y) + 0.4
		if MobCatalog.MOBS[id].get("flying", false):
			y += float(MobCatalog.MOBS[id].get("hover", 3.0))
		m.position = Vector3(xz.x, y, xz.y)
		m.rotation.y = rng.randf() * TAU
		m.home = Vector3(xz.x, y, xz.y)
		if calm:
			pass
		elif i == 0 and rng.randf() < 0.35:
			var keys := Mob.ELITES.keys()
			m.elite = String(keys[rng.randi() % keys.size()])
		elif i > 0:
			m.elite = roll_elite(rng, level, night)
		if String(g.kind) in ["fort_ruin", "watchtower"]:
			m.stay_put = true
		m.set_meta(Bands.BAND, _poi_key(g))
		list.append(m)
	if String(g.kind) == "camp" and not start and ids.all(func(i: StringName) -> bool: return i == &"sandscale_raider"):
		RimLife.make_camp(list, c, float(g.radius), gen)
	for m: Mob in list:
		let_in(m)
	g.mobs = list


## The smaller places and who keeps them (maps and tests).
func poi_sites() -> Array:
	return _pois


## Where each castle's garrison stands (for maps and tests).
func garrison_sites() -> Array:
	return _garrisons


# --- Two players in one land (scripts/net/shared_mobs.gd) ---------------------

static func _cell_key(c: Vector2i) -> String:
	return "c:%d,%d" % [c.x, c.y]


static func _poi_key(g: Dictionary) -> String:
	return "p:%s@%d,%d" % [g.name, roundi(g.pos.x), roundi(g.pos.z)]


## Every band this spawner has out, or knows to be beaten for now.
func held() -> Array:
	var out: Array = _cells.keys().map(_cell_key)
	for id: StringName in _lairs:
		if _bosses.has(id) or _time < float(_boss_dead_until.get(id, -1.0)):
			out.append("b:" + String(id))
	for g: Dictionary in _garrisons:
		if not (g.mobs as Array).is_empty() or _time < float(g.until):
			out.append("g:" + String(g.name))
	for g: Dictionary in _pois:
		if not (g.mobs as Array).is_empty() or _time < float(g.until):
			out.append(_poi_key(g))
	return out


## The other player's game has this band now (`beaten`: it fell there). It is not filled here in its place.
func lose(key: String, beaten: bool) -> void:
	if key.begins_with("c:"):
		var n := key.substr(2).split_floats(",")
		var c := Vector2i(int(n[0]), int(n[1]))
		_cells.erase(c)
		if beaten:
			_cleared[c] = _time + (START_RESPAWN if EconomyBalance.is_start_area(_cell_centre(c)) else RESPAWN_TIME)
	elif key.begins_with("b:"):
		var id := StringName(key.substr(2))
		_bosses.erase(id)
		if beaten and not HiddenMounts.LAIRS.has(id):
			_boss_dead_until[id] = _time + BOSS_RESPAWN_TIME
	for g: Dictionary in _garrisons:
		if key == "g:" + String(g.name):
			g.mobs = []
			g.until = _time + GARRISON_RESPAWN if beaten else -1.0
	for g: Dictionary in _pois:
		if key == _poi_key(g):
			g.mobs = []
			g.until = _time + POI_RESPAWN if beaten else -1.0


# --- Boss health bar ---------------------------------------------------------

## A big bar at the top of the screen while a boss is fighting the player.
func _update_boss_bar() -> void:
	var boss: Mob = null
	if player and is_instance_valid(player):
		var best := BOSS_BAR_RANGE
		for id in _bosses:
			if not is_instance_valid(_bosses[id]):
				continue
			var b: Mob = _bosses[id]
			if not b.is_inside_tree() or b.is_dead() or b.fight != null:   # fights draw their own bar
				continue
			if b.state in [Mob.State.ALERT, Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER]:
				var d := b.global_position.distance_to(player.global_position)
				if d < best:
					best = d
					boss = b
	if boss == null:
		if _bar:
			_bar.visible = false
		_bar_boss = null
		return
	if _bar == null:
		_build_bar()
	_bar.visible = true
	if boss != _bar_boss:
		_bar_boss = boss
		_bar_name.text = boss.display_name
	var f := clampf(boss.health / maxf(boss.max_health, 1.0), 0.0, 1.0)
	_bar_fill.size.x = _bar_back.size.x * f


func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.name = "BossBar"
	_bar.layer = 5
	_bar.add_to_group(DeathCard.ASIDE)
	add_child(_bar)
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-360, 28)
	box.size = Vector2(720, 60)
	_bar.add_child(box)
	_bar_name = Label.new()
	_bar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_name.size = Vector2(720, 30)
	_bar_name.add_theme_font_size_override("font_size", 24)
	_bar_name.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	_bar_name.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.12))
	_bar_name.add_theme_constant_override("outline_size", 6)
	box.add_child(_bar_name)
	var frame := ColorRect.new()
	frame.color = Color(0.85, 0.66, 0.3)   # gold trim
	frame.position = Vector2(-3, 33)
	frame.size = Vector2(726, 18)
	box.add_child(frame)
	_bar_back = ColorRect.new()
	_bar_back.color = Color(0.1, 0.07, 0.12)
	_bar_back.position = Vector2(0, 36)
	_bar_back.size = Vector2(720, 12)
	box.add_child(_bar_back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.62, 0.08, 0.12)  # crimson
	_bar_fill.position = Vector2(0, 36)
	_bar_fill.size = Vector2(720, 12)
	box.add_child(_bar_fill)
