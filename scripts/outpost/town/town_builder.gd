@tool
class_name TownBuilder
extends Node3D
## The outpost town: winding cobbled streets and dirt lanes, a stream from a
## glowing spring that falls off the cliff, rolling grassy ground, and about
## forty buildings, every one enterable and furnished.
##
## OutpostBuilder adds this node and calls build(). Everything here sits
## between the cliff edge (z = +40) and the ring road (z = -190); the Wall,
## the Wallwood forest and the shafts belong to OutpostBuilder.
##
## Map (top view, metres, north = -Z):
##   z = +38   cliff lip: drystone wall, lookout (x = 0), arrival trailhead (x = -70),
##             the stream's waterfall (x = +140)
##   z = +28   Cliff Walk, a wavy promenade along the edge; The Ledge tavern, bathhouse
##   z = +36 .. -80   Lantern Way: the market street, stalls and shops, bunting, sky lanterns
##   z = -95   Shrine Plaza: the Heart Tree, the shrine fountain, Loot Exchange (E), inn (NE)
##   west      Forge Lane: smithy, armory, runesmith, training yard, duel ring, windmill
##   east      Hearth Lane: bunkhouses, stream with bridges, east hamlet
##   north     Cartographer's tower, Relic Vault, chapel, stables, Moonwell spring, warden lodge
##   z = -190  ring road (passes every shaft trail start)
##
## Intro / guide markers (Marker3D, see HANDOFF.md): OutpostArrival, group
## "inn_markers" (InnDoor, InnkeeperSpot, FirstNightBed, FirstNightRoomDoor),
## group "tour_stops" (TourMarket, TourShrine, TourDuelRing, TourExchange,
## TourWallGate, TourInn).

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Joinery := preload("res://scripts/outpost/town/joinery.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const RING_ROAD_Z := -190.0
const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const Terraces := preload("res://scripts/outpost/town/town_terraces.gd")
const Ruins := preload("res://scripts/outpost/town/town_ruins.gd")

@export var town_seed: int = 4242
## Grass tufts are the most expensive part; lower on weak machines.
@export var grass_density: float = 1.0
## Reuse the last build from user://cache/ when nothing that shapes the town
## has changed (scripts, seed, specs). Turns a few seconds of building into a
## quick scene load. The key covers every script in scripts/outpost/town/,
## OutpostKit and ArtStyle, so editing any of them rebuilds automatically.
@export var use_cache: bool = true

## Bump to throw away every cached town (e.g. after changing a shader-free
## build step outside the hashed scripts).
const CACHE_VERSION := 42
## Lantern Way's stalls: [wares (MarketStall.PLANS, TownWares.stall_wares), name on the sign]
const STALLS := [
	["plate", "Hollis Plate & Mail"], ["blades", "Keen Edge Blades"], ["loot", "Loot Barrow"],
	["relics", "Relics & Curios"], ["maps", "Map Data"], ["brews", "Brews & Tonics"],
	["furs", "Furs & Hides"], ["gems", "Gems of the Deep"], ["bolts", "Bolts & Strings"],
	["charms", "Charms & Wards"], ["rations", "Trail Rations"], ["rope", "Rope & Climbing Gear"],
	["cloth", "Cloth & Dyes"], ["shields", "Second-Hand Shields"],
]
## Stalls whose keepers moved into the big stores (Noah, Dec 30 2026: far too many booths). Still planned, so that
## nothing else moves; a seat, a tree or a few crates stand there instead (_plant_pitch). To bring one back take it
## out here and give it somebody in ShopCatalog.FOLK. The stalls that are left sell nothing either: they are there to
## look at, and their keepers to talk to.
const STALLS_GONE: Array[String] = ["blades", "loot", "maps", "brews", "furs", "bolts", "rope", "cloth", "shields"]
## Houses taken out of town at Noah's wish. Their plot is still counted while the town is planned, so that
## nothing else moves, and is planted instead (_plant_plot). To bring a house back, take its name out.
const GONE: Array[String] = []
const PLOT_NAMES := {"Tailor": "LanternGarden"}
## The fountain court at the end of Lily's garden (scripts/housing/garden/fountain_court.gd): the round of it and
## the neck to the garden's end wall. It came after the trees, so it only takes away what stood on it.
const COURT_AT := Vector2(-45.5, -53.0)
const COURT_R := 8.6
const COURT_NECK := Rect2(-41.0, -62.0, 4.6, 8.0)
const COURT_LEVEL := 3.52
const STALL_PAD := Vector2(3.4, 2.7)   # half size of the level ground under a market stall
const STALL_ROOM := Vector2(2.9, 2.7)   # half size of what a stall and its customers take up
const PlayersStage := preload("res://scripts/outpost/town/players_stage.gd")
const Cobbles := preload("res://scripts/outpost/town/cobbles.gd")
const Meadow := preload("res://scripts/outpost/town/places/meadow.gd")
## Headless Godot forgets where the pieces of a MultiMesh stand, so a town built there is saved without its grass
## and cobbles. Such runs (tests) keep a cache of their own and never touch the one that is played.
static var CACHE_DIR := "user://cache_headless" if DisplayServer.get_name() == "headless" else "user://cache"
const CliffWall := preload("res://scripts/outpost/town/cliff_wall.gd")
const HeartRoots := preload("res://scripts/outpost/town/heart_roots.gd")
const HeartCrown := preload("res://scripts/outpost/town/heart_crown.gd")
const Shrine := preload("res://scripts/outpost/town/shrine.gd")
const CACHE_HASHED := ["res://scripts/essentials/far_versions.gd", "res://scripts/outpost/town/", "res://scripts/outpost/town/doors/", "res://scripts/outpost/town/places/", "res://scripts/plants/herbs.gd", "res://scripts/outpost/outpost_kit.gd", "res://scripts/outpost/rise.gd", "res://art/art_style.gd", "res://scripts/polish/carving.gd", "res://scripts/loot/chest_models.gd",
	"res://models/town/heart_tree_limbs.res"]
## Ground that stays open so a shop front can be seen from the street (world XZ).
## The old city leaves its walls and columns out here, and lamps, trees and
## bunting poles keep off it too. Lily's shop: between its corners and the paving.
const OPEN_FRONTS: Array[Rect2] = [Rect2(-10.9, -75.0, 8.6, 16.6)]
## How the last build() went: "built", "cached" (loaded from the cache) or "".
var cache_status := ""

var ground: TownGround
var ground_mat: ShaderMaterial      # the painted ground's, for humps of turf laid on it (churchyard.gd)
var _land := RID()
const Places := preload("res://scripts/outpost/town/places/places.gd")
const Ways := preload("res://scripts/world/ways.gd")
const FarVersions := preload("res://scripts/essentials/far_versions.gd")
var anim: TownAnim
var roads := {}          # name -> {pts: PackedVector2Array (sampled 1 m), w, kind}
var stream_pts := PackedVector2Array()
var bridges: Array = []     # where roads cross the stream: {a, b (its two ends), width, stone}
var buildings: Array = []   # results of TownBuilding.build
var footprints: Array = []  # [center Vector2, half Vector2, yaw rad]
var marker_nodes := {}
var posts: Array = []        # what stands along the streets by itself, when built and not read from the cache: [kind, foot, height] (tests/posts_clear_test.gd)

var _rng := RandomNumberGenerator.new()
var _shaft_xs: Array = []
var _stalls: Array = []     # every market stall: {at, yaw, n (away from the street), level, wares, title}
var _fronts: Array = []     # like footprints: what houses have out in front, see _on_porch()
var _nav: AStar3D           # streets as a graph, see route()


## shaft_xs: x of every shaft trail start (the ring road passes through them).
func build(shaft_xs: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_shaft_xs = shaft_xs
	_rng.seed = town_seed
	ground = TownGround.new(town_seed)
	anim = TownAnim.new()
	anim.name = "Anim"
	add_child(anim)
	buildings.clear()
	footprints.clear()
	marker_nodes.clear()
	posts.clear()
	_stalls.clear()
	_nav = null
	var t0 := Time.get_ticks_msec()
	var specs := await _plan()
	var standing := specs.filter(func(s: Dictionary) -> bool: return not s.name in GONE)
	var key := _cache_key(specs)
	await Pace.rest("town: cache key")
	if use_cache and not only_keep:
		await TownAhead.wait()      # begun on the title: what is left of it goes on beside the screen
	var grids := "%s/ground_%s.bin" % [CACHE_DIR, key]
	if not use_cache or not ground.load_grids(grids):
		await _stamp_all(specs)
		await Pace.rest("town: stamp ground")
		var g := ground
		await Pace.on_worker(func() -> void:
			g.finish()
			g.level_plots(), "town: level the ground")
		await Pace.rest("town: finish ground")
		if use_cache:
			DirAccess.make_dir_recursive_absolute(CACHE_DIR)
			for f in DirAccess.get_files_at(CACHE_DIR):
				if f.begins_with("ground_") and f.ends_with(".bin"):
					DirAccess.remove_absolute(CACHE_DIR + "/" + f)
			ground.save_grids(grids)
			await Pace.rest("town: save grids")
	var td := Time.get_ticks_msec()
	await Pace.rest("town: ground grids")
	if use_cache and await _load_cache(key, standing):
		cache_status = "cached"
		_grow_plants()
		await Pace.rest("town: plants")
		var wild := Meadow.begin(self)
		await Cobbles.lay(self, ground)
		await Meadow.lay(self, wild)
		_stalls = _stalls.filter(_standing)
		await _prepare_nav()
		print_verbose("Town: layout %d ms, loaded from cache in %d ms" % [td - t0, Time.get_ticks_msec() - td])
		return
	cache_status = "built"
	Cobbles.start_band(ground)   # the paving is painted by now; the stones come last
	await _build_ground()
	await Pace.rest("town: ground meshes")
	var t1 := Time.get_ticks_msec()
	for s in standing:
		buildings.append(await TownBuilding.build(self, s))
		await Pace.rest("town: building")
	anim.rescan(self)      # rune rings, clock hands, the armillary sphere
	var t2 := Time.get_ticks_msec()
	await _build_plaza()
	await Pace.rest("town: plaza")
	await _build_market()
	await Pace.rest("town: market")
	await _build_stream()
	await Pace.rest("town: stream")
	await _build_districts()
	await Pace.rest("town: districts")
	await _build_cliff_edge()
	await Pace.rest("town: cliff edge")
	# the old city under the town: retaining walls with stairs, then the ruins
	await _dice_of_old()
	var terraces := Terraces.new()
	_stairs_gone.clear()
	var levelled := ground.without_plots()      # the walls follow the land as it was; none are drawn on a manor's plot
	var steps: Array = await terraces.build(self, ground, _hits_footprint)
	ground.with_plots(levelled)
	for st: Dictionary in steps:
		if st.gone:      # kept clear until the trees are planted, or every one of them would stand somewhere else
			_stairs_gone.append(footprints.size())
			_stairs_gone.append(footprints.size() + 1)
		footprints.append([Vector2(st.top.x, st.top.z), Vector2(2.2, 2.2), 0.0])
		footprints.append([Vector2(st.foot.x, st.foot.z), Vector2(2.2, 2.2), 0.0])
	await Pace.rest("town: terraces")
	var old := Ruins.new()
	footprints.append_array(await old.build(self, ground, func(p: Vector2, r: float) -> bool: return _hits_footprint(p, r) or Homestead.on_land(p, r)))
	for l in old.lights:
		TownFx.light(self, l[0], l[1], l[2], l[3])
	await Pace.rest("town: ruins")
	await _build_lamps_and_lanterns()
	await Pace.rest("town: lamps")
	await Places.build(self)
	await Pace.rest("town: places")
	await _build_nature()
	await Pace.rest("town: nature")
	_build_markers()
	await Pace.rest("town: markers")
	await _thin_far_shadows()
	await _thin_far_houses()
	print_verbose("Town: ground %d ms, buildings %d ms, rest %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	if use_cache:
		var t3 := Time.get_ticks_msec()
		await _save_cache(key)
		await Pace.rest("town: save cache")
		print_verbose("Town: cache saved in %d ms" % (Time.get_ticks_msec() - t3))
	if only_keep:
		return
	await _grow_plants()
	await Pace.rest("town: plants")
	var wild := Meadow.begin(self)
	await Cobbles.lay(self, ground)
	await Meadow.lay(self, wild)
	_stalls = _stalls.filter(_standing)
	await _prepare_nav()


## Where everything goes, before anything is built.
func _plan() -> Array:
	_define_roads()
	_define_stream()
	_plan_bridges()
	var specs := _building_specs()
	_claim_footprints(specs)
	_claim_fronts(specs)
	_outgrow(specs)
	_plan_stalls()
	_map_ways(specs)
	for r in OPEN_FRONTS:      # (the side towards the shop: the rest is street)
		footprints.append([Vector2(r.position.x + 1.4, r.get_center().y), Vector2(1.4, r.size.y * 0.5 - 0.2), 0.0])
	await Pace.rest("town: plan")
	return specs


## Built only to be kept on disk (town_ahead.gd).
var only_keep := false


## Is the town as it would be built now on disk? Safe on a thread as long as nobody builds a town.
static func is_kept(shaft_xs: Array) -> bool:
	var t := TownBuilder.new()
	t._shaft_xs = shaft_xs
	t._rng.seed = t.town_seed
	t.ground = TownGround.new(t.town_seed)
	var key := t._cache_key(await t._plan())
	t.free()
	return FileAccess.file_exists("%s/town_%s/done" % [CACHE_DIR, key])


## The plan and the ground alone, for tests/place_studio.gd.
var standing_specs := []

func lay_out(shaft_xs: Array) -> void:
	_shaft_xs = shaft_xs
	_rng.seed = town_seed
	ground = TownGround.new(town_seed)
	standing_specs = await _plan()
	await _stamp_all(standing_specs)
	ground.finish()
	ground.level_plots()


## The streets as a graph, for the townspeople: 80 ms, so on a worker.
func _prepare_nav() -> void:
	var out: Array = []
	await Pace.on_worker(func() -> void: out.append(_build_nav()), "town: street graph")
	if _nav == null:
		_nav = out[0]


## Trees and bushes are listed while building (and kept in the cache as a plain
## list), then grown here.
var _plants: Array = []


func _grow_plants() -> void:
	var n := get_node_or_null("PlantList")
	if n:
		await TownProps.grow(self, n.get_meta("plants"), _gy)


# ---------------------------------------------------------------- build cache

## The ground every building, doorstep and yard takes up.
func _claim_footprints(specs: Array) -> void:
	for s in specs:
		footprints.append_array(_plot_of(s))
	for s in specs:
		var yard := _yard_of(s)
		if not yard.is_empty():
			footprints.append(yard)
	footprints.append([PlayersStage.ROOM_AT, PlayersStage.ROOM, 0.0])
	footprints.append([Vector2(-27.6, -61.8), Vector2(9.2, 7.9), 0.0])   # Lily's garden, behind the Apothecary


func _plot_of(s: Dictionary) -> Array:
	# and the ground in front of the door, so no ruin or lamp blocks the way in
	var hd: float = (s.w if s.get("round", false) else s.d) / 2
	var dl := Basis(Vector3.UP, deg_to_rad(s.yaw)) * Vector3(s.get("door_x", 0.0), 0, hd + 1.6)
	return [[Vector2(s.pos.x, s.pos.z), Vector2(s.w / 2, (s.w if s.get("round", false) else s.d) / 2), deg_to_rad(s.yaw)],
		[Vector2(s.pos.x + dl.x, s.pos.z + dl.z), Vector2(1.6, 1.7), deg_to_rad(s.yaw)]]


static func in_open_front(p: Vector2) -> bool:
	return OPEN_FRONTS.any(func(r: Rect2) -> bool: return r.has_point(p))


func _cache_key(specs: Array) -> String:
	var parts := PackedStringArray([str(CACHE_VERSION), Engine.get_version_info().string, str(town_seed),
		str(grass_density), str(_shaft_xs), var_to_str(specs), var_to_str(Homestead.PLOTS)])
	for path in CACHE_HASHED:
		if path.ends_with("/"):
			var files := Array(DirAccess.get_files_at(path))
			files.sort()
			for f in files:
				if f.ends_with(".gd") or f.ends_with(".gdc"):
					parts.append(f + FileAccess.get_md5(path + f))
		else:
			parts.append(path + FileAccess.get_md5(path))
	return "|".join(parts).md5_text().substr(0, 16)


## The cached town is a folder with one file per child of the town, so each can
## be read on a thread and put in place in its own frame. "done" comes last.
func _cache_path(key: String) -> String:
	return "%s/town_%s" % [CACHE_DIR, key]


## Reads the parts in order on a few workers of the fast lane. Not with
## load_threaded_request(): that queues in the workers' slow lane (3 places on a
## 12-thread processor), some parts stop there until the main thread draws or
## ends its frame, and Godot prepares pipelines in the same lane. When something
## new came into view meanwhile, the main thread waited for its pipeline, the
## pipeline for a place, the places for the main thread: hung for good
## (tests/town_read_test.gd).
class StoredParts extends RefCounted:
	var _paths: PackedStringArray
	var _next := 0
	var _got := {}
	var _lock := Mutex.new()
	var _readers := 0
	var _threads: Array[Thread] = []
	var _stopped := false

	func _init(paths: PackedStringArray) -> void:
		_paths = paths
		_readers = clampi(OS.get_processor_count() / 4, 1, 3)
		Pace.jobs += 1       # the screen stays until the reading is over
		# Threads of our own, not Pace.on_worker(): the parts share materials, and
		# worker jobs that load such files side by side can wait for each other for
		# good in Godot 4.8 (tests/lost_job_test.gd).
		for i in _readers:
			var t := Thread.new()
			_threads.append(t)
			t.start(func() -> void: _read())      # a lambda: it keeps this object alive

	## The town goes away before it is whole (the game is closed): the part being
	## read is finished first, or the game ends under a working thread and crashes.
	func stop() -> void:
		_stopped = true
		var t := Time.get_ticks_msec()
		while _busy() and Time.get_ticks_msec() - t < 500:
			RenderingServer.force_sync()       # what the part may be waiting for
			OS.delay_usec(500)
		if not _busy():
			finish()

	## Everything is read (or stop() saw the last reader out).
	func finish() -> void:
		if _threads.is_empty():
			return
		for t in _threads:
			t.wait_to_finish()
		_threads.clear()
		Pace.jobs -= 1

	func _busy() -> bool:
		_lock.lock()
		var yes := _readers > 0
		_lock.unlock()
		return yes

	func _read() -> void:
		_read_all()
		_lock.lock()
		_readers -= 1
		_lock.unlock()

	func _read_all() -> void:
		while not _stopped:
			_lock.lock()
			var i := _next
			_next += 1
			_lock.unlock()
			if i >= _paths.size():
				return
			var part := ResourceLoader.load(_paths[i], "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			_lock.lock()
			_got[_paths[i]] = part
			_lock.unlock()

	func has(path: String) -> bool:
		_lock.lock()
		var yes := _got.has(path)
		_lock.unlock()
		return yes

	func take(path: String) -> PackedScene:
		_lock.lock()
		var part: PackedScene = _got[path]
		_got.erase(path)
		_lock.unlock()
		return part


var _stored: StoredParts


func _exit_tree() -> void:
	Ways.clear_land(_land)
	if _stored:
		_stored.stop()


func _load_cache(key: String, specs: Array) -> bool:
	var dir := _cache_path(key)
	if not FileAccess.file_exists(dir + "/done"):
		return false
	var count := FileAccess.get_file_as_string(dir + "/done").to_int()
	var paths := PackedStringArray()
	for i in count:
		paths.append("%s/%03d.scn" % [dir, i])
	var ok := count > 0
	var threaded: bool = Pace.active   # the screen may lift while we read
	var stored: StoredParts
	if threaded:
		stored = StoredParts.new(paths)
		_stored = stored
	for p in paths:
		var ps: PackedScene
		if threaded:
			while not stored.has(p):
				await get_tree().process_frame
			ps = stored.take(p)
		elif ok:
			ps = ResourceLoader.load(p, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		var c := ps.instantiate() if ps and ok else null
		if c == null:
			ok = false
			continue
		c.scene_file_path = ""
		_relink_materials(c)
		var parts: Array[Node] = []
		if c.get_child_count() > 24:   # ground, terraces, ruins: a few parts a frame
			parts = c.get_children()
			for k in parts:
				c.remove_child(k)
				_clear_owner(k)      # or every one is a warning in the log
		add_child(c)
		for k in parts:
			c.add_child(k)
			await Pace.rest("town cache: part")
		await Pace.rest("town cache: " + String(c.name))
	if stored:
		stored.finish()
	_stored = null
	if not ok:
		_drop_children()
		return false
	# rebuild what the rest of the game asks the town for
	buildings.clear()
	for s in specs:
		var n := get_node_or_null(NodePath(String(s.name))) as Node3D
		if n == null or not n.has_meta("town_door"):
			push_warning("Town cache is missing %s; rebuilding." % s.name)
			_drop_children()
			return false
		buildings.append({"node": n, "door": n.get_meta("town_door"), "markers": n.get_meta("town_markers")})
	anim.rescan(self)
	await Pace.rest("town cache: anim")
	return true


func _drop_children() -> void:
	for c in get_children():
		if c != anim:
			remove_child(c)
			c.queue_free()


func _save_cache(key: String) -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	# keep just the newest cache
	for f in DirAccess.get_files_at(CACHE_DIR):
		if f.begins_with("town_") and f.ends_with(".scn"):   # the old single-file kind
			DirAccess.remove_absolute(CACHE_DIR + "/" + f)
	for d in DirAccess.get_directories_at(CACHE_DIR):
		if d.begins_with("town_"):
			for f in DirAccess.get_files_at(CACHE_DIR + "/" + d):
				DirAccess.remove_absolute(CACHE_DIR + "/" + d + "/" + f)
				await Pace.rest("town: clear old cache")
			DirAccess.remove_absolute(CACHE_DIR + "/" + d)
	var dir := _cache_path(key)
	DirAccess.make_dir_recursive_absolute(dir)
	await Pace.rest("town: clear old cache")
	# Packed here one child at a time (packing reads the nodes).
	var packs: Array = []
	for c in get_children():
		if c == anim:
			continue
		for m: MultiMeshInstance3D in c.find_children("*", "MultiMeshInstance3D", true, false) + ([c] if c is MultiMeshInstance3D else []):
			if not Strewn.whole(m.multimesh):
				push_error("Town cache: %s in %s would lose its pieces, see strewn.gd" % [m.name, c.name])
				return
		for k in c.get_children():
			_set_owner(k, c)
		var ps := PackedScene.new()
		var err := ps.pack(c)
		for k in c.get_children():
			_clear_owner(k)
		await Pace.rest("town: pack cache")
		if err != OK:
			push_warning("Town cache: %s not packed (%d)" % [c.name, err])
			return
		packs.append([ps, "%s/%03d.scn" % [dir, packs.size()], c.name])
	# Saved one after another behind the loading screen, whose pump answers the
	# mesh reads. (Saved after it lifted, each read waited for a frame of play,
	# the save took minutes, and quitting meanwhile hung: critic, PR 388.)
	# The copy of the game that builds ahead has no picture to keep moving, and saves side by side.
	if only_keep:
		var bad := []
		await Pace.on_workers(func(i: int) -> void:
			if ResourceSaver.save(packs[i][0], packs[i][1], ResourceSaver.FLAG_COMPRESS) != OK:
				bad.append(i), packs.size(), "town: save cache", true)
		if not bad.is_empty():
			push_warning("Town cache: %d parts not saved" % bad.size())
			return
	for p: Array in packs if not only_keep else []:
		var err := [OK]
		await Pace.on_worker(func() -> void: err[0] = ResourceSaver.save(p[0], p[1], ResourceSaver.FLAG_COMPRESS), "town: save cache", true)
		if err[0] != OK:
			push_warning("Town cache: %s not saved (%d)" % [p[2], err[0]])
			return
	var done := FileAccess.open(dir + "/done", FileAccess.WRITE)
	if done:
		done.store_string(str(packs.size()))
		done.close()       # at once: the copy of the game that builds ahead ends right after this


## The plain shapes that cast the houses' and street things' shadows (TownMesh.cast_as_one) get coarser
## versions. A shadow two hundred metres off is a few dots of the shadow map wide; whole, these shapes were
## a third of everything the town draws. Done once: the cache keeps them.
func _thin_far_shadows() -> void:
	# [MeshInstance3D, how many surfaces get coarser versions, lod_bias]
	# (cloth and leaves, after the first surface, move or are cut out: they stay whole)
	var list: Array = []
	for s: MeshInstance3D in find_children("Shadow", "MeshInstance3D", true, false):
		if s.mesh is ArrayMesh:
			list.append([s, 1, 0.3])
	await _thin_far(list, "town: far shadows")


## The houses and everything else made in code: corners that touching triangles share are kept once (they were
## 400 MB on the graphics card, each worked out up to six times), and what is solid gets coarser versions for
## the distance. Rooms and small goods, which are not drawn from afar, only get the first.
func _thin_far_houses() -> void:
	var list: Array = []
	var same := {}      # mesh -> everything that shows it
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var am := mi.mesh as ArrayMesh
		if am == null or am.get_surface_count() == 0 or mi.name == "Shadow" or mi.skin:
			continue
		if same.has(am):
			same[am].append(mi)
			continue
		var corners := 0
		var solid := PackedByteArray()
		var plain := true
		for i in am.get_surface_count():
			corners += am.surface_get_array_len(i)
			solid.append(int(TownMesh._is_solid(am.surface_get_material(i))))
			plain = plain and am.surface_get_array_index_len(i) == 0 and am.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES \
				and am.surface_get_format(i) & ~(Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_COLOR) & 0x1fff == 0
		if not plain or corners < 600:
			continue
		if mi.visibility_range_end > 0.0 and mi.visibility_range_end < 60.0:
			solid.fill(0)
		same[am] = [mi]
		list.append([mi, solid, mi.lod_bias])
	await _thin_far(list, "town: far houses")
	for all: Array in same.values():
		for mi: MeshInstance3D in all:
			mi.mesh = all[0].mesh


## Coarser far versions (FarVersions.of) for every entry of `list`, all cores at
## once: [MeshInstance3D, surfaces, lod_bias]. One by one they kept the loading
## screen waiting ~7 s on a cold build.
func _thin_far(list: Array, label: String) -> void:
	var meshes: Array = list.map(func(e: Array) -> ArrayMesh: return (e[0] as MeshInstance3D).mesh as ArrayMesh)
	var made: Array = []
	made.resize(list.size())
	await Pace.on_workers(func(i: int) -> void: made[i] = FarVersions.of(meshes[i], list[i][1]), list.size(), label, true)
	for i in list.size():
		var mi: MeshInstance3D = list[i][0]
		if is_instance_valid(mi) and made[i] != null:
			mi.mesh = made[i]
			mi.lod_bias = list[i][2]
	await Pace.rest(label)


func _set_owner(n: Node, o: Node) -> void:
	n.owner = o
	for c in n.get_children():
		_set_owner(c, o)


func _clear_owner(n: Node) -> void:
	n.owner = null
	for c in n.get_children():
		_clear_owner(c)


## Cached meshes carry copies of the town materials; point them back at the
## shared ones in TownMats so a change there (or at runtime) reaches every building.
func _relink_materials(n: Node) -> void:
	if n is MultiMeshInstance3D:
		Strewn.settle((n as MultiMeshInstance3D).multimesh)
	if n.has_meta("town_mat"):
		(n as GeometryInstance3D).material_override = TownMats.get_mat(n.get_meta("town_mat"))
	elif n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var am := (n as MeshInstance3D).mesh as ArrayMesh
		for i in am.get_surface_count():
			var k := String(am.surface_get_name(i))
			if k != "" and _is_town_mat(k):
				am.surface_set_material(i, TownMats.get_mat(k))
	for c in n.get_children():
		_relink_materials(c)


func _is_town_mat(k: String) -> bool:
	return TownMats.SURFACES.has(k) or TownMats.GLOWS.has(k) or TownMats.CLOTHS.has(k) or TownMats.FOLIAGE.has(k) \
		or TownMats.is_cut(k) or k in TownMats.JOINED or k in ["bark", "bark_pale", "water", "still_water", "spill", "splash", "rapid", "void", "gold", "drystone", "pottery", "door", "canvas"]


# ---------------------------------------------------------------- roads

static func catmull(ctrl: Array, step: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, n - 1)]
		var segs := maxi(1, int(p1.distance_to(p2) / step))
		for k in segs:
			var t := float(k) / segs
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(ctrl[n - 1])
	return out


func _road(name: String, ctrl: Array, w: float, kind: String) -> void:
	roads[name] = {"pts": catmull(ctrl), "w": w, "kind": kind}


func _define_roads() -> void:
	roads.clear()
	var V := func(x: float, z: float) -> Vector2: return Vector2(x, z)
	_road("lantern_way", [V.call(-2, 37), V.call(-8, 22), V.call(-4, 6), V.call(6, -12), V.call(9, -30), V.call(2, -50), V.call(-5, -66), V.call(0, -82)], 6.5, "cobble")
	_road("lantern_north", [V.call(0, -108), V.call(4, -122), V.call(10, -136), V.call(3, -152), V.call(-5, -166), V.call(-2, -180), V.call(0, -192)], 6.0, "cobble")
	_road("cliff_walk", [V.call(-262, 26), V.call(-215, 30), V.call(-175, 24), V.call(-135, 29), V.call(-100, 26), V.call(-70, 31),
		V.call(-40, 27), V.call(-15, 31), V.call(15, 30), V.call(45, 26), V.call(80, 29), V.call(115, 25), V.call(150, 29), V.call(185, 24),
		V.call(220, 28), V.call(262, 26)], 4.2, "dirt")
	_road("forge_lane", [V.call(-22, -92), V.call(-42, -80), V.call(-55, -62), V.call(-72, -48), V.call(-100, -44), V.call(-130, -52),
		V.call(-160, -46), V.call(-195, -55), V.call(-245, -48)], 5.0, "cobble")
	_road("hearth_lane", [V.call(22, -90), V.call(40, -74), V.call(52, -56), V.call(70, -44), V.call(100, -42), V.call(128, -50),
		V.call(160, -44), V.call(195, -56), V.call(245, -50)], 5.0, "cobble")
	_road("west_link", [V.call(-5, 2), V.call(-30, -4), V.call(-52, -16), V.call(-62, -34), V.call(-72, -48)], 4.0, "dirt")
	_road("east_link", [V.call(8, -22), V.call(30, -14), V.call(52, -20), V.call(66, -32), V.call(70, -44)], 4.0, "dirt")
	_road("north_west", [V.call(5, -140), V.call(-25, -148), V.call(-55, -140), V.call(-90, -150), V.call(-125, -142), V.call(-160, -152),
		V.call(-200, -145), V.call(-232, -162), V.call(-250, -190)], 4.5, "dirt")
	_road("north_east", [V.call(9, -138), V.call(32, -146), V.call(62, -138), V.call(95, -150), V.call(130, -142), V.call(165, -152),
		V.call(205, -146), V.call(236, -164), V.call(250, -190)], 4.5, "dirt")
	_road("west_outer", [V.call(-175, 24), V.call(-183, 0), V.call(-178, -25), V.call(-195, -55)], 3.6, "dirt")
	_road("east_outer", [V.call(185, 24), V.call(178, 0), V.call(182, -25), V.call(195, -56)], 3.6, "dirt")
	_road("west_hamlet", [V.call(-130, -52), V.call(-142, -80), V.call(-128, -108), V.call(-125, -142)], 3.6, "dirt")
	_road("east_hamlet", [V.call(128, -50), V.call(142, -80), V.call(128, -110), V.call(130, -142)], 3.6, "dirt")
	_road("duel_path", [V.call(-18, -104), V.call(-30, -110), V.call(-42, -112)], 3.6, "dirt")
	# Ring road: through every shaft trail start (exactly on z = -190), wandering in between.
	var ring := [V.call(-262, RING_ROAD_Z)]
	var xs := _shaft_xs.duplicate()
	xs.sort()
	for i in xs.size():
		ring.append(V.call(xs[i], RING_ROAD_Z))
		if i < xs.size() - 1:
			var mid: float = (xs[i] + xs[i + 1]) / 2.0
			ring.append(V.call(mid, RING_ROAD_Z + [6.0, -2.5, 3.0, -3.5, 7.5][i % 5]))
	ring.append(V.call(262, RING_ROAD_Z))
	_road("ring_road", ring, 2.8, "dirt")      # a woodland path, not a street


func _define_stream() -> void:
	var V := func(x: float, z: float) -> Vector2: return Vector2(x, z)
	stream_pts = catmull([V.call(68, -176), V.call(78, -160), V.call(88, -140), V.call(82, -118), V.call(92, -98), V.call(108, -80),
		V.call(114, -62), V.call(108, -44), V.call(118, -22), V.call(132, -5), V.call(126, 12), V.call(134, 28), V.call(140, 39.9)])
	if ground:
		ground.stream = stream_pts


## A bridge wherever a road crosses the stream, its middle over the middle of
## the water. Planned before the ground is stamped: the banks come out to meet it.
func _plan_bridges() -> void:
	bridges.clear()
	for name in roads:
		var pts: PackedVector2Array = roads[name].pts
		var at := -1      # the road's nearest point to the stream in this crossing
		var least := 1.0
		for i in pts.size():
			var gap := INF
			for k in stream_pts.size() - 1:
				gap = minf(gap, Geometry2D.get_closest_point_to_segment(pts[i], stream_pts[k], stream_pts[k + 1]).distance_to(pts[i]))
			if gap < least:
				least = gap
				at = i
			elif at >= 0 and i - at > 6:
				bridges.append({"a": pts[maxi(at - 6, 0)], "b": pts[at + 6], "width": minf(roads[name].w, 4.5),
					"stone": roads[name].kind == "cobble" or name == "cliff_walk"})
				at = -1
				least = 1.0


## Nearest point on any road: {p: Vector2, dir: Vector2, w: float, road: String, dist: float}
func nearest_road(p: Vector2, skip: Array = []) -> Dictionary:
	var best := {"dist": INF}
	for name in roads:
		if name in skip:
			continue
		var pts: PackedVector2Array = roads[name].pts
		for i in range(0, pts.size() - 1, 2):
			var j := mini(i + 2, pts.size() - 1)
			var c := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[j])
			var dd := c.distance_to(p)
			if dd < best.dist:
				best = {"p": c, "dir": (pts[j] - pts[i]).normalized(), "w": roads[name].w, "road": name, "dist": dd}
	return best


func road_point(name: String, s: float) -> Dictionary:
	var pts: PackedVector2Array = roads[name].pts
	var i := clampi(int(s), 0, pts.size() - 2)
	return {"p": pts[i], "dir": (pts[i + 1] - pts[i]).normalized()}


# ---------------------------------------------------------------- buildings

## Rough centre -> snapped to face its nearest road at a tidy distance.
func _snap(spec: Dictionary, gap: float = 2.5) -> Dictionary:
	var c: Vector2 = spec.at
	var nr := nearest_road(c, spec.get("skip_roads", ["duel_path"]))
	var to_road: Vector2 = (nr.p - c).normalized()
	var d: float = spec.get("w", 8.0) if spec.get("round", false) else spec.get("d", 7.0)
	if spec.get("round", false):
		d = spec.get("w", 8.0)
	var center: Vector2 = nr.p - to_road * (nr.w / 2.0 + gap + d / 2.0)
	if spec.has("yaw"):
		center = c
	if not spec.has("yaw"):
		spec.yaw = rad_to_deg(atan2(to_road.x, to_road.y)) + _rng.randf_range(-4, 4)
	# stands at the level of the ground before its door
	var front := center + Vector2(sin(deg_to_rad(spec.yaw)), cos(deg_to_rad(spec.yaw))) * (d / 2.0 + gap)
	if spec.has("old"):      # where its middle was when it was smaller (_outgrow)
		spec.old_at = nr.p - to_road * (nr.w / 2.0 + gap + spec.old[1] / 2.0)
	spec.pos = Vector3(center.x, Levels.smooth(front.x, front.y), center.y)
	return spec


## The cottages, in order, by who lives in them (TownCharacter builds what they do).
const FOLK := [
	{"trade_look": "fisher", "yard": 3.2, "wall": "boards_blue", "roof": "shingle_wood", "porch": false, "green": false, "hood": false, "turret": 0},
	{"trade_look": "gardener", "yard": 3.2, "roof": "thatch", "flowers_all": true, "ivy": true, "porch": false, "turret": 0},
	{"trade_look": "woodcutter", "yard": 3.4, "wall": "boards", "upper": "boards", "roof": "shingle_wood", "timber": false, "flowers": false, "green": false, "porch": false, "turret": 0},
	{"trade_look": "mushrooms", "round": true, "w": 6.4, "floors": 1, "h1": 4.3, "wall": "plaster", "roof_form": "open", "door_x": 0.0, "stairs": false, "turret": 0},
	{"trade_look": "beekeeper", "yard": 3.0, "wall": "plaster_ochre", "upper": "plaster_ochre", "roof": "thatch", "porch": false, "turret": 0},
	{"trade_look": "potter", "yard": 3.6, "wall": "brick", "upper": "plaster", "roof": "shingle_red", "porch": false, "green": false, "turret": 0},
	{"trade_look": "quilter", "yard": 2.4, "upper": "plaster_rose", "roof": "shingle_plum", "porch": false, "turret": 0},
	{"trade_look": "stargazer", "yard": 2.4, "upper": "plaster_sky", "wall": "stone_blue", "roof": "shingle_blue", "timber": false, "flowers": false, "hood": false, "turret": 0},
	{"trade_look": "birds", "yard": 3.0, "roof": "shingle_teal", "turret": 0},
	{"trade_look": "candles", "yard": 2.8, "wall": "stone_warm", "roof": "shingle_ochre", "porch": false, "green": false, "flowers": false, "hood": false, "turret": 0},
	{"trade_look": "cider", "yard": 3.4, "wall": "plaster_sage", "roof": "shingle_moss", "porch": false, "turret": 0},
	{"trade_look": "adventurer", "flowers": false, "yard": 2.6, "wall": "stone_dark", "upper": "plaster", "roof": "slate", "porch": false, "hood": false, "green": false, "turret_roof": "shingle_red"},
	{"trade_look": "musician", "yard": 4.4, "wall": "plaster_lilac", "roof": "shingle_teal", "porch": false, "hood": false, "turret": 0},
	{"trade_look": "painter", "yard": 3.4, "ivy": false, "blind_yard": true, "wall": "plaster", "roof": "shingle_ochre", "porch": false, "green": false, "turret": 0},
	{"trade_look": "carver", "yard": 3.6, "wall": "stone_big", "roof": "slate", "porch": false, "green": false, "flowers": false, "hood": false, "turret": 0},
	{"trade_look": "hunter", "yard": 2.4, "wall": "boards_grey", "roof": "shingle_wood", "porch": false, "green": false, "flowers": false, "hood": false, "turret": 0},
	{"trade_look": "cats", "yard": 2.9, "wall": "plaster_rose", "roof": "shingle_red", "turret": 0, "lean": 0.0},
	{"trade_look": "clocks", "yard": 1.4, "wall": "brick", "upper": "plaster", "roof": "shingle_blue", "porch": false, "timber": false, "hood": false, "turret": 0},
]


func _building_specs() -> Array:
	var B := []
	var r := _rng
	# --- Lantern Way: shops between the stalls
	B.append({"name": "Bakery", "title": "Crust & Crumb\nbakery", "at": Vector2(-20, 14), "w": 9, "d": 7.5, "floors": 2, "kind": "bakery",
		"wall": "stone_warm", "upper": "plaster_ochre", "roof": "thatch", "porch": true, "ivy": true, "trade_look": "baker", "yard": 3.0})
	B.append({"name": "Tailor", "title": "Needle & Hem\nclothes, harnesses, packs", "at": Vector2(-14, -34), "w": 8, "d": 8, "floors": 2, "kind": "tailor",
		"wall": "stone_warm", "upper": "plaster_rose", "roof": "shingle_plum", "turret": -1, "trade_look": "tailor", "yard": 3.4, "rooms": "needle", "hall": true, "chimney": false})
	# Lily's shop; her walled garden and what's in it: scripts/housing/apothecary_home.gd
	B.append({"name": "Apothecary", "title": "Moss & Wildflower\napothecary", "at": Vector2(-14.5, -66), "fixed": Vector2(-14.5, -66), "yaw": 90.0,
		"w": 9.5, "d": 8.0, "floors": 2, "h1": 3.8, "hu": 2.9, "kind": "apothecary", "goods": "potions", "back_door": true, "seed": 777,
		"stairs": true, "stairs_side": true, "rooms": "lily", "lean": 0.0,
		"wall": "stone_warm", "upper": "plaster_fairy", "timber": true, "roof": "shingle_moss", "ivy": true, "flowers": true, "flowers_all": true, "chimney": true, "trade_look": "herbalist"})
	B.append({"name": "Scribe", "title": "Inkwell & Quill\nbooks, ink, letters", "at": Vector2(22, 0), "w": 8.5, "d": 7.5, "floors": 2, "kind": "shop", "goods": "books", "trade": "scribe",
		"wall": "brick", "upper": "plaster_sky", "roof": "shingle_blue", "trade_look": "scribe", "gable_front": true, "pitch": 1.25, "lean": 0.0, "sag": 0.0, "hood": false, "green": false})
	B.append({"name": "Fletcher", "title": "Grey Goose\nbows & crossbows", "at": Vector2(26, -44), "w": 9, "d": 9.5, "old": [8, 7], "floors": 1, "kind": "shop", "goods": "goods", "trade": "fletcher", "rooms": "goose", "range": true, "ivy": true, "blind_yard": true,
		"wall": "plaster", "timber": true, "roof": "shingle_wood", "porch": true, "trade_look": "fletcher", "gable_front": true, "pitch": 1.35, "lean": 0.0, "sag": 0.0, "yard": 2.6, "green": false, "flowers": false})
	# --- around the plaza
	B.append({"name": "LootExchange", "floor_mat": "floor_dark", "title": "The Loot Exchange\nwe buy what you bring back", "at": Vector2(44, -100), "w": 17, "d": 11, "floors": 1, "h1": 5.6,
		"kind": "exchange", "wall": "stone_big", "roof": "slate", "turret": 1, "arched_windows": true, "chimney": false, "skip_roads": ["duel_path", "hearth_lane", "lantern_north"], "yaw": -90.0, "fixed": Vector2(46, -100), "trade_look": "exchange", "hood": false, "green": false, "flowers": false})
	B.append({"name": "LastHearthInn", "title": "The Last Hearth\ninn & lodging", "at": Vector2(34, -122), "w": 14, "d": 11, "floors": 3, "kind": "inn", "stairs": true,
		"wall": "stone", "upper": "plaster", "roof": "shingle_red", "turret": -1, "porch": true, "ivy": true, "skip_roads": ["duel_path", "north_east", "hearth_lane"], "yaw": -125.0, "fixed": Vector2(34, -124), "trade_look": "inn", "stack": 1.7, "vane": true, "banners": false, "pitch": 1.15})
	B.append({"name": "Runesmith", "title": "Vell the Runesmith\nstaffs, rings, amulets", "at": Vector2(-36, -126), "w": 9, "d": 8, "floors": 2, "kind": "runesmith",
		"wall": "stone_rune", "turret_wall": "stone_rune", "upper": "plaster_lilac", "roof": "shingle_plum", "turret": 1, "arched_windows": true, "skip_roads": ["duel_path", "north_west", "forge_lane"], "yaw": 125.0, "fixed": Vector2(-34, -128), "trade_look": "runesmith", "rooms": "runesmith", "hall": true, "chimney": false, "floor_mat": "floor_stone", "turret_roof": "", "flowers": false, "green": false, "hood": false})
	# --- forge quarter (west)
	B.append({"name": "Emberforge", "title": "Emberforge\nblades & hammers forged", "at": Vector2(64, -62), "w": 11, "d": 9, "floors": 1, "h1": 4.6, "kind": "smithy",
		"wall": "stone_smoked", "roof": "slate", "porch": true, "trade_look": "smith", "yard": 4.2, "rooms": "emberforge", "floor_mat": "floor_stone", "flowers": false, "green": false, "shutters": "wood_dark", "door_mat": "boards_grey"})
	B.append({"name": "WallstoneArmory", "title": "Wallstone Armory\nplate, mail & shields", "at": Vector2(-90, -30), "w": 10, "d": 8, "floors": 2, "kind": "armory",
		"wall": "stone_keep", "upper": "stone_keep", "roof": "slate", "timber": false, "trade_look": "armourer", "yard": 1.6, "roof_form": "flat", "rooms": "armory", "hall": true, "floor_mat": "floor_stone", "door_mat": "boards_grey", "chimney": false, "flowers": false, "green": false, "hood": false, "shutters": "wood_dark"})
	B.append({"name": "StashHouse", "title": "The Stash House\nleave what you can't lose", "at": Vector2(-34, -20), "w": 9, "d": 8, "floors": 1, "kind": "stash",
		"wall": "stone_dark", "roof": "shingle_teal", "chimney": false, "trade_look": "stash", "yard": 1.4, "roof_form": "hip", "pitch": 0.75, "flowers": false, "green": false, "hood": false, "shutters": "wood_dark"})
	B.append({"name": "Windmill", "title": "", "at": Vector2(-202, -4), "w": 6.4, "round": true, "floors": 3, "h1": 4.0, "hu": 3.0, "kind": "stable",
		"wall": "shingle_wood", "roof": "thatch", "roof_form": "open", "trade_look": "miller"})
	# --- east
	B.append({"name": "Bunkhouse1", "title": "Bunkhouse\na cot for a coin", "at": Vector2(86, -28), "w": 14, "d": 7, "floors": 1, "kind": "bunkhouse",
		"wall": "boards", "roof": "thatch", "trade_look": "bunk_laundry", "green": false, "hood": false})
	B.append({"name": "Bunkhouse2", "title": "Bunkhouse\na cot for a coin", "at": Vector2(84, -60), "w": 13, "d": 7, "floors": 1, "kind": "bunkhouse",
		"wall": "boards_grey", "roof": "sod", "trade_look": "bunk_sod", "green": false, "hood": false, "pitch": 0.85})
	B.append({"name": "LedgeTavern", "title": "The Ledge\ntavern", "at": Vector2(50, 14), "w": 12, "d": 9, "floors": 2, "kind": "tavern",
		"wall": "stone_warm", "upper": "plaster", "roof": "shingle_ochre", "porch": true, "skip_roads": ["east_link", "lantern_way"], "trade_look": "tavern", "yard": 3.4, "banners": false})
	B.append({"name": "Bathhouse", "stone_floor": true, "title": "Steamhollow\nbaths", "at": Vector2(98, 10), "w": 12, "d": 10, "floors": 1, "h1": 4.4, "kind": "bath",
		"wall": "stone_blue", "roof": "shingle_teal", "arched_windows": true, "trade_look": "baths", "yard": 3.6, "roof_form": "terrace", "chimney": false, "flowers": false, "hood": false})
	# --- north quarter
	B.append({"name": "CartographerTower", "title": "Cartographer\nmap data bought & sold", "at": Vector2(-52, -160), "w": 6.6, "round": true, "floors": 4, "h1": 4.0, "hu": 3.4,
		"kind": "cartographer", "wall": "stone", "roof": "shingle_blue", "trade_look": "cartographer", "roof_form": "open"})
	B.append({"name": "RelicVault", "floor_mat": "vault_floor", "title": "The Relic Vault", "at": Vector2(52, -124), "w": 11, "d": 9, "floors": 1, "h1": 5.0, "kind": "vault",
		"wall": "stone_dark", "roof": "slate", "chimney": false, "arched_windows": true, "skip_roads": ["duel_path", "lantern_north", "hearth_lane"], "trade_look": "vault", "roof_form": "steps", "flowers": false, "green": false, "hood": false, "banners": false})
	# (cathedral.gd builds it; "old" is the plot of the chapel it replaced, see _old_plots)
	B.append({"name": "Chapel", "title": "Cathedral", "at": Vector2(-96, -166), "w": 18.4, "d": 26, "old": [9, 13], "floors": 1, "kind": "cathedral", "turret": 1,
		"wall": "minster_wall", "chimney": false, "trade_look": "chapel", "yard": 1.4, "hood": false, "banners": false, "green": false, "flowers": false})
	B.append({"name": "Stables", "title": "Stables", "at": Vector2(118, -166), "w": 14, "d": 8, "floors": 1, "kind": "stable",
		"wall": "boards", "roof": "thatch", "chimney": false, "trade_look": "stables", "yard": 3.4, "flowers": false, "hood": false, "green": false})
	B.append({"name": "WardenLodge", "title": "Shaft Wardens\nask which shaft goes where", "at": Vector2(18, -176), "w": 9, "d": 7, "floors": 2, "kind": "warden",
		"wall": "stone", "upper": "boards_grey", "roof": "shingle_moss", "trade_look": "wardens", "banners": false, "hood": false, "green": false, "pitch": 0.85, "lean": 0.0})
	B.append({"name": "NorthHouse1", "title": "", "at": Vector2(-22, -156), "w": 8, "d": 7, "floors": 2, "kind": "home",
		"wall": "plaster", "roof": "shingle_red", "trade_look": "lamplighter", "yard": 2.2})
	# --- hamlets: cottages, each a little different
	var walls := ["plaster", "plaster_rose", "plaster_sky", "plaster_sage", "plaster_ochre", "plaster_lilac", "stone", "stone_warm", "boards", "brick"]
	var roofs := ["shingle_red", "shingle_blue", "shingle_plum", "shingle_ochre", "shingle_teal", "shingle_moss", "thatch", "slate", "shingle_wood"]
	var spots := [Vector2(150, -30), Vector2(172, -66), Vector2(208, -38), Vector2(226, -68), Vector2(155, -98), Vector2(114, -100),
		Vector2(150, -128), Vector2(186, -134), Vector2(-150, -30), Vector2(-172, -68), Vector2(-210, -38), Vector2(-226, -66),
		Vector2(-155, -96), Vector2(-112, -102), Vector2(-150, -128), Vector2(-186, -132), Vector2(-120, 12), Vector2(160, 10)]
	var k := 0
	for p in spots:
		var floors := 1 if r.randf() < 0.55 else 2
		B.append({"name": "Cottage%02d" % k, "title": "", "at": p, "w": r.randf_range(6.5, 9.0), "d": r.randf_range(6.0, 7.5),
			"floors": floors, "kind": "home", "wall": walls[r.randi() % walls.size()], "upper": walls[r.randi() % 6],
			"roof": roofs[r.randi() % roofs.size()], "turret": (0 if r.randf() < 0.75 else (1 if r.randf() < 0.5 else -1)),
			"porch": r.randf() < 0.4, "ivy": r.randf() < 0.35, "door_x": r.randf_range(-1.2, 1.2), "stairs": floors == 2 and r.randf() >= 0.0})
		(B[-1] as Dictionary).merge(FOLK[k], true)      # who lives there
		k += 1
	for s in B:
		if s.has("seed"):
			r.randf()      # the roll _snap would have made: keeps every other house as it was
		else:
			s.seed = hash(s.name) + town_seed
		if s.has("fixed"):
			s.at = s.fixed
		_snap(s)
	return B


## The yard beside a house as a footprint (TownBuilding.yard_side() says which side), or [].
func _yard_of(s: Dictionary) -> Array:
	var deep: float = s.get("yard", 0.0)
	if deep <= 0.0:
		return []
	var side := TownBuilding.yard_side_of(s)
	var at: Vector3 = s.pos + Basis(Vector3.UP, deg_to_rad(s.yaw)) * Vector3(side * (s.w + deep) / 2.0, 0, 0)
	return [Vector2(at.x, at.z), Vector2(deep / 2.0, s.d / 2.0), deg_to_rad(s.yaw)]


# ---------------------------------------------------------------- ground

func _stamp_all(specs: Array) -> void:
	var chan := {"dirt": 0, "cobble": 1, "flag": 2}
	for name in roads:
		var rd: Dictionary = roads[name]
		var pts: PackedVector2Array = rd.pts
		var w: float = rd.w
		var ch: int = chan[rd.kind]
		await Pace.rest("town: stamp road")
		for i in pts.size():
			var p := pts[i]
			ground.stamp_flat(p.x, p.y, w / 2 + 1.0, 5.0)
			# slight width wobble so edges are not parallel lines
			var ww := w / 2 + sin(i * 0.13 + w) * 0.35
			ground.stamp_paint(p.x, p.y, ww, ch)
			if rd.kind == "cobble":
				ground.stamp_paint(p.x, p.y, ww + 0.9, 0, 0.55)   # worn earth along the kerb
	# plaza: an irregular flagstone blob
	await Pace.rest("town: stamp road")
	for i in 60:
		await Pace.rest("town: stamp plaza")
		var a := TAU * i / 60.0
		var rr := 1.0 + 0.12 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0)
		for t in [0.0, 0.18, 0.36, 0.52, 0.68, 0.84, 1.0]:
			var p: Vector2 = Vector2(0, -96) + Vector2(cos(a) * 25.0, sin(a) * 19.0) * rr * t
			ground.stamp_flat(p.x, p.y, 4.0, 6.0)
			ground.stamp_paint(p.x, p.y, 3.5, 2)
	# open places: duel ring, training yard, camps, lookout, spring, arrival
	for c in [[Vector2(-58, -112), 18.0, 0], [Vector2(-120, -16), 15.0, 0], [Vector2(-205, -100), 14.0, 0], [Vector2(205, -100), 14.0, 0],
			[Vector2(68, -178), 9.0, 2], [Vector2(-70, 34), 4.0, 0]]:
		var cr: float = c[1]
		ground.stamp_pad(c[0], Vector2(cr, cr) * (1.05 if cr > 17.0 else 0.85), 0.0, Levels.smooth(c[0].x, c[0].y), 8.0)
		ground.stamp_paint(c[0].x, c[0].y, c[1] - 2.0, c[2], 0.6 if c[2] == 0 else 1.0)
	# The duel ring's floor, wall to wall.
	ground.stamp_paint(-58, -112, 12.6, 1)
	# The Lookout: level and paved right up to its parapet.
	ground.stamp_pad(Vector2(0, 36), Vector2(9.0, 5.0), 0.0, 0.0, 6.0)
	for lx in range(-7, 8):
		for lz in range(33, 41):
			ground.stamp_paint(lx, lz, 1.0, 1)
	# ... and over the cliff walk where it crosses, so no bare earth shows between.
	for lx in range(-9, 8):
		ground.stamp_paint(lx, 30.5, 2.6, 1)
	for p in Levels.PITS:
		ground.stamp_pad(p.c, Vector2(p.r, p.r) * 0.95, 0.0, 0.0, 8.0)
		for k in 8:
			ground.stamp_paint(p.c.x + cos(k * PI / 4) * p.r * 0.45, p.c.y + sin(k * PI / 4) * p.r * 0.45, p.r * 0.5, 2, 0.9)
	await Pace.rest("town: stamp places")
	for s in specs:
		await Pace.rest("town: stamp house")
		var half := Vector2(s.w / 2 + 1.5, (s.w if s.get("round", false) else s.d) / 2 + 1.5)
		var c2 := Vector2(s.pos.x, s.pos.z)
		ground.stamp_pad(c2, half, deg_to_rad(s.yaw), s.pos.y, 9.0)
		var yard := _yard_of(s)
		if not yard.is_empty():
			ground.stamp_pad(yard[0], (yard[1] as Vector2) + Vector2(0.6, 0.6), yard[2], s.pos.y, 6.0)
		if s.get("range", false):      # a lane to shoot down, level with the floor, the green rising either side of it
			var back := Vector2(0, -1).rotated(-deg_to_rad(s.yaw))
			ground.stamp_pad(c2 + back * 18.6, Vector2(5.0, 13.2), deg_to_rad(s.yaw), s.pos.y, 4.0)
			for k in 24:
				var on: Vector2 = c2 + back * (6.5 + k) + Vector2(0.5 * sin(k * 1.7), 0).rotated(-deg_to_rad(s.yaw))
				ground.stamp_paint(on.x, on.y, 1.5 + 0.4 * sin(k * 2.3), 0, 0.7)
		for p in _door_path(s):
			ground.stamp_paint(p.x, p.y, 1.1, 0, 0.8)
		if s.name in GONE:      # the path goes on to the bench
			for k in 10:
				var on := c2 + Vector2(0, float(s.d) / 2 + 2.0 - k * 0.7).rotated(-deg_to_rad(s.yaw))
				ground.stamp_paint(on.x, on.y, 0.9 if k < 7 else 1.5, 0, 0.8)
	ground.stamp_pad(COURT_AT, Vector2(COURT_R, COURT_R) - Vector2(0.8, 0.8), 0.0, COURT_LEVEL, 4.0)
	# level ground under every stall, up to the pads of the houses beside it
	for st: Dictionary in _stalls:
		ground.stamp_pad(st.at, STALL_PAD, deg_to_rad(st.yaw), st.level, 4.0, true)
	# the first stretch of every shaft trail, up to where the forest takes over
	for x in _shaft_xs:
		await Pace.rest("town: stamp trail")
		for k in 13:
			ground.stamp_paint(x, RING_ROAD_Z - k, 1.4, 0, 0.9)
	# stream bed: carved, wet banks
	for i in stream_pts.size():
		await Pace.rest("town: stamp stream")
		var p := stream_pts[i]
		var t := float(i) / stream_pts.size()
		var r := lerpf(1.6, 2.4, t) * (1.0 + 0.16 * sin(i * 0.9) + 0.13 * sin(i * 0.37 + 2.0))   # pools and narrows
		ground.stamp_flat(p.x, p.y, r + 1.0, 9.0)   # its own little valley: the hills used to bury the water
		ground.stamp_carve(p.x, p.y, r)
		ground.stamp_paint(p.x, p.y, r + 1.8, 3)
	Places.paint(ground)
	for i: Dictionary in Homestead.PLOTS:      # the way from every manor's gate to the street
		for k in range(1, i.way.size()):
			var a: Vector2 = i.way[k - 1]
			var b: Vector2 = i.way[k]
			var n := ceili(a.distance_to(b))
			for m in n + 1:
				var on := a.lerp(b, float(m) / n)
				ground.stamp_paint(on.x, on.y, 1.2, 0, 0.85)
	for br: Dictionary in bridges:
		ground.stamp_abutments(br.a, br.b, br.width / 2)
		if br.a.y < Rise.Z_START:      # the hillside leans across the road here: level ground to step off onto
			var over: Vector2 = (br.b - br.a).normalized().orthogonal()
			for end: Vector2 in [br.a, br.b]:
				ground.stamp_pad(end, Vector2(br.width / 2 + 0.9, 1.6), atan2(-over.y, over.x), Levels.smooth(end.x, end.y), 4.0, true)


## The worn path from a house door to the road, a point every metre.
func _door_path(s: Dictionary) -> PackedVector2Array:
	var fwd := Vector2(sin(deg_to_rad(s.yaw)), cos(deg_to_rad(s.yaw)))
	var from: Vector2 = Vector2(s.pos.x, s.pos.z) + fwd * ((s.w if s.get("round", false) else s.d) / 2 + 2.0)
	var to: Vector2 = nearest_road(from).p
	var steps := int(from.distance_to(to))
	var out := PackedVector2Array()
	for k in steps + 1:
		out.append(from.lerp(to, float(k) / maxf(steps, 1)))
	return out


const WAY_CELL := 8.0
const WAY_REACH := 4.0
var _houses: Array = []      # [centre, half size, yaw]
var _ways := {}      # cell -> [[point, half width], ...] of every street and door path


## Call before in_street(): lists the streets and door paths cell by cell.
func _map_ways(specs: Array) -> void:
	_ways.clear()
	_houses.clear()
	for name in roads:
		for p: Vector2 in roads[name].pts:
			_add_way(p, roads[name].w / 2.0)
	for s in specs:
		for p in _door_path(s):
			_add_way(p, 1.0)
		_houses.append([Vector2(s.pos.x, s.pos.z), Vector2(s.w, s.w if s.get("round", false) else s.d) * 0.5, deg_to_rad(s.yaw)])


func in_house(p: Vector2, margin := 0.0) -> bool:
	for h: Array in _houses:
		var d := (p - (h[0] as Vector2)).rotated(h[2])
		if absf(d.x) < h[1].x + margin and absf(d.y) < h[1].y + margin:
			return true
	return false


func _add_way(p: Vector2, half: float) -> void:
	var r := Vector2.ONE * (half + WAY_REACH)
	var lo := ((p - r) / WAY_CELL).floor()
	var hi := ((p + r) / WAY_CELL).floor()
	for i in range(int(lo.x), int(hi.x) + 1):
		for j in range(int(lo.y), int(hi.y) + 1):
			var c := Vector2i(i, j)
			if not _ways.has(c):
				_ways[c] = []
			_ways[c].append([p, half])


## Is this spot on a street or a house's path, or within `margin` (up to 4 m) of one?
## Nothing solid may be put there: tests/street_clear_test.gd.
func in_street(p: Vector2, margin := 0.0) -> bool:
	for d: Array in _ways.get(Vector2i((p / WAY_CELL).floor()), []):
		if p.distance_to(d[0]) < d[1] + margin:
			return true
	return false


func _build_ground() -> void:
	var g := Node3D.new()
	g.name = "Ground"
	add_child(g)
	var mat := ShaderMaterial.new()
	ground_mat = mat
	mat.shader = preload("res://scenes/outpost/materials/town_ground.gdshader")
	mat.set_shader_parameter("mask_tex", ground.paint_texture())
	mat.set_shader_parameter("mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ))
	mat.set_shader_parameter("lane_tex", _lane_texture())
	await ground.build_meshes(mat, g)
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	await Pace.rest("town: ground chunk")
	for cs in ground.build_shapes():
		body.add_child(cs)
	g.add_child(body)
	_land = body.get_rid()
	Ways.set_land(ground.height, 2.0, _land)


## For the ground's shader: how far each square metre lies to one side of the middle of its dirt lane, so that
## ruts can run along it. Where lanes meet, or run into paving, nobody's wheels have their way.
func _lane_texture() -> ImageTexture:
	var n := TownGround.SX * TownGround.SZ
	var near := PackedFloat32Array()
	var other := PackedFloat32Array()
	var off := PackedFloat32Array()
	near.resize(n)
	other.resize(n)
	off.resize(n)
	near.fill(99.0)
	other.fill(99.0)
	for name: String in roads:
		var pts: PackedVector2Array = roads[name].pts
		var dirt: bool = roads[name].kind == "dirt"
		var mine := {}
		for i in pts.size() - 1:
			var a := pts[i]
			var dir := (pts[i + 1] - a).normalized()
			for cz in range(maxi(floori(a.y - TownGround.Z0) - 5, 0), mini(floori(a.y - TownGround.Z0) + 6, TownGround.SZ)):
				for cx in range(maxi(floori(a.x - TownGround.X0) - 5, 0), mini(floori(a.x - TownGround.X0) + 6, TownGround.SX)):
					var d := Vector2(TownGround.X0 + cx, TownGround.Z0 + cz) - a
					var k := cz * TownGround.SX + cx
					var far := d.length()
					if far < 5.0 and (not mine.has(k) or far < absf(mine[k][0])):
						mine[k] = [far, dir.cross(d)]
		for k: int in mine:
			var far: float = mine[k][0] if dirt else maxf(float(mine[k][0]) - 1.5, 0.0)
			if dirt and far < near[k]:
				other[k] = minf(other[k], near[k])
				near[k] = far
				off[k] = mine[k][1]
			else:
				other[k] = minf(other[k], far)
	var img := PackedByteArray()
	img.resize(n * 2)
	for k in n:
		img[k * 2] = clampi(roundi((0.5 + off[k] / 8.0) * 255.0), 0, 255)
		img[k * 2 + 1] = roundi(255.0 * smoothstep(2.4, 4.8, other[k])) if near[k] < 5.0 else 0
	return ImageTexture.create_from_image(Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_RG8, img))


# ---------------------------------------------------------------- places

func _gy(x: float, z: float) -> float:
	return ground.height(x, z)


func _build_plaza() -> void:
	var tm := TownMesh.new()
	var c := Vector3(0, _gy(0, -96), -96)
	# Shrine of Accord: a fountain where a crystal floats in rings of runes.
	var fc := c + Vector3(10, 0, 4)
	await Pace.rest("town: plaza")
	await Pace.rest("town: district piece")
	await Shrine.build(self, tm, fc, anim)
	await Pace.rest("town: district piece")
	await Pace.rest("town: shrine")
	await Pace.rest("town: district piece")
	# benches around the fountain, facing it
	for i in 7:
		await Pace.rest("town: district piece")
		var a := TAU * i / 7.0 + 0.25
		TownFurniture.bench(tm, fc + Vector3(cos(a) * 9.0, 0, sin(a) * 9.0), rad_to_deg(atan2(-cos(a), -sin(a))), 2.4)
	# The Heart Tree: an ancient tree whose roots grip the flagstones, hung with lanterns.
	var ht := Vector3(HeartRoots.AT.x, _gy(HeartRoots.AT.x, HeartRoots.AT.y), HeartRoots.AT.y)
	await _heart_tree(tm, ht)
	await Pace.rest("town: district piece")
	await Pace.rest("town: heart tree")
	await Pace.rest("town: district piece")
	# clay between the benches: what people leave for the Shrine
	var pot_dice := RandomNumberGenerator.new()
	pot_dice.seed = 96
	await Pace.rest("town: district piece")
	for i: int in [1, 3, 5, 6]:
		await Pace.rest("town: district piece")
		var a := TAU * (i + 0.5) / 7.0 + 0.25
		var d := Vector3(cos(a), 0, sin(a))
		CliffWall.Pottery.group(tm, fc + d * 9.4, -d, pot_dice, 3, 0.1)
	await tm.pottery.flush(self, "Plaza")
	await Pace.rest("town: district piece")
	# notice board for bounties and duel challenges
	var nb := c + Vector3(18, 0, 14)
	tm.push_at(nb, -30)
	await Pace.rest("town: district piece")
	TownProps.Street.notice_board(tm)
	await Pace.rest("town: district piece")
	tm.gable_roof(Vector3.ZERO, 3.6, 1.0, 2.75, 0.9, "shingle_red", 0.25, 0.05, 0.1, 0.1, "", false)
	await Pace.rest("town: district piece")
	tm.pop()
	await Pace.rest("town: district piece")
	var nbb := Basis(Vector3.UP, deg_to_rad(-30.0))
	Carving.place(Carving.board(self, Transform3D(nbb, nb + nbb * Vector3(0, 0.8, 0.1)), Vector3(2.9, 0.36, 0.08), "Bounties & Duel Challenges", false),
		"Bounties & Duel Challenges", nb)
	# a well near the market end, where the plaza is level (it used to hang over the bank)
	TownProps.well(tm, Vector3(-13.5, 0, -86), _gy)
	await Pace.rest("town: district piece")
	await Pace.rest("town: plaza")
	await Pace.rest("town: district piece")
	tm.one_shadow = true
	tm.commit(self, "Plaza")
	await Pace.rest("town: district piece")
	var stage := TownMesh.new()
	var sp := PlayersStage.AT
	var stage_at := Vector3(sp.x, _gy(sp.x, sp.y), sp.y)
	await Pace.on_worker(func() -> void: PlayersStage.build(stage, stage_at), "town: players' stage")
	await Pace.rest("town: district piece")
	stage.commit(self, "PlayersStage", false, 60.0)
	await Pace.rest("town: district piece")
	var shade := TownMesh.new()
	PlayersStage.shade(shade, stage_at)
	await Pace.rest("town: district piece")
	shade.commit(self, "PlayersStageShade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	await Pace.rest("town: district piece")
	await Pace.rest("town: plaza commit")
	await Pace.rest("town: district piece")
	# no name stone (Noah: not necessary); the map still calls it by its name
	var named := Node3D.new()
	named.name = "ShrineNamed"
	named.position = fc
	add_child(named)
	Carving.place(named, "Shrine of Accord", fc)
	await Pace.rest("town: district piece")
	marker_nodes["TourShrine"] = fc + Vector3(0, 0, 8.5)
	await Pace.rest("town: district piece")
	marker_nodes["TourMarket"] = Vector3(-4, 0, 4)   # moved by _build_market


func _heart_tree(tm: TownMesh, base: Vector3) -> void:
	var tree := HeartRoots.build(self, base)      # wood, and what the roots did to the paving
	await Pace.rest("heart tree: trunk")
	await HeartCrown.build(tree, tm, _plants)     # all that grows and hangs on it


## Where every market stall stands. Planned before the ground is shaped, which
## is then levelled under each one (_stamp_all).
func _plan_stalls() -> void:
	_stalls.clear()   # _hits_footprint counts them
	var planned := []
	var slots := [[16, 1], [26, -1], [36, 1], [46, -1], [54, 1], [64, 1], [70, -1], [80, -1], [86, 1], [96, 1], [104, -1], [112, 1], [118, -1], [58, -1]]
	var used := []
	for i in STALLS.size():
		var s: int = slots[i][0]
		var side: int = slots[i][1]
		# The spot it was given, or the nearest free one up or down the street,
		# with room for level ground round it if there is any such spot.
		var rp := {}
		var n := Vector2.ZERO
		var p := Vector2.INF
		for room: Vector2 in [Vector2(4.2, 8.2), Vector2(2.6, 6.2)]:   # clear of buildings, of other stalls
			for step: int in [0, 4, -4, 8, -8, 12, -12, 16, -16, 20, -20]:
				for sd: int in [side, -side]:
					rp = road_point("lantern_way", s + step)
					n = Vector2(-rp.dir.y, rp.dir.x) * sd
					p = rp.p + n * 6.2
					if (step == 0 and sd != side) or _hits_footprint(p, room.x) or used.any(func(u: Vector2) -> bool: return u.distance_to(p) < room.y):
						p = Vector2.INF
					if p != Vector2.INF:
						break
				if p != Vector2.INF:
					break
			if p != Vector2.INF:
				break
		if p == Vector2.INF:
			push_warning("no room for the stall " + STALLS[i][1])
			continue
		var yaw := rad_to_deg(atan2(-n.x, -n.y))
		# level with the street in front, so the counter is at a customer's waist
		planned.append({"at": p, "yaw": yaw, "n": n, "level": Levels.smooth(rp.p.x, rp.p.y),
			"wares": STALLS[i][0], "title": STALLS[i][1]})
		used.append(p)
	_stalls = planned


func _build_market() -> void:
	# three stretches of street, so what is behind you or far off isn't drawn
	var parts: Array[TownMesh] = [TownMesh.new(), TownMesh.new(), TownMesh.new()]
	var things: Array[TownMesh] = [TownMesh.new(), TownMesh.new(), TownMesh.new()]
	var shades: Array[TownMesh] = [TownMesh.new(), TownMesh.new(), TownMesh.new()]
	var zs := _stalls.map(func(st: Dictionary) -> float: return st.at.y)
	zs.sort()
	var tm: TownMesh
	for i in _stalls.size():
		var st: Dictionary = _stalls[i]
		var part := mini(zs.find(st.at.y) * parts.size() / zs.size(), parts.size() - 1)
		tm = parts[part]
		var p: Vector2 = st.at
		var n: Vector2 = st.n
		var yaw: float = st.yaw
		var sy := _gy(p.x, p.y)
		if not _standing(st):
			_plant_pitch(tm, st, i)
			continue
		# half a second of work each: off the main thread, or the loading screen stutters
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(st.wares)
		await Pace.on_worker(func() -> void: TownProps.stall(tm, Vector3(p.x, sy, p.y), yaw, st.wares, dice, things[part]), "town: stall")
		TownProps.MarketStall.shade(shades[part], Vector3(p.x, sy, p.y), yaw, st.wares)
		# stores and wares in clay past the crate or barrel at one end of every stall
		var pot_dice := RandomNumberGenerator.new()
		pot_dice.seed = 900 + i
		var end := p + Vector2(4.1 if i % 2 else -4.1, -0.7).rotated(-deg_to_rad(yaw))
		var face := Vector2(0, 1).rotated(-deg_to_rad(yaw))
		if not _hits_footprint(end, 0.7) and nearest_road(end).dist > 2.2:
			CliffWall.Pottery.group(tm, Vector3(end.x, _gy(end.x, end.y), end.y), Vector3(face.x, 0, face.y), pot_dice, 2 + i % 4, 0.05, _gy)
		stall_sign(self, Vector3(p.x, sy, p.y), yaw, st.title, st.wares)
		await Pace.rest("town: stall")
	for i in parts.size():
		await parts[i].pottery.flush(self, "Market%d" % i)
		# the small wares: gone by 65 m from the middle of their stretch
		parts[i].commit(self, "Market%d" % i, false, 65.0)
		# the wares themselves, and all that stands about: a speck from further off than this
		var lying := things[i].commit(self, "MarketThings%d" % i, false, 65.0)
		if lying:
			lying.visibility_range_end = 60.0
		shades[i].commit(self, "MarketShade%d" % i).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		await Pace.rest("town: market stretch")
	tm = TownMesh.new()
	# bunting zig-zagging across the street between stalls and shops
	for s in range(14, 120, 9):
		# posts on alternate sides, each beside a stall and never before one
		var sd := 1.0 if (s / 9) % 2 else -1.0
		var pa := _clear_roadside("lantern_way", s, 5.0 * sd, 0.2)
		var pb := _clear_roadside("lantern_way", s + 9, -5.0 * sd, 0.2)
		if pa == Vector2.INF or pb == Vector2.INF:
			continue
		var ya := 4.6
		var ga := _gy(pa.x, pa.y)
		var gb := _gy(pb.x, pb.y)
		var on := tm
		if _through_house("Tailor", Vector3(pa.x, 0, pa.y), Vector3(pb.x, 0, pb.y), 1.3):
			on = TownMesh.new()      # drawn and thrown away: the dice again
		TownProps.MarketStall.pole(on, Vector3(pa.x, ga - 0.2, pa.y), Vector3(pa.x, ga + ya + 0.2, pa.y), 0.10, 0.06, _rng, "timber", 2.5)
		if on == tm:
			posts.append(["string", Vector3(pa.x, ga, pa.y), ya, Vector3(pb.x, gb + ya, pb.y)])
		TownProps.bunting(on, Vector3(pa.x, ga + ya, pa.y), Vector3(pb.x, gb + ya, pb.y), _rng, 0.6)
	await Pace.rest("town: bunting")
	await tm.pottery.flush(self, "Market")
	tm.one_shadow = true
	tm.commit(self, "Market")
	const Yard := preload("res://scripts/outpost/town/places/market_yard.gd")
	marker_nodes["TourMarket"] = Vector3(Yard.STOP.x, 0, Yard.STOP.y)


## Does the straight line from a to b come within r of this house, seen from above?
func _through_house(named: String, a: Vector3, b: Vector3, r: float) -> bool:
	var home := building_named(named)
	if home.is_empty():
		return false
	for f: Array in footprints:
		if (f[0] as Vector2).distance_to(Vector2(home.node.position.x, home.node.position.z)) > 0.1:
			continue
		for k in 21:
			var p := a.lerp(b, k / 20.0)
			var d := (Vector2(p.x, p.z) - (f[0] as Vector2)).rotated(f[2])
			if absf(d.x) < f[1].x + r and absf(d.y) < f[1].y + r:
				return true
	return false


static func _standing(st: Dictionary) -> bool:
	return not st.wares in STALLS_GONE


## What stands where a stall was: by turns a seat under a small tree, a seat among flowers, and goods waiting to be
## carried in to a store. The street side stays open.
func _plant_pitch(tm: TownMesh, st: Dictionary, i: int) -> void:
	var r := RandomNumberGenerator.new()      # its own, so nothing else in town moves
	r.seed = hash(st.title) + town_seed
	var turn := deg_to_rad(st.yaw)
	var at := func(x: float, z: float) -> Vector3:
		var p: Vector2 = (st.at as Vector2) + Vector2(x, z).rotated(-turn)
		return Vector3(p.x, _gy(p.x, p.y), p.y)
	var kind := i % 3
	var before: Variant = tm.plants
	tm.plants = _plants      # real trees and bushes, grown at the end
	if kind < 2:
		TownFurniture.bench(tm, at.call(0.0, 0.2), st.yaw, 2.0)
	if kind == 0:
		TownProps.tree(tm, at.call(-1.9, -0.9), r, ["blossom", "gold"][i % 2], 0.7)
		TownProps.bush(tm, at.call(1.7, -0.9), r, 0.8, "leaf_blossom")
		TownDetails.flower_clump(tm, at.call(2.3, -0.1), r)
	elif kind == 1:
		for x: float in [-2.2, -0.8, 0.8, 2.2]:
			TownDetails.flower_clump(tm, at.call(x, -0.9 + r.randf_range(-0.25, 0.25)), r)
		TownProps.rock(tm, at.call(-1.9, 0.3), r, 0.4)
	else:
		TownDetails.crates(tm, at.call(-1.0, -0.5), r)
		TownFurniture.barrel(tm, at.call(0.9, -0.6))
		TownFurniture.barrel(tm, at.call(1.7, -0.3))
		TownProps.bush(tm, at.call(-2.3, -0.9), r, 0.8, "leaf_gold")
		TownDetails.flower_clump(tm, at.call(2.6, -0.9), r)
	tm.plants = before


## The words on a stall's board, and its lamp. Merchants find their stall by the words.
func stall_sign(parent: Node, at: Vector3, yaw: float, title: String, wares: String) -> void:
	var out := Basis(Vector3.UP, deg_to_rad(yaw)).z
	Carving.place(TownProps.MarketStall.sign_words(parent, at, yaw, title, wares), title, at + out * 1.2, out)
	TownProps.MarketStall.light(parent, at, yaw)


func near_stall(p: Vector2, r: float) -> bool:
	for st in _stalls:
		if (st.at as Vector2).distance_to(p) < r:
			return true
	return false


## Within r of a stall or the ground its customers stand on.
func _hits_stall(p: Vector2, r: float) -> bool:
	for st in _stalls:
		var d := (p - (st.at as Vector2)).rotated(deg_to_rad(st.yaw))   # +y is the street side
		if absf(d.x) < STALL_ROOM.x + r and absf(d.y - 0.9) < STALL_ROOM.y + r:
			return true
	return false


## The spot nearest to s along a road, this far to its side, that is clear of
## every stall and building.
func _clear_roadside(road: String, s: float, off: float, r: float) -> Vector2:
	for step: float in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var rp := road_point(road, s + step)
		var p: Vector2 = rp.p + Vector2(-rp.dir.y, rp.dir.x) * off
		if not _hits_footprint(p, r) and not in_street(p, 0.4) and not _on_porch(p, r):
			return p
	return Vector2.INF


## How far a house's porch, washing lines and awnings reach out in front, over its whole width.
const FRONT_DEEP := {"bunk_laundry": 2.1, "bunk_sod": 2.1, "baker": 1.4}


## Is p under or among what a house has out in front? (No post may stand there; the street may run
## closer than that, so it is not part of the footprints.)
func _on_porch(p: Vector2, r: float) -> bool:
	return _fronts.any(func(f: Array) -> bool:
		var d := (p - (f[0] as Vector2)).rotated(f[2]).abs()
		return d.x < (f[1] as Vector2).x + r and d.y < (f[1] as Vector2).y + r)


func _claim_fronts(specs: Array) -> void:
	_fronts.clear()
	for s: Dictionary in specs:
		var deep: float = FRONT_DEEP.get(s.get("trade_look", ""), 0.0)
		if deep > 0.0:
			var at: Vector3 = s.pos + Basis(Vector3.UP, deg_to_rad(s.yaw)) * Vector3(0, 0, (float(s.d) + deep) / 2.0)
			_fronts.append([Vector2(at.x, at.z), Vector2(float(s.w) / 2.0, deep / 2.0), deg_to_rad(s.yaw)])


func _hits_footprint(p: Vector2, r: float) -> bool:
	if _hits_stall(p, r):
		return true
	for f in footprints:
		var c: Vector2 = f[0]
		var half: Vector2 = f[1]
		var d := (p - c).rotated(f[2])
		if absf(d.x) < half.x + r and absf(d.y) < half.y + r:
			return true
	return false


## The Moonwell's floor: level ground part of the way up the climb.
static func spring() -> Vector3:
	return Vector3(68, Levels.smooth(68, -178), -178)


func _build_stream() -> void:
	var tm := TownMesh.new()
	# water ribbon
	# (wider than its bed, so the banks draw its edge and not the ribbon)
	var across := func(i: int) -> Vector2:
		var d := (stream_pts[mini(i + 1, stream_pts.size() - 1)] - stream_pts[maxi(i - 1, 0)]).normalized()
		return Vector2(-d.y, d.x)
	var spare := TownMesh.new()
	for i in stream_pts.size() - 1:
		await Pace.rest("town: stream bank")
		var a := stream_pts[i]
		var b := stream_pts[i + 1]
		var n: Vector2 = across.call(i)
		var n1: Vector2 = across.call(i + 1)
		var w := lerpf(1.6, 2.4, float(i) / stream_pts.size()) + 2.2
		var p0 := a + n * w
		var p1 := a - n * w
		var p2 := b - n1 * w
		var p3 := b + n1 * w
		var y := ground.water_y(a.x, a.y)      # level across, falling along
		var y1 := ground.water_y(b.x, b.y)
		tm.quad(Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(p2.x, y1, p2.y), Vector3(p3.x, y1, p3.y), "stream", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		# stones and ferns at the waterline, in bunches, so the banks are no ruler
		if i > 4 and a.y < 36.0 and _rng.randf() < 0.75:
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var spot := a + n * side * (w - 1.3 + _rng.randf_range(0.1, 0.9))
			var near_road := false
			for road in roads:
				for rq: Vector2 in roads[road].pts:
					if rq.distance_to(spot) < 4.5:
						near_road = true
			if not near_road:
				for k in _rng.randi_range(1, 4):
					var bp := spot + Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.9, 0.9))
					var big := _rng.randf_range(0.14, 0.5)
					TownProps.rock(spare, Vector3(bp.x, _gy(bp.x, bp.y) - 0.08, bp.y), _rng, big)      # (asked for its dice only: quarry chips have no business in a stream)
					TownProps.boulder(tm, Vector3(bp.x, _gy(bp.x, bp.y) + big * 0.1, bp.y), Vector3(1.0, 0.56, 0.8) * big, i * 40 + k, "river_stone")
				if _rng.randf() < 0.6:
					var fp := spot + n * side * _rng.randf_range(0.5, 1.1)
					_plants.append(["fern", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.5, 0.95)), Vector3(fp.x, _gy(fp.x, fp.y) - 0.04, fp.y)),
						Color(0.3, 0.42, 0.18).lerp(Color(0.42, 0.48, 0.2), _rng.randf())])
	await _stream_stones(across)
	_rapids(tm)
	for br: Dictionary in bridges:
		await Pace.rest("town: bridges")
		TownProps.bridge(tm, Vector3(br.a.x, _gy(br.a.x, br.a.y), br.a.y), Vector3(br.b.x, _gy(br.b.x, br.b.y), br.b.y), br.width, br.stone)
	# the Moonwell: a ring of standing stones round a glowing pool
	var sp := spring()
	await preload("res://scripts/outpost/town/shrine.gd").moonwell(self, sp)
	await Pace.rest("town: moonwell")
	tm.cyl(sp + Vector3(0, 0.2, 0), 3.85, 0.04, "spring", 22)
	var gone := TownMesh.new()
	for k in 7:
		var a := TAU * k / 7.0
		var p := sp + Vector3(cos(a) * 6.2, 0, sin(a) * 6.2)
		tm.push_at(p, rad_to_deg(-a), Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)))
		var bs := BoxShape3D.new()   # (the stones themselves: shrine.gd, moonwell)
		bs.size = Vector3(0.9, 2.8 + _rng.randf() * 1.2, 0.6)
		tm.add_shape(bs, Transform3D(Basis(), Vector3(0, 1.4, 0)))
		tm.pop()
		var mp := p + Vector3(cos(a + 0.4) * 1.2, 0, sin(a + 0.4) * 1.2)
		mp.y = minf(_gy(mp.x, mp.z), _gy(mp.x - 0.6, mp.z - 0.6))
		TownProps.mushrooms(gone, mp, _rng, true)      # (they are in places/moonwell.gd now; this keeps the dice as they were)
	await Pace.rest("town: moonwell")
	tm.commit_in_squares(self, "Stream", 80.0)
	await Pace.rest("town: stream commit")
	TownFx.light(self, sp + Vector3(0, 1.5, 0), Color(0.66, 0.84, 0.90), 1.9, 14.0)
	add_child(TownFx.motes(sp + Vector3(0, 1.5, 0), 4.0, Color(0.82, 0.93, 0.95), 34))
	_name_stone(sp, 7.5, "Moonwell\ndrink, and be seen", "The Moonwell")
	await preload("res://scripts/outpost/town/stream_lip.gd").build(self, stream_pts[stream_pts.size() - 1], TownGround.WATER_Y)


