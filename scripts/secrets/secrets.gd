extends Node
## Autoload "Secrets": hidden places in the outpost and the land beyond.
##
## Plugs into scenes as they load (like Essentials): when the outpost or the
## land beyond is ready it builds that scene's SecretPlaces, then each frame
## shows the prompt of the nearest SecretSpot and answers E / gamepad Y.
## The land beyond needs one hook line before its scatter is built, so trees
## keep clear of the hidden places:
##     clear.append_array(Secrets.beyond_clearings(gen, landmarks))
##
## Saved state: SaveGame.extra["secrets"][id] = {found, solved, seal_open,
## opened_once, looted_day, sockets, revealed, xz}.
## Data: SecretCatalog. Look: SecretBuilder / SecretMats. Logic: SecretPlace.
## Rewards: the loot thread's LootTables.roll_cache(theme, tier, rng) when it
## exists, else ItemCatalog.random_drop.
## Debug: run the beyond scene with  -- --secrets-debug  to print where every
## place went.
## Hidden chests (HiddenStashes, 8 per region) are built here too, after the
## places; -- --no-stashes skips them.

const Carving := preload("res://scripts/polish/carving.gd")
const MAIN_SCENE := "res://scenes/main.tscn"
const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"
const LOOT_TABLES := "res://scripts/loot/loot_tables.gd"

var scene: Node
var in_beyond := false
var places: Array = []            # SecretPlace nodes in the current scene
var stashes: HiddenStashes        # hidden chests in the land beyond (scripts/secrets/hidden_stashes.gd)

var _layer: CanvasLayer
var _prompt: Label
var _status: Label
var _notice: Label
var _banner: Control
var _banner_title: Label
var _banner_name: Label
var _banner_lore: Label
var _notice_tw: Tween
var _spot: SecretSpot
var _spots_cache := {}            # gen instance id -> {id: [Vector3 pos, yaw]}


func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	PlayerData.register_items(SecretCatalog.ITEMS)
	_build_ui()


func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root:
		return
	if node.scene_file_path == MAIN_SCENE:
		preload("res://scripts/ui/loading/load_pace.gd").done_signal(node).connect(_on_scene_ready.bind(node, false), CONNECT_ONE_SHOT)
	elif node.scene_file_path == BEYOND_SCENE:
		node.ready.connect(_on_scene_ready.bind(node, true), CONNECT_ONE_SHOT)


func _on_scene_ready(s: Node, beyond: bool) -> void:
	scene = s
	in_beyond = beyond
	places.clear()
	stashes = null
	var kept := s.get_node_or_null("Secrets") if beyond else null
	if kept and kept.has_meta("whole"):   # the land beyond was kept from the last trip, these with it
		for p in kept.get_children():
			if p is SecretPlace:
				places.append(p)
		stashes = s.get_node_or_null("HiddenStashes") as HiddenStashes
		_refresh_markers()
		return
	if beyond and s.get("ready_to_play") == false and s.has_signal("world_ready"):
		await s.world_ready
	else:
		for i in 3:
			await get_tree().physics_frame
	if not is_instance_valid(s) or s != scene:
		return
	if beyond:
		Pace.build_in_play()      # in slices to the last stash, also long after the curtain
		await _build_beyond(s)
		Pace.built_in_play()
	else:
		await _build_outpost(s)


# --- State -------------------------------------------------------------------

func state(id: String) -> Dictionary:
	if not SaveGame.extra.has("secrets") or not SaveGame.extra.secrets is Dictionary:
		SaveGame.extra["secrets"] = {}
	var all: Dictionary = SaveGame.extra.secrets
	if not all.has(id):
		all[id] = {}
	return all[id]


func found_count() -> int:
	var n := 0
	for p in SecretCatalog.PLACES:
		if state(p.id).get("found", false):
			n += 1
	return n


## Places for the map: [{id, name, xz: Vector2, where, found, revealed}]
## for every place that is found or marked by a chart.
func known_places(where: String) -> Array:
	var out: Array = []
	for p in SecretCatalog.places_in(where):
		var s := state(p.id)
		if (s.get("found", false) or s.get("revealed", false)) and s.has("xz"):
			out.append({"id": p.id, "name": p.name, "xz": Vector2(s.xz[0], s.xz[1]), "where": where,
				"found": s.get("found", false), "revealed": s.get("revealed", false)})
	return out


func carried_sigils() -> Array:
	var out: Array = []
	for id in SecretCatalog.sigil_ids():
		for k in PlayerData.count_of(id):
			out.append(id)
	return out


