class_name HiddenStashes
extends Node3D
## Hidden chests scattered over the land beyond the Wall: tucked between
## boulders, inside hollow logs, under the roots of great stumps, on ledges
## under overhangs, behind ruined walls, under overturned carts, in ice
## crevices and crystal clusters. Eight in every region, placed the same way
## every time (from the world seed), away from spawns, landmarks, castles and
## the hidden places (SecretCatalog).
##
## Each one is a LootCache (refills daily, contents from LootTables). Tiers
## grow with distance from the nearest spawn: the far corners hold reliquaries.
## A faint glint shows within GLINT_RANGE until you have found it. Finding one
## gives experience and counts toward "Hidden caches found n of N" (saved in
## SaveGame.extra["stashes"] = {key: true}).
##
## Built by the Secrets autoload (scripts/secrets/secrets.gd), which also adds
## their clearings so scatter trees don't grow through them.
## Debug: -- --secrets-debug prints where each went; -- --no-stashes skips.

const PER_REGION := 8
const APART := 160.0          # metres between stashes
const FIND_RADIUS := 3.4
const GLINT_RANGE := 24.0
const CLEAR_RADIUS := 6.5

## Hiding places that suit each region (BeyondWorldGen.Biome order).
const KINDS := [
	["boulders", "log", "ruin", "wreck", "cairn", "ledge"],          # Verdant Vale
	["log", "roots", "boulders", "ruin", "roots"],                    # Deepwood
	["ice", "ledge", "boulders", "cairn", "ice"],                     # Frostpeaks
	["ledge", "wreck", "ruin", "boulders", "cairn"],                  # Sunscar Badlands
	["log", "roots", "wreck", "ruin"],                                # Mirefen
	["ledge", "boulders", "ruin", "boulders"],                        # Ashen Reach
	["crystals", "ledge", "boulders", "crystals", "ruin"],            # Shimmerglass Wilds
	["ledge", "cairn", "boulders", "ruin", "wreck"],                  # Stonehorn Highlands
]

static var _spot_cache := {}  # gen instance id -> Array of stash dicts

var gen: BeyondWorldGen
var stashes: Array = []       # [{key, pos, tier, kind, region, cache: LootCache, glint: Node3D}]
var _t := 0.0


# --- Placement ---------------------------------------------------------------

## Every stash: {key, pos: Vector3 (ground), yaw, region, kind, tier}.
## `avoid` is [[Vector2 xz, radius], ...] (hidden places etc.).
## [name, Vector2 position, is a floating island] for each named landmark.
## Taken on the main thread, it lets the spot searches run on a worker.
static func landmark_list(landmarks: Variant) -> Array:
	if landmarks is Array:
		return landmarks
	var out: Array = []
	if landmarks is Node:
		for l in (landmarks as Node).get_children():
			if l is Node3D and l.has_meta("landmark_name"):
				out.append([String(l.name), Vector2(l.position.x, l.position.z), String(l.name).begins_with("FloatingIsland")])
	return out


