class_name BeyondStructures
extends Node3D
## Smaller places between the big landmarks of the land beyond: ruined
## watchtowers, camps, roadside shrines, farmsteads, stilt huts, broken fort
## walls, dig sites, lumber camps and cairns. About fifty of them, chosen to
## fit each region, so the walk between landmarks keeps turning something up.
##
## Placement is deterministic from BeyondWorldGen.SEED: flat dry ground, away
## from spawns, landmarks and each other. Built with TownMesh and committed
## through BeyondMats (same textured materials as the castles and sites).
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
	B.VALE: ["stone_warm", "stone", "thatch", "cloth_red", "rune"],
	B.DEEPWOOD: ["stone_moss", "stone_moss", "shingle_moss", "cloth_green", "spirit"],
	B.FROSTPEAKS: ["stone_frost", "rock_frost", "roof_ice", "cloth_blue", "frost_rune"],
	B.BADLANDS: ["sandstone_red", "stone_sand", "roof_rust", "cloth_orange", "ember_seam"],
	B.MIREFEN: ["stone_mire", "stone_mire", "thatch", "cloth_green", "bog_glow"],
	B.ASHEN: ["stone_black", "obsidian", "slate", "cloth_crimson", "ember_seam"],
	B.SHIMMER: ["stone_lilac", "rock_lilac", "shingle_plum", "cloth_purple", "prism"],
	B.HIGHLANDS: ["stone_big", "stone_dark", "slate", "cloth_blue", "rune"],
	B.EVERFALL: ["stone_warm", "stone_moss", "shingle_plum", "cloth_orange", "ember_seam"],
	B.SALTMIRROR: ["stone_frost", "rock_frost", "slate", "cloth_blue", "prism"],
	B.NIGHTFOLD: ["stone_black", "obsidian", "shingle_plum", "cloth_purple", "spirit"],
	B.SHORE: ["stone_dark", "stone_mire", "slate", "cloth_crimson", "frost_rune"],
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

var gen: BeyondWorldGen
var rng := RandomNumberGenerator.new()
var tm: TownMesh
var root: Node3D
var look: Array
var _lights: Array = []
var _fires: Array = []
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
	for s in spots:
		var b: int = gen.biome_at(s.x, s.y)
		var list: Array = KINDS[b]
		var n: int = per_region.get(b, 0)
		per_region[b] = n + 1
		_build_one(s, b, list[n % list.size()], n)
		await Pace.rest("structure: %s" % list[n % list.size()])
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
		_mark_out(s, kind)
		_waiting.append([root, b, kind, rng.randi()])
	_watch()


## Builds the north places the player comes near, one at a time.
func _watch() -> void:
	await Pace.lifted()
	while is_inside_tree() and not _waiting.is_empty():
		var who: Variant = get_parent().get("player")
		if who is Node3D and is_instance_valid(who):
			for w: Array in _waiting:
				if (w[0] as Node3D).global_position.distance_to((who as Node3D).global_position) < NORTH_BUILD:
					_waiting.erase(w)
					raise_waiting(w)
					break
		await get_tree().create_timer(0.7).timeout


func raise_waiting(w: Array) -> void:
	root = w[0]
	rng.seed = w[3]
	_raise(w[1], w[2])
	LootCache.populate(get_parent())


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
	_mark_out(xz, kind)
	_raise(b, kind)


## The place itself, still empty: name, kind and where it stands.
func _mark_out(xz: Vector2, kind: String) -> void:
	root = Node3D.new()
	var title := _name(kind)
	root.name = title.replace(" ", "")
	root.set_meta("poi_name", title)
	root.set_meta("poi_kind", kind)
	root.set_meta("poi_radius", RADIUS[kind])
	root.add_to_group("beyond_pois")
	root.position = Vector3(xz.x, _footing(xz, RADIUS[kind] * 0.5), xz.y)
	root.rotation.y = rng.randf() * TAU
	add_child(root)


func _raise(b: int, kind: String) -> void:
	tm = TownMesh.new()
	look = LOOK[b]
	_lights.clear()
	_fires.clear()
	match kind:
		"farmstead": _farmstead()
		"watchtower": _watchtower(b)
		"shrine": _shrine(b)
		"camp": _camp(b)
		"fort_ruin": _fort_ruin()
		"lumber_camp": _lumber_camp()
		"cairns": _cairns()
		"dig_site": _dig_site()
		"stilt_hut": _stilt_hut()
	BeyondMats.commit(tm, root, "Mesh", true)
	for l in _lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.light_energy = l[3]
		light.omni_range = l[2]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 90.0
		light.distance_fade_length = 30.0
		root.add_child(light)
	for f in _fires:
		root.add_child(_flame(f))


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


## Ground height at local (x, z), relative to the root.
func _g(x: float, z: float) -> float:
	var w := root.transform * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - root.position.y


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, _g(x, z), z)


