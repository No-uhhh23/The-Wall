class_name Habitats
extends RefCounted
## Where each creature of the land beyond is found, for the Map tab. It asks the same data the spawner does
## (MobCatalog "biomes" and "lands", RimLife, RimHomes, castles, lairs), so a creature moved there moves here.
## Which land lies where comes with the chart (MapCharts.life: one code per cell, see code_at()).

const NOBODY := 0                 # sea, cliffs, off the mountain
const LANDS_FROM := 16            # below: 1 + biome of the old squares; from here: land * 8 + lake + 1
const BRINK := 128                # added near the rim of the world, where the cloud rays sail
const BRINK_WIDE := 170.0
const DUSK := 0.5                 # night creatures and day creatures alike
const DEN_REACH := 150.0          # how far round a lair or a castle the chart is coloured
const FEWEST := 0.22              # the faintest colour that still reads as "here"
const HOME_NAMES := {"tusk_ring": "Tusk ring", "lynx_den": "Lynx den", "owl_roost": "Owl roost", "skua_ledge": "Skua ledge",
	"false_beacon": "False beacon", "tide_heap": "Tide heap", "scarab_mound": "Scarab mound", "cobra_nest": "Cobra nest",
	"quill_wallow": "Wallow", "horn_stone": "Horn stone", "crawler_cone": "Vent cone", "mud_slide": "Mud slide",
	"otter_holt": "Otter holt", "raider_camp": "Raider camp"}
## Those with no country of their own.
const ANYWHERE := {
	&"filch": "Calls no place home. It turns up wherever there is something to steal.",
	&"mimic": "Calls no place home. Any chest beyond the Wall could be one.",
}


## What the chart's painter writes for a cell (it runs on a worker thread and only reads).
static func code_at(gen: BeyondWorldGen, x: float, z: float, h: float, biome: int, steep: float, from_rim: float) -> int:
	var code := NOBODY
	if h > BeyondWorldGen.SEA_LEVEL + 0.6 and steep > 0.72 and from_rim > 120.0 and z < BeyondWorldGen.HALF - 120.0:
		if BeyondWorldGen.inside(x, z):
			code = 1 + biome
		else:
			var land := 0
			var best := INF
			for i in BeyondRim.LANDS.size():
				var d: float = Vector2(x, z).distance_to(BeyondRim.LANDS[i][1]) / float(BeyondRim.LANDS[i][2])
				if d < best:
					best = d
					land = i
			var lake := 0
			for i in BeyondRim.LAKES.size():
				if h < RimLife.LAKE_LOW and Vector2(x, z).distance_to(BeyondRim.LAKES[i][1]) < RimLife.LAKE_REACH:
					lake = i + 1
			code = LANDS_FROM + land * 8 + lake
	if from_rim > 0.0 and from_rim < BRINK_WIDE and z < BeyondWorldGen.HALF - 300.0:
		code += BRINK
	return code


## Whether the map has anything to show for it.
static func has_place(id: StringName) -> bool:
	return not ANYWHERE.has(id)


## A sentence about when and where, or "".
static func note(id: StringName) -> String:
	if ANYWHERE.has(id):
		return ANYWHERE[id]
	var from := parent_of(id)
	if from != &"":
		return "Bursts out of the %s when it dies." % MobCatalog.MOBS[from].name
	var d: Dictionary = MobCatalog.MOBS[id]
	if id == &"cloud_ray":
		return "Sails along the rim of the world, over the clouds."
	if d.get("boss", false):
		return "It has one lair, and keeps to it."
	if d.get("garrison", false):
		return "Holds the castles, forts and watchtowers."
	if d.get("hours", "") == "night":
		return "Mostly out at night."
	return ""


## Who bursts into this one on dying, or &"".
static func parent_of(id: StringName) -> StringName:
	for other: StringName in MobCatalog.MOBS:
		if StringName(MobCatalog.MOBS[other].get("splits", {}).get("into", &"")) == id:
			return other
	return &""


## 0..1 for every place that has a name: [[name, how likely a pack there is this one]], likeliest first.
static func places(id: StringName) -> Array:
	var from := parent_of(id)
	if from != &"":
		return places(from)
	var out: Array = []
	for b in BeyondWorldGen.BIOMES:
		out.append([BeyondWorldGen.BIOME_NAMES[b], _share(id, _weights(1 + b))])
	for i in BeyondRim.LANDS.size():
		out.append([BeyondRim.LANDS[i][0], _share(id, _weights(LANDS_FROM + i * 8))])
	for i in BeyondRim.LAKES.size():
		out.append([BeyondRim.LAKES[i][0], _share(id, RimLife.weights_in("", BeyondRim.LAKES[i][0], DUSK))])
	out = out.filter(func(p: Array) -> bool: return p[1] > 0.0)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## Single spots: lairs, castles, homes. [{name, xz, main}] (main: worth a line in the list)