static func spots(g: BeyondWorldGen, landmarks: Variant, avoid_extra: Array = []) -> Array:
	var ck := g.get_instance_id()
	if _spot_cache.has(ck):
		return _spot_cache[ck]
	var avoid: Array = avoid_extra.duplicate()
	for l in landmark_list(landmarks):
		avoid.append([l[1], 110.0 if not l[2] else 30.0])
	var spawn_xz: Array = []
	for sp in BeyondTravel.SPAWNS:
		var xz: Vector2 = BeyondTravel.SPAWNS[sp].xz
		spawn_xz.append(xz)
		avoid.append([xz, 140.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = BeyondWorldGen.SEED + 9127
	var lim := BeyondWorldGen.HALF - 200.0
	var step := 34.0
	var by_region := {}
	var z := -lim
	while z <= lim:
		var x := -lim
		while x <= lim:
			var q := Vector2(x + rng.randf_range(-10, 10), z + rng.randf_range(-10, 10))
			var h := g.height_at(q.x, q.y)
			if h > 2.5:
				var b := g.biome_at(q.x, q.y)
				if not by_region.has(b):
					by_region[b] = []
				by_region[b].append([q, rng.randf()])
			x += step
		z += step
	var out: Array = []
	var chosen: Array = []
	for region in 8:
		var cands: Array = by_region.get(region, [])
		cands.sort_custom(func(a, b): return a[1] < b[1])
		var kinds: Array = KINDS[region]
		var n := 0
		# pass 0: take the kinds in turn so each region gets a mix; pass 1:
		# fill any gap with whatever suits the ground
		for pass_i in 2:
			for c in cands:
				if n >= PER_REGION:
					break
				var q: Vector2 = c[0]
				if not _clear_of(g, q, region, avoid, chosen):
					continue
				var near := _range(g, q, 3.0)
				var mid := _range(g, q, 7.0)
				var ledge_ok := mid >= 2.0 and mid <= 9.0
				var flat_ok := near < 1.8
				var kind := ""
				if pass_i == 0:
					var want := String(kinds[n % kinds.size()])
					if (want == "ledge" and ledge_ok) or (want != "ledge" and flat_ok):
						kind = want
				else:
					for k: String in kinds:
						if (k == "ledge" and ledge_ok) or (k != "ledge" and flat_ok):
							kind = k
							break
				if kind == "":
					continue
				var far := 1e9
				for s: Vector2 in spawn_xz:
					far = minf(far, q.distance_to(s))
				var tier := 2 if far < 420.0 else (3 if far < 900.0 else 4)
				var roll := fposmod(c[1] * 7919.0, 1.0)
				if roll < 0.18:
					tier -= 1
				elif roll > 0.86:
					tier += 1
				tier = clampi(tier, 1 if kind == "cairn" else 2, 2 if kind == "cairn" else 4)
				var yaw := fposmod(c[1] * 4567.0, 1.0) * TAU
				if kind == "ledge":
					var nrm := g.normal_at(q.x, q.y)
					yaw = atan2(nrm.x, nrm.z)   # open side faces downhill
				chosen.append(q)
				out.append({"key": "%s_%d_%d" % [kind, int(q.x), int(q.y)], "pos": Vector3(q.x, g.height_at(q.x, q.y), q.y),
					"yaw": yaw, "region": region, "kind": kind, "tier": tier})
				n += 1
	_spot_cache[ck] = out
	return out


static func _clear_of(g: BeyondWorldGen, q: Vector2, region: int, avoid: Array, chosen: Array) -> bool:
	for a in avoid:
		if q.distance_to(a[0]) < float(a[1]):
			return false
	for o: Vector2 in chosen:
		if q.distance_to(o) < APART:
			return false
	# inside its region (so the dressing matches the ground) and not by water
	for k in 4:
		var e := q + Vector2.from_angle(TAU * k / 4.0) * 20.0
		if g.biome_at(e.x, e.y) != region or g.height_at(e.x, e.y) < 1.5:
			return false
	return true


static func _range(g: BeyondWorldGen, q: Vector2, r: float) -> float:
	var lo := INF
	var hi := -INF
	for k in 9:
		var o := q if k == 8 else q + Vector2.from_angle(TAU * k / 8.0) * r
		var h := g.height_at(o.x, o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


static func clearings(g: BeyondWorldGen, landmarks: Variant, avoid_extra: Array = []) -> Array:
	var out: Array = []
	for s in spots(g, landmarks, avoid_extra):
		out.append([Vector2(s.pos.x, s.pos.z), CLEAR_RADIUS])
	return out


static func found_map() -> Dictionary:
	if not SaveGame.extra.get("stashes") is Dictionary:
		SaveGame.extra["stashes"] = {}
	return SaveGame.extra["stashes"]


static func total() -> int:
	return PER_REGION * 8


# --- Building ------------------------------------------------------------------

static func build_all(scene: Node, g: BeyondWorldGen, landmarks: Node, avoid_extra: Array = []) -> HiddenStashes:
	var root := HiddenStashes.new()
	root.name = "HiddenStashes"
	root.gen = g
	scene.add_child(root)
	var art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null
	var i := 0
	for s in spots(g, landmarks, avoid_extra):
		i += 1
		root._build_one(s, BeyondWorldGen.SEED + 31337 + i * 71)
		if art:
			art.toonify_tree(root.get_child(root.get_child_count() - 1))
		BeyondReach.fit(root.get_child(root.get_child_count() - 1), BeyondReach.HIDDEN, [], 0.0, 400.0)
		if "--secrets-debug" in OS.get_cmdline_user_args():
			print("stash %-28s tier %d at %s (%s)" % [s.key, s.tier, Vector3(s.pos).round(), BeyondWorldGen.BIOME_NAMES[s.region]])
		await preload("res://scripts/ui/loading/load_pace.gd").rest("stash: " + String(s.key))
		if not is_instance_valid(root) or not root.is_inside_tree():   # the place was left
			return null
	return root


func _build_one(s: Dictionary, seed_value: int) -> void:
	var node := Node3D.new()
	node.name = "Stash_" + String(s.key)
	add_child(node)
	node.position = s.pos
	node.rotation.y = s.yaw
	var theme := String(SecretCatalog.REGION_THEMES[s.region])
	var b := SecretBuilder.new()
	b.root = node
	b.def = {"theme": theme}
	b.th = SecretCatalog.theme(theme)
	b.ground = gen.height_at
	b.rng.seed = seed_value
	b._noise.seed = seed_value
	b._noise.frequency = 0.35
	var chest := Vector3(0, 0, -0.3)
	match String(s.kind):
		"boulders": chest = _boulders(b)
		"log": chest = _log(b)
		"roots": chest = _roots(b)
		"ledge": chest = _ledge(b)
		"ruin": chest = _ruin(b)
		"wreck": chest = _wreck(b)
		"cairn": chest = _cairn(b)
		"ice": chest = _ice(b)
		"crystals": chest = _crystals(b)
	SecretMats.commit(b.tm, node, "Hide", true)
	var entry := {"key": s.key, "pos": s.pos, "tier": s.tier, "kind": s.kind, "region": s.region}
	var world := node.global_transform * chest
	if not "--no-loot" in OS.get_cmdline_user_args():
		entry["cache"] = LootCache.spawn(node, world, LootTables.theme_of_region(s.region), int(s.tier), s.yaw)
	if not found_map().has(String(s.key)):
		entry["glint"] = _glint(node, chest + Vector3(0, 0.75, 0.1))
	stashes.append(entry)


func _rock_box(b: SecretBuilder, c: Vector3, r: Vector3, mat := "", rough := 0.3) -> void:
	b._rock(c, r, mat, rough)
	b._shape_box(c, r * 1.5)


## Chest between three boulders with a slab leaning over them.
func _boulders(b: SecretBuilder) -> Vector3:
	var y := maxf(b._g(0, 0), b._g(0, -1)) - 0.05
	_rock_box(b, Vector3(-1.9, y + 0.9, -0.3), Vector3(1.4, 1.4, 1.6))
	_rock_box(b, Vector3(1.9, y + 1.0, -0.2), Vector3(1.4, 1.5, 1.5))
	_rock_box(b, Vector3(0.1, y + 1.2, -2.1), Vector3(2.3, 1.6, 1.4))
	b._rock(Vector3(0.1, y + 2.5, -0.7), Vector3(2.4, 0.5, 1.7), "", 0.15)
	_rock_box(b, Vector3(1.4, y + 0.35, 1.5), Vector3(0.75, 0.6, 0.7))
	_dress(b, Vector3(-1.2, y, 1.4))
	return Vector3(0, y, -0.4)


## A giant hollow log, open at +Z, with the chest inside its mouth.
func _log(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -1.5)
	var c := Vector3(0, y + 0.95, -2.8)
	# One hollow trunk, thicker toward the roots, laid along Z (lathe's up = +Z).
	b.tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -3.3)))
	b.tm.lathe(Vector3.ZERO, [Vector2(0.3, -0.25), Vector2(1.45, 0.0), Vector2(1.28, 0.5), Vector2(1.13, 1.3), Vector2(1.07, 2.4), Vector2(1.12, 3.5), Vector2(1.04, 4.7), Vector2(1.07, 5.7), Vector2(1.02, 6.5)], 20, "bark")
	b.tm.lathe(Vector3.ZERO, [Vector2(1.02, 6.5), Vector2(0.86, 6.42), Vector2(0.84, 3.5), Vector2(0.8, 0.6), Vector2(0.0, 0.5)], 20, "wood_dark")
	# splinters where it broke
	for k in 9:
		var a := TAU * k / 9.0 + b.rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		b.tm.tube([d * 0.94 + Vector3(0, 6.2, 0), d * 0.95 + Vector3(0, 6.55, 0), d * 0.97 + Vector3(0, b.rng.randf_range(6.7, 7.0), 0)], [0.13, 0.1, 0.015], "bark", 6)
	# the torn-up roots at the far end
	for k in 9:
		var a := TAU * k / 9.0 + b.rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * b.rng.randf_range(-0.5, 0.5)
		var far := b.rng.randf_range(1.9, 2.6)
		b.tm.tube([d * 0.75 + Vector3(0, 0.75, 0), d * 1.35 + Vector3(0, 0.1, 0), d * lerpf(1.35, far, 0.55) + side * 0.4 + Vector3(0, -0.25, 0), d * far + side + Vector3(0, b.rng.randf_range(-0.7, 0.1), 0)], [0.36, 0.28, 0.17, 0.03], "bark", 8)
	b.tm.pop()
	# a broken branch
	b.tm.tube([c + Vector3(0.6, 0.6, -1.6), c + Vector3(1.05, 1.15, -1.5), c + Vector3(1.25, 1.75, -1.25)], [0.24, 0.16, 0.09], "bark", 8)
	for sx in [-1.0, 1.0]:
		b._shape_box(Vector3(sx * 1.1, y + 0.95, c.z), Vector3(0.3, 1.9, 6.4))
	b._shape_box(Vector3(0, y + 1.0, c.z - 3.4), Vector3(2.6, 2.0, 1.0))
	_dress(b, Vector3(1.5, y, 0.8))
	return Vector3(0, y + 0.02, -0.9)