func _footing(xz: Vector2, radius: float) -> float:
	var h := gen.height_at(xz.x, xz.y)
	for a in 8:
		var o := Vector2.from_angle(a * TAU / 8.0) * radius
		h = minf(h, gen.height_at(xz.x + o.x, xz.y + o.y))
	return h


func _rock(p: Vector3, s: Vector3, mat: String, collide := true) -> void:
	tm.blob(p, s, mat, 7, 4)
	if collide:
		var sh := SphereShape3D.new()
		sh.radius = minf(s.x, minf(s.y, s.z))
		tm.add_shape(sh, Transform3D(Basis(), p))


func _rubble(c: Vector3, span: float, count: int) -> void:
	for k in count:
		var p := c + Vector3(rng.randf_range(-span, span), 0, rng.randf_range(-span, span))
		p.y = _g(p.x, p.z)
		var s := rng.randf_range(0.3, 0.8)
		tm.box(p + Vector3(0, s * 0.3, 0), Vector3(s * 1.4, s, s), look[0],
			Vector3(rng.randf_range(-25, 25), rng.randf() * 360.0, rng.randf_range(-25, 25)), false)


## A campfire ring with logs; the flame and light are added after commit.
func _campfire(p: Vector3) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		_rock(p + Vector3(cos(a), 0.1, sin(a)) * 0.9, Vector3(0.28, 0.2, 0.28), "stone_dark", false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		tm.tube([p + Vector3(cos(a), 0.15, sin(a)) * 0.6, p + Vector3(0, 0.45, 0)], [0.09, 0.07], "log", 5)
	_fires.append(p + Vector3(0, 0.3, 0))
	_lights.append([p + Vector3(0, 1.2, 0), Color(1.0, 0.62, 0.3), 9.0, 2.2])


## A ridge tent: two sloped cloth panels on poles.
func _tent(p: Vector3, yaw: float, cloth: String, w := 3.2, d := 2.6, h := 2.1) -> void:
	tm.push_at(p, yaw)
	for s: float in [-1.0, 1.0]:
		tm.quad(Vector3(-w * 0.5, 0.0, s * d * 0.5), Vector3(w * 0.5, 0.0, s * d * 0.5),
			Vector3(w * 0.5, h, 0), Vector3(-w * 0.5, h, 0), cloth)
		tm.quad(Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0),
			Vector3(w * 0.5, 0.0, s * d * 0.5), Vector3(-w * 0.5, 0.0, s * d * 0.5), cloth)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * (w * 0.5 + 0.05), h * 0.5, 0), Vector3(0.08, h + 0.3, 0.08), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, h, 0), Vector3(w + 0.4, 0.07, 0.07), "timber", Vector3.ZERO, false)
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, h * 0.8, d * 0.8)
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, h * 0.4, 0)))
	tm.pop()


func _crates(p: Vector3, n: int) -> void:
	for k in n:
		var s := rng.randf_range(0.7, 1.0)
		var q := p + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
		q.y = _g(q.x, q.z)
		tm.box(q + Vector3(0, s * 0.5, 0), Vector3(s, s, s), "boards", Vector3(0, rng.randf() * 90.0, 0))
		if k == 0 and n > 2:
			tm.box(q + Vector3(0, s + 0.35, 0), Vector3(0.7, 0.7, 0.7), "boards_grey", Vector3(0, 20, 0))


func _barrel(p: Vector3) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.38, 0), Vector2(0.45, 0.5), Vector2(0.38, 1.0), Vector2(0, 1.0)], 10, "boards", Vector3.ZERO, true)


func _fence(points: Array) -> void:
	for k in points.size() - 1:
		var a: Vector3 = points[k]
		var c: Vector3 = points[k + 1]
		a.y = _g(a.x, a.z)
		c.y = _g(c.x, c.z)
		tm.box(a + Vector3(0, 0.6, 0), Vector3(0.16, 1.3, 0.16), "timber", Vector3.ZERO, false)
		tm.tube([a + Vector3(0, 0.95, 0), c + Vector3(0, 0.95, 0)], [0.06, 0.06], "timber", 4)
		tm.tube([a + Vector3(0, 0.5, 0), c + Vector3(0, 0.5, 0)], [0.05, 0.05], "timber", 4)


# --- The kinds ---------------------------------------------------------------

