class_name Wonders
extends Node3D
## The wonders of the land beyond: strange sights, small mysteries and things
## that only happen at night, one of each (WonderCatalog), standing where the
## trails were emptiest (WonderPlaces).
##
## beyond.gd: `await wonders.choose(self, clear)` after the trails exist and
## before the scatter, so no tree grows through them; `wonders.start(player)`
## once the player is in. Nothing is built while the loading screen is up:
## each goes up in slices when the player comes near enough.
##
## Tests: -- --no-wonders skips them, -- --wonders-debug prints where they went.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const PLACES_VERSION := 14

var gen
var beyond: Node3D
var player: Node3D
var spots := {}                 # id -> {xz, yaw, road, gap}
var small := {}                 # the same for the small things between them (SmallCatalog)
var made := {}                  # id -> Wonder
var _busy := false
var _tick := 0.0
var _greeted := {}


func choose(world: Node3D, clear: Array) -> void:
	beyond = world
	gen = world.gen
	name = "Wonders"
	PlayerData.register_items(WonderCatalog.ITEMS)
	if "--no-wonders" in OS.get_cmdline_user_args():
		return
	var gates: Array = []
	for s: StringName in gen.arrivals:
		var at: Vector3 = gen.arrivals[s][0]
		gates.append(Vector2(at.x, at.z))
	var seen: Array = gates.duplicate()
	for group: String in ["beyond_landmarks", "beyond_pois"]:
		for n in get_tree().get_nodes_in_group(group):
			seen.append(Vector2((n as Node3D).global_position.x, (n as Node3D).global_position.z))
	var taken: Array = []
	for c: Array in clear:
		taken.append([c[0], float(c[1])])
	for key: StringName in BeyondPlaces.PLACES:       # the north's hand-made places, not built yet
		var place: Dictionary = BeyondPlaces.PLACES[key]
		seen.append(place.xz)
		taken.append([place.xz, float(place.radius) + 60.0])
	for town: String in BeyondWorldGen.TOWNS:
		seen.append(BeyondWorldGen.TOWNS[town][0])
		taken.append([BeyondWorldGen.TOWNS[town][0], 130.0])
	for c: Dictionary in world.trails.camps:
		seen.append(c.xz)
		taken.append([c.xz, 14.0])
	var lines: Array = []
	for e: Dictionary in world.trails.edges:
		lines.append(Array(e.pts))
	spots = await Pace.cached("beyond_wonders", [PLACES_VERSION, BeyondWorldGen.VERSION, BeyondWorldGen.passes_key(), seen, taken, hash(lines), WonderCatalog.ALL],
		func() -> Dictionary: return WonderPlaces.choose(gen, lines, seen, taken, gates), "wonders: find places")
	# Then the small things, wherever the road is still empty. What stands beside it already counts.
	for id: String in spots:
		seen.append(spots[id].xz)
		taken.append([spots[id].xz, float(WonderCatalog.get_def(id).room) + 12.0])
	var props: Node = world.trails.get_node_or_null("Props")
	for q: Dictionary in props.props if props else []:
		taken.append([q.xz, 5.0])
		if q.kind in ["bones", "cart", "bridge", "poles", "camp"]:
			seen.append(q.xz)
	small = await Pace.cached("beyond_small", [PLACES_VERSION, BeyondWorldGen.VERSION, BeyondWorldGen.passes_key(), seen, taken, hash(lines), SmallCatalog.ALL, SmallCatalog.APART, SmallCatalog.SAME],
		func() -> Dictionary: return WonderPlaces.sprinkle(gen, lines, seen, taken, gates), "wonders: small things")
	if "--wonders-debug" in OS.get_cmdline_user_args():
		for id: String in spots:
			print("WONDER ", id, " ", spots[id])
		for id: String in small:
			print("SMALL ", id, " ", small[id])


## [Vector2, radius, how far short grass stays away] for the scatter and the grass.
func clearings() -> Array:
	var out := []
	for id: String in spots:
		var d := WonderCatalog.get_def(id)
		out.append([spots[id].xz, float(d.get("clear", d.room)), float(d.get("bare", 0.0))])
		if d.get("open", false):                 # no trees between it and the trail
			var to: Vector2 = spots[id].road - spots[id].xz
			for k in range(1, int(to.length() / 7.0) + 1):
				out.append([spots[id].xz + to.normalized() * k * 7.0, 8.0, 0.0])
	for id: String in small:
		out.append([small[id].xz, float(SmallCatalog.get_def(id).room) + 1.0, float(SmallCatalog.get_def(id).get("bare", 0.0))])
	return out


func start(p: Node3D) -> void:
	player = p


