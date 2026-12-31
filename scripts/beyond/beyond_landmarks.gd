class_name BeyondLandmarks
extends Node3D
## Big, recognisable things to steer by (and get lost between):
## six themed castles (BeyondCastles), eight hand-shaped sites (BeyondSites),
## the Beacon (a colossal glowing crystal seen from everywhere), floating
## islands over the Shimmerglass Wilds (BeyondIsles), a stone arch in the
## badlands, the ribs of a fallen titan, and standing stones. Each landmark is a Node3D in group "beyond_landmarks"
## with a `landmark_name` meta, so later systems (map, quests, monster lairs)
## can find them.

## name -> [kind, approximate world XZ, region (optional)]. A site with a
## region is placed on the flattest open ground of that region near its XZ,
## well apart from the other sites and the way-in shafts; others are nudged
## to flat ground.
## Castles take their look from the region they stand in (BeyondCastles.THEMES);
## the other kinds are hand-shaped sites (BeyondSites) or the older pieces below.
const SITES := {
	"Beacon of Aster": ["beacon", Vector2(-80, -120)],
	"Ruins of Caer Vel": ["castle", Vector2(-1500, 900), BeyondWorldGen.Biome.VALE],
	"Hollowmere Keep": ["castle", Vector2(-1150, -1050), BeyondWorldGen.Biome.HIGHLANDS],
	"Duskhold": ["castle", Vector2(1000, 720), BeyondWorldGen.Biome.ASHEN],
	"Thornwatch": ["castle", Vector2(900, 1300), BeyondWorldGen.Biome.SHIMMER],
	"Frostfang Citadel": ["castle", Vector2(-1300, -300), BeyondWorldGen.Biome.FROSTPEAKS],
	"Sunscar Bastion": ["castle", Vector2(100, -850), BeyondWorldGen.Biome.BADLANDS],
	"Windhallow": ["castle", Vector2(4418, -1376), BeyondWorldGen.Biome.VALE],
	"The Elder Tree": ["elder_tree", Vector2(-760, -1000), BeyondWorldGen.Biome.DEEPWOOD],
	"The Drowned Temple": ["drowned_temple", Vector2(640, -1300), BeyondWorldGen.Biome.MIREFEN],
	"The Geode Crown": ["geode", Vector2(-300, 1350), BeyondWorldGen.Biome.SHIMMER],
	"The Ember Forge": ["forge", Vector2(1000, 380), BeyondWorldGen.Biome.ASHEN],
	"The Sunken Colossus": ["colossus", Vector2(150, 1650), BeyondWorldGen.Biome.BADLANDS],
	"The Frozen Falls": ["frozen_falls", Vector2(-700, -380), BeyondWorldGen.Biome.FROSTPEAKS],
	"The Giant's Stair": ["giants_stair", Vector2(100, -1400), BeyondWorldGen.Biome.HIGHLANDS],
	"Millbrook": ["hamlet", Vector2(-1250, 700), BeyondWorldGen.Biome.VALE],
	"The Sunscar Arch": ["arch", Vector2(380, -650)],
	"Titan's Ribs": ["ribs", Vector2(1450, -250)],
	"The Old Circle": ["circle", Vector2(-200, 1450)],
	"The Watchers": ["circle", Vector2(640, 220)],
}
## Where the open-ground sites were found (site_spots). Kept, so that a small change of the hills moves none of them:
## saves, trails and maps know these spots. A new site needs none: it is looked for near its hint.
const STANDS := {
	"Beacon of Aster": Vector2(24.000, -96.000),
	"The Elder Tree": Vector2(-537.489, -1089.938),
	"The Drowned Temple": Vector2(815.951, -1304.151),
	"The Geode Crown": Vector2(-369.535, 1242.534),
	"The Ember Forge": Vector2(1407.073, 294.279),
	"The Sunken Colossus": Vector2(302.862, 1315.250),
	"The Frozen Falls": Vector2(-758.657, -0.507),
	"The Giant's Stair": Vector2(52.095, -1403.013),
	"Millbrook": Vector2(-882.454, 681.717),
	"The Sunscar Arch": Vector2(468.000, -698.000),
	"Titan's Ribs": Vector2(1370.000, -162.000),
	"The Old Circle": Vector2(-200.000, 1514.000),
	"The Watchers": Vector2(672.000, 108.000),
}


