extends RefCounted
## The Wallwood spilling into the town. South of z -196 the wood thins
## out in clumps: grown trees first, then young ones, saplings and ferns, then
## single bushes in the meadow. Streets, doors and yards keep a clear margin, so
## the way through is always open.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SOUTH := -98.0     ## nothing of the wood grows south of this
const NORTH := -196.0    ## where the Wallwood's own planting takes over
const STEP := 5.5
const ROAD_MARGIN := 2.6


## `town` is the TownBuilder, `tm` collects the plants and the trunks to bump
## into, `trees` are the spots (Vector2) already taken. What would stand inside a
## house that outgrew its plot goes to `spare` (TownBuilder._outgrow).
static func grow(town, tm: TownMesh, trees: Array, spare: TownMesh) -> void:
	var rng := RandomNumberGenerator.new()   # its own: nothing else in town moves
	rng.seed = town.town_seed + 433
	var clumps := FastNoiseLite.new()
	clumps.seed = town.town_seed + 5
	clumps.frequency = 0.021
	var taken := trees.duplicate()
	var z := NORTH
	while z < SOUTH:
		await Pace.rest("town: wood edge")
		var x := -256.0
		while x < 256.0:
			var p := Vector2(x + rng.randf_range(-2.4, 2.4), z + rng.randf_range(-2.4, 2.4))
			x += STEP
			# 1 at the edge of the Wallwood, 0 deep in town, with tongues and bays
			var near := clampf((SOUTH - p.y) / (SOUTH - NORTH) + clumps.get_noise_2dv(p) * 0.55, 0.0, 1.0)
			var roll := rng.randf()
			if roll > near * near * 0.8 or not _free(town, p, ROAD_MARGIN, 4.5):
				continue
			var at := Vector3(p.x, town._gy(p.x, p.y), p.y)
			var kind := rng.randf()
			var to := spare if town._taken(p, 4.0) or (kind < 0.72 and Rise.heath(p.x, p.y) > 0.35) else tm      # (nothing tall before the fissure)
			if kind < 0.42 * near + 0.06 and _room(taken, p, 5.2):
				taken.append(p)
				TownProps.tree(to, at, rng, _species(rng), lerpf(0.6, 1.1, near) * rng.randf_range(0.85, 1.2))
				_skirt(town, to, p, rng, near)
			elif kind < 0.72 and _room(taken, p, 2.6):
				_plant(to, ["oak", "aspen", "spruce", "spruce"][rng.randi() % 4], at, rng.randf_range(0.2, 0.42), rng)
			else:
				_plant(to, ["fern", "fern", "shrub"][rng.randi() % 3], at, rng.randf_range(0.7, 1.25), rng)
		z += STEP


## Ferns and low bushes in the shade of a tree.
static func _skirt(town, tm: TownMesh, p: Vector2, rng: RandomNumberGenerator, near: float) -> void:
	for k in rng.randi_range(0, 1 + int(near * 3.0)):
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.2, 3.2)
		if _free(town, q, 2.0, 2.0):
			_plant(tm, "fern" if rng.randf() < 0.7 else "shrub", Vector3(q.x, town._gy(q.x, q.y), q.y), rng.randf_range(0.55, 1.1), rng)


static func _plant(tm: TownMesh, kind: String, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var c := Color(0.26, 0.4, 0.18).lerp(Color(0.4, 0.48, 0.22), rng.randf())
	if kind == "spruce":
		c = Color(0.18, 0.3, 0.18).lerp(Color(0.26, 0.36, 0.2), rng.randf())
	tm.plants.append([kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), at), c])


static func _species(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	return "oak" if r < 0.45 else ("pine" if r < 0.72 else ("silver" if r < 0.9 else "autumn"))


static func _room(taken: Array, p: Vector2, r: float) -> bool:
	for q: Vector2 in taken:
		if q.distance_squared_to(p) < r * r:
			return false
	return true


static func _free(town, p: Vector2, road: float, house: float) -> bool:
	if town.ground._cell(town.ground.carve, p.x, p.y) > 0.1:
		return false
	if town._hits_footprint(p, house) or town._no_planting(p.x, p.y, 0.2) or town._in_homestead(p):
		return false
	var r: Dictionary = town.nearest_road(p)
	return not r.has("w") or float(r.dist) > float(r.w) * 0.5 + road