func _process(delta: float) -> void:
	if not is_instance_valid(player) or beyond == null or not beyond.ready_to_play:
		return
	var p := player.global_position
	for id: String in made:
		var w: Wonder = made[id]
		if not w.built:
			continue
		var d := Vector2(p.x - w.global_position.x, p.z - w.global_position.z).length()
		if d < float(w.def.wake):
			w.awake = true
			w.tick(delta, d)
			if d < float(w.def.get("find", 0.0)) and not w.def.get("roam", false):
				found(w)
		elif w.awake:
			w.awake = false
			w.rest()
	_tick -= delta
	if _tick > 0.0 or _busy:
		return
	_tick = 0.6
	for id: String in spots:
		if made.has(id) or (spots[id].xz.y < -BeyondWorldGen.HALF and not beyond.north_ready):
			continue
		var d := WonderCatalog.get_def(id)
		var reach := maxf(float(d.get("far", 0.0)), float(d.wake) + 200.0)
		if (spots[id].xz as Vector2).distance_to(Vector2(p.x, p.z)) < reach:
			await _make(id)
			return
	for id: String in small:
		var away := (small[id].xz as Vector2).distance_to(Vector2(p.x, p.z))
		var reach := maxf(float(SmallCatalog.get_def(id).get("far", 0.0)), 230.0)
		if made.has(id):
			if away > reach + 90.0:          # there are many of these: gone again when you are
				made[id].queue_free()
				made.erase(id)
		elif away < reach and (small[id].xz.y >= -BeyondWorldGen.HALF or beyond.north_ready):
			await _make(id)
			return
	if WorldTime.night_amount() > 0.3 and not "--no-wonders" in OS.get_cmdline_user_args():
		for d: Dictionary in WonderCatalog.ALL:
			if d.get("roam", false) and not made.has(d.id):
				await _make(d.id)
				return


## Builds one now (tests call this directly).
func _make(id: String) -> Wonder:
	_busy = true
	Pace.build_in_play()     # what it builds with rest() goes up in slices
	var little := small.has(id)
	var d := SmallCatalog.get_def(id) if little else WonderCatalog.get_def(id)
	var kind := "res://scripts/wonders/%s/%s.gd" % ["small" if little else "kinds", d.script]
	var w: Wonder = load(kind).new()
	if little:
		(w as SmallWonder).turn_of = int(id.get_slice("#", 1))
	w.id = id
	w.def = d
	w.gen = gen
	w.beyond = beyond
	w.player = player
	w.name = (d.get("name", (d.script as String).capitalize() + str(small.keys().find(id))) as String).replace(" ", "").replace("'", "")
	w.rng.seed = hash(id) ^ BeyondWorldGen.SEED
	made[id] = w
	add_child(w)
	if spots.has(id) or little:
		var s: Dictionary = small[id] if little else spots[id]
		w.spot_info = s
		w.biome = gen.biome_at(s.xz.x, s.xz.y)
		w.global_position = Vector3(s.xz.x, gen.height_at(s.xz.x, s.xz.y), s.xz.y)
		w.rotation.y = s.yaw
		if not little:
			w.add_to_group("wonders")
		w.add_to_group("beyond_wonders")
	# Read its sculpts from disk on a thread first.
	var wait: Array = d.get("models", []).map(func(n: String) -> String: return Wonder.DIR % n)
	for path: String in wait:
		ResourceLoader.load_threaded_request(path)
	while wait.any(func(path: String) -> bool: return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		await get_tree().process_frame
	w.set_meta("models", wait.map(func(path: String) -> Resource: return ResourceLoader.load_threaded_get(path)))
	if not is_instance_valid(w):
		Pace.built_in_play()
		return null
	await w.build()
	if is_instance_valid(w) and is_inside_tree():   # the land may have been left meanwhile
		w.built = true
		BeyondReach.fit(w)
		if spots.has(id):   # no place without something to find
			await get_tree().physics_frame
			if is_instance_valid(w):
				await PlaceFinds.fill(w, [], {"radius": minf(float(d.room), 24.0), "small": 2, "main": false})
	Pace.built_in_play()
	_busy = false
	return w


# --- finding them ---------------------------------------------------------------------------

static func memory(id: String) -> Dictionary:
	if not SaveGame.extra.get("wonders") is Dictionary:
		SaveGame.extra["wonders"] = {}
	var all: Dictionary = SaveGame.extra["wonders"]
	if not all.has(id):
		all[id] = {}
	return all[id]


static func found_count() -> int:
	var n := 0
	for d: Dictionary in WonderCatalog.ALL:
		if memory(d.id).get("found", false):
			n += 1
	return n


## The found ones, for the map: [{name, xz}].
static func known() -> Array:
	var out := []
	for d: Dictionary in WonderCatalog.ALL:
		var m := memory(d.id)
		if m.get("found", false) and m.has("xz"):
			out.append({"name": d.name, "xz": Vector2(m.xz[0], m.xz[1])})
	return out


func found(w: Wonder) -> void:
	if _greeted.has(w.id):
		return
	_greeted[w.id] = true
	var m := memory(w.id)
	if not w.def.get("roam", false):
		m["xz"] = [w.global_position.x, w.global_position.z]
	if m.get("found", false):
		return
	m["found"] = true
	var xp := 60
	PlayerData.add_xp(xp, true)
	var secrets := get_node_or_null("/root/Secrets")
	if secrets:
		SecretSfx.play("discover", self, 0.8, -6.0)
		secrets._show_banner("Wonder  (%d of %d)" % [found_count(), WonderCatalog.ALL.size()], String(w.def.name), String(w.def.lore))
	Combat.events.notice.emit("+%d experience (carried home)" % xp)