## White water where the brook drops from one pool to the next, between stones it has rolled there itself.
func _rapids(tm: TownMesh) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6120
	for i in range(4, stream_pts.size() - 3):
		var a := stream_pts[i]
		var b := stream_pts[i + 1]
		if a.y > Rise.Z_START - 18.0:
			break      # (hardly a drop any more)
		# how far down its rapid each end is, a little run-out into the pool below included
		var t0 := fposmod(1.04 - (Rise.Z_START - a.y) / Rise.POOL, 1.0) / (Rise.RAPID + 0.16)
		var t1 := t0 + (b.y - a.y) / Rise.POOL / (Rise.RAPID + 0.16)
		if t0 > 1.0 or a.y < Rise.SPRING_FOOT:
			continue
		var side := (b - a).normalized().orthogonal() * 2.4
		var q := []
		for e: Array in [[a, -1.0], [a, 1.0], [b, 1.0], [b, -1.0]]:
			var at: Vector2 = e[0] + side * float(e[1])
			q.append(Vector3(at.x, ground.water_y(e[0].x, e[0].y) + 0.035, at.y))
		tm.quad(q[0], q[1], q[2], q[3], "rapid", [Vector2(-1, t0), Vector2(1, t0), Vector2(1, t1), Vector2(-1, t1)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		for k in r.randi_range(1, 3):
			var on := a + side * r.randf_range(-0.75, 0.75)
			var big := r.randf_range(0.18, 0.5)
			TownProps.boulder(tm, Vector3(on.x, _gy(on.x, on.y) + big * 0.35, on.y), Vector3(1.0, 0.75, 0.85) * big, 3300 + i * 4 + k, "river_stone")


## Stones on the bed of the stream, more of them where a bend slows the water,
## some near enough the bank to show their backs.
func _stream_stones(across: Callable) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5521
	var shapes: Array[Mesh] = []
	for k in 3:
		var bench := TownMesh.new()
		TownProps.boulder(bench, Vector3.ZERO, Vector3(0.5, 0.27, 0.4), 700 + k * 13, "river_stone")
		var am := ArrayMesh.new()
		bench._add_surface(am, "river_stone", bench._surfaces["river_stone"], PackedColorArray())
		shapes.append(am)
	const REACH := 12      # stream points to a batch, so far ones are not drawn
	for from in range(0, stream_pts.size() - 1, REACH):
		await Pace.rest("town: stream stones")
		var lay: Array[Array] = [[], [], []]
		for i in range(from, mini(from + REACH, stream_pts.size() - 1)):
			var a := stream_pts[i]
			var b := stream_pts[i + 1]
			var side: Vector2 = across.call(i)
			var crowd := 0.5 + 0.5 * sin(i * 0.55) + r.randf() * 0.5
			for k in int(a.distance_to(b) * 9.0 * crowd + r.randf()):
				var off := r.randf_range(-1.0, 1.0)
				var at := a.lerp(b, r.randf()) + side * off * 2.7
				var s := lerpf(0.13, 0.75, pow(r.randf(), 3.0))
				var y := _gy(at.x, at.y)
				if y > ground.water_y(at.x, at.y) + 0.05:
					continue
				var turn := Basis.from_euler(Vector3(r.randf_range(-0.25, 0.25), r.randf() * TAU, r.randf_range(-0.25, 0.25)))
				lay[r.randi() % 3].append(Transform3D(turn.scaled(Vector3(s, s * r.randf_range(0.8, 1.25), s)), Vector3(at.x, y + s * 0.06, at.y)))
		for k in 3:
			if lay[k].is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = shapes[k]
			mm.instance_count = lay[k].size()
			for i in lay[k].size():
				Strewn.at(mm, i, lay[k][i])
			var node := MultiMeshInstance3D.new()
			node.name = "StreamStones_%d_%d" % [from, k]
			node.multimesh = mm
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 42.0
			add_child(node)


## The duel ring's kerb and its two banks of seats: curved tiers of hewn
## stone, every block its own size and lean, laid course on course, with worn
## plank seats pegged along the tops. Collision is one plain box per stretch.
func _duel_seats(tm: TownMesh, dr: Vector3) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	# kerb round the sand: long, low old blocks, and a taller stone here and there
	# with a duellist's tally of notches cut in its edge
	var a := 0.0
	while a < TAU - 0.02:
		var step := r.randf_range(0.13, 0.19)
		if a + step > TAU - 0.06:
			step = TAU - a
		var m := a + step * 0.5
		var h := r.randf_range(0.36, 0.56)
		# a way in at each end, between the seats: nobody climbs into a duel
		if absf(angle_difference(m, 0.0)) < step * 0.5 + 0.11 or absf(angle_difference(m, PI)) < step * 0.5 + 0.11:
			a += step
			continue
		var marker := fposmod(m * 8.0 / TAU, 1.0) < step * 8.0 / TAU
		var at := Vector3(cos(m) * 13.0, h * 0.5, sin(m) * 13.0)
		tm.push(Transform3D(Basis(Vector3.UP, -m), dr + at))
		Stones.block(tm, Vector3.ZERO, Vector3(0.55, h, step * 13.0 - 0.03), "ancient_cut", Vector3(r.randfn(0, 1.6), r.randfn(0, 2.5), r.randfn(0, 2.0)), 3, 0.09)
		if marker:
			Stones.block(tm, Vector3(0.1, 0.42, 0), Vector3(0.5, 1.15, 0.62), "ancient_cut", Vector3(r.randfn(0, 3.0), r.randfn(0, 6.0), r.randfn(0, 3.0)), 5, 0.11, 0.2)
			for q in 5:
				tm.tube([Vector3(-0.155, 0.34 + q * 0.09, -0.13), Vector3(-0.165, 0.36 + q * 0.09, 0.1)], [0.011, 0.007], "ancient_dark", 4)
		tm.pop()
		var cs := BoxShape3D.new()
		cs.size = Vector3(0.55, h, step * 13.0)
		tm.add_shape(cs, Transform3D(Basis(Vector3.UP, -m), dr + at))
		a += step
	# seats: three tiers on two sides
	const COURSE := 0.45
	for half in [0, 1]:
		var a0: float = PI * 0.15 + half * PI
		var span := PI * 0.7
		for k in 3:
			var rad := 15.5 + k * 1.45
			var arc := 0.0
			while arc < span - 0.01:
				var len := r.randf_range(1.0, 1.5)
				var step := minf(len / rad, span - arc)
				if span - arc - step < 0.7 / rad:
					step = span - arc
				var m := a0 + arc + step * 0.5
				var basis := Basis(Vector3.UP, -m)
				var out := Vector3(cos(m), 0, sin(m))
				var seg_len := step * rad
				var top := COURSE * (k + 1)
				tm.push(Transform3D(basis, dr + out * rad))
				# the courses under the seat, joints broken from course to course
				for c in k + 1:
					var y := COURSE * c
					var left := seg_len
					var z := -seg_len * 0.5
					var first := true
					while left > 0.05:
						var l := left if c == k else (r.randf_range(0.5, 0.9) * seg_len if first else left)
						if c == k:
							l = left
						var sz := Vector3(1.4 + r.randf_range(-0.04, 0.05), COURSE - 0.015 + (r.randf_range(-0.04, 0.0) if c == k else 0.0), l - 0.025)
						Stones.block(tm, Vector3(r.randf_range(-0.02, 0.03), y + sz.y * 0.5, z + l * 0.5), sz, "ancient_cut",
							Vector3(r.randfn(0, 1.0), r.randfn(0, 1.6), r.randfn(0, 1.0)), 3, 0.06)
						z += l
						left -= l
						first = false
				# where people like to sit there is half a log, flat side up, or an old
				# cushion of sacking; between them only the stone, worn hollow
				var pick := r.randf()
				if pick < 0.46:
					var lw := r.randf_range(0.42, 0.62)
					Joinery.beam(tm, Vector3(r.randf_range(-0.1, 0.12), top + 0.03, -seg_len * 0.5 + r.randf_range(0.02, 0.14)), Vector3(r.randf_range(-0.1, 0.12), top + 0.03, seg_len * 0.5 - r.randf_range(0.02, 0.14)), lw, 0.12, "timber_old", r.randi() % 40, {"arris": 0.05, "rough": 0.02})
				elif pick < 0.56:
					Joinery.cushion(tm, Vector3(-0.05, top + 0.05, r.randf_range(-0.2, 0.2)), Vector3(0.5, 0.16, 0.52), "sackcloth", r.randi() % 50, 0.4, 10, 6)
				tm.pop()
				var cs := BoxShape3D.new()
				cs.size = Vector3(1.4, top + 0.08, seg_len)
				tm.add_shape(cs, Transform3D(basis, dr + out * rad + Vector3(0, (top + 0.08) * 0.5, 0)))
				arc += step


## The ring's banner pole: a young tree, its bark off, a yard lashed across for
## the cloth, last year's ribbons under it.
func _banner_pole(tm: TownMesh, p: Vector3, seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9200 + seed_value
	var top := p + Vector3(r.randf_range(-0.12, 0.12), 5.9, r.randf_range(-0.12, 0.12))
	TownProps.MarketStall.pole(tm, p + Vector3(0, -0.3, 0), top, 0.105, 0.055, r, "timber_old", 3.0)
	for k in 5:
		var a := TAU * k / 5.0
		tm.hewn(p + Vector3(cos(a) * 0.2, 0.06, sin(a) * 0.2), Vector3(0.26, 0.3, 0.22), "ancient", Vector3(r.randf_range(-8, 8), rad_to_deg(-a), 9), false)
	var yard := p.lerp(top, 0.94)
	TownProps.MarketStall.pole(tm, yard - Vector3(0.35, -0.04, 0), yard + Vector3(1.55, 0.05, 0), 0.04, 0.03, r, "timber_old", 1.0)
	TownProps.MarketStall.lash(tm, yard, Vector3.UP, 0.075, r, 4)
	StreetArt.gonfalon(tm, yard + Vector3(0.78, -0.03, 0), Vector3.RIGHT, 1.25, r.randf_range(2.6, 3.3), ["cloth_wine", "cloth_slate"][seed_value % 2], seed_value * 5, 2 + seed_value % 2)
	StreetArt._beast_head(tm, Transform3D(Basis(Vector3.UP, r.randf() * TAU), top), 0.4, "timber_old", seed_value % 2)


func _build_districts() -> void:
	var tm := TownMesh.new()
	# Duel ring: a sunken sand circle with stepped stone seats on two sides.
	var dr := Vector3(-58, _gy(-58, -112), -112)
	# (its floor is cobbles, laid by cobbles.gd where _stamp_all paints them)
	_duel_seats(tm, dr)
	await Pace.rest("town: district piece")
	for i in 4:
		await Pace.rest("town: district piece")
		var a := TAU * i / 4.0 + PI / 4
		var p := dr + Vector3(cos(a) * 14.0, 0, sin(a) * 14.0)
		StreetArt.cresset(tm, p, i)
		TownFx.light(self, p + Vector3(0, 2.3, 0), Color(1, 0.55, 0.25), 1.8, 10)
		_banner_pole(tm, p + Vector3(0.9, 0, 0), i)
	_name_stone(dr, 18.0, "Duel Ring\nblood only\nby mutual accord", "Duel Ring")
	await Pace.rest("town: district piece")
	marker_nodes["TourDuelRing"] = dr + Vector3(15.8, 0, 0)      # by the way in: the Ring behind him, no fire between
	await Pace.rest("town: district piece")
	await Pace.rest("town: duel ring")
	await Pace.rest("town: district piece")
	# Training yard, camps and watchtowers: scripts/outpost/town/places. What they used to throw is still
	# thrown, so that everything after them stays where it was.
	var ty := Vector3(-120, _gy(-120, -16), -16)
	var gone := TownMesh.new()
	for part: Vector2i in [Vector2i(0, 4), Vector2i(7, 20)]:
		var seg := []
		for i in range(part.x, part.y + 1):
			var a := TAU * i / 20.0
			seg.append(Vector2(ty.x + cos(a) * 12.0, ty.z + sin(a) * 9.0))
		TownProps.fence(gone, seg, ground, _rng, false)
	_name_post(ty, 11.0, "Training Yard")
	await Pace.rest("town: training yard")
	for cpos in [Vector3(-205, _gy(-205, -100), -100), Vector3(205, _gy(205, -100), -100)]:
		TownProps.campfire(tm, cpos)
		await Pace.rest("town: campfire")
		TownFx.light(self, cpos + Vector3(0, 1.4, 0), Color(1, 0.55, 0.2), 2.4, 12)
		add_child(TownFx.smoke(cpos + Vector3(0, 1.5, 0)))
		for i in 6:
			_rng.randf_range(-0.2, 0.2)
			_rng.randf_range(8.0, 10.0)
			TownProps.tent(gone, Vector3.ZERO, 0.0, "cloth_oat", _rng)
			await Pace.rest("town: tent")
		_name_post(cpos, 13.0, "Wanderers' Camp")
		await Pace.rest("town: camp")
	for i in 4:
		_rng.randf_range(-0.5, 0.5)
	# Windmill sails (the mill itself is a round building)
	for b in buildings:
		await Pace.rest("town: district piece")
		if (b.node as Node3D).name == "Windmill":
			var mill: Node3D = b.node
			var sails := Node3D.new()
			sails.name = "Sails"
			sails.position = Vector3(0, 9.6, 4.3)      # clear of the gallery
			mill.add_child(sails)
			var stm := TownMesh.new()
			stm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			stm.cyl(Vector3(0, -1.3, 0), 0.35, 1.7, "wood_dark", 8)
			stm.pop()
			for k in 4:
				stm.push(Transform3D(Basis(Vector3.BACK, k * PI / 2), Vector3(0, 0, 0.3)))
				Joinery.beam(stm, Vector3(0, -0.2, 0), Vector3(0, 7.2, 0), 0.24, 0.2, "timber", k + 3, {"up": Vector3.BACK, "taper": 0.55, "rough": 0.008, "arris": 0.03})
				for j in 9:      # the lattice the cloth is laced to
					var y := 1.35 + j * 0.7
					Joinery.beam(stm, Vector3(-0.16, y, 0.06), Vector3(1.32, y, -0.05), 0.07, 0.045, "timber", j + k * 9, {"up": Vector3.BACK, "arris": 0.01})
				for x: float in [0.66, 1.27]:
					Joinery.beam(stm, Vector3(x, 1.2, 0.0), Vector3(x, 7.05, 0.0), 0.05, 0.04, "timber", k + int(x * 10.0), {"up": Vector3.BACK, "arris": 0.008})
				# sailcloth, bellied by the wind between the bars; one arm is half furled
				var foot := 3.4 if k == 2 else 1.3
				Joinery.cloth(stm, 8, 24, ["cloth_oat", "cloth_oat", "cloth_rust", "cloth_oat"][k], 0, Vector2(1.2, 5.6), func(u: float, v: float) -> Vector3:
					var y := lerpf(foot, 6.95, v)
					return Vector3(lerpf(0.09, 1.3, u) - 0.05 * absf(sin((y - 1.35) / 0.7 * PI)) * u, y + 0.05 * sin(u * 4.0 + k), 0.1 + 0.1 * sin(u * PI) * (0.55 + 0.45 * absf(sin((y - 1.35) / 0.7 * PI)))))
				if k == 2:
					stm.tube([Vector3(0.08, 3.3, 0.14), Vector3(0.6, 3.22, 0.17), Vector3(1.32, 3.32, 0.12)], [0.09, 0.13, 0.07], "sackcloth", 9)
				for j in 8:
					stm.tube([Vector3(0.1, 1.75 + j * 0.7, 0.11), Vector3(-0.13, 1.68 + j * 0.7, 0.05)], [0.012, 0.012], "rope", 4)
				stm.pop()
			stm.commit(sails, "Sails")
			anim.spin(sails, Vector3(0, 0, 0.45))
	await Pace.rest("town: windmill")
	await Pace.rest("town: district piece")
	# yards: stores kept along the side wall of every other house
	var pot_dice := RandomNumberGenerator.new()
	pot_dice.seed = 41
	await Pace.rest("town: district piece")
	var all := _building_specs()
	for i in range(0, all.size(), 2):
		await Pace.rest("town: district piece")
		if all[i / 2].get("yard", 0.0) > 0.0:
			continue      # that ground is spoken for
		var f: Array = footprints[i]
		var sx := 1.0 if i % 4 == 0 else -1.0
		var out := Vector2(sx, 0).rotated(-float(f[2]))
		var p: Vector2 = f[0] + Vector2(sx * (f[1].x + 0.62), f[1].y * pot_dice.randf_range(-0.4, 0.5)).rotated(-float(f[2]))
		if ground.relief(p.x, p.y, 0.9) < 0.5 and nearest_road(p).dist > 2.4:
			CliffWall.Pottery.group(tm, Vector3(p.x, _gy(p.x, p.y), p.y), Vector3(out.x, 0, out.y), pot_dice, pot_dice.randi_range(2, 4), 0.15, _gy)
	await tm.pottery.flush(self, "Yard")
	await Pace.rest("town: district piece")
	tm.commit_in_squares(self, "Districts", 125.0)


func _build_cliff_edge() -> void:
	## The old drystone wall along the lip, the Lookout's parapet, the arrival
	## steps and cairns: cliff_wall.gd.
	var tm := TownMesh.new()
	var arrival_x := -70.0
	var wall := CliffWall.new()
	await wall.build(self, tm, _gy)
	# Lookout: a little stone balcony jutting over the drop with a railing.
	var lc := Vector3(0, 0, 36.0)
	# The slab is only the bed; the stones you walk on are laid by cobbles.gd.
	tm.box(lc + Vector3(0, -0.32, 1.5), Vector3(16, 0.4, 7), "stone_dark", Vector3.ZERO, false)
	var deck := BoxShape3D.new()
	deck.size = Vector3(16, 0.5, 7)
	tm.add_shape(deck, Transform3D(Basis(), lc + Vector3(0, -0.25, 1.5)), "cobble")
	TownDetails.spyglass_spot(self, Transform3D(Basis(), lc + Vector3(3, 0, 2.75)), "lookout")
	var stand := CylinderShape3D.new()
	stand.radius = 0.3
	stand.height = 1.5
	tm.add_shape(stand, Transform3D(Basis(), lc + Vector3(3, 0.75, 2.75)))
	# (in the corner by the parapet, clear of both streets, turned to whoever comes down Lantern Way)
	Carving.place(Carving.post(self, lc + Vector3(6.9, 0, -2.0), -150.0, "The Lookout"), "The Lookout", lc)
	# Arrival trailhead: its gate and sign are cliff_guard.gd's.
	var ap := Vector3(arrival_x, 0, 38.0)
	marker_nodes["OutpostArrival"] = [ap + Vector3(0, 0, -1.0), 180.0]
	tm.one_shadow = true
	tm.commit(self, "CliffEdge")


func _build_lamps_and_lanterns() -> void:
	var tm := TownMesh.new()
	var lights := []
	for name in roads:
		if name in ["ring_road", "duel_path"]:
			continue
		var pts: PackedVector2Array = roads[name].pts
		var w: float = roads[name].w
		var spacing := 22.0 if roads[name].kind == "cobble" else 34.0
		var s := 8.0
		var side := 1.0
		while s < pts.size() - 4:
			var rp := road_point(name, s)
			var n := Vector2(-rp.dir.y, rp.dir.x) * side
			var p: Vector2 = rp.p + n * (w / 2 + 0.9)
			if _hits_stall(p, 0.4):      # beside the stall, not in front of its counter
				p = _clear_roadside(name, s, (w / 2 + 0.9) * side, 0.4)
			for shift: float in [3.0, -3.0, 6.0, -6.0]:      # where streets cross: beside both, in neither
				if p == Vector2.INF or not in_street(p, 0.4):
					break
				rp = road_point(name, s + shift)
				n = Vector2(-rp.dir.y, rp.dir.x) * side
				p = rp.p + n * (w / 2 + 0.9)
			for shift: float in [2.0, -2.0, 4.0, -4.0, 6.0, -6.0, 8.0, -8.0]:      # along the street, clear of a porch or a signpost
				if p == Vector2.INF or not (_on_porch(p, 0.8) or Places.at_signpost(p)):
					break
				rp = road_point(name, s + shift)
				n = Vector2(-rp.dir.y, rp.dir.x) * side
				p = rp.p + n * (w / 2 + 0.9)
			if p != Vector2.INF and not in_street(p, 0.4) and not _on_porch(p, 0.8) and not _hits_footprint(p, 0.4 if near_stall(p, 6.0) else 1.0) and ground.is_flat(p.x, p.y):
				var lp := TownProps.lamp_post(tm, Vector3(p.x, _gy(p.x, p.y), p.y), rad_to_deg(atan2(-n.x, -n.y)) + 90, _rng)
				lights.append(lp)
				posts.append(["lamp", Vector3(p.x, _gy(p.x, p.y), p.y), 3.8, lp])
				await Pace.rest("town: lamp post")
			s += spacing
			side = -side
	tm.commit_in_squares(self, "Lamps", 100.0)
	await Pace.rest("town: lamps commit")
	for i in lights.size():
		if i % 2 == 0:
			TownFx.light(self, lights[i], Color(1, 0.7, 0.4), 1.2, 9.0)
	# sky lanterns drifting over Lantern Way and the plaza
	# (folded paper, three shapes: a pleated drum, a lotus bud, a tall one like a pear)
	var paper: Array[Mesh] = []
	for kind in 3:
		var lm := TownMesh.new()
		_paper_lantern(lm, kind)
		var holder := Node3D.new()
		paper.append(lm.commit(holder, "L", false).mesh)
		holder.free()
	var root := Node3D.new()
	root.name = "SkyLanterns"
	add_child(root)
	for i in 34:
		var p: Vector2
		if i < 22:
			var rp := road_point("lantern_way", _rng.randf_range(6, 118))
			p = rp.p + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-3, 3))
		else:
			p = Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-112, -80))
		var l := MeshInstance3D.new()
		l.mesh = paper[i % 3]
		l.position = Vector3(p.x, _gy(p.x, p.y) + _rng.randf_range(7.5, 12.0), p.y)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sc := _rng.randf_range(0.8, 1.3)
		l.scale = Vector3(sc, sc, sc)
		root.add_child(l)
		anim.bob(l, _rng.randf_range(0.2, 0.5), _rng.randf_range(0.4, 0.8), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))