## Region (BeyondWorldGen.Biome) -> castle theme.
const CASTLE_THEMES := ["vale", "highlands", "frost", "badlands", "mire", "ashen", "shimmer", "highlands"]

static func castle_theme(castle: String, biome: int) -> String:
	return "gale" if castle == "Windhallow" else CASTLE_THEMES[biome]


const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var gen: BeyondWorldGen
var _rng := RandomNumberGenerator.new()


const SITES_VERSION := 3


func build(world: BeyondWorldGen) -> void:
	gen = world
	_rng.seed = BeyondWorldGen.SEED + 300
	var site_seed := 0
	var placed: Array = []
	var where := {}
	# Where every site stands: wide searches over the land, only reading it, so
	# all done in one worker job and kept in user://cache (bump SITES_VERSION
	# when the searches change).
	var spots: Array = await Pace.cached("beyond_sites", [SITES_VERSION, BeyondWorldGen.VERSION, BeyondWorldGen.passes_key(), BeyondWorldGen.SEED, SITES, BeyondWorldGen.CASTLES], func() -> Array:
		var found := site_spots()
		return found, "landmarks: find sites")
	# The castles' drawings start now, side by side, with the same theme and seed
	# as in the loop below (BeyondCastles.draw_ahead).
	var castles: Array = []
	var k := 0
	for site_name in SITES:
		k += 1
		if SITES[site_name][0] == "castle":
			var at: Vector2 = spots[k - 1]
			castles.append([castle_theme(site_name, gen.biome_at(at.x, at.y)), BeyondWorldGen.SEED + k * 7919])
	BeyondCastles.draw_ahead(castles)
	for site_name in SITES:
		site_seed += 1
		var kind: String = SITES[site_name][0]
		var is_castle := kind == "castle"
		var xz: Vector2 = spots[placed.size()]
		placed.append(xz)
		where[site_name] = xz
		var root := Node3D.new()
		root.name = (site_name as String).replace(" ", "").replace("'", "")
		root.set_meta("landmark_name", site_name)
		root.set_meta("landmark_kind", kind)
		root.add_to_group("beyond_landmarks")
		root.position = Vector3(xz.x, _footing(xz, 18.0), xz.y)
		root.rotation.y = _rng.randf() * TAU
		if is_castle or kind in BeyondSitesKinds:
			# Face the way people arrive: toward the nearest way-in.
			root.rotation.y = _facing_nearest_spawn(xz)
		if is_castle:
			root.rotation.y = BeyondWorldGen.CASTLES[site_name][2]
			root.position.y = BeyondWorldGen.CASTLES[site_name][1]
		if kind in BeyondSitesKinds:
			root.position.y = gen.height_at(xz.x, xz.y)
		add_child(root)
		match kind:
			"beacon": await Monuments.new(root, gen).beacon()
			"castle":
				root.add_to_group("beyond_castles")
				await BeyondCastles.build(root, gen, castle_theme(site_name, gen.biome_at(xz.x, xz.y)), BeyondWorldGen.SEED + site_seed * 7919)
			"arch": await Monuments.new(root, gen).arch()
			"ribs": await Monuments.new(root, gen).ribs()
			"circle": await Monuments.new(root, gen).circle(_rng, site_name == "The Watchers")
			_:
				await BeyondSites.build(root, gen, kind, BeyondWorldGen.SEED + site_seed * 7919)
		await Pace.rest("landmark: " + site_name)
	await BeyondIsles.build(self, gen, _rng, 9)
	await Pace.rest("landmark: isles")
	# Remember where each landmark really stands (placement can move it ~200 m
	# from its SITES hint), so the outpost recommends the right shaft.
	where["v"] = BeyondWorldGen.VERSION
	SaveGame.extra["landmark_xz"] = where