## A ruined square tower: thick walls broken off at different heights, a
## doorway, arrow slits, fallen blocks and a lone banner.
func _watchtower(b: int) -> void:
	var w := 6.0
	var base := _g(0, 0)
	var top := 13.0 + rng.randf() * 5.0
	tm.box(Vector3(0, base - 1.0, 0), Vector3(w + 1.2, 2.4, w + 1.2), look[0])   # plinth
	for s in 4:
		tm.push_at(Vector3(0, base, 0), s * 90.0)
		var h := top - rng.randf() * 6.0 if s != 0 else top
		if s == 1:
			# Doorway side.
			for sx: float in [-1.0, 1.0]:
				tm.box(Vector3(sx * (w * 0.25 + 0.45), h * 0.5, -w * 0.5), Vector3(w * 0.5 - 0.9, h, 0.9), look[0])
			tm.box(Vector3(0, (h + 3.2) * 0.5, -w * 0.5), Vector3(1.8, h - 3.2, 0.9), look[0])
		else:
			tm.box(Vector3(0, h * 0.5, -w * 0.5), Vector3(w, h, 0.9), look[0])
			tm.box(Vector3(0, h * 0.6, -w * 0.5 - 0.46), Vector3(0.25, 1.4, 0.05), "void", Vector3.ZERO, false)
		# Broken crenels on the tallest side.
		if s == 0:
			for k in 3:
				tm.box(Vector3(-w * 0.35 + k * w * 0.35, h + 0.6, -w * 0.5), Vector3(0.9, 1.2, 0.9), look[0])
		tm.pop()
	# A floor halfway up, half collapsed, reached by a ramp of rubble inside.
	tm.box(Vector3(-w * 0.2, base + 6.0, 0), Vector3(w * 0.55, 0.3, w - 1.0), "boards_grey")
	for k in 6:
		tm.box(Vector3(w * 0.15, base + 0.6 + k * 0.9, -w * 0.3 + k * 0.5), Vector3(1.4, 0.5, 0.9), look[0], Vector3(0, 0, 0))
	_rubble(Vector3(w * 0.9, 0, w * 0.6), 3.0, 9)
	_rubble(Vector3(-w * 0.8, 0, -w * 0.9), 2.5, 6)
	# Banner pole on top.
	tm.box(Vector3(0, base + top + 2.5, w * 0.3), Vector3(0.12, 5.0, 0.12), "timber", Vector3.ZERO, false)
	tm.quad(Vector3(0.06, base + top + 4.8, w * 0.3), Vector3(1.9, base + top + 4.6, w * 0.3),
		Vector3(1.9, base + top + 3.3, w * 0.3), Vector3(0.06, base + top + 3.5, w * 0.3), look[3])
	if b == B.FROSTPEAKS:
		tm.box(Vector3(0, base + top + 0.1, -w * 0.5), Vector3(w + 0.2, 0.25, 1.2), "snow_cap", Vector3.ZERO, false)


## A small holy place: stepped stone dais, an obelisk with a glowing rune
## band, a kneeling stone, offerings and candles.
func _shrine(b: int) -> void:
	var c := _at(0, 0)
	for k in 3:
		var r := 4.6 - k * 1.3
		tm.lathe(c + Vector3(0, -1.2 + k * 0.45, 0), [Vector2(0, 0), Vector2(r, 0), Vector2(r, 1.65), Vector2(0, 1.65)], 8, look[0], Vector3.ZERO, true)
	var top := c + Vector3(0, 1.4, 0)
	if b == B.SHIMMER:
		# A cluster of glass prisms instead of a carved stone.
		for k in 5:
			var a := TAU * k / 5.0
			var dir := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized()
			tm.push(Transform3D(Basis(Quaternion(Vector3.UP, dir)), top + Vector3(cos(a), 0, sin(a)) * 0.5))
			tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.35, 0.2), Vector2(0.3, 2.6 + k * 0.4), Vector2(0, 3.2 + k * 0.4)], 6, "prism")
			tm.pop()
		tm.lathe(top, [Vector2(0, 0), Vector2(0.4, 0.3), Vector2(0.35, 5.0), Vector2(0, 5.8)], 6, "prism", Vector3.ZERO, true)
	else:
		tm.lathe(top, [Vector2(0, 0), Vector2(0.75, 0), Vector2(0.6, 4.6), Vector2(0, 5.6)], 4, look[0], Vector3.ZERO, true, 1.0, PI / 4.0)
		tm.lathe(top + Vector3(0, 2.6, 0), [Vector2(0.68, 0), Vector2(0.68, 0.35), Vector2(0.66, 0.35)], 4, look[4], Vector3.ZERO, false, 1.0, PI / 4.0)
	# Offerings at the foot.
	for k in 5:
		var a := rng.randf_range(-0.8, 0.8) + PI * 0.5
		var p := top + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.1, 1.6)
		tm.cyl(p + Vector3(0, -0.05, 0), 0.07, 0.25 + rng.randf() * 0.15, "candle", 6)
	tm.box(top + Vector3(0, 0.1, 1.6), Vector3(1.0, 0.3, 0.6), look[1])
	_lights.append([top + Vector3(0, 3.0, 0), BeyondMats.GLOWS.get(look[4], [Color(0.6, 0.8, 1.0)])[0], 8.0, 1.4])
	# A ring of low standing stones.
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var p := _at(cos(a) * 8.5, sin(a) * 8.5)
		tm.box(p + Vector3(0, 0.6, 0), Vector3(0.8, 2.0 + rng.randf(), 0.6), look[1], Vector3(rng.randf_range(-8, 8), rad_to_deg(-a), rng.randf_range(-8, 8)))