func _paper_lantern(t: TownMesh, kind: int) -> void:
	var prof: Array = [[Vector2(0.13, 0.0), Vector2(0.25, 0.1), Vector2(0.28, 0.26), Vector2(0.25, 0.42), Vector2(0.12, 0.52)],
		[Vector2(0.09, 0.0), Vector2(0.27, 0.12), Vector2(0.24, 0.3), Vector2(0.11, 0.46), Vector2(0.02, 0.56)],
		[Vector2(0.15, 0.0), Vector2(0.24, 0.16), Vector2(0.18, 0.38), Vector2(0.13, 0.55), Vector2(0.07, 0.62)]][kind]
	const N := 16
	for k in prof.size() - 1:
		for i in N:
			var pt := func(j: int, row: int) -> Vector3:
				var a := TAU * j / N
				var rad: float = (prof[row] as Vector2).x * (0.86 if j % 2 else 1.0)      # the pleats
				return Vector3(cos(a) * rad, (prof[row] as Vector2).y, sin(a) * rad)
			t.quad(pt.call(i + 1, k), pt.call(i, k), pt.call(i, k + 1), pt.call(i + 1, k + 1), "lantern_paper")
	for row in [0, prof.size() - 1]:      # a sheet across each end, or you look right through it
		var rim: Vector2 = prof[row]
		var up := Vector3.UP if row else Vector3.DOWN
		for i in 8:
			var a := TAU * i / 8.0
			var c := TAU * (i + 1) / 8.0
			t.tri(Vector3(0, rim.y, 0), Vector3(cos(a) * rim.x, rim.y, sin(a) * rim.x), Vector3(cos(c) * rim.x, rim.y, sin(c) * rim.x), "lantern_paper", [], [up, up, up])


