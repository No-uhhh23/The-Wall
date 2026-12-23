class_name BeyondStructures
extends Node3D
## Smaller places between the big landmarks of the land beyond: ruined
## watchtowers, camps, roadside shrines, farmsteads, stilt huts, broken fort
## walls, dig sites, lumber camps and cairns. About fifty of them, chosen to
## fit each region, so the walk between landmarks keeps turning something up.
##
## Placement is deterministic from BeyondWorldGen.SEED: flat dry ground, away
## from spawns, landmarks and each other. What stands there is modelled by
## small_places.gd, each from a seed of its own.
## Each place is a Node3D in group "beyond_pois" with metas "poi_name",
## "poi_kind" and "poi_radius", for maps, quests, mobs and loot to use.
##
## beyond.gd builds it after the landmarks: structures.build(gen, avoid)

const B := BeyondWorldGen.Biome

## Kinds that suit each region (picked in turn, so a region gets a mix).
const KINDS := {
	B.VALE: ["farmstead", "watchtower", "shrine", "camp", "fort_ruin"],
	B.DEEPWOOD: ["lumber_camp", "shrine", "camp", "watchtower", "fort_ruin"],
	B.FROSTPEAKS: ["cairns", "watchtower", "shrine", "camp"],
	B.BADLANDS: ["dig_site", "camp", "fort_ruin", "watchtower", "shrine"],
	B.MIREFEN: ["stilt_hut", "shrine", "camp", "stilt_hut", "fort_ruin"],
	B.ASHEN: ["dig_site", "shrine", "fort_ruin", "camp", "watchtower"],
	B.SHIMMER: ["shrine", "watchtower", "camp", "fort_ruin", "cairns"],
	B.HIGHLANDS: ["farmstead", "cairns", "watchtower", "dig_site", "camp"],
	B.EVERFALL: ["shrine", "lumber_camp", "fort_ruin", "camp", "farmstead", "watchtower"],
	B.SALTMIRROR: ["dig_site", "cairns", "watchtower", "camp", "shrine"],
	B.NIGHTFOLD: ["shrine", "camp", "fort_ruin", "watchtower", "stilt_hut"],
	B.SHORE: ["stilt_hut", "cairns", "watchtower", "camp", "fort_ruin"],
}
const RADIUS := {"farmstead": 26.0, "watchtower": 16.0, "shrine": 12.0, "camp": 18.0, "fort_ruin": 24.0,
	"lumber_camp": 20.0, "cairns": 16.0, "dig_site": 20.0, "stilt_hut": 18.0}
## Names: a first word and a word for the kind, e.g. "Ravenhollow Watch".
const NOUNS := {"farmstead": ["Farm", "Steading", "Croft"], "watchtower": ["Watch", "Tower", "Lookout"],
	"shrine": ["Shrine", "Altar", "Sanctum"], "camp": ["Camp", "Encampment", "Bivouac"],
	"fort_ruin": ["Ruins", "Fort", "Bulwark"], "lumber_camp": ["Lumber Camp", "Sawpit", "Woodcutters"],
	"cairns": ["Cairns", "Stones", "Waymarks"], "dig_site": ["Dig", "Mine", "Diggings"],
	"stilt_hut": ["Stilt Hut", "Fenhouse", "Reedhouse"]}
const FIRST := ["Raven", "Hollow", "Grey", "Thorn", "Wind", "Bramble", "Iron", "Crow", "Moss", "Stone",
	"Elder", "Hush", "Ash", "Fox", "Harrow", "Gall", "Wolf", "Stag", "Bitter", "Dun", "Vane", "Marrow",
	"Cinder", "Frost", "Gold", "Sable", "Willow", "Rook", "Briar", "Kettle", "Owl", "Lantern", "Salt",
	"Hare", "Copper", "Mire", "Wren", "Black", "Tarn", "Cold"]