static func dens(id: StringName) -> Array:
	var out: Array = []
	var d: Dictionary = MobCatalog.MOBS[id]
	if HiddenMounts.LAIRS.has(id):
		out.append({"name": HiddenMounts.LAIRS[id].title, "xz": HiddenMounts.LAIRS[id].at, "main": true})
	elif d.get("boss", false):
		var lair: Dictionary = d.get("lair", {})
		if lair.has("landmark"):
			out.append({"name": String(lair.landmark), "xz": _landmark(String(lair.landmark)), "main": true})
		elif BeyondTravel.SPAWNS.has(lair.get("near", &"")):
			# (not named after the gate it is near: a gate that isn't open yet is on no map)
			out.append({"name": "Its lair", "xz": BeyondTravel.SPAWNS[lair.near].xz + lair.get("offset", Vector2.ZERO), "main": true})
	elif d.get("garrison", false):
		var own: bool = RimLife.garrison_kind("Windhallow", &"revenant") == id or RimLife.garrison_kind("Windhallow", &"revenant_archer") == id
		for n: String in BeyondLandmarks.SITES:
			if BeyondLandmarks.SITES[n][0] == "castle" and (n == "Windhallow") == own:
				out.append({"name": n, "xz": _landmark(n), "main": true})
		if not own:
			for n: Dictionary in _nodes():
				if n.kind in ["fort_ruin", "watchtower"]:
					out.append({"name": n.name, "xz": n.xz, "main": false})
	elif id == &"snuffling":
		out.append({"name": "Candlewake", "xz": BeyondWorldGen.TOWNS["Candlewake"][0], "main": true})
	for h: Array in RimHomes.AT:
		if RimHomes.KINDS[h[0]].mob == id:
			out.append({"name": HOME_NAMES.get(h[0], "Den"), "xz": Vector2(h[1], h[2]), "main": false})
	return out


## New heroes meet these round the first gate, whatever lives there later (EconomyBalance).
static func at_first_gate(id: StringName) -> bool:
	return EconomyBalance.is_green() and EconomyBalance.START_MOBS.has(id)


## The colouring for the chart: one byte a cell, 0 where it is not found, brightest where it is likeliest.
## Null until the chart is drawn.
static func mask(id: StringName) -> Image:
	var life := MapCharts.life
	if life == null:
		return null
	var from := parent_of(id)
	if from != &"":
		return mask(from)
	var codes := life.get_data()
	var w := life.get_width()
	var share := PackedFloat32Array()
	share.resize(256)
	var most := 0.0
	for c in range(1, LANDS_FROM + BeyondRim.LANDS.size() * 8):
		share[c] = _share(id, _weights(c))
		share[c + BRINK] = share[c]
		most = maxf(most, share[c])
	var lut := PackedByteArray()
	lut.resize(256)
	for c in 256:
		var v := lerpf(FEWEST, 1.0, share[c] / most) if share[c] > 0.0 else 0.0
		if id == &"cloud_ray" and c >= BRINK:
			v = 1.0
		lut[c] = roundi(v * 255.0)
	var out := PackedByteArray()
	out.resize(codes.size())
	for i in codes.size():
		out[i] = lut[codes[i]]
	for den: Dictionary in dens(id):
		_spot(out, codes, w, den.xz, DEN_REACH, 1.0, false)
	if at_first_gate(id):
		_spot(out, codes, w, BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz, EconomyBalance.START_RADIUS, 0.8, true)
	return Image.create_from_data(w, life.get_height(), false, Image.FORMAT_L8, out)


## Colours the cells within `reach` metres of `xz`, fading outward; only where something can stand if `dry`.
static func _spot(out: PackedByteArray, codes: PackedByteArray, w: int, xz: Vector2, reach: float, top: float, dry: bool) -> void:
	var sheet := MapCharts.world_rect()
	var cell := sheet.size.x / w
	var at := (xz - sheet.position) / cell
	var r := reach / cell
	for y in range(maxi(0, floori(at.y - r)), mini(codes.size() / w - 1, ceili(at.y + r)) + 1):
		for x in range(maxi(0, floori(at.x - r)), mini(w - 1, ceili(at.x + r)) + 1):
			var far := Vector2(x + 0.5, y + 0.5).distance_to(at) / r
			if far < 1.0 and not (dry and codes[y * w + x] % BRINK == NOBODY):
				out[y * w + x] = maxi(out[y * w + x], roundi(255.0 * top * minf(1.0, (1.0 - far) * 3.0)))


static func _share(id: StringName, weights: Dictionary) -> float:
	if not weights.has(id):
		return 0.0
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	return float(weights[id]) / maxf(total, 0.001)


static func _weights(code: int) -> Dictionary:
	if code >= LANDS_FROM:
		var lake := (code - LANDS_FROM) % 8
		if lake > BeyondRim.LAKES.size():
			return {}
		return RimLife.weights_in(BeyondRim.LANDS[(code - LANDS_FROM) / 8][0], BeyondRim.LAKES[lake - 1][0] if lake else "", DUSK)
	var out := {}
	if code >= 1 and code <= BeyondWorldGen.BIOMES:
		for id: StringName in MobCatalog.for_biome(code - 1):
			out[id] = float(MobCatalog.MOBS[id].get("weight", 1.0))
	return out


static var _trail_nodes: Array = []

static func _nodes() -> Array:
	if _trail_nodes.is_empty():
		_trail_nodes = preload("res://scripts/beyond/beyond_trails.gd").load_stored().get("nodes", [])
	return _trail_nodes


## Where a landmark really stands: where its trail ends, for those the hint in SITES is only a hint.
static func _landmark(title: String) -> Vector2:
	for n: Dictionary in _nodes():
		if n.name == title:
			return n.xz
	return BeyondLandmarks.placed_xz(title)