## Tents round a fire, log seats, crates, a rack, a lookout post.
func _camp(b: int) -> void:
	var c := _at(0, 0)
	_campfire(c)
	var cloth: String = look[3]
	for k in 3:
		var a := TAU * k / 3.0 + rng.randf_range(-0.3, 0.3)
		var p := _at(cos(a) * 7.0, sin(a) * 7.0)
		_tent(p, rad_to_deg(-a) + 90.0, cloth if k != 1 else "cloth_cream")
	for k in 3:
		var a := TAU * k / 3.0 + PI / 3.0
		var p := _at(cos(a) * 2.6, sin(a) * 2.6)
		tm.tube([p + Vector3(-sin(a), 0.3, cos(a)) * 1.0, p + Vector3(sin(a), 0.3, -cos(a)) * 1.0], [0.22, 0.22], "log", 7)
	_crates(_at(-4.5, 5.0), 3)
	_barrel(_at(-3.0, 6.2))
	_barrel(_at(-2.2, 5.6))
	# Drying rack.
	var r := _at(5.0, -4.5)
	for s: float in [-1.0, 1.0]:
		tm.box(r + Vector3(s * 1.2, 0.9, 0), Vector3(0.1, 1.8, 0.1), "timber", Vector3.ZERO, false)
	tm.box(r + Vector3(0, 1.7, 0), Vector3(2.6, 0.08, 0.08), "timber", Vector3.ZERO, false)
	for k in 3:
		tm.quad(r + Vector3(-0.9 + k * 0.7, 1.68, 0), r + Vector3(-0.5 + k * 0.7, 1.68, 0),
			r + Vector3(-0.5 + k * 0.7, 1.0, 0.02), r + Vector3(-0.9 + k * 0.7, 1.0, 0.02), "parchment" if b != B.ASHEN else "cloth_crimson")
	# A lookout post on stilts.
	var lp := _at(-9.0, -8.0)
	for k in 4:
		tm.box(lp + Vector3((k % 2 - 0.5) * 2.0, 2.5, (k / 2 - 0.5) * 2.0), Vector3(0.2, 5.0, 0.2), "timber", Vector3.ZERO, true)
	tm.box(lp + Vector3(0, 4.6, 0), Vector3(2.6, 0.2, 2.6), "boards")
	for s in 4:
		tm.push_at(lp + Vector3(0, 4.6, 0), s * 90.0)
		tm.box(Vector3(0, 0.55, -1.25), Vector3(2.6, 0.9, 0.1), "boards_grey", Vector3.ZERO, false)
		tm.pop()
	# Sharpened stakes along one side.
	for k in 9:
		var a := -0.9 + k * 0.22
		var p := _at(cos(a) * 12.0, sin(a) * 12.0)
		tm.push(Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), deg_to_rad(-25.0)), p))
		tm.lathe(Vector3(0, -0.3, 0), [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.14, 1.8), Vector2(0, 2.4)], 5, "timber", Vector3.ZERO, false)
		tm.pop()


## A stretch of fort wall with a gate arch, a broken corner tower, a fallen
## column and rubble, half swallowed by the land.
func _fort_ruin() -> void:
	var m: String = look[0]
	var len := 22.0
	for k in 7:
		var x := -len * 0.5 + (k + 0.5) * len / 7.0
		if k == 3:
			continue   # the gate gap
		var h := 6.0 - absf(k - 3.0) * 0.4 - rng.randf() * 2.5
		if k == 0 or k == 6:
			h *= 0.6
		var g := minf(_g(x - 1.5, 0), _g(x + 1.5, 0))
		tm.box(Vector3(x, g + h * 0.5 - 0.8, 0), Vector3(len / 7.0 + 0.02, h + 1.6, 2.0), m)
	# The gate arch.
	var gy := minf(_g(-2.0, 0), _g(2.0, 0))
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 1.9, gy + 3.0, 0), Vector3(0.9, 7.6, 2.6), m)
	var arch := []
	for k in 9:
		var t := PI * k / 8.0
		arch.append(Vector3(cos(t) * 1.9, gy + 5.0 + sin(t) * 1.7, 0))
	tm.tube(arch, [0.55, 0.55, 0.55, 0.55, 0.55, 0.55, 0.55, 0.55, 0.55], m, 6)
	tm.box(Vector3(0, gy + 7.4, 0), Vector3(4.8, 0.9, 2.6), m)
	# Corner tower, broken open.
	var tp := _at(len * 0.5 + 2.5, 2.0)
	tm.lathe(tp + Vector3(0, -1.5, 0), [Vector2(0, 0), Vector2(3.4, 0), Vector2(3.2, 8.5), Vector2(2.4, 8.5), Vector2(2.6, 1.5), Vector2(0, 1.5)], 12, m, Vector3.ZERO, true)
	# A fallen column and its drum segments.
	var cp := _at(-6.0, 7.0)
	for k in 4:
		var p := cp + Vector3(k * 1.9, 0.6, k * 0.4)
		p.y = _g(p.x, p.z) + 0.6
		tm.push(Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, k * 0.3), p))
		tm.cyl(Vector3(0, -0.85, 0), 0.65, 1.7, "marble" if look[0] == "stone_warm" else m, 10)
		tm.pop()
	_rubble(Vector3(0, 0, 3.5), 6.0, 14)
	_rubble(Vector3(-len * 0.45, 0, -2.5), 3.0, 6)