var _stairs_gone: Array[int] = []      # where in footprints the stairs that were taken out are

## A house that outgrew its plot ("old" in its spec: how big it was) must not send
## every tree in town somewhere else. The dice below see the plot as it was, and
## whatever they put where the house stands now goes to `spare`, unused.
var _lane_at := Vector2.INF     # the house with the range (spec "range") and how it is turned
var _lane_yaw := 0.0
var _outgrown: Array = []      # [its plot now, its plot then], each [house, doorstep, yard]


func _outgrow(specs: Array) -> void:
	_outgrown.clear()
	for s: Dictionary in specs:
		if s.get("range", false):
			_lane_at = Vector2(s.pos.x, s.pos.z)
			_lane_yaw = deg_to_rad(s.yaw)
		if s.has("old"):
			var was := s.duplicate()
			was.w = s.old[0]
			was.d = s.old[1]
			was.pos = Vector3(s.old_at.x, s.pos.y, s.old_at.y)
			_outgrown.append([_plot_of(s) + [_yard_of(s)], _plot_of(was) + [_yard_of(was)]])


## The old city's stairs and ruins as they stood before the land climbed to the Wall: made on that land and thrown
## away again. Trees and bushes are diced against them, so that those south of the climb stand where they always did.
var _built_before: Array = []
var _new_plots: Array = []