const SECOND := ["", "hollow", "mere", "wick", "fell", "brook", "stead", "moor", "ridge", "ford", "crag", "dale"]
## Places per region; rugged regions accept rougher ground.
const PER_REGION := 6
const ROUGH := {B.VALE: 3.0, B.DEEPWOOD: 4.5, B.FROSTPEAKS: 7.0, B.BADLANDS: 6.0, B.MIREFEN: 3.0,
	B.ASHEN: 6.0, B.SHIMMER: 3.6, B.HIGHLANDS: 5.5,
	B.EVERFALL: 4.0, B.SALTMIRROR: 3.0, B.NIGHTFOLD: 4.5, B.SHORE: 4.5}

## Region look: [masonry, rough rock, roof, cloth, glow]
const LOOK := {
	B.VALE: ["stone_warm", "stone", "thatch", "cloth_wine", "rune"],
	B.DEEPWOOD: ["stone_moss", "stone_moss", "shingle_moss", "cloth_moss", "spirit"],
	B.FROSTPEAKS: ["stone_frost", "rock_frost", "roof_ice", "cloth_slate", "frost_rune"],
	B.BADLANDS: ["sandstone_red", "stone_sand", "roof_rust", "cloth_rust", "ember_seam"],
	B.MIREFEN: ["stone_mire", "stone_mire", "thatch", "cloth_moss", "bog_glow"],
	B.ASHEN: ["stone_black", "obsidian", "slate", "cloth_wine", "ember_seam"],
	B.SHIMMER: ["stone_lilac", "rock_lilac", "shingle_plum", "cloth_oat", "prism"],
	B.HIGHLANDS: ["stone_big", "stone_dark", "slate", "cloth_slate", "rune"],
	B.EVERFALL: ["stone_warm", "stone_moss", "shingle_plum", "cloth_rust", "ember_seam"],
	B.SALTMIRROR: ["stone_frost", "rock_frost", "slate", "cloth_slate", "prism"],
	B.NIGHTFOLD: ["stone_black", "obsidian", "shingle_plum", "cloth_oat", "spirit"],
	B.SHORE: ["stone_dark", "stone_mire", "slate", "cloth_wine", "frost_rune"],
}

const TARGET := 48           # places to try to make
## The land north of the mountains has its own list, so the old one never moves.
const NORTH_TARGET := 52
const NORTH_PER_REGION := 10
const NORTH_BUILD := 720.0    # north of the mountains a place goes up when you are this near
const MIN_APART := 180.0     # between places
const AVOID_SPAWN := 130.0
const AVOID_LANDMARK := 190.0

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SmallPlaces := preload("res://scripts/beyond/small_places.gd")

var gen: BeyondWorldGen
var rng := RandomNumberGenerator.new()
var _names := {}
var _waiting: Array = []     # north places not built yet: [root, biome, kind, seed]