## A single cottage with a barn, a fenced field, haystacks and a cart.
func _farmstead() -> void:
	var p := _at(-4.0, -2.0)
	tm.push_at(p, 0.0)
	var w := 8.0
	var d := 5.5
	tm.box(Vector3(0, -0.6, 0), Vector3(w + 0.6, 1.6, d + 0.6), "stone")
	var walls: String = ["plaster", "plaster_ochre", "plaster_sage"][rng.randi() % 3]
	for s in 4:
		var along := w if s % 2 == 0 else d
		var off := d * 0.5 if s % 2 == 0 else w * 0.5
		tm.push_at(Vector3.ZERO, s * 90.0)
		if s == 0:
			for sx: float in [-1.0, 1.0]:
				tm.box(Vector3(sx * (along * 0.25 + 0.6), 1.9, -off), Vector3(along * 0.5 - 1.2, 3.8, 0.4), walls)
			tm.box(Vector3(0, 3.4, -off), Vector3(1.2, 0.8, 0.4), walls)
			tm.box(Vector3(0, 1.3, -off + 0.05), Vector3(1.1, 2.6, 0.12), "boards", Vector3.ZERO, false)
		else:
			tm.box(Vector3(0, 1.9, -off), Vector3(along, 3.8, 0.4), walls)
			tm.box(Vector3(0, 2.2, -off - 0.21), Vector3(0.9, 1.0, 0.05), "pane", Vector3.ZERO, false)
		tm.pop()
	for c in 4:
		tm.box(Vector3((c % 2 - 0.5) * w, 1.9, (c / 2 - 0.5) * d), Vector3(0.35, 3.9, 0.35), "timber", Vector3.ZERO, false)
	tm.gable_roof(Vector3.ZERO, w, d, 3.8, 0.95, look[2], 0.7, 0.3, 0.25, 0.3, walls)
	tm.box(Vector3(w * 0.3, 5.0, d * 0.15), Vector3(0.8, 2.4, 0.8), "stone_dark")   # chimney
	tm.pop()
	# Barn: plank walls under a big roof.
	var bp := _at(8.0, 5.0)
	tm.push_at(bp, 90.0)
	tm.box(Vector3(0, -0.4, 0), Vector3(9.4, 1.2, 6.4), "stone")
	for s in 4:
		var along := 9.0 if s % 2 == 0 else 6.0
		var off := 3.0 if s % 2 == 0 else 4.5
		tm.push_at(Vector3.ZERO, s * 90.0)
		if s == 2:
			for sx: float in [-1.0, 1.0]:
				tm.box(Vector3(sx * 3.0, 2.0, -off), Vector3(3.0, 4.0, 0.3), "boards_red")
		else:
			tm.box(Vector3(0, 2.0, -off), Vector3(along, 4.0, 0.3), "boards_red")
		tm.pop()
	tm.gable_roof(Vector3.ZERO, 9.0, 6.0, 4.0, 1.1, look[2], 0.8, 0.35, 0.2, 0.3, "boards_red")
	tm.pop()
	# Haystacks and a cart.
	for k in 3:
		var hp := _at(-10.0 + k * 2.8, 9.0 + rng.randf() * 2.0)
		tm.lathe(hp + Vector3(0, -0.2, 0), [Vector2(0, 0), Vector2(1.4, 0), Vector2(1.3, 1.2), Vector2(0.6, 2.2), Vector2(0, 2.5)], 10, "straw", Vector3.ZERO, true)
	var cp := _at(3.0, -8.0)
	tm.push_at(cp, 30.0)
	tm.box(Vector3(0, 0.9, 0), Vector3(2.8, 0.15, 1.5), "boards")
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(0, 1.25, sx * 0.72), Vector3(2.8, 0.6, 0.08), "boards", Vector3.ZERO, false)
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.3, 0.6, sx * 0.85)))
		tm.cyl(Vector3(0, -0.06, 0), 0.6, 0.12, "timber", 12)
		tm.pop()
	tm.box(Vector3(2.4, 0.75, 0), Vector3(2.4, 0.1, 0.1), "timber", Vector3(0, 0, -8), false)
	tm.pop()
	# A fenced field.
	var pts := []
	for k in 9:
		pts.append(Vector3(-16.0 + k * 3.0, 0, -12.0))
	_fence(pts)
	_fence([Vector3(-16, 0, -12), Vector3(-16, 0, -6), Vector3(-16, 0, 0), Vector3(-16, 0, 6)])
	# Furrows: low rows of soil in the field.
	for k in 5:
		var a := _at(-14.0, -10.0 + k * 1.6)
		var e := _at(-6.0, -10.0 + k * 1.6)
		tm.tube([a + Vector3(0, 0.05, 0), e + Vector3(0, 0.05, 0)], [0.25, 0.25], "straw" if k % 2 else "floor_dark", 4)
	_barrel(_at(-1.0, 2.6))