## Where every site stands, in SITES order. Castles have their own hills
## (BeyondWorldGen.CASTLES); the others look for flat ground near their hint.
func site_spots() -> Array:
	var found: Array = []
	for n: String in SITES:
		var e: Array = SITES[n]
		if BeyondWorldGen.CASTLES.has(n):
			found.append(BeyondWorldGen.CASTLES[n][0])
		elif STANDS.has(n):
			found.append(STANDS[n])
		else:
			found.append(_find_site(e[1], e[2], found) if e.size() > 2 else gen.find_flat(e[1], 160.0, 3.0))
	return found


## Where a landmark stands: its real placement once the land beyond has been
## built on this save (same world version), else its SITES hint.
static func placed_xz(site_name: String) -> Vector2:
	var w: Dictionary = SaveGame.extra.get("landmark_xz", {})
	if int(w.get("v", -1)) >= 12 and w.get(site_name) is Vector2:
		return w[site_name]
	return SITES[site_name][1] if SITES.has(site_name) else Vector2.ZERO


const BeyondSitesKinds := ["elder_tree", "drowned_temple", "geode", "forge", "colossus", "frozen_falls", "giants_stair", "hamlet"]


## Flattest open spot of `region` near `hint`: inside the region (not on its
## border), dry, away from other sites and from spawns.
func _find_site(hint: Vector2, region: int, placed: Array) -> Vector2:
	var best := gen.find_flat(hint, 160.0, 3.0)
	var best_score := -INF
	var lim := BeyondWorldGen.HALF - 280.0
	for ri in 36:
		var radius := ri * 16.0
		var n := maxi(1, ri * 6)
		for k in n:
			var q := hint + Vector2.from_angle(TAU * k / n + ri * 0.37) * radius
			if absf(q.x) > lim or q.y < -lim or q.y > BeyondWorldGen.HALF - 200.0:
				continue
			if gen.biome_at(q.x, q.y) != region:
				continue
			var h := gen.height_at(q.x, q.y)
			if h < 2.5:
				continue
			var ok := true
			for p: Vector2 in placed:
				if p.distance_to(q) < 230.0:
					ok = false
					break
			if ok:
				for sp in BeyondTravel.SPAWNS:
					if (BeyondTravel.SPAWNS[sp].xz as Vector2).distance_to(q) < 140.0:
						ok = false
						break
			if not ok:
				continue
			var score := -radius * 0.025
			for a in 8:
				var o := Vector2.from_angle(a * TAU / 8.0)
				score -= absf(gen.height_at(q.x + o.x * 28.0, q.y + o.y * 28.0) - h) * 1.0
				score -= absf(gen.height_at(q.x + o.x * 14.0, q.y + o.y * 14.0) - h) * 1.5
				if gen.biome_at(q.x + o.x * 60.0, q.y + o.y * 60.0) != region:
					score -= 6.0
			if score > best_score:
				best_score = score
				best = q
	return best


## Yaw that turns local -Z toward the nearest spawn (way in from the Wall).
func _facing_nearest_spawn(xz: Vector2) -> float:
	var best := Vector2.ZERO
	var best_d := INF
	for k in BeyondTravel.SPAWNS:
		var p: Vector2 = BeyondTravel.SPAWNS[k].xz
		var d := p.distance_to(xz)
		if d < best_d:
			best_d = d
			best = p
	var dir := best - xz
	return atan2(-dir.x, -dir.y)


## Landmark root by display name (e.g. "Duskhold"), or null.
func find_landmark(display_name: String) -> Node3D:
	for c in get_children():
		if c.get_meta("landmark_name", "") == display_name:
			return c
	return null


## Lowest ground under a footprint, so buildings sit in, not above, slopes.
func _footing(xz: Vector2, radius: float) -> float:
	var h := gen.height_at(xz.x, xz.y)
	for a in 8:
		var o := Vector2.from_angle(a * TAU / 8.0) * radius
		h = minf(h, gen.height_at(xz.x + o.x, xz.y + o.y))
	return h