func _dice_of_old() -> void:
	var now := footprints
	footprints = footprints.duplicate()
	var dice := _rng.state
	var plants := _plants.duplicate()
	var plots := ground.without_plots()
	ground.hgt = ground.unclimbed
	var old_walls := Terraces.new()
	for st: Dictionary in await old_walls.build(self, ground, _hits_footprint):
		footprints.append([Vector2(st.top.x, st.top.z), Vector2(2.2, 2.2), 0.0])
		footprints.append([Vector2(st.foot.x, st.foot.z), Vector2(2.2, 2.2), 0.0])
	ground.with_plots(plots)
	var old := Ruins.new()
	footprints.append_array(await old.build(self, ground, func(p: Vector2, r: float) -> bool: return _hits_footprint(p, r) or Homestead.on_land(p, r)))
	for named: String in ["Terraces", "Ruins"]:
		var n := get_node(named)
		remove_child(n)
		n.free()
	_built_before = footprints
	footprints = now
	_plants = plants
	_rng.state = dice


func _plots_before() -> Array:
	return _built_before.map(func(f: Array) -> Array:
		for o: Array in _outgrown:
			var i: int = o[0].find(f)
			if i >= 0:
				return o[1][i]
		return f)


static func _off_plot(p: Vector2, c: Vector2, half: Vector2, yaw: float) -> float:
	var d := (p - c).rotated(yaw).abs() - half
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()