## Felled trunks in stacks, stumps, a saw pit, a hut and an axe in a block.
func _lumber_camp() -> void:
	var hp := _at(-6.0, 4.0)
	tm.push_at(hp, 15.0)
	tm.box(Vector3(0, -0.3, 0), Vector3(5.4, 1.0, 4.4), "stone_moss")
	for k in 5:
		# Log-cabin walls: stacked round logs.
		tm.tube([Vector3(-2.5, 0.3 + k * 0.5, -2.0), Vector3(2.5, 0.3 + k * 0.5, -2.0)], [0.25, 0.25], "log", 7)
		tm.tube([Vector3(-2.5, 0.3 + k * 0.5, 2.0), Vector3(2.5, 0.3 + k * 0.5, 2.0)], [0.25, 0.25], "log", 7)
		tm.tube([Vector3(-2.3, 0.55 + k * 0.5, -2.2), Vector3(-2.3, 0.55 + k * 0.5, 2.2)], [0.25, 0.25], "log", 7)
		if k > 1:
			tm.tube([Vector3(2.3, 0.55 + k * 0.5, -2.2), Vector3(2.3, 0.55 + k * 0.5, 2.2)], [0.25, 0.25], "log", 7)
	var sh := BoxShape3D.new()
	sh.size = Vector3(5.0, 2.8, 4.4)
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, 1.4, 0)))
	tm.gable_roof(Vector3.ZERO, 5.0, 4.4, 2.7, 0.8, look[2], 0.6, 0.2, 0.2, 0.25, "boards")
	tm.pop()
	# Log piles.
	for pile in 2:
		var pp := _at(4.0 + pile * 4.5, -3.0 - pile * 2.0)
		var yaw := rng.randf_range(-20, 20)
		tm.push_at(pp, yaw)
		var rows := [4, 3, 2]
		for r in rows.size():
			for k in rows[r]:
				var x: float = (k - (rows[r] - 1) * 0.5) * 0.72
				tm.tube([Vector3(x, 0.36 + r * 0.62, -3.0), Vector3(x, 0.36 + r * 0.62, 3.0)], [0.34, 0.34], "log", 8)
		var ps := BoxShape3D.new()
		ps.size = Vector3(3.0, 2.0, 6.0)
		tm.add_shape(ps, Transform3D(Basis(), Vector3(0, 1.0, 0)))
		tm.pop()
	# Stumps all round, some with an axe.
	for k in 9:
		var a := rng.randf() * TAU
		var p := _at(cos(a) * rng.randf_range(9.0, 15.0), sin(a) * rng.randf_range(9.0, 15.0))
		var r := rng.randf_range(0.35, 0.6)
		tm.lathe(p + Vector3(0, -0.2, 0), [Vector2(0, 0), Vector2(r * 1.3, 0), Vector2(r, 0.25), Vector2(r, 0.75), Vector2(0, 0.75)], 8, "bark", Vector3.ZERO, true)
		tm.cyl(p + Vector3(0, 0.55, 0), r * 0.98, 0.02, "log", 8)
	var block := _at(1.5, 3.0)
	tm.cyl(block, 0.5, 0.7, "log", 9, -1.0, true)
	tm.box(block + Vector3(0.1, 1.0, 0), Vector3(0.06, 0.7, 0.06), "timber", Vector3(0, 0, 25), false)
	tm.box(block + Vector3(-0.05, 0.75, 0), Vector3(0.3, 0.2, 0.04), "iron", Vector3(0, 0, 25), false)
	# Saw horse with a half-cut log.
	var sp := _at(0.0, -6.0)
	for s: float in [-1.0, 1.0]:
		tm.box(sp + Vector3(s * 1.2, 0.5, 0), Vector3(0.12, 1.1, 0.9), "timber", Vector3(0, 0, 0), false)
	tm.tube([sp + Vector3(-2.2, 1.15, 0), sp + Vector3(2.2, 1.15, 0)], [0.3, 0.3], "log", 7)
	_campfire(_at(-1.5, -1.0))