## Marks up to n undiscovered places beyond the Wall on the map. Returns their names.
func reveal_some(n: int) -> Array:
	var names: Array = []
	for p in SecretCatalog.places_in("beyond"):
		if names.size() >= n:
			break
		var s := state(p.id)
		if s.get("found", false) or s.get("revealed", false) or p.form == "vault":
			continue
		s["revealed"] = true
		names.append(p.name)
	return names


func save_soon() -> void:
	# State lives in SaveGame.extra, which every regular save writes (outpost
	# autosave, coming home). Nothing to force here: forcing a save beyond the
	# Wall would let a death be undone.
	pass


# --- Events from places -------------------------------------------------------

func discover(place: SecretPlace) -> void:
	var s: Dictionary = place.st
	if s.get("found", false):
		return
	s["found"] = true
	var def := place.def
	var xp := 30 + int(def.tier) * 30
	PlayerData.add_xp(xp, in_beyond)
	SecretSfx.play("discover", self)
	_show_banner("Hidden place found  (%d of %d)" % [found_count(), SecretCatalog.PLACES.size()], String(def.name), String(def.lore))
	Combat.events.notice.emit("+%d experience%s" % [xp, " (carried home)" if in_beyond else ""])
	_refresh_markers()


func whisper(place: SecretPlace) -> void:
	notice(String(place.def.get("whisper", "")), 6.0)
	SecretSfx.play("whisper", place, 1.0, -14.0)


func on_solved(_place: SecretPlace) -> void:
	pass


## Items and gold for a cache. The relic only the first time.
func roll_cache(def: Dictionary, first: bool, rng: RandomNumberGenerator) -> Dictionary:
	var tier := clampi(int(def.get("tier", 1)), 1, 5)
	var entries: Array = []
	var gold := 0
	if ResourceLoader.exists(LOOT_TABLES):
		var lt: Script = load(LOOT_TABLES)
		if lt and lt.has_method("roll_cache"):
			entries = lt.call("roll_cache", String(def.theme), tier, rng)
			if lt.has_method("cache_gold"):
				gold = int(lt.call("cache_gold", tier, rng))
	if entries.is_empty():
		var n := 1 + rng.randi_range(tier / 2, 1 + tier / 2)
		for k in n:
			var id := ItemCatalog.random_drop(clampi(tier - (1 if k > 0 else 0), 1, 5), "", rng)
			if id != "":
				entries.append({"id": id, "count": 1})
		if def.theme in SecretCatalog.REGION_THEMES:
			var mats := PlayerData.MOB_LOOT.keys()
			if not mats.is_empty():
				entries.append({"id": mats[rng.randi_range(0, mats.size() - 1)], "count": rng.randi_range(1, 3)})
	if gold <= 0:
		gold = int(round(tier * 28.0 * rng.randf_range(0.7, 1.4)))
	if first and def.get("relic", "") != "":
		entries.append({"id": StringName(def.relic), "count": 1})
	var items: Array = []
	for e in entries:
		var id := StringName(str(e.get("id", "")))
		if id == &"":
			continue
		var it := PlayerData.item(id)
		items.append({"id": id, "count": int(e.get("count", 1)), "name": it.get("name", String(id)), "value": int(it.get("value", 10))})
	return {"items": items, "gold": gold}


# --- The land beyond -----------------------------------------------------------

## [Vector2 xz, radius] clearings for BeyondScatter so no trees grow through
## the hidden places.
## [name, Vector2 position, is a floating island] for each named landmark,
## taken on the main thread so spot searches can run on a worker.
static func landmark_list(landmarks: Variant) -> Array:
	return HiddenStashes.landmark_list(landmarks)


## landmarks: the Landmarks node, or landmark_list() of it (from a worker).
func beyond_clearings(gen: BeyondWorldGen, landmarks: Variant) -> Array:
	var out: Array = []
	var spots := beyond_spots(gen, landmarks)
	for id in spots:
		var p: Vector3 = spots[id][0]
		var form := String(SecretCatalog.get_place(id).form)
		var r: float = {"grotto": 22.0, "vault": 26.0, "ring": 24.0, "spire": 12.0, "buried": 7.0}.get(form, 15.0)
		if SecretCatalog.get_place(id).get("deep", false):
			r = 27.0
		out.append([Vector2(p.x, p.z), r])
	if not "--no-stashes" in OS.get_cmdline_user_args():
		out.append_array(HiddenStashes.clearings(gen, landmarks, _stash_avoid(spots)))
	return out