## Is this Lily's fountain court, or within r of it?
static func in_court(p: Vector2, r := 0.0) -> bool:
	return p.distance_to(COURT_AT) < COURT_R + r or COURT_NECK.grow(r).has_point(p)


## Is there a grown house, or its yard, within r of p?
func _built_over(p: Vector2, r: float) -> bool:
	return in_court(p, r) or _outgrown.any(func(o: Array) -> bool: return _off_plot(p, o[0][0][0], o[0][0][1], o[0][0][2]) < r)


## ... or a place that is kept clear of trees and bushes?
func _taken(p: Vector2, r: float) -> bool:
	return _built_over(p, r) or Places.clears(p, r) or Homestead.on_land(p, minf(r, 1.5)) or _on_lane(p, r) or _newly_built(p, r)


## ... or something of the old city that stands elsewhere since the land climbs?
func _newly_built(p: Vector2, r: float) -> bool:
	return p.y < Rise.Z_START + 5.0 and _new_plots.any(func(f: Array) -> bool: return _off_plot(p, f[0], f[1], f[2]) < r * 0.6)


## ... or where the Grey Goose shoots?
func _on_lane(p: Vector2, r: float) -> bool:
	if p.distance_squared_to(_lane_at) > 2500.0:
		return false
	var q := (p - _lane_at).rotated(_lane_yaw)
	return preload("res://scripts/outpost/stores/goose_yard.gd").on_lane(q.x, q.y, r)