## A great rotten stump whose roots arch over the chest.
func _roots(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -0.5)
	var c := Vector3(0, y, -1.9)
	b.tm.lathe(c + Vector3(0, -0.3, 0), [Vector2(1.95, 0), Vector2(1.72, 0.5), Vector2(1.5, 1.2), Vector2(1.38, 2.1), Vector2(1.36, 2.8), Vector2(1.22, 2.78)], 20, "bark", Vector3.ZERO, true)
	b.tm.cyl(c + Vector3(0, 2.45, 0), 1.26, 0.03, "wood", 20)
	for k in 7:
		var a := PI + (k - 3) * 0.55
		if absf(wrapf(a, -PI, PI)) < 0.5:
			continue
		var d := Vector3(sin(a), 0, cos(a))
		var side := Vector3(-d.z, 0, d.x) * b.rng.randf_range(-0.7, 0.7)
		var way := [c + d * 1.05 + Vector3(0, 1.35, 0), c + d * 1.7 + Vector3(0, 0.62, 0), c + d * 2.4 + side * 0.3, c + d * 3.1 + side * 0.8, c + d * 3.9 + side]
		for q in range(2, 5):      # along the ground, then under it
			way[q].y = b._g(way[q].x, way[q].z) + [0.18, 0.06, -0.2][q - 2]
		b.tm.tube(way, [0.34, 0.42, 0.33, 0.21, 0.07], "bark", 9)
	# two roots arching forward over the chest, one either side
	for sx in [-1.0, 1.0]:
		b.tm.tube([c + Vector3(sx * 0.9, 1.9, 0.8), Vector3(sx * 1.3, y + 1.6, 0.2), Vector3(sx * 1.6, y + 0.8, 1.2), Vector3(sx * 1.8, y - 0.2, 2.0)], [0.34, 0.3, 0.24, 0.14], "bark", 9)
	b.tm.blob(Vector3(0.9, y + 0.45, 1.6), Vector3(0.8, 0.55, 0.5), "leaf_dark", 7, 4)
	b.tm.blob(Vector3(-0.7, y + 0.3, 1.9), Vector3(0.5, 0.35, 0.4), "ivy", 7, 4)
	for k in 5:
		var p := c + Vector3(b.rng.randf_range(-2.0, 2.0), 0, b.rng.randf_range(1.0, 2.0))
		p.y = b._g(p.x, p.z)
		var s := b.rng.randf_range(0.25, 0.55)
		b.tm.cyl(p, s * 0.16, s, "mushroom_stem", 6)
		b.tm.lathe(p + Vector3(0, s * 0.9, 0), [Vector2(0, 0), Vector2(s * 0.6, 0), Vector2(s * 0.45, s * 0.25), Vector2(0, s * 0.4)], 8, "mushroom_glow" if b.th.dress == "mushrooms" else "mushroom_cap")
	return Vector3(0, y, -0.1)