## Stacked-stone cairns on a ridge, prayer cloths strung between poles.
func _cairns() -> void:
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(3.0, 9.0)
		var p := _at(cos(a) * r, sin(a) * r)
		var y := 0.0
		var stones := rng.randi_range(4, 7)
		for s in stones:
			var sz := lerpf(0.9, 0.3, float(s) / stones) * rng.randf_range(0.85, 1.15)
			tm.blob(p + Vector3(rng.randf_range(-0.08, 0.08), y + sz * 0.35, rng.randf_range(-0.08, 0.08)), Vector3(sz, sz * 0.45, sz * 0.9), look[1], 7, 3)
			y += sz * 0.7
		var sh := CylinderShape3D.new()
		sh.radius = 0.8
		sh.height = y
		tm.add_shape(sh, Transform3D(Basis(), p + Vector3(0, y * 0.5, 0)))
	# Two poles with a line of small cloths.
	var a0 := _at(-6.0, -4.0)
	var a1 := _at(6.0, -6.0)
	for p in [a0, a1]:
		tm.box(p + Vector3(0, 2.0, 0), Vector3(0.14, 4.0, 0.14), "timber", Vector3.ZERO, false)
	var cloths := ["cloth_red", "cloth_blue", "cloth_gold", "cloth_green", "cloth_cream", "cloth_purple"]
	for k in 10:
		var t := (k + 0.5) / 10.0
		var p: Vector3 = (a0 as Vector3).lerp(a1, t) + Vector3(0, 3.8 - sin(t * PI) * 0.7, 0)
		tm.quad(p + Vector3(-0.22, 0, 0), p + Vector3(0.22, 0, 0), p + Vector3(0.22, -0.55, 0.03), p + Vector3(-0.22, -0.55, 0.03), cloths[k % cloths.size()])
	tm.tube([a0 + Vector3(0, 3.9, 0), (a0 as Vector3).lerp(a1, 0.5) + Vector3(0, 3.2, 0), a1 + Vector3(0, 3.9, 0)], [0.02, 0.02, 0.02], "timber", 3)


## A miners' dig: a timber headframe over a shaft, rails and a tipped cart,
## ore heaps, a tool shed and a lantern post.
func _dig_site() -> void:
	var c := _at(0, 0)
	# Shaft mouth: a dark square with a stone collar.
	tm.box(c + Vector3(0, 0.15, 0), Vector3(4.2, 0.6, 4.2), look[0], Vector3.ZERO, false)
	tm.box(c + Vector3(0, 0.47, 0), Vector3(3.0, 0.02, 3.0), "void", Vector3.ZERO, false)
	var ring := BoxShape3D.new()
	ring.size = Vector3(4.2, 1.2, 4.2)
	tm.add_shape(ring, Transform3D(Basis(), c + Vector3(0, 0.3, 0)))
	# Headframe: four raked legs, a cross beam and a wheel.
	for k in 4:
		var sx := (k % 2) * 2.0 - 1.0
		var sz := (k / 2) * 2.0 - 1.0
		tm.tube([c + Vector3(sx * 2.4, 0.0, sz * 2.4), c + Vector3(sx * 0.7, 7.0, sz * 0.7)], [0.2, 0.16], "timber", 5)
	tm.box(c + Vector3(0, 7.0, 0), Vector3(2.0, 0.3, 2.0), "timber", Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 7.6, 0)))
	tm.lathe(Vector3(0, -0.1, 0), [Vector2(1.1, 0), Vector2(1.2, 0), Vector2(1.2, 0.2), Vector2(1.1, 0.2)], 14, "iron")
	tm.pop()
	tm.tube([c + Vector3(0, 7.6, 0), c + Vector3(0, 0.6, 0)], [0.03, 0.03], "iron", 3)
	# Rails out to a spoil heap, and a tipped cart.
	var e := _at(0, 13.0)
	for s: float in [-1.0, 1.0]:
		tm.tube([c + Vector3(s * 0.5, 0.6, 2.2), e + Vector3(s * 0.5, 0.15, 0)], [0.05, 0.05], "iron", 4)
	for k in 7:
		var p := (c + Vector3(0, 0.55, 2.4)).lerp(e + Vector3(0, 0.1, 0), (k + 0.5) / 7.0)
		tm.box(p, Vector3(1.4, 0.12, 0.25), "timber", Vector3.ZERO, false)
	tm.push_at(e + Vector3(1.0, 0.7, -1.0), 20.0, Vector3(0, 0, 35))
	tm.box(Vector3.ZERO, Vector3(1.6, 0.9, 1.1), "iron")
	tm.pop()
	for k in 3:
		var hp := _at(rng.randf_range(-3.0, 4.0), 15.0 + rng.randf_range(-1.0, 3.0))
		_rock(hp + Vector3(0, 0.2, 0), Vector3(2.4, 1.3, 2.0) * rng.randf_range(0.7, 1.2), look[1])
	# Tool shed.
	var sp := _at(-7.0, -2.0)
	tm.push_at(sp, -20.0)
	tm.box(Vector3(0, -0.3, 0), Vector3(3.6, 0.8, 3.0), look[0])
	for s in 3:
		tm.push_at(Vector3.ZERO, s * 90.0 + 90.0)
		tm.box(Vector3(0, 1.3, -1.4 if s != 1 else -1.7), Vector3(3.4 if s != 1 else 2.8, 2.6, 0.18), "boards_grey")
		tm.pop()
	tm.gable_roof(Vector3.ZERO, 3.4, 3.0, 2.6, 0.5, look[2], 0.4, 0.1, 0.1, 0.2, "boards_grey")
	tm.pop()
	_crates(_at(-5.0, 2.5), 3)
	var lp := _at(3.5, -3.0)
	tm.box(lp + Vector3(0, 1.6, 0), Vector3(0.15, 3.2, 0.15), "timber", Vector3.ZERO, false)
	tm.box(lp + Vector3(0.4, 3.0, 0), Vector3(0.8, 0.1, 0.1), "timber", Vector3.ZERO, false)
	TownFurniture.lantern(tm, lp + Vector3(0.72, 2.96, 0), "lantern", 1.2)
	_lights.append([lp + Vector3(0.75, 2.6, 0), Color(1.0, 0.7, 0.4), 8.0, 1.5])