## Is this spot kept flat (more than `most`) or uneven, as far as planting goes?
func _no_planting(x: float, z: float, most: float) -> bool:
	var p := Vector2(x, z)
	if Homestead.on_land(p, 11.0) and not _built_over(p, 11.0):      # as if nobody had levelled the plots
		var was := ground.before_plots(x, z)
		return was.x > most or was.y > 1.1
	if not _built_over(p, 11.0):
		return ground._cell(ground.flat, x, z) > most or ground.old_relief(x, z) > 1.1
	# beside a grown house: as flat as its old plot and the street would make it
	var x0 := floorf(x)
	var z0 := floorf(z)
	return in_court(p, 11.0) and ground.old_relief(x, z) > 1.1 or lerpf(lerpf(_flat_before(x0, z0), _flat_before(x0 + 1.0, z0), x - x0), lerpf(_flat_before(x0, z0 + 1.0), _flat_before(x0 + 1.0, z0 + 1.0), x - x0), z - z0) > most


func _flat_before(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var f := 0.0
	for o: Array in _outgrown:
		var was: Array = o[1]
		f = maxf(f, 1.0 - smoothstep(0.0, 9.0, _off_plot(p, was[0][0], (was[0][1] as Vector2) + Vector2(1.5, 1.5), was[0][2])))
		if not was[2].is_empty():
			f = maxf(f, 1.0 - smoothstep(0.0, 6.0, _off_plot(p, was[2][0], (was[2][1] as Vector2) + Vector2(0.6, 0.6), was[2][2])))
	var street := nearest_road(p)
	return maxf(f, 1.0 - smoothstep(float(street.w) / 2.0 + 1.0, float(street.w) / 2.0 + 6.0, street.dist))


func _build_nature() -> void:
	var now := footprints
	_new_plots = now.filter(func(f: Array) -> bool: return not f in _built_before)
	footprints = _plots_before()
	var spare := TownMesh.new()
	spare.plants = []
	var tm := TownMesh.new()
	tm.plants = _plants
	var kinds_town := ["oak", "oak", "autumn", "blossom", "poplar", "gold", "oak"]
	var placed := []
	var tries := 0
	while placed.size() < 190 and tries < 6000:
		tries += 1
		await Pace.rest("town: trees")
		var x := _rng.randf_range(-258, 258)
		var z := _rng.randf_range(-184, 34)
		var p := Vector2(x, z)
		if ground._cell(ground.carve, x, z) > 0.1 or _hits_footprint(p, 4.0) or _no_planting(x, z, 0.2) or _in_homestead(p):
			continue
		var ok := true
		for q in placed:
			if (q as Vector2).distance_to(p) < 7.0:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var kind: String = kinds_town[_rng.randi() % kinds_town.size()]
		if z < -165:
			kind = "pine" if _rng.randf() < 0.7 else "oak"
		elif Vector2(68, -178).distance_to(p) < 30.0:
			kind = "silver"
		elif z > 15:
			kind = "blossom" if _rng.randf() < 0.6 else "oak"
		elif absf(x) > 200:
			kind = "pine" if _rng.randf() < 0.5 else "autumn"
		TownProps.tree(spare if _taken(p, 4.0) or Rise.heath(x, z) > 0.35 else tm, Vector3(x, _gy(x, z), z), _rng, kind, _rng.randf_range(0.85, 1.35))
	await load("res://scripts/outpost/town/wood_edge.gd").grow(self, tm, placed, spare)
	# bushes, flowers, rocks, mushrooms
	var flowers := ["", "leaf_blossom", "leaf_gold", ""]
	for i in 320:
		await Pace.rest("town: bushes and rocks")
		var x := _rng.randf_range(-258, 258)
		var z := _rng.randf_range(-186, 34)
		var by_gate := Vector2(x, z).distance_to(Vector2(140, 36)) < 11.0      # the water gate is not to be hidden
		var to := spare if by_gate or _taken(Vector2(x, z), 1.5) else tm
		if ground._cell(ground.carve, x, z) > 0.5:
			if _rng.randf() < 0.3:
				TownProps.rock(spare if by_gate else tm, Vector3(x, _gy(x, z), z), _rng, _rng.randf_range(0.3, 0.7))
			continue
		if _hits_footprint(Vector2(x, z), 1.5) or _no_planting(x, z, 0.9) or _in_homestead(Vector2(x, z)):
			continue
		var roll := _rng.randf()
		if roll < 0.55:
			TownProps.bush(to, Vector3(x, _gy(x, z), z), _rng, _rng.randf_range(0.7, 1.3), flowers[_rng.randi() % flowers.size()])
		elif roll < 0.8:
			TownProps.rock(to, Vector3(x, _gy(x, z), z), _rng, _rng.randf_range(0.4, 1.4))
		else:
			TownProps.mushrooms(to, Vector3(x, _gy(x, z), z), _rng, z < -150 or _rng.randf() < 0.2)
	# flower beds along house walls
	for f in footprints:
		var c: Vector2 = f[0]
		var half: Vector2 = f[1]
		if _rng.randf() < 0.5:
			continue
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var local := Vector2(side * (half.x + 0.7), _rng.randf_range(-half.y * 0.5, half.y * 0.5))
		var wp: Vector2 = c + local.rotated(-f[2])
		TownProps.bush(spare if _taken(wp, 0.4) else tm, Vector3(wp.x, _gy(wp.x, wp.y), wp.y), _rng, 0.6, ["leaf_blossom", "leaf_gold", "leaf_autumn"][_rng.randi() % 3])
	footprints = now
	for i in range(_stairs_gone.size() - 1, -1, -1):      # so grass grows here
		footprints.remove_at(_stairs_gone[i])
	_stairs_gone.clear()
	await Pace.rest("town: flower beds")
	for s in _building_specs():
		if s.name in GONE:
			_plant_plot(tm, s)
	tm.one_shadow = true
	tm.commit(self, "Nature")
	await Pace.rest("town: nature commit")
	var list := Node3D.new()
	list.name = "PlantList"
	list.set_meta("plants", _plants)
	list.set_meta("built_on", footprints)      # with the terraces and ruins, which a town read from the cache does not know of (meadow.gd)
	add_child(list)
	await _build_grass()


## A little garden where a house used to be: a bench under a blossom tree at the end of the old door path,
## shrubs and flowers round the edge, grass over the rest.
func _plant_plot(tm: TownMesh, s: Dictionary) -> void:
	var c := Vector2(s.pos.x, s.pos.z)
	var turn := deg_to_rad(s.yaw)
	var yard := _yard_of(s)
	footprints = footprints.filter(func(f: Array) -> bool:      # so grass grows here
		return (f[0] as Vector2).distance_to(c) > 0.1 and (yard.is_empty() or (f[0] as Vector2).distance_to(yard[0]) > 0.1))
	var at := func(x: float, z: float) -> Vector3:
		var p := c + Vector2(x, z).rotated(-turn)
		return Vector3(p.x, _gy(p.x, p.y), p.y)
	var r := RandomNumberGenerator.new()      # its own, so nothing else in town moves
	r.seed = hash(s.name) + town_seed
	var w: float = s.w / 2.0
	var d: float = s.d / 2.0
	TownFurniture.bench(tm, at.call(0.0, -1.5), s.yaw, 2.0)
	TownProps.tree(tm, at.call(-2.6, -2.7), r, "blossom", 0.95)
	TownProps.tree(tm, at.call(w - 0.4, -0.9), r, "gold", 0.75)
	for x: float in [-w - 0.4, -0.7, 0.9, 2.6, w + 0.3]:
		TownProps.bush(tm, at.call(x + r.randf_range(-0.3, 0.3), -d + r.randf_range(-0.2, 0.4)), r, r.randf_range(0.8, 1.2), ["", "leaf_blossom"][r.randi() % 2])
	for side: float in [-1.0, 1.0]:
		TownProps.bush(tm, at.call(side * (w - 0.2), r.randf_range(1.0, 2.0)), r, r.randf_range(0.7, 0.95), "leaf_gold" if side > 0.0 else "leaf_blossom")
		for z: float in [0.6, 2.4]:
			TownDetails.flower_clump(tm, at.call(side * r.randf_range(1.9, 2.4), z + r.randf_range(-0.3, 0.3)), r)
		TownProps.rock(tm, at.call(side * r.randf_range(1.7, 2.0), d - 0.3), r, r.randf_range(0.3, 0.45))
	# people who used to call at the house meet here (PeopleRoster haunts, RomanceOutpost)
	var here := Node3D.new()
	here.name = PLOT_NAMES.get(s.name, s.name + "Garden")
	here.position = at.call(0.0, 0.0)
	add_child(here)
	marker_nodes[here.name + "_Door"] = at.call(0.0, 1.2)


## Where the four plots of Cliffside Row were. Kept because the dice for trees and bushes saw them:
## without this every plant in town would move. The manors' plots: Homestead.on_land (_taken).
func _in_homestead(p: Vector2) -> bool:
	for c in [Vector2(-213, 17), Vector2(-194, 11), Vector2(-167, 8), Vector2(-139, 12)]:
		if absf(p.x - c.x) < 9.0 and p.y > c.y - 9.0 and p.y < c.y + 14.0:
			return true
	return false


func grass_material(far_share: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/outpost/materials/town_grass.gdshader")
	mat.set_shader_parameter("mask_tex", ground.paint_texture())
	mat.set_shader_parameter("mask_rect", Vector4(TownGround.X0 - 0.5, TownGround.Z0 - 0.5, TownGround.SX, TownGround.SZ))
	mat.set_shader_parameter("far_share", far_share)
	mat.set_shader_parameter("flex", 0.2)
	mat.set_shader_parameter("flex_height", 0.3)
	mat.set_shader_parameter("push_ground", 1.0)
	return mat


func _build_grass() -> void:
	const BLADES := 80
	const FAR_BLADES := 14
	const CHUNK := 24.0
	const STEP := 1.25
	const NEAR := 43.0     # chunks nearer than this get the full blades
	var turf := preload("res://scripts/plants/turf_mesh.gd")
	var mat := grass_material(float(FAR_BLADES) / BLADES)
	var meshes: Array[ArrayMesh] = [turf.patch(BLADES, BLADES, 1.6, 0.17, 0.42, 2, town_seed),
			turf.patch(FAR_BLADES, BLADES, 1.6, 0.17, 0.42, 0, town_seed)]
	for m in meshes:
		m.surface_set_material(0, mat)
	await Pace.rest("town: grass blades")
	var root := Node3D.new()
	root.name = "Grass"
	add_child(root)
	var rng := RandomNumberGenerator.new()   # its own, so grass never moves anything else
	rng.seed = town_seed + 71
	var n := int(CHUNK / STEP)
	for cz in 10:
		for cx in int(520.0 / CHUNK):
			await Pace.rest("town: grass")
			var xf: Array[Transform3D] = []
			for i in n * n:
				if i & 127 == 127:
					await Pace.rest("town: grass tufts")
				var x := -260.0 + cx * CHUNK + (i % n + rng.randf()) * STEP
				var z := -198.0 + cz * CHUNK + (i / n + rng.randf()) * STEP
				var yaw := rng.randf() * TAU
				if rng.randf() > grass_density or z > 39.0 or ground._cell(ground.carve, x, z) > 0.3:
					continue
				# Level ground is a street (the mask keeps blades off it) or the land
				# round a house, which wants grass right up to the wall.
				if ground._cell(ground.flat, x, z) > 0.8 and (_hits_footprint(Vector2(x, z), 0.75) or Homestead.on_house(Vector2(x, z))):
					continue
				if in_court(Vector2(x, z), -0.5) or Places.bare(Vector2(x, z)):
					continue
				var up := Vector3(_gy(x - 0.7, z) - _gy(x + 0.7, z), 1.4, _gy(x, z - 0.7) - _gy(x, z + 0.7)).normalized()
				if up.y < 0.86:
					continue
				var side := up.cross(Vector3.FORWARD).normalized()
				xf.append(Transform3D(Basis(side, up, side.cross(up)) * Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), Vector3(x, _gy(x, z) - 0.01, z)))
			if xf.is_empty():
				continue
			for far in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[far]
				mm.instance_count = xf.size()
				for i in xf.size():
					Strewn.at(mm, i, xf[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if far:
					mmi.visibility_range_begin = NEAR
				mmi.visibility_range_end = 96.0 if far else NEAR
				root.add_child(mmi)


# ---------------------------------------------------------------- markers & labels

## Where a landmark's sign stands: beside the nearest street, `out` metres
## from the landmark at most, and facing the people on that street.
func _sign_spot(c: Vector3, out: float) -> Array:
	var rd := nearest_road(Vector2(c.x, c.z))
	var to := Vector2(0, 1)
	var far := out
	if rd.dist < INF:
		to = ((rd.p as Vector2) - Vector2(c.x, c.z)).normalized()
		far = clampf(float(rd.dist) - float(rd.w) * 0.5 - 1.4, 2.0, out)
	var side := Vector2(-to.y, to.x)
	var p := Vector2(c.x, c.z) + to * far + side * 3.2
	for shift: float in [3.2, -3.2, 5.5, -5.5, 8.0]:
		p = Vector2(c.x, c.z) + to * far + side * shift
		if not _hits_footprint(p, 1.8):
			break
	return [Vector3(p.x, _gy(p.x, p.y) - 0.05, p.y), rad_to_deg(atan2(to.x, to.y))]


func _name_stone(c: Vector3, out: float, text: String, title: String) -> void:
	var at := _sign_spot(c, out)
	Carving.place(Carving.stone(self, at[0], at[1], text), title, c)


func _name_post(c: Vector3, out: float, title: String) -> void:
	var at := _sign_spot(c, out)
	Carving.place(Carving.post(self, at[0], at[1], title), title, c)


func _build_markers() -> void:
	var root := Node3D.new()
	root.name = "Markers"
	add_child(root)
	for b in buildings:
		var nm := String((b.node as Node3D).name)
		var mk: Dictionary = b.markers
		if nm == "LastHearthInn":
			_marker(root, "InnDoor", b.door, "inn_markers", (b.node as Node3D).rotation_degrees.y + 180.0)
			_marker(root, "TourInn", b.door + ((b.node as Node3D).global_basis.z * 2.0), "tour_stops")
			for k in ["InnkeeperSpot", "FirstNightBed", "FirstNightRoomDoor", "InnUpstairs", "InnStairsFoot"]:
				if mk.has(k):
					_marker(root, k, mk[k], "inn_markers" if not k in ["InnUpstairs", "InnStairsFoot"] else "")
		if nm == "LootExchange" and mk.has("TourExchange"):
			_marker(root, "TourExchange", mk["TourExchange"], "tour_stops")
		for k in mk:
			if k in ["Shopkeeper", "Barkeep", "Appraiser", "Warden"]:
				_marker(root, "%s_%s" % [nm, k], mk[k], "npc_spots")
		_marker(root, "%s_Door" % nm, b.door, "building_doors")
	for k in marker_nodes:
		var v = marker_nodes[k]
		var group := "tour_stops" if String(k).begins_with("Tour") else ("building_doors" if String(k).ends_with("_Door") else "")
		if v is Array:
			_marker(root, k, v[0], group, v[1])
		else:
			_marker(root, k, v, group)
	_marker(root, "TourWallGate", Vector3(0, _gy(0, RING_ROAD_Z + 12), RING_ROAD_Z + 12), "tour_stops")


func _marker(root: Node3D, name: String, pos: Vector3, group: String, yaw: float = 0.0) -> void:
	var m := Marker3D.new()
	m.name = name
	root.add_child(m)
	# spots inside buildings know their own floor; open-air ones take the ground
	m.global_position = Vector3(pos.x, maxf(_gy(pos.x, pos.z), pos.y) if group in ["npc_spots", "inn_markers", "building_doors", ""] else _gy(pos.x, pos.z), pos.z)
	m.rotation_degrees.y = yaw
	if group != "":
		m.add_to_group(group, true)


## Inn spots for the intro, in global coordinates (same as the inn_markers group).
func inn_info() -> Dictionary:
	var b := building_named("LastHearthInn")
	if b.is_empty():
		return {}
	var m: Dictionary = b.markers
	return {"door": b.door, "counter": m.get("InnkeeperSpot", b.door), "first_night_bed": m.get("FirstNightBed", b.door),
		"first_night_room_door": m.get("FirstNightRoomDoor", b.door)}


## All building results (for tests and other systems).
func building_named(n: String) -> Dictionary:
	for b in buildings:
		if (b.node as Node3D).name == n:
			return b
	return {}


# ---------------------------------------------------------------- getting about

## Way from a to b along the streets (world points, ground height), for people
## who should not walk into a retaining wall. Short hops on open ground go
## straight. Built the first time someone asks.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	# in and out of a sunken place by its stairs, never over its wall
	var from := Levels.pit_at(Vector2(a.x, a.z), 1.0)
	if not from.is_empty() and a.y > _gy(from.c.x, from.c.y) + float(from.depth) - 0.4:
		from = {}      # still up on the rim
	var to := Levels.pit_at(Vector2(b.x, b.z), -0.5)
	if from == to:
		return _streets(a, b) if from.is_empty() else PackedVector3Array([b])
	var out := PackedVector3Array()
	if not from.is_empty():
		var up := _pit_way(from, a, b)
		up.reverse()
		var at := Vector2(a.x, a.z) - (from.c as Vector2)
		var dir := (Vector2(up[-1].x, up[-1].z) - (from.c as Vector2)).normalized()
		while absf(at.cross(dir)) < 1.7 and at.dot(dir) > dir.dot(Vector2(up[0].x, up[0].z) - (from.c as Vector2)):
			up.remove_at(0)      # on the stairs already
		out.append_array(up)
		a = up[-1]
	if to.is_empty():
		out.append_array(_streets(a, b))
		return out
	var down := _pit_way(to, b, a)
	out.append_array(_streets(a, down[0]))
	out.append_array(down.slice(1))
	out.append(b)
	return out


## Down the stairs of pit p that suit somebody going between `inside` and `outside` best:
## before them, their lip, halfway, their foot.
func _pit_way(p: Dictionary, inside: Vector3, outside: Vector3) -> PackedVector3Array:
	var best := PackedVector3Array()
	var least := INF
	for turn: float in p.stairs:
		var dir := Levels.pit_stair(p, turn)
		var way := PackedVector3Array()
		for r: float in [p.r + 4.0, p.r + 1.0, p.r - 3.6, p.r - 7.4]:
			var at: Vector2 = p.c + dir * r
			way.append(Vector3(at.x, _gy(at.x, at.y), at.y))
		var far := way[-1].distance_to(inside) + way[0].distance_to(outside)
		if far < least:
			least = far
			best = way
	return best


func _streets(a: Vector3, b: Vector3) -> PackedVector3Array:
	var flat_d := Vector2(a.x - b.x, a.z - b.z).length()
	if flat_d < 10.0 and absf(a.y - b.y) < 1.2:
		return PackedVector3Array([b])
	if _nav == null:
		_nav = _build_nav()
	var ia := _nav.get_closest_point(a)
	var ib := _nav.get_closest_point(b)
	if ia < 0 or ib < 0:
		return PackedVector3Array([b])
	var out := _nav.get_point_path(ia, ib)
	# skip the first corner if we are already past it
	if out.size() > 1 and Vector2(out[1].x - a.x, out[1].z - a.z).length() < Vector2(out[1].x - out[0].x, out[1].z - out[0].z).length():
		out.remove_at(0)
	out.append(b)
	return out


## A random spot on a street, ground height.
func street_point(r: RandomNumberGenerator) -> Vector3:
	if _nav == null:
		_nav = _build_nav()
	var ids := _nav.get_point_ids()
	if ids.is_empty():
		return Vector3.ZERO
	return _nav.get_point_position(ids[r.randi() % ids.size()])


func _build_nav() -> AStar3D:
	var nav := AStar3D.new()
	var id := 0
	var all: Array = []      # [id, Vector2, road]
	for rname in roads:
		var pts: PackedVector2Array = roads[rname].pts
		var prev := -1
		var k := 0
		while k < pts.size():
			var p := pts[k]
			if p.distance_to(HeartRoots.AT) > HeartRoots.CLEAR:      # one street ends among the Heart Tree's roots
				nav.add_point(id, Vector3(p.x, _gy(p.x, p.y), p.y))
				all.append([id, p, rname])
				if prev >= 0:
					nav.connect_points(prev, id)
				prev = id
				id += 1
			else:
				prev = -1
			if k == pts.size() - 1:
				break
			k = mini(k + 5, pts.size() - 1)
	# the plaza is open ground: spokes between the streets that meet it
	for q in [Vector2(0, -84), Vector2(-15, -82.6), Vector2(-23.5, -89), Vector2(-24.5, -98), Vector2(-1, -104), Vector2(20, -100), Vector2(20, -90)]:
		nav.add_point(id, Vector3(q.x, _gy(q.x, q.y), q.y))
		all.append([id, q, "plaza"])
		id += 1
	for i in all.size():
		for j in range(i + 1, all.size()):
			if all[i][2] == all[j][2] and all[i][2] != "plaza":
				continue
			var d: float = (all[i][1] as Vector2).distance_to(all[j][1])
			var near_plaza: bool = all[i][2] == "plaza" or all[j][2] == "plaza"
			if near_plaza and Geometry2D.get_closest_point_to_segment(HeartRoots.AT, all[i][1], all[j][1]).distance_to(HeartRoots.AT) < HeartRoots.CLEAR:
				continue      # not across the Heart Tree's roots
			if d < (24.0 if all[i][2] == "plaza" and all[j][2] == "plaza" else (11.0 if near_plaza else 5.5)):
				nav.connect_points(all[i][0], all[j][0])

	return nav