## A flat stone shelf on a slope, under an overhang, with steps up from below.
func _ledge(b: SecretBuilder) -> Vector3:
	var y := -INF
	for p in [Vector2(-1.4, -1.6), Vector2(1.4, -1.6), Vector2(-1.4, 0.8), Vector2(1.4, 0.8), Vector2(0, -0.4)]:
		y = maxf(y, b._g(p.x, p.y))
	var st := String(b.th.stone)
	b.tm.box(Vector3(0, y - 1.6, -0.4), Vector3(3.4, 3.4, 2.8), st)
	_rock_box(b, Vector3(0, y + 1.3, -2.6), Vector3(2.6, 2.0, 1.4))
	for sx in [-1.0, 1.0]:
		_rock_box(b, Vector3(sx * 2.3, y + 0.9, -0.9), Vector3(1.0, 1.5, 1.7))
	b._rock(Vector3(0.0, y + 2.7, -1.1), Vector3(2.6, 0.55, 1.9), "", 0.15)
	var gz := b._g(0, 3.6)
	if gz < y - 0.3:
		b._ramp(Vector3(0, y, 0.95), Vector3(0, gz + 0.05, 3.6 + (y - gz) * 0.6), 1.4, st, 0.4)
	_dress(b, Vector3(-1.8, y, 0.6))
	return Vector3(0, y + 0.02, -0.6)