## A reed-roofed hut on stilts over the marsh, a plank walk to dry ground,
## a moored punt and hanging lanterns.
func _stilt_hut() -> void:
	var c := Vector3(0, maxf(_g(0, 0), 0.0) + 2.4, 0)
	for k in 6:
		var x := (k % 3 - 1) * 2.6
		var z := (k / 3 - 0.5) * 4.0
		var gy := minf(_g(x, z), 0.0) - 1.0
		tm.box(Vector3(x, (gy + c.y) * 0.5, z), Vector3(0.28, c.y - gy, 0.28), "timber", Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), true)
	tm.box(c, Vector3(7.4, 0.25, 5.4), "boards")
	tm.push_at(c, 0.0)
	for s in 4:
		var along := 6.0 if s % 2 == 0 else 4.2
		var off := 2.1 if s % 2 == 0 else 3.0
		tm.push_at(Vector3.ZERO, s * 90.0)
		if s == 0:
			for sx: float in [-1.0, 1.0]:
				tm.box(Vector3(sx * 1.9, 1.5, -off), Vector3(2.2, 3.0, 0.16), "boards_grey")
		else:
			tm.box(Vector3(0, 1.5, -off), Vector3(along, 3.0, 0.16), "boards_grey")
		tm.pop()
	tm.gable_roof(Vector3.ZERO, 6.0, 4.2, 3.0, 1.0, "thatch", 0.9, 0.4, 0.3, 0.3, "boards_grey")
	tm.pop()
	# Boardwalk to the bank, sagging on short posts.
	var bank := Vector3(0, 0, -16.0)
	bank.y = _g(bank.x, bank.z)
	var steps := 10
	for k in steps:
		var t := (k + 0.5) / steps
		var p := Vector3(0, 0, -2.8).lerp(Vector3(0, 0, -15.5), t)
		var y := lerpf(c.y, maxf(bank.y, 0.4) + 0.3, t) - sin(t * PI) * 0.4
		tm.box(Vector3(p.x, y, p.z), Vector3(1.8, 0.14, 1.25), "boards", Vector3(0, rng.randf_range(-4, 4), 0))
		if k % 2 == 0:
			var gy := minf(_g(p.x, p.z), 0.0) - 0.8
			tm.box(Vector3(0.95, (gy + y) * 0.5, p.z), Vector3(0.14, y - gy, 0.14), "timber", Vector3.ZERO, false)
	# A punt tied below.
	tm.push_at(Vector3(4.6, 0.15, 1.0), 80.0)
	tm.box(Vector3(0, 0, 0), Vector3(4.0, 0.3, 1.2), "boards", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(0, 0.25, s * 0.6), Vector3(4.0, 0.3, 0.1), "boards", Vector3.ZERO, false)
	tm.pop()
	for lp in [Vector3(-3.5, c.y + 2.6, -2.6), Vector3(3.5, c.y + 2.6, -2.6)]:
		TownFurniture.lantern(tm, lp + Vector3(0, 0.3, 0), "lantern", 1.2)
		_lights.append([lp + Vector3(0, -0.2, -0.3), Color(0.9, 1.0, 0.55), 7.0, 1.2])
	_barrel(c + Vector3(-2.5, 0.12, 1.4))


# --- Fire ----------------------------------------------------------------------

## A small flickering fire: two crossed glowing cards that sway.
func _flame(p: Vector3) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = "Fire"
	var st := TownMesh.new()
	for k in 3:
		st.push(Transform3D(Basis(Vector3.UP, k * PI / 3.0), Vector3.ZERO))
		st.tri(Vector3(-0.35, 0, 0), Vector3(0.35, 0, 0), Vector3(0, 1.1, 0), "fire")
		st.tri(Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 1.1, 0), "fire")
		st.pop()
	var holder := Node3D.new()
	holder.name = "Campfire"
	holder.position = p
	BeyondMats.commit(st, holder, "Flame", false)
	holder.set_meta("flicker", true)
	return holder