## Hidden places the stashes keep away from.
func _stash_avoid(spots: Dictionary) -> Array:
	var out: Array = []
	for id in spots:
		var p: Vector3 = spots[id][0]
		out.append([Vector2(p.x, p.z), 70.0])
	return out


## id -> [Vector3 ground position, yaw] for every place beyond the Wall.
## Deterministic: same world, same spots.
func beyond_spots(gen: BeyondWorldGen, landmarks: Variant) -> Dictionary:
	var key := gen.get_instance_id()
	if _spots_cache.has(key):
		return _spots_cache[key]
	var avoid: Array = []     # [Vector2, radius]
	for l in landmark_list(landmarks):
		avoid.append([l[1], 150.0 if not l[2] else 40.0])
	var spawn_xz: Array = []
	for sp in BeyondTravel.SPAWNS:
		var xz: Vector2 = BeyondTravel.SPAWNS[sp].xz
		spawn_xz.append(xz)
		avoid.append([xz, 170.0])
	var lim := BeyondWorldGen.HALF - 260.0
	var step := 40.0
	var by_region := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = BeyondWorldGen.SEED + 4401
	var z := -lim
	while z <= BeyondWorldGen.HALF - 230.0:
		var x := -lim
		while x <= lim:
			var q := Vector2(x + rng.randf_range(-12, 12), z + rng.randf_range(-12, 12))
			var b := gen.biome_at(q.x, q.y)
			if not by_region.has(b):
				by_region[b] = []
			by_region[b].append(q)
			x += step
		z += step
	var placed := {}
	var chosen: Array = []
	for p in SecretCatalog.places_in("beyond"):
		var cands: Array
		if int(p.region) >= 0:
			cands = by_region.get(int(p.region), [])
		else:
			cands = []
			for b in by_region:
				for q in by_region[b]:
					if q.y > BeyondWorldGen.HALF - 760.0 and q.y < BeyondWorldGen.HALF - 330.0:
						cands.append(q)
		var flat_r := {"spire": 7.0, "buried": 6.0}.get(p.form, 12.0) as float
		var flat_base := {"spire": 5.0, "buried": 3.0}.get(p.form, 2.6) as float
		var best := Vector2.INF
		# strict first; if a rugged region has no such spot, relax step by step
		for level in 4:
			best = _pick_spot(gen, p, cands, avoid, chosen, spawn_xz, flat_r, flat_base * [1.0, 2.0, 3.5, 8.0][level],
				[14.0, 26.0, 60.0, 999.0][level], [55.0, 30.0, 0.0, 0.0][level], [300.0, 230.0, 180.0, 150.0][level], [1.0, 1.0, 0.75, 0.5][level])
			if best != Vector2.INF:
				break
		if best == Vector2.INF:
			var any: Array = cands if not cands.is_empty() else by_region.values()[0]
			best = gen.find_flat(any[any.size() / 2], 200.0, 3.0)
		chosen.append(best)
		var yaw := 0.0
		var nearest := Vector2.INF
		for s: Vector2 in spawn_xz:
			if nearest == Vector2.INF or best.distance_to(s) < best.distance_to(nearest):
				nearest = s
		var to := nearest - best
		yaw = atan2(to.x, to.y)
		if String(p.form) in ["grotto", "vault"]:
			yaw = _open_side(gen, best, yaw, 7.6 if p.get("deep", false) or p.form == "vault" else 5.6)
		placed[p.id] = [Vector3(best.x, gen.height_at(best.x, best.y), best.y), yaw]
	_spots_cache[key] = placed
	return placed


## The heading nearest to `yaw` with no bank of land standing before the door
## (R: the chamber's radius, as SecretBuilder._grotto lays it out).
func _open_side(gen: BeyondWorldGen, at: Vector2, yaw: float, R: float) -> float:
	var best := yaw
	var least := INF
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 110.0, -110.0, 145.0, -145.0, 180.0]:
		var a := yaw + deg_to_rad(turn)
		var ahead := Vector2(sin(a), cos(a))
		var c := at - ahead * 3.0
		var sill := gen.height_at(at.x + ahead.x * (R + 2.0), at.y + ahead.y * (R + 2.0))
		for k in 12:
			var d := Vector2.from_angle(TAU * k / 12.0) * (R + 0.5)
			sill = maxf(sill, gen.height_at(c.x + d.x, c.y + d.y))
		var bank := -INF
		for d: float in [5.0, 7.0, 10.0, 13.0, 17.0]:
			for side: float in [-2.0, 2.0]:
				var q := at + ahead * (R + d) + ahead.orthogonal() * side
				bank = maxf(bank, gen.height_at(q.x, q.y) - sill)
		if bank < 1.2:
			return a
		if bank < least:
			least = bank
			best = a
	return best