## The corner of a fallen building: two broken walls, a toppled column.
func _ruin(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -0.5)
	var st := String(b.th.stone)
	var heights := [2.6, 2.1, 1.5, 0.9]
	for k in 4:   # back wall, broken down to the right
		b.tm.box(Vector3(-1.6 + k * 1.05, y + heights[k] * 0.5, -1.6), Vector3(1.0, heights[k], 0.6), st)
	for k in 3:   # left wall, broken toward the front
		var h: float = [2.4, 1.6, 0.7][k]
		b.tm.box(Vector3(-2.0, y + h * 0.5, -0.6 + k * 1.0), Vector3(0.6, h, 0.95), st)
	b.tm.box(Vector3(-1.2, y + 2.75, -1.6), Vector3(1.9, 0.3, 0.8), st, Vector3(0, 0, -6))
	# a toppled column across the front-right, and its drum
	b.tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(1.6, y + 0.4, 0.8)))
	b.tm.cyl(Vector3(0, -1.4, 0), 0.38, 2.8, st, 10, -1.0, true)
	b.tm.pop()
	b.tm.cyl(Vector3(2.4, y, -0.6), 0.42, 0.7, st, 10, -1.0, true)
	b.tm.box(Vector3(0.2, y + 0.04, -0.6), Vector3(2.6, 0.08, 1.6), String(b.th.floor), Vector3(0, 4, 0), false)
	_dress(b, Vector3(-1.4, y + 2.2, -1.3))
	_dress(b, Vector3(1.0, y, 1.6))
	return Vector3(-0.3, y + 0.04, -0.6)


## An overturned cart on its side, a loose wheel, the chest under the bed.
func _wreck(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -0.5)
	var wood := "boards_grey" if b.th.dress in ["sand", "embers", "heather"] else "boards"
	b.tm.push(Transform3D(Basis(Vector3.BACK, 1.15), Vector3(0.3, y + 1.1, -0.6)))
	b.tm.box(Vector3.ZERO, Vector3(0.12, 2.4, 3.2), wood, Vector3.ZERO, false)
	b.tm.box(Vector3(0.35, 1.15, 0), Vector3(0.6, 0.1, 3.2), wood, Vector3.ZERO, false)
	b.tm.box(Vector3(0.35, -1.15, 0), Vector3(0.6, 0.1, 3.2), wood, Vector3.ZERO, false)
	b.tm.pop()
	b._shape_box(Vector3(1.2, y + 0.9, -0.6), Vector3(0.6, 1.8, 3.2))
	# a wheel lying flat, another leaning on the bed, the shaft in the dirt
	b.tm.cyl(Vector3(-1.9, y + 0.02, 1.2), 0.65, 0.12, "wood_dark", 12)
	b.tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5 - 0.3), Vector3(1.55, y + 0.7, 1.2)))
	b.tm.cyl(Vector3(0, -0.06, 0), 0.65, 0.12, "wood_dark", 12)
	b.tm.pop()
	b.tm.push(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, 0.2), Vector3(-1.0, y + 0.15, -2.4)))
	b.tm.box(Vector3.ZERO, Vector3(0.12, 0.12, 2.6), "wood_dark", Vector3.ZERO, false)
	b.tm.pop()
	for k in 3:
		b.tm.box(Vector3(b.rng.randf_range(-1.8, -0.6), y + 0.1, b.rng.randf_range(-1.6, 0.6)), Vector3(0.7, 0.05, 0.25), wood, Vector3(0, b.rng.randf() * 180.0, 0), false)
	_dress(b, Vector3(-0.6, y, 1.7))
	return Vector3(0.0, y, -0.6)