## `avoid`: [Vector2, radius] areas to stay clear of (spawns, landmarks).
func build(world: BeyondWorldGen, avoid: Array) -> void:
	gen = world
	rng.seed = BeyondWorldGen.SEED + 900
	var spots: Array = []
	await Pace.on_worker(func() -> void: spots.append_array(_choose_spots(avoid)), "structures: choose spots")
	await Pace.rest("structures: choose spots")
	var per_region := {}
	var todo: Array = []   # [root, region, kind, seed], marked out in the same order as always
	for s in spots:
		var b: int = gen.biome_at(s.x, s.y)
		var list: Array = KINDS[b]
		var n: int = per_region.get(b, 0)
		per_region[b] = n + 1
		var kind: String = list[n % list.size()]
		var root := _mark_out(s, kind)
		todo.append([root, b, kind, rng.randi()])
	# The next place is shaped on a worker while this one is dressed here, so
	# the loading screen's frames go to building, not to waiting on a worker.
	var ahead: Array = _shape_aside(todo[0]) if not todo.is_empty() else []
	for i in todo.size():
		var now: Array = ahead
		ahead = _shape_aside(todo[i + 1]) if i + 1 < todo.size() else []
		var tree := get_tree()
		while is_inside_tree() and not WorkerThreadPool.is_task_completed(now[1]):
			await tree.process_frame
		if not is_inside_tree():   # you left while these were going up: let both jobs end
			WorkerThreadPool.wait_for_task_completion(now[1])
			if not ahead.is_empty():
				WorkerThreadPool.wait_for_task_completion(ahead[1])
			return
		WorkerThreadPool.wait_for_task_completion(now[1])
		await _stand(todo[i][0], now[0])
		await Pace.rest("structure: %s" % todo[i][2])
		if not is_inside_tree():
			if not ahead.is_empty():
				WorkerThreadPool.wait_for_task_completion(ahead[1])
			return
	# The far north: only marked out now (the trails, the map and the monsters
	# need to know), built when you come near.
	rng.seed = BeyondWorldGen.SEED + 1900
	spots.clear()
	await Pace.on_worker(func() -> void: spots.append_array(_choose_spots(avoid, true)), "structures: choose north spots")
	per_region.clear()
	for s in spots:
		var b: int = gen.biome_at(s.x, s.y)
		var list: Array = KINDS[b]
		var n: int = per_region.get(b, 0)
		per_region[b] = n + 1
		var kind: String = list[n % list.size()]
		var root := _mark_out(s, kind)
		root.set_meta("nothing_to_find", true)   # not yet: raise_waiting() lifts it
		_waiting.append([root, b, kind, rng.randi()])
	_watch()


## Builds the north places the player comes near, one at a time.
func _watch() -> void:
	if _watching:
		return
	_watching = true
	await Pace.lifted()
	while is_inside_tree() and not _waiting.is_empty():
		var who: Variant = get_parent().get("player")
		if who is Node3D and is_instance_valid(who):
			for w: Array in _waiting:
				if (w[0] as Node3D).global_position.distance_to((who as Node3D).global_position) < NORTH_BUILD:
					_waiting.erase(w)
					await raise_waiting(w)
					break
		await get_tree().create_timer(0.7).timeout
	_watching = false


## The land beyond kept between trips (Beyond.re_enter): out of the tree the
## watch above ends, so it is started again when the land comes back.
func watch_again() -> void:
	if not _waiting.is_empty():
		_watch()


var _watching := false


func raise_waiting(w: Array) -> void:
	var root: Node3D = w[0]
	Pace.build_in_play()
	await _raise(root, w[1], w[2], w[3])
	if is_instance_valid(root) and root.is_inside_tree():
		await get_tree().physics_frame      # so rays meet what was just built
		root.remove_meta("nothing_to_find")
		await PlaceFinds.fill(root)
	Pace.built_in_play()


## Clearing areas for the scatter and ground cover: [Vector2, radius].
func clearings() -> Array:
	var out := []
	for c in get_children():
		out.append([Vector2(c.position.x, c.position.z), float(c.get_meta("poi_radius", 20.0))])
	return out


# --- Placement ---------------------------------------------------------------