func _pick_spot(gen: BeyondWorldGen, p: Dictionary, cands: Array, avoid: Array, chosen: Array, spawn_xz: Array,
		flat_r: float, flat_max: float, rough_max: float, inside_r: float, apart: float, avoid_mult: float) -> Vector2:
	var best := Vector2.INF
	var best_score := -INF
	for q: Vector2 in cands:
		if gen.height_at(q.x, q.y) < 3.0:
			continue
		var ok := true
		for a in avoid:
			if q.distance_to(a[0]) < float(a[1]) * avoid_mult:
				ok = false
				break
		if not ok:
			continue
		for c: Vector2 in chosen:
			if q.distance_to(c) < apart:
				ok = false
				break
		if not ok:
			continue
		if int(p.region) >= 0 and inside_r > 0.0:
			for k in 4:
				var o := q + Vector2.from_angle(TAU * k / 4.0) * inside_r
				if gen.biome_at(o.x, o.y) != int(p.region):
					ok = false
					break
			if not ok:
				continue
		var r1 := _height_range(gen, q, flat_r)
		if r1 > flat_max:
			continue
		var r2 := _height_range(gen, q, 34.0)
		if r2 > rough_max:
			continue
		var far := 1e9
		for s: Vector2 in spawn_xz:
			far = minf(far, q.distance_to(s))
		var score := -r1 * 2.0 - absf(r2 - 4.0) * 0.4 + minf(far, 900.0) * 0.004 + _hash01(q) * 1.5
		if p.form == "vault":
			score = -absf(q.x) * 0.01 - r1 * 2.0
		if score > best_score:
			best_score = score
			best = q
	return best