## A cairn of stacked stones with a satchel or chest at its foot.
func _cairn(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -1.2)
	var st := String(b.th.stone)
	var r := 1.1
	var h := y
	for k in 6:
		b.tm.blob(Vector3(b.rng.randf_range(-0.12, 0.12), h + r * 0.35, -1.4), Vector3(r, r * 0.42, r * 0.9), st, 8, 4)
		h += r * 0.62
		r *= 0.78
	b._shape_box(Vector3(0, y + 1.0, -1.4), Vector3(2.0, 2.0, 1.8))
	for k in 5:
		var a := b.rng.randf() * TAU
		_rock_box(b, Vector3(cos(a) * 2.1, y + 0.25, -1.2 + sin(a) * 1.6), Vector3(0.45, 0.35, 0.4))
	b.tm.box(Vector3(0.9, y + 0.6, -0.5), Vector3(0.1, 1.2, 0.1), "wood_dark", Vector3(0, 0, 12), false)
	b.tm.box(Vector3(0.95, y + 1.05, -0.5), Vector3(0.6, 0.06, 0.04), "cloth_red", Vector3(0, 20, 12), false)
	return Vector3(0, y, 0.0)


## A crevice between two ice-clad rocks, half filled with snow.
func _ice(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -0.6)
	for sx in [-1.0, 1.0]:
		_rock_box(b, Vector3(sx * 1.9, y + 1.3, -0.8), Vector3(1.4, 2.0, 2.0), "rock_frost")
		b.tm.push(Transform3D(Basis(Vector3.BACK, -sx * 0.25), Vector3(sx * 1.3, y, 0.6)))
		b.tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.4, 0.2), Vector2(0.3, 1.6), Vector2(0, 2.3)], 6, "ice_block")
		b.tm.pop()
	_rock_box(b, Vector3(0, y + 1.0, -2.6), Vector3(2.4, 1.8, 1.2), "rock_frost")
	b._rock(Vector3(0, y + 2.6, -1.0), Vector3(2.2, 0.6, 1.9), "rock_frost", 0.15)
	b.tm.blob(Vector3(0, y + 3.05, -1.0), Vector3(2.0, 0.35, 1.7), "snow_cap", 9, 4)
	b.tm.blob(Vector3(0.6, y + 0.15, 0.9), Vector3(1.2, 0.35, 0.8), "snow_cap", 8, 3)
	return Vector3(0, y, -0.7)


## A cluster of tall crystals leaning over the chest.
func _crystals(b: SecretBuilder) -> Vector3:
	var y := b._g(0, -0.4)
	for k in 9:
		var a := PI + (k - 4) * 0.62
		var d := Vector3(sin(a), 0, cos(a))
		var p := Vector3(0, y - 0.3, -0.4) + d * b.rng.randf_range(1.5, 2.2)
		var lean := (Vector3.UP - d * 0.5 + Vector3(0, 0, 0.2)).normalized()
		b.tm.push(Transform3D(Basis(Quaternion(Vector3.UP, lean)), p))
		var hh := b.rng.randf_range(1.8, 3.6)
		b.tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.42, 0.3), Vector2(0.36, hh * 0.8), Vector2(0, hh)], 6, "prism" if k % 3 != 0 else "prism_teal")
		b.tm.pop()
		if absf(wrapf(a, -PI, PI)) > 0.8:
			var sh := CylinderShape3D.new()
			sh.radius = 0.45
			sh.height = 2.2
			b.tm.add_shape(sh, Transform3D(Basis(), p + Vector3(0, 1.1, 0)))
	_rock_box(b, Vector3(0, y + 0.6, -2.4), Vector3(1.8, 1.1, 1.0), "rock_lilac")
	b._light(Vector3(0, y + 1.6, -0.6), 0.9, 6.0)
	for l in b._lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.omni_range = l[2]
		light.light_energy = l[3]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 20.0
		b.root.add_child(light)
	b._lights.clear()
	return Vector3(0, y, -0.4)


