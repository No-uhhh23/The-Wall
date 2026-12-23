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
const SEEN_FROM := 420.0
const Pieces := preload("res://scripts/secrets/stash_pieces.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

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
		await root._build_one(s, BeyondWorldGen.SEED + 31337 + i * 71)
		if not is_instance_valid(root) or not root.is_inside_tree():   # the place was left
			return null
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
	var place := await raise(node, gen, String(s.kind), int(s.region), seed_value)
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var entry := {"key": s.key, "pos": s.pos, "tier": s.tier, "kind": s.kind, "region": s.region}
	if not "--no-loot" in OS.get_cmdline_user_args():
		var cache := LootCache.spawn(node, node.global_transform * place, LootTables.theme_of_region(s.region), int(s.tier), s.yaw)
		cache.settle_from = 0.6      # under whatever leans over it
		entry["cache"] = cache
	if not found_map().has(String(s.key)):
		entry["glint"] = _glint(node, place + Vector3(0, 0.75, 0.1))
	stashes.append(entry)


## Models one hiding place under `node`, which already stands where it belongs.
## Returns where the chest goes, in the node's space.
static func raise(node: Node3D, g: BeyondWorldGen, kind: String, region: int, seed_value: int) -> Vector3:
	var piece = Pieces.plan(g, node.transform, region, BeyondStructures.LOOK[region], seed_value)
	await Pace.on_worker(func() -> void: piece.shape_stash(kind), "stash: shape")
	if not is_instance_valid(node) or not node.is_inside_tree():
		return Vector3.ZERO
	await piece.finish(node)
	if is_instance_valid(node):
		for c in node.get_children():
			if c is GeometryInstance3D:
				c.visibility_range_end = minf(c.visibility_range_end, SEEN_FROM) if c.visibility_range_end > 0.0 else SEEN_FROM
	return piece.chest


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


## Where the nearest chest nobody has found lies, or Vector3.INF (Mount smells it).
func nearest_hidden(from: Vector3, within: float) -> Vector3:
	var best := Vector3.INF
	var found := found_map()
	for s in stashes:
		var d := from.distance_to(s.pos)
		if d < within and not found.has(String(s.key)):
			within = d
			best = s.pos
	return best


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