static func _height_range(gen: BeyondWorldGen, q: Vector2, r: float) -> float:
	var lo := INF
	var hi := -INF
	for k in 9:
		var o := q if k == 8 else q + Vector2.from_angle(TAU * k / 8.0) * r
		var h := gen.height_at(o.x, o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


static func _hash01(q: Vector2) -> float:
	return fposmod(sin(q.x * 12.9898 + q.y * 78.233) * 43758.5453, 1.0)


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _build_beyond(s: Node) -> void:
	var gen: BeyondWorldGen = s.gen
	var spots := beyond_spots(gen, s.get("landmarks"))
	var art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null
	var root := Node3D.new()
	root.name = "Secrets"
	s.add_child(root)
	var terrain = s.get("terrain")
	SecretMats.land = terrain.material if terrain != null and terrain.material is ShaderMaterial else null
	var i := 0
	# One place a slice, so a loading screen still up keeps moving.
	for p in SecretCatalog.places_in("beyond"):
		i += 1
		if not spots.has(p.id):
			continue
		var place := SecretPlace.new()
		place.name = String(p.id).to_pascal_case()
		place.def = p
		place.st = state(p.id)
		place.st["xz"] = [spots[p.id][0].x, spots[p.id][0].z]
		place.ground = gen.height_at
		place.gen = gen
		place.seed_value = BeyondWorldGen.SEED + i * 131
		place.position = spots[p.id][0]
		place.rotation.y = spots[p.id][1]
		root.add_child(place)
		await place.setup()
		if not is_instance_valid(s):
			return
		await Pace.rest("secrets beyond: set up " + String(p.id))
		if not is_instance_valid(s) or not is_instance_valid(place):
			return
		if art:
			art.toonify_tree(place)
		for rocks: String in ["Outcrops", "Stones"]:          # part of the hill's outline; the rest is not
			var hill := place.get_node_or_null(rocks) as GeometryInstance3D
			if hill:
				BeyondReach.fit(hill, BeyondReach.HIDDEN * 0.4)
		BeyondReach.fit(place, BeyondReach.HIDDEN, ["CaveRock", "CaveFloor", "Dripstone"], 120.0, 600.0)
		places.append(place)
		if "--secrets-debug" in OS.get_cmdline_user_args():
			print("secret %s at %s (%s)" % [p.id, place.position, BeyondWorldGen.BIOME_NAMES[gen.biome_at(place.position.x, place.position.z)]])
		await Pace.rest("secrets beyond: " + String(p.id))
		if not is_instance_valid(s) or s != scene or not s.is_inside_tree():   # left already
			return
	if not "--no-stashes" in OS.get_cmdline_user_args():
		stashes = await HiddenStashes.build_all(s, gen, s.get("landmarks"), _stash_avoid(spots))
		if not is_instance_valid(s) or s != scene or not s.is_inside_tree():
			return
	root.set_meta("whole", true)   # all of it stands (a kept land beyond reuses it: Beyond.put_aside)
	_refresh_markers()


# --- The outpost -----------------------------------------------------------------

func _ray(from: Vector3, to: Vector3) -> Variant:
	if scene == null or not (scene is Node3D) or not scene.is_inside_tree():
		return null
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position if hit else null


func _ground_at(x: float, z: float) -> float:
	var hit: Variant = _ray(Vector3(x, 80, z), Vector3(x, -60, z))
	return (hit as Vector3).y if hit is Vector3 else 0.0


func _build_outpost(s: Node) -> void:
	var root := Node3D.new()
	root.name = "Secrets"
	s.add_child(root)
	var outpost := s.find_child("Outpost", true, false)
	for p in SecretCatalog.places_in("outpost"):
		var pos := Vector3.ZERO
		var yaw := 0.0
		match String(p.form):
			"shelf":
				pos = Vector3(140.0, 0.0, 38.2)
				pos.y = 0.0
			"crack":
				var x := -95.0   # on the open face, well west of the fissure
				var face: Variant = _ray(Vector3(x, Rise.H + 1.5, -288.0), Vector3(x, Rise.H + 1.5, -340.0))
				var fz := (face as Vector3).z if face is Vector3 else -300.0
				# far enough out that the altar and tablet (4.2 m behind this) stand clear of the Wall
				pos = Vector3(x, 0, fz + 6.2)
				pos.y = _ground_at(x, fz + 9.0)
				await _clear_trees(outpost, pos + Vector3(0, 0, 3.0), 11.0)
			"moonstone":
				var sp := Vector3(68, 0, -178)
				var well := Carving.find(get_tree(), "The Moonwell")
				if well:
					sp = well.get_meta("anchor")
				var off := Vector3(7.6, 0, 3.0)
				pos = sp + off
				pos.y = _ground_at(pos.x, pos.z)
				yaw = atan2(off.x, off.z)
		var place := SecretPlace.new()
		place.name = String(p.id).to_pascal_case()
		place.def = p
		place.st = state(p.id)
		place.st["xz"] = [pos.x, pos.z]
		place.ground = _ground_at
		place.probe = _ray
		place.seed_value = 777 + places.size() * 31
		place.position = pos
		place.rotation.y = yaw
		await preload("res://scripts/ui/loading/load_pace.gd").rest("secrets: place")
		if not is_instance_valid(s):
			return
		root.add_child(place)
		await place.setup()
		if not is_instance_valid(s):
			return
		places.append(place)
		await preload("res://scripts/ui/loading/load_pace.gd").next("secrets: " + String(p.id))
		if not is_instance_valid(s):
			return
	var art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null
	if art:
		art.toonify_tree(root)


## Hides forest trees (MultiMesh instances) and their trunk colliders round
## a hidden place, so the Wallwood doesn't grow through it.
func _clear_trees(under: Node, centre: Vector3, radius: float) -> void:
	if under == null:
		return
	var c2 := Vector2(centre.x, centre.z)
	await preload("res://scripts/ui/loading/load_pace.gd").rest("secrets: before clearing trees")
	if not is_instance_valid(under):
		return
	for mmi: MultiMeshInstance3D in under.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := mmi.multimesh
		if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		# Reading an instance back stalls the graphics card, once per MultiMesh:
		# only the ones that reach this spot are worth asking.
		var box := mmi.global_transform * mmi.get_aabb()
		if c2.distance_to(c2.clamp(Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z))) > radius + 1.0:
			continue
		for i in mm.instance_count:
			var o := mmi.global_transform * mm.get_instance_transform(i).origin
			if Vector2(o.x, o.z).distance_to(c2) < radius:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), mm.get_instance_transform(i).origin))
		await preload("res://scripts/ui/loading/load_pace.gd").rest("secrets: clear trees")
		if not is_instance_valid(under):
			return
	await preload("res://scripts/ui/loading/load_pace.gd").rest("secrets: clear trees")
	if not is_instance_valid(under):
		return
	var shapes := under.find_children("*", "CollisionShape3D", true, false)
	await preload("res://scripts/ui/loading/load_pace.gd").rest("secrets: find tree trunks")
	for cs: CollisionShape3D in shapes:
		if not is_instance_valid(cs):
			continue
		if cs.shape is CylinderShape3D:
			var o := cs.global_position
			if Vector2(o.x, o.z).distance_to(c2) < radius and absf(o.y - centre.y) < 20.0:
				cs.disabled = true