## A tuft of the region's plants (or snow, sand, embers) to half-hide a gap.
func _dress(b: SecretBuilder, at: Vector3) -> void:
	match String(b.th.dress):
		"ice":
			b.tm.blob(at + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.7), "snow_cap", 8, 3)
		"sand":
			b.tm.blob(at + Vector3(0, 0.1, 0), Vector3(1.0, 0.3, 0.7), "sand_plain", 8, 3)
		"embers":
			b.tm.blob(at + Vector3(0, 0.15, 0), Vector3(0.5, 0.2, 0.5), "obsidian", 6, 3)
		"crystals":
			b.tm.lathe(at, [Vector2(0, 0), Vector2(0.18, 0.1), Vector2(0.14, 0.7), Vector2(0, 1.0)], 6, "prism")
		"heather":
			b.tm.blob(at + Vector3(0, 0.35, 0), Vector3(0.9, 0.5, 0.7), "leaf_autumn", 7, 4)
		"mushrooms", "mire":
			b.tm.blob(at + Vector3(0, 0.4, 0), Vector3(0.9, 0.6, 0.7), "leaf_dark", 7, 4)
		_:
			b.tm.blob(at + Vector3(0, 0.4, 0), Vector3(0.9, 0.6, 0.7), "hedge", 7, 4)


## A few slow gold sparkles over the chest, only seen up close.
func _glint(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Glint"
	p.position = at
	p.amount = 4
	p.lifetime = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.5, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var m := SphereMesh.new()
	m.radius = 0.035
	m.height = 0.07
	m.radial_segments = 6
	m.rings = 3
	m.material = SecretMats.get_mat("gold_glint")
	p.mesh = m
	p.emitting = false
	p.visible = false
	parent.add_child(p)
	return p


# --- Finding them ------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.3:
		return
	_t = 0.0
	var secrets := get_node_or_null("/root/Secrets")
	var p: Node3D = secrets.player_body() if secrets else null
	if p == null:
		return
	var pp := p.global_position
	var found := found_map()
	for s in stashes:
		var d := pp.distance_to(s.pos)
		if d > 60.0:
			var gl: Variant = s.get("glint")
			if gl is CPUParticles3D and (gl as CPUParticles3D).visible:
				(gl as CPUParticles3D).visible = false
				(gl as CPUParticles3D).emitting = false
			continue
		var g: Variant = s.get("glint")
		if g is CPUParticles3D and is_instance_valid(g):
			var on := d < GLINT_RANGE
			if (g as CPUParticles3D).visible != on:
				(g as CPUParticles3D).visible = on
				(g as CPUParticles3D).emitting = on
		if d < FIND_RADIUS and absf(pp.y - float(s.pos.y)) < 4.0 and not found.has(String(s.key)):
			_discover(s, secrets)


func _discover(s: Dictionary, secrets: Node) -> void:
	var found := found_map()
	found[String(s.key)] = true
	var g: Variant = s.get("glint")
	if g is CPUParticles3D and is_instance_valid(g):
		(g as CPUParticles3D).emitting = false
		(g as Node).queue_free()
	s.erase("glint")
	var xp := 10 + int(s.tier) * 10
	var in_beyond := true
	PlayerData.add_xp(xp, in_beyond)
	SecretSfx.play("discover", self, 1.25, -6.0)
	if secrets and secrets.has_method("notice"):
		secrets.notice("Hidden cache found  (%d of %d)" % [found.size(), total()], 4.0)
	Combat.events.notice.emit("+%d experience (carried home)" % xp)