func _choose_spots(avoid: Array, north := false) -> Array:
	var count := {}
	var cands := []
	var lim := BeyondWorldGen.HALF - 330.0
	var step := 50.0
	var n := int(lim * 2.0 / step)
	for j in n:
		for i in n:
			var q := Vector2(-lim + (i + rng.randf()) * step, -lim + (j + rng.randf()) * step)
			if q.y > BeyondWorldGen.HALF - 380.0:
				continue   # keep clear of the Wall's foot
			if north:
				q.y -= BeyondWorldGen.HALF * 2.0
				if q.y > -BeyondWorldGen.HALF - 260.0 or BeyondPlaces.WAVE.has_point(q):
					continue
			cands.append([q, rng.randf()])
	cands.sort_custom(func(a, b): return a[1] < b[1])   # shuffled, deterministic
	var out := []
	for c in cands:
		if out.size() >= (NORTH_TARGET if north else TARGET):
			break
		var q: Vector2 = c[0]
		var h := gen.height_at(q.x, q.y)
		if h < 2.5 or h > 260.0:
			continue
		var region := gen.biome_at(q.x, q.y)
		if count.get(region, 0) >= (NORTH_PER_REGION if north else PER_REGION):
			continue
		var ok := true
		for a in avoid:
			if q.distance_to(a[0]) < maxf(a[1] + 60.0, AVOID_SPAWN if a[1] < 40.0 else AVOID_LANDMARK):
				ok = false
				break
		if ok:
			for p: Vector2 in out:
				if p.distance_to(q) < MIN_APART:
					ok = false
					break
		if not ok:
			continue
		# Flat enough over the footprint, and dry all round.
		var worst := 0.0
		for k in 12:
			var o := Vector2.from_angle(k * TAU / 12.0)
			for r: float in [8.0, 14.0]:
				var hh := gen.height_at(q.x + o.x * r, q.y + o.y * r)
				if hh < 1.2:
					worst = 99.0
				worst = maxf(worst, absf(hh - h))
		if worst > ROUGH[region]:
			continue
		out.append(q)
		count[region] = count.get(region, 0) + 1
	return out


# --- Building ----------------------------------------------------------------

func _build_one(xz: Vector2, b: int, kind: String, _index: int) -> void:
	await _raise(_mark_out(xz, kind), b, kind, rng.randi())


## The place itself, still empty: name, kind and where it stands.
func _mark_out(xz: Vector2, kind: String) -> Node3D:
	var root := Node3D.new()
	var title := _name(kind)
	root.name = title.replace(" ", "")
	root.set_meta("poi_name", title)
	root.set_meta("poi_kind", kind)
	root.set_meta("poi_radius", RADIUS[kind])
	root.add_to_group("beyond_pois")
	root.position = Vector3(xz.x, _lowest(xz, RADIUS[kind] * 0.5), xz.y)
	root.rotation.y = rng.randf() * TAU
	add_child(root)
	return root


## Starts shaping a marked-out place on a worker: [plan, task id].
func _shape_aside(w: Array) -> Array:
	var place := SmallPlaces.plan(gen, (w[0] as Node3D).transform, w[1], LOOK[w[1]], w[3])
	return [place, WorkerThreadPool.add_task(place.shape.bind(w[2]), false, "structure: %s" % w[2])]


func _raise(root: Node3D, b: int, kind: String, seed_value: int) -> void:
	var place := SmallPlaces.plan(gen, root.transform, b, LOOK[b], seed_value)
	await Pace.on_worker(func() -> void: place.shape(kind), "structure: %s" % kind)
	await _stand(root, place)


## Dresses a shaped place and puts it up, a slice at a time.
func _stand(root: Node3D, place: RefCounted) -> void:
	if not is_instance_valid(root):
		return
	root.set_meta("finds", place.finds)
	await place.dress(root)
	await place.finish(root)
	if is_instance_valid(root):
		BeyondReach.fit(root, BeyondReach.PLACE)


func _lowest(xz: Vector2, radius: float) -> float:
	var h := gen.height_at(xz.x, xz.y)
	for a in 8:
		var o := Vector2.from_angle(a * TAU / 8.0) * radius
		h = minf(h, gen.height_at(xz.x + o.x, xz.y + o.y))
	return h


func _name(kind: String) -> String:
	for attempt in 40:
		var first: String = FIRST[rng.randi() % FIRST.size()]
		var second: String = SECOND[rng.randi() % SECOND.size()]
		var noun: String = NOUNS[kind][rng.randi() % NOUNS[kind].size()]
		var n := "%s%s %s" % [first, second, noun]
		if not _names.has(n):
			_names[n] = true
			return n
	return "Lost " + NOUNS[kind][0]