# --- Each frame: prompts and E ----------------------------------------------------

func player_body() -> Node3D:
	if scene == null or not is_instance_valid(scene):
		return null
	var p = scene.get("player")
	if is_instance_valid(p) and p is Node3D:
		return p
	var ctl := scene.find_child("PlayerController", true, false)
	return ctl.get_parent() as Node3D if ctl else null


func _process(_delta: float) -> void:
	_spot = null
	var text := ""
	var p := player_body() if not places.is_empty() else null
	if p and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _modal_open():
		var best_d := INF
		for s in get_tree().get_nodes_in_group("secret_spots"):
			var sp := s as SecretSpot
			if sp.radius <= 0.0 or not sp.is_visible_in_tree():
				continue
			var d := sp.global_position.distance_to(p.global_position + Vector3(0, 0.9, 0))
			if d < sp.radius and d < best_d:
				var t := sp.prompt()
				if t != "":
					best_d = d
					_spot = sp
					text = t
	_prompt.text = ("E   " + text) if text != "" else ""
	_prompt.visible = text != ""


func _modal_open() -> bool:
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if _spot == null or not is_instance_valid(_spot):
		return
	var pressed: bool = event.is_action_pressed("interact") if InputMap.has_action("interact") else (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E)
	if pressed:
		var s := _spot
		_spot = null
		s.use()


## Compass markers for places a chart has revealed but you haven't found.
func _refresh_markers() -> void:
	for p in places:
		var pl := p as SecretPlace
		var want: bool = pl.st.get("revealed", false) and not pl.st.get("found", false)
		if want:
			pl.add_to_group("compass_markers")
			pl.set_meta("compass_kind", "secret")
			pl.set_meta("compass_label", "?")
		elif pl.is_in_group("compass_markers"):
			pl.remove_from_group("compass_markers")


# --- UI -----------------------------------------------------------------------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)
	_prompt = _label(24, Color(0.97, 0.93, 0.82))
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -210
	_prompt.offset_bottom = -170
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_status = _label(22, Color(1.0, 0.7, 0.4))
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_top = 96
	_status.offset_bottom = 130
	_status.offset_left = -300
	_status.offset_right = 300
	_notice = _label(22, Color(0.92, 0.9, 0.84))
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_notice.offset_top = -300
	_notice.offset_bottom = -220
	_notice.offset_left = -520
	_notice.offset_right = 520
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate.a = 0.0
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 150
	_banner.offset_left = -480
	_banner.offset_right = 480
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_layer.add_child(_banner)
	_banner_title = _label(20, Color(0.85, 0.66, 0.3), _banner)
	_banner_name = _label(46, Color(0.97, 0.93, 0.82), _banner)
	_banner_lore = _label(20, Color(0.85, 0.83, 0.78), _banner)
	_banner_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_lore.custom_minimum_size.x = 900


func _label(size: int, col: Color, parent: Node = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", UiTheme.font("heading_bold" if size >= 40 else ("heading" if size <= 20 else "body")))
	(parent if parent else _layer).add_child(l)
	return l


func notice(text: String, seconds := 4.5) -> void:
	if text == "":
		return
	_notice.text = text
	_notice.modulate.a = 1.0
	if _notice_tw:
		_notice_tw.kill()
	_notice_tw = create_tween()
	_notice_tw.tween_interval(seconds)
	_notice_tw.tween_property(_notice, "modulate:a", 0.0, 0.8)


func set_status(text: String) -> void:
	_status.text = text


## The same banner for finds that are not secrets (towns).
func banner(title: String, place_name: String, words: String) -> void:
	_show_banner(title, place_name, words)


func _show_banner(title: String, place_name: String, lore: String) -> void:
	_banner_title.text = title.to_upper()
	_banner_name.text = place_name
	_banner_lore.text = lore
	_banner.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.6)
	tw.tween_interval(6.0)
	tw.tween_property(_banner, "modulate:a", 0.0, 1.4)
